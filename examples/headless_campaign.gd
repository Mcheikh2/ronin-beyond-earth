extends SceneTree
## Plays a whole campaign with no window: the scripted player (Autopilot) against the AI
## civilisations, through the same simulation classes the game uses. Prints the outcome and how
## long each cycle took to resolve.
##
##   godot --headless --path . -s res://examples/headless_campaign.gd -- --seed=2026 --size=1 --cycles=200
##   godot --headless --path . -s res://examples/headless_campaign.gd -- --bench
##
## --size: 0 small (260 stars), 1 standard (520), 2 large (1000), 3 huge (2400).
## --victories=0 switches every victory path off so the game runs all the cycles asked for.
## --bench plays 100 cycles on every size and prints one timing line per size.


func _init() -> void:
	var opts := {"seed": "2026", "size": "1", "cycles": "200", "civs": "3", "victories": str(Rules.VIC_ALL)}
	var bench := false
	for a in OS.get_cmdline_user_args():
		if a == "--bench":
			bench = true
		elif a.begins_with("--") and a.contains("="):
			opts[a.substr(2, a.find("=") - 2)] = a.substr(a.find("=") + 1)
	if bench:
		for size in Galaxy.SIZE_STARS.size():
			_play(2026, size, 3, 0, 100, false)
	else:
		_play(int(opts["seed"]), int(opts["size"]), int(opts["civs"]), int(opts["victories"]), int(opts["cycles"]), true)
	quit(0)


func _play(seed_in: int, size: int, civs: int, victories: int, cycles: int, verbose: bool) -> void:
	var t0 := Time.get_ticks_usec()
	var st := GameState.new_game(seed_in, size, civs, victories)
	var gen_ms := (Time.get_ticks_usec() - t0) / 1000.0
	var times := PackedFloat64Array()
	for i in cycles:
		Autopilot.play(st)
		var t1 := Time.get_ticks_usec()
		TurnResolver.end_turn(st)
		times.append((Time.get_ticks_usec() - t1) / 1000.0)
		if st.outcome != GameState.OUT_NONE:
			break
	var sorted := times.duplicate()
	sorted.sort()
	var total := 0.0
	for t in times:
		total += t
	var mean := total / maxf(1.0, times.size())
	var p95: float = sorted[int(floor((sorted.size() - 1) * 0.95))] if sorted.size() > 0 else 0.0
	var worst: float = sorted[sorted.size() - 1] if sorted.size() > 0 else 0.0
	print("%s galaxy, %d stars, seed %d: generated in %.0f ms; %d cycles resolved, mean %.2f ms, p95 %.2f ms, worst %.2f ms" % [
		Galaxy.SIZE_NAMES[size], st.galaxy.star_count, seed_in, gen_ms, times.size(), mean, p95, worst])
	if verbose:
		print("cycle %d. player: %d colonies, %d outposts, %d of %d technologies, %d credits" % [
			st.turn, st.colonies_of(0).size(), st.outposts_of(0).size(), st.tech_count(0), Rules.TECHS.size(), st.stock(0, 0)])
		for e in range(1, st.empire_count):
			print("  %s: %s, %d colonies, met %s" % [st.empire_short(e), "alive" if st.emp_alive[e] == 1 else "gone", st.colonies_of(e).size(), "yes" if st.met(0, e) else "no"])
		match st.outcome:
			GameState.OUT_VICTORY:
				print("VICTORY (%s): %s" % [st.outcome_kind, st.outcome_text])
			GameState.OUT_DEFEAT:
				print("DEFEAT (%s): %s" % [st.outcome_kind, st.outcome_text])
			_:
				print("No outcome yet after %d cycles." % times.size())
