extends "res://tests/test_case.gd"
## Generated audio, measured on the exact buffers the game plays: no clipping, no DC offset, no click at
## the music loop's seam or at the start and end of a cue, and the loudness of each recorded in the log.

const CLIP := 0.9
const DC_MAX := 0.001


func _ms(seconds: float) -> int:
	return int(seconds * Synth.RATE)


func _rms(buf: PackedFloat32Array) -> float:
	var s := 0.0
	for v in buf:
		s += v * v
	return sqrt(s / maxf(1.0, float(buf.size())))


func test_music_loop_levels_and_seam() -> void:
	var t0 := Time.get_ticks_msec()
	var buf := Synth.music()
	var ms := Time.get_ticks_msec() - t0
	eq(buf.size(), int(Synth.MUSIC_SECONDS * Synth.RATE), "the loop is %.0f s long" % Synth.MUSIC_SECONDS)
	var peak := Synth.peak(buf)
	check(peak <= CLIP, "music peak %.3f stays below %.2f (no clipping)" % [peak, CLIP])
	check(peak >= 0.3, "music is not silent (peak %.3f)" % peak)
	var dc := Synth.dc(buf)
	check(absf(dc) < DC_MAX, "music DC offset %.6f is below %.3f" % [dc, DC_MAX])
	# The seam: the jump from the last sample back to the first must look like any other step.
	var inside := Synth.max_step(buf)
	var seam := absf(buf[0] - buf[buf.size() - 1])
	check(seam <= inside, "loop seam step %.4f is no larger than the largest step inside the loop (%.4f)" % [seam, inside])
	check(seam < 0.02, "loop seam step %.4f is below 0.02 (no click)" % seam)
	# Around the seam, the waveform's slope continues: compare the two steps either side of it.
	var before := absf(buf[buf.size() - 1] - buf[buf.size() - 2])
	var after := absf(buf[1] - buf[0])
	check(absf(seam - (before + after) * 0.5) < 0.01, "the slope runs through the seam (%.4f between %.4f and %.4f)" % [seam, before, after])
	note("music loop: %.1f s, peak %.3f (%.1f dBFS), RMS %.1f dBFS, DC %.6f, seam step %.4f, largest inner step %.4f, made in %d ms" % [
		Synth.MUSIC_SECONDS, peak, 20.0 * log(peak) / log(10.0), Synth.rms_db(buf), dc, seam, inside, ms])


func test_music_is_deterministic() -> void:
	var a := Synth.music()
	var b := Synth.music()
	eq(a.size(), b.size(), "same length twice")
	check(a == b, "the loop is generated sample for sample the same every time")


func test_every_cue_levels_and_ends() -> void:
	for name in Synth.SFX_NAMES:
		var buf := Synth.sfx(name)
		var peak := Synth.peak(buf)
		check(buf.size() > 0, "%s has samples" % name)
		check(peak <= CLIP, "%s peak %.3f stays below %.2f" % [name, peak, CLIP])
		check(peak > 0.05, "%s is audible (peak %.3f)" % [name, peak])
		var dc := Synth.dc(buf)
		check(absf(dc) < DC_MAX, "%s DC offset %.6f" % [name, dc])
		# Note ends: the first and last samples sit at (almost) zero and the last 2 ms are near silence,
		# so starting or stopping a cue does not click.
		check(absf(buf[0]) < 0.01, "%s starts at zero (%.4f)" % [name, buf[0]])
		check(absf(buf[buf.size() - 1]) < 0.01, "%s ends at zero (%.4f)" % [name, buf[buf.size() - 1]])
		var tail := buf.slice(buf.size() - _ms(0.002))
		check(_rms(tail) < 0.01, "%s fades out: last 2 ms RMS %.4f" % [name, _rms(tail)])
		note("%-8s %.2f s  peak %.3f  RMS %.1f dBFS  DC %.6f  first %.4f  last %.4f" % [name, buf.size() / float(Synth.RATE), peak, Synth.rms_db(buf), dc, buf[0], buf[buf.size() - 1]])


func test_streams_are_16_bit_and_loop_where_needed() -> void:
	var cue := Synth.to_stream(Synth.sfx("click"), false)
	eq(cue.format, AudioStreamWAV.FORMAT_16_BITS, "cues are 16-bit")
	eq(cue.mix_rate, Synth.RATE, "cue sample rate")
	eq(cue.loop_mode, AudioStreamWAV.LOOP_DISABLED, "cues do not loop")
	eq(cue.data.size(), Synth.sfx("click").size() * 2, "two bytes per sample")
	var buf := Synth.music()
	var loop := Synth.to_stream(buf, true)
	eq(loop.loop_mode, AudioStreamWAV.LOOP_FORWARD, "the music loops")
	eq(loop.loop_end, buf.size(), "the loop covers the whole buffer")
	# No sample is clamped by the 16-bit conversion (the peak check above leaves headroom).
	var clamped := 0
	for i in buf.size():
		var v := buf[i] * 32767.0
		if v > 32767.0 or v < -32768.0:
			clamped += 1
	eq(clamped, 0, "no sample clamped when converted to 16 bits")
