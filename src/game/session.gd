class_name Session
extends RefCounted
## The running game as the interface sees it: the state, the selection and the player's orders. Every
## order goes through Orders, exactly as the AI and the tests use them; the interface never edits the
## state directly.

signal changed
signal selection_changed
signal cycle_ended(reports: Array)
signal said(text: String, ok: bool)

var st: GameState
var selected_star := -1
var selected_fleet := -1
var tutorial := true
## Battle and contact reports of the last cycle, newest last.
var last_reports: Array = []


func _init(state: GameState) -> void:
	st = state


## Report an order's result and, when it changed something, refresh what depends on it.
func order(res: Dictionary) -> bool:
	var ok := bool(res.get("ok", false))
	said.emit(str(res.get("msg", "")), ok)
	if ok:
		st.refresh()
		_check_selection()
		changed.emit()
	return ok


func select_star(s: int) -> void:
	selected_star = s
	if selected_fleet >= 0 and (not fleet_alive(selected_fleet) or st.fl_star[selected_fleet] != s):
		selected_fleet = -1
	selection_changed.emit()


func select_fleet(f: int) -> void:
	selected_fleet = f
	if f >= 0:
		selected_star = st.fl_star[f]
	selection_changed.emit()


func fleet_alive(f: int) -> bool:
	return f >= 0 and f < st.fl_alive.size() and st.fl_alive[f] == 1


func own_fleet(f: int) -> bool:
	return fleet_alive(f) and st.fl_owner[f] == 0


func _check_selection() -> void:
	if selected_fleet >= 0 and not fleet_alive(selected_fleet):
		selected_fleet = -1
		selection_changed.emit()


func end_cycle() -> Array:
	if st.outcome != GameState.OUT_NONE:
		return []
	var reports := TurnResolver.end_turn(st)
	last_reports = reports
	_check_selection()
	cycle_ended.emit(reports)
	changed.emit()
	selection_changed.emit()
	return reports


## The player's fleets in a stable order, for Tab cycling and the fleet list.
func my_fleets() -> PackedInt32Array:
	return st.fleets_of(0)


## Player-visible ownership of a star: what the charts show (own stars always; others when seen).
func owner_shown(s: int) -> int:
	var o := st.star_owner[s]
	if o == 0:
		return 0
	if o < 0:
		return -1
	var k := st.idx(0, s)
	if st.visible[k] == 1 or st.known[k] >= GameState.K_VISITED:
		return o
	return -1


## Cycles a fleet needs to finish its current course at its present speed (0 when idle).
func eta(f: int) -> int:
	var path: PackedInt32Array = st.fl_path[f]
	if st.fl_next[f] < 0 and path.is_empty():
		return 0
	var start := st.fl_next[f] if st.fl_next[f] >= 0 else st.fl_star[f]
	var dist := st.galaxy.path_length(start, path)
	if st.fl_next[f] >= 0:
		dist += st.galaxy.lane_length(st.fl_star[f], st.fl_next[f]) - st.fl_progress[f]
	var speed := st.fleet_speed(f)
	return int(ceil(dist / speed)) if speed > 0.0 else 0
