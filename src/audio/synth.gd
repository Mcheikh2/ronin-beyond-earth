class_name Synth
extends RefCounted
## Every sound in the game is generated here from code: a slow ambient loop for the chart room and short
## instrument-panel cues. Buffers are mono floats in -1..1; [method to_stream] turns them into 16-bit
## AudioStreamWAV. All generation is deterministic (no clock, no global random), so tests can measure the
## exact buffers the game plays: peak level, DC offset, clicks at the loop seam and at note ends.

const RATE := 22050
const TABLE_SIZE := 4096
const MUSIC_SECONDS := 32.0
## The loop's drone notes complete a whole number of cycles in MUSIC_SECONDS, so the seam is continuous.
const DRONE_HZ := [55.0, 82.5]
const PEAK := 0.89

const SFX_NAMES := ["click", "open", "close", "cycle", "contact", "battle", "event", "research", "error", "victory", "defeat"]

const ENV_SIZE := 1024

static var _sine := PackedFloat32Array()
static var _env := PackedFloat32Array()


static func _table() -> PackedFloat32Array:
	if _sine.is_empty():
		_sine.resize(TABLE_SIZE)
		for i in TABLE_SIZE:
			_sine[i] = sin(TAU * float(i) / float(TABLE_SIZE))
	return _sine


## Raised cosine from 0 to 1 over ENV_SIZE points (exactly 0 at index 0).
static func _rise() -> PackedFloat32Array:
	if _env.is_empty():
		_env.resize(ENV_SIZE)
		for i in ENV_SIZE:
			_env[i] = 0.5 - 0.5 * cos(PI * float(i) / float(ENV_SIZE - 1))
	return _env


## Add a sine partial to buf[start .. start + count) with a raised-cosine attack and release (read from a
## table), so the note starts and ends at exactly zero.
static func _tone(buf: PackedFloat32Array, start: int, count: int, hz: float, amp: float, attack: int, release: int, vibrato: float = 0.0) -> void:
	var tab := _table()
	var rise := _rise()
	var mask := TABLE_SIZE - 1
	var inc := hz * float(TABLE_SIZE) / float(RATE)
	var vib_inc := 5.5 * float(TABLE_SIZE) / float(RATE)
	var phase := 0.0
	var vib := 0.0
	var n := buf.size()
	attack = maxi(1, attack)
	release = maxi(1, release)
	var top := float(ENV_SIZE - 1)
	for i in count:
		var j := start + i
		if j >= n:
			break
		var env := 1.0
		if i < attack:
			env = rise[int(top * float(i) / float(attack))]
		elif i >= count - release:
			env = rise[int(top * float(count - 1 - i) / float(release))]
		buf[j] += tab[int(phase) & mask] * amp * env
		if vibrato > 0.0:
			phase += inc * (1.0 + vibrato * tab[int(vib) & mask])
			vib += vib_inc
		else:
			phase += inc


## A decaying ping (exponential decay with a short cosine fade at both ends).
static func _ping(buf: PackedFloat32Array, start: int, seconds: float, hz: float, amp: float, decay: float) -> void:
	var tab := _table()
	var mask := TABLE_SIZE - 1
	var inc := hz * float(TABLE_SIZE) / float(RATE)
	var count := int(seconds * RATE)
	var fade := mini(count >> 1, int(0.004 * RATE))
	var tail := mini(count >> 1, int(0.03 * RATE))
	var phase := 0.0
	for i in count:
		var j := start + i
		if j >= buf.size():
			break
		var env := exp(-decay * float(i) / float(RATE))
		if i < fade:
			env *= 0.5 - 0.5 * cos(PI * float(i) / float(fade))
		if i >= count - tail:
			env *= 0.5 - 0.5 * cos(PI * float(count - 1 - i) / float(tail))
		buf[j] += tab[int(phase) & mask] * amp * env
		phase += inc


static func _normalise(buf: PackedFloat32Array, peak: float) -> void:
	var mean := 0.0
	for v in buf:
		mean += v
	mean /= maxf(1.0, float(buf.size()))
	var top := 0.0
	for i in buf.size():
		buf[i] -= mean
		top = maxf(top, absf(buf[i]))
	if top <= 0.0:
		return
	var k := peak / top
	for i in buf.size():
		buf[i] *= k


## The chart-room loop: two drones that close exactly at the seam, slow pad chords that fade in and out
## inside the loop, and sparse telemetry pings on a fixed pattern.
static func music() -> PackedFloat32Array:
	var n := int(MUSIC_SECONDS * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	# Drones: whole cycles over the loop, constant amplitude, so the end meets the start.
	for hz in DRONE_HZ:
		var tab := _table()
		var mask := TABLE_SIZE - 1
		var inc := float(hz) * float(TABLE_SIZE) / float(RATE)
		var amp := 0.16 if float(hz) < 60.0 else 0.08
		var phase := 0.0
		for i in n:
			buf[i] += tab[int(phase) & mask] * amp
			phase += inc
			if phase >= float(TABLE_SIZE * 1024):
				phase -= float(TABLE_SIZE * 1024)
	# Pad chords (A minor colour with an open fifth): each lasts 7 s and fades fully inside the loop.
	var chords := [
		[0.4, [220.0, 261.63, 329.63]],
		[8.4, [196.0, 246.94, 293.66]],
		[16.4, [174.61, 220.0, 261.63]],
		[24.2, [164.81, 207.65, 246.94]],
	]
	for ch in chords:
		var start := int(float(ch[0]) * RATE)
		var count := int(7.2 * RATE)
		for hz2 in ch[1]:
			_tone(buf, start, count, float(hz2), 0.06, int(2.6 * RATE), int(3.0 * RATE), 0.0015)
	# Telemetry pings: a quiet five-note figure that repeats with variations, ending well before the seam.
	var pings := [[2.0, 1760.0], [2.5, 1318.5], [6.0, 1760.0], [10.0, 2093.0], [10.4, 1568.0], [14.0, 1760.0],
		[18.0, 1318.5], [18.5, 1568.0], [22.0, 2093.0], [26.0, 1760.0], [26.4, 1318.5], [29.0, 1568.0]]
	for p in pings:
		_ping(buf, int(float(p[0]) * RATE), 1.2, float(p[1]), 0.05, 5.5)
	_normalise(buf, 0.7)
	return buf


## Short interface cues. Every one starts and ends at zero.
static func sfx(name: String) -> PackedFloat32Array:
	var dur := 0.25
	match name:
		"click":
			dur = 0.06
		"open", "close":
			dur = 0.16
		"cycle":
			dur = 0.9
		"contact":
			dur = 1.6
		"battle":
			dur = 1.1
		"event":
			dur = 0.7
		"research":
			dur = 0.9
		"error":
			dur = 0.3
		"victory", "defeat":
			dur = 2.4
	var n := int(dur * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	match name:
		"click":
			_ping(buf, 0, dur, 2400.0, 0.5, 60.0)
		"open":
			_ping(buf, 0, 0.12, 880.0, 0.4, 25.0)
			_ping(buf, int(0.05 * RATE), 0.11, 1320.0, 0.35, 25.0)
		"close":
			_ping(buf, 0, 0.12, 1320.0, 0.35, 25.0)
			_ping(buf, int(0.05 * RATE), 0.11, 880.0, 0.4, 25.0)
		"cycle":
			for hz in [523.25, 659.25, 783.99]:
				_ping(buf, 0, dur, hz, 0.22, 4.5)
		"contact":
			_tone(buf, 0, n, 440.0, 0.18, int(0.2 * RATE), int(0.6 * RATE), 0.004)
			_tone(buf, int(0.15 * RATE), n - int(0.15 * RATE), 554.37, 0.14, int(0.2 * RATE), int(0.6 * RATE), 0.004)
			_tone(buf, int(0.3 * RATE), n - int(0.3 * RATE), 659.25, 0.12, int(0.2 * RATE), int(0.6 * RATE), 0.004)
		"battle":
			_noise_burst(buf, 0, n, 0.5)
			_ping(buf, 0, dur, 70.0, 0.6, 5.0)
		"event":
			_ping(buf, 0, 0.35, 1046.5, 0.3, 9.0)
			_ping(buf, int(0.18 * RATE), 0.5, 1396.9, 0.3, 8.0)
		"research":
			_ping(buf, 0, 0.5, 659.25, 0.25, 7.0)
			_ping(buf, int(0.12 * RATE), 0.5, 880.0, 0.25, 7.0)
			_ping(buf, int(0.24 * RATE), 0.6, 1318.5, 0.25, 6.0)
		"error":
			_tone(buf, 0, int(0.12 * RATE), 155.56, 0.35, int(0.01 * RATE), int(0.03 * RATE))
			_tone(buf, int(0.16 * RATE), int(0.12 * RATE), 146.83, 0.35, int(0.01 * RATE), int(0.03 * RATE))
		"victory":
			var notes := [392.0, 523.25, 659.25, 783.99]
			for i in notes.size():
				_tone(buf, int(i * 0.28 * RATE), n - int(i * 0.28 * RATE), float(notes[i]), 0.16, int(0.05 * RATE), int(1.2 * RATE))
		"defeat":
			var notes2 := [392.0, 349.23, 311.13, 261.63]
			for i in notes2.size():
				_tone(buf, int(i * 0.32 * RATE), n - int(i * 0.32 * RATE), float(notes2[i]), 0.16, int(0.05 * RATE), int(1.2 * RATE))
	_normalise(buf, 0.6 if name != "click" else 0.35)
	return buf


## Filtered noise with a smooth envelope, from a fixed seed.
static func _noise_burst(buf: PackedFloat32Array, start: int, count: int, amp: float) -> void:
	var r := RoninRng.new(1969)
	var lp := 0.0
	var fade := int(0.005 * RATE)
	for i in count:
		var j := start + i
		if j >= buf.size():
			break
		lp += (r.range_float(-1.0, 1.0) - lp) * 0.12
		var env := exp(-4.0 * float(i) / float(RATE))
		if i < fade:
			env *= float(i) / float(fade)
		var tail := int(0.05 * RATE)
		if i >= count - tail:
			env *= 0.5 - 0.5 * cos(PI * float(count - 1 - i) / float(tail))
		buf[j] += lp * amp * env


static func to_stream(buf: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(buf.size() * 2)
	for i in buf.size():
		var v := clampi(int(round(buf[i] * 32767.0)), -32768, 32767)
		data.encode_s16(i * 2, v)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = buf.size()
	return w


# --- measurements used by the tests and the audio notes -------------------------------------------

static func peak(buf: PackedFloat32Array) -> float:
	var p := 0.0
	for v in buf:
		p = maxf(p, absf(v))
	return p


static func dc(buf: PackedFloat32Array) -> float:
	var s := 0.0
	for v in buf:
		s += v
	return s / maxf(1.0, float(buf.size()))


static func rms_db(buf: PackedFloat32Array) -> float:
	var s := 0.0
	for v in buf:
		s += v * v
	var rms := sqrt(s / maxf(1.0, float(buf.size())))
	return 20.0 * log(maxf(rms, 1e-9)) / log(10.0)


## The largest jump between consecutive samples, the click detector used for seams and note ends.
static func max_step(buf: PackedFloat32Array) -> float:
	var m := 0.0
	for i in range(1, buf.size()):
		m = maxf(m, absf(buf[i] - buf[i - 1]))
	return m
