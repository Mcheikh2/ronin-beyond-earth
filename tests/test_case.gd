extends RefCounted
## Base of every test suite. Each method whose name starts with "test_" runs once, in file order. A test
## fails when a check fails or when the engine logs an error while it runs (see run_tests.gd).

var failures: PackedStringArray = PackedStringArray()
var checks := 0
## Measured numbers worth keeping in the log (timings, loudness...).
var notes: PackedStringArray = PackedStringArray()
## Engine errors the current test provokes on purpose (for example a refused file).
var expected_errors := 0
## The SceneTree running the tests, for suites that need frames or a scene.
var tree: SceneTree


func check(cond: bool, msg: String) -> bool:
	checks += 1
	if not cond:
		failures.append(msg)
	return cond


func eq(got: Variant, want: Variant, msg: String) -> bool:
	checks += 1
	var same := false
	var numeric := [TYPE_INT, TYPE_FLOAT]
	if numeric.has(typeof(got)) and numeric.has(typeof(want)):
		same = float(got) == float(want)
	else:
		same = typeof(got) == typeof(want) and got == want
	if not same:
		failures.append("%s: got %s, want %s" % [msg, _short(got), _short(want)])
	return same


func near(got: float, want: float, eps: float, msg: String) -> bool:
	checks += 1
	if is_nan(got) or absf(got - want) > eps:
		failures.append("%s: got %s, want %s (within %s)" % [msg, str(got), str(want), str(eps)])
		return false
	return true


func has_text(text: String, part: String, msg: String) -> bool:
	checks += 1
	if not text.contains(part):
		failures.append("%s: \"%s\" does not contain \"%s\"" % [msg, text, part])
		return false
	return true


func note(text: String) -> void:
	notes.append(text)


func _short(v: Variant) -> String:
	var s := str(v)
	return s if s.length() <= 160 else s.substr(0, 157) + "..."


# --- shared helpers for building game situations --------------------------------------------------

## A fresh standard game with three AI civilisations.
func new_game(seed_value: int = 2026, size_class: int = Galaxy.SIZE_SMALL, civs: int = 3, mask: int = Rules.VIC_ALL) -> GameState:
	return GameState.new_game(seed_value, size_class, civs, mask)


## Make [param a] and [param b] meet, as if their scouts had crossed.
func meet(st: GameState, a: int, b: int) -> void:
	if st.dstate(a, b) == Rules.D_UNMET:
		Diplomacy.first_contact(st, a, b)


## Play [param cycles] cycles with the scripted player.
func play(st: GameState, cycles: int) -> void:
	for i in cycles:
		if st.outcome != GameState.OUT_NONE:
			return
		Autopilot.play(st)
		TurnResolver.end_turn(st)


## A copy of a state through the save format (the same path a saved and loaded game takes).
func clone(st: GameState) -> GameState:
	var res := SaveIO.decode(SaveIO.encode(st))
	if not check(bool(res["ok"]), "clone through the save format: " + str(res["msg"])):
		return null
	return res["state"]


## A design index for [param e] made of [param hull] and [param mods], saved through the orders.
func design(st: GameState, e: int, label: String, hull: int, mods: Array) -> int:
	var res := Orders.save_design(st, e, label, hull, PackedInt32Array(mods))
	if not check(bool(res["ok"]), "save design %s: %s" % [label, str(res["msg"])]):
		return -1
	return int(res["design"])


## Learn every technology for [param e] (tests that need late designs).
func learn_all(st: GameState, e: int) -> void:
	for t in Rules.TECHS.size():
		st.tech_done[e * Rules.TECHS.size() + t] = 1
	st.invalidate_designs(e)
