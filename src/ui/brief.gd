class_name Brief
extends PanelContainer
## The mission brief: seven first steps, each ticked off by the game state itself (not by reading
## screens), with the current one in orange. F1 shows or hides it.

const STEPS := [
	["Survey", "Press Tab to select a fleet. SURVEY 1 carries a survey lab: press X and it explores on its own."],
	["Research", "Press R and choose a project. Points earned with nothing chosen are banked."],
	["End the cycle", "Press Enter. Every civilisation moves at once; the log lists what happened."],
	["Shipyard", "Double-click Sol, or select it and press V, then lay down a ship at the yard."],
	["Set course", "Select COLONY 1 and right-click a surveyed star with a habitable world (0.5 or better)."],
	["Colonise", "When it arrives, open that star's chart and press COLONISE on the planet."],
	["First contact", "Meet another civilisation, then press P. Win by the Array, a concord of allies, or dominance."],
]

var session: Session
## Steps the state cannot show by itself, set by the game (for example "yard" when a ship is laid down).
var flags := {}
## Steps once done stay done (a ship laid down and finished still counts as the yard step).
var _latched := {}
var _rows: VBoxContainer
var _head: Label


func _ready() -> void:
	theme_type_variation = "GhostPanel"
	set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	offset_right = -16
	offset_left = -16 - 400
	offset_top = 72
	custom_minimum_size.x = 400
	mouse_filter = Control.MOUSE_FILTER_STOP
	var v := UI.vbox(6)
	add_child(v)
	var head := UI.hbox()
	_head = UI.caption("Mission brief", Pal.ORANGE)
	head.add_child(_head)
	head.add_child(UI.spacer())
	head.add_child(UI.caption("F1 hides"))
	v.add_child(head)
	_rows = UI.vbox(5)
	v.add_child(_rows)


func done(i: int) -> bool:
	if _latched.has(i):
		return true
	if _check(i):
		_latched[i] = true
		return true
	return false


func _check(i: int) -> bool:
	var st := session.st
	match i:
		0:
			for f in st.fleets_of(0):
				if st.fl_auto[f] == 1:
					return true
			# A survey ordered by hand counts too: more than the home system is surveyed.
			var surveyed := 0
			for s in st.galaxy.star_count:
				if st.known[s] >= GameState.K_SURVEYED:
					surveyed += 1
			return surveyed > 1
		1:
			return st.emp_research[0] >= 0 or st.tech_count(0) > 0
		2:
			return st.turn >= 2
		3:
			if flags.has("yard"):
				return true
			for q in st.bq_owner.size():
				if st.bq_owner[q] == 0:
					return true
			return false
		4:
			if st.colonies_of(0).size() >= 2:
				return true
			for f in st.fleets_of(0):
				if st.fleet_ship_with(f, "colony") >= 0 and st.fl_dest[f] >= 0:
					return true
			return false
		5:
			return st.colonies_of(0).size() >= 2
		6:
			for e in range(1, st.empire_count):
				if st.met(0, e):
					return true
			return false
	return false


func all_done() -> bool:
	for i in STEPS.size():
		if not done(i):
			return false
	return true


func refresh() -> void:
	if session == null or _rows == null:
		return
	UI.clear(_rows)
	var current := -1
	var count := 0
	for i in STEPS.size():
		var ok := done(i)
		if ok:
			count += 1
		elif current < 0:
			current = i
	_head.text = "MISSION BRIEF  %d OF %d" % [count, STEPS.size()]
	if current < 0:
		# Complete: the card folds down to one note so it no longer covers the chart.
		_rows.add_child(UI.para("All seven first steps are done. The rest of the galaxy is yours to chart. F1 hides this card.", 370, 14, Pal.CREAM))
		return
	for i in STEPS.size():
		var ok := done(i)
		var line := UI.hbox(10)
		var mark := UI.label("DONE" if ok else "%02d" % (i + 1), 12, Pal.DIM if ok else (Pal.ORANGE if i == current else Pal.FAINT), Pal.mono_bold())
		mark.custom_minimum_size.x = 40
		mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		line.add_child(mark)
		if i == current:
			var col := UI.vbox(2)
			col.add_child(UI.label(str(STEPS[i][0]).to_upper(), 13, Pal.WHITE, Pal.mono_bold()))
			col.add_child(UI.para(str(STEPS[i][1]), 330, 14, Pal.CREAM))
			line.add_child(col)
		else:
			line.add_child(UI.label(str(STEPS[i][0]).to_upper(), 13, Pal.DIM if ok else Pal.FAINT))
		_rows.add_child(line)
