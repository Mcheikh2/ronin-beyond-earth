class_name FleetsSheet
extends Sheet
## Fleet management: every fleet we own, and for the chosen one its figures, its ships (detach or scrap
## each), fleets it can join at the same star, standing orders and a new name.

signal show_fleet(f: int)

var _list: VBoxContainer
var _detail: VBoxContainer
var _fleet := -1
var _rename: LineEdit


func _ready() -> void:
	var row := UI.hbox(22)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(row)
	_list = UI.vbox(2)
	var sc := UI.scroll(_list)
	sc.custom_minimum_size.x = 560
	sc.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.add_child(sc)
	_detail = UI.vbox(8)
	row.add_child(UI.scroll(_detail))


func open_fleet(f: int) -> void:
	_fleet = f
	refresh()


func refresh() -> void:
	if session == null or _list == null:
		return
	var st := session.st
	var mine := session.my_fleets()
	if not session.own_fleet(_fleet):
		_fleet = session.selected_fleet if session.own_fleet(session.selected_fleet) else (mine[0] if not mine.is_empty() else -1)
	var ships := 0
	for f in mine:
		ships += st.ships_of(f).size()
	set_heading("FLEETS", "%d FLEETS, %d SHIPS, %d ON THE SLIPS" % [mine.size(), ships, _queued()])
	UI.clear(_list)
	var head := UI.label("%-14s %-13s %-10s %5s %5s" % ["FLEET", "WHERE", "TASK", "SHIPS", "ATK"], 12, Pal.DIM)
	_list.add_child(head)
	for f in mine:
		var b := Button.new()
		b.theme_type_variation = "FlatButton"
		b.toggle_mode = true
		b.button_pressed = f == _fleet
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 13)
		var task: String = GameState.TASK_NAMES[st.fl_task[f]]
		if st.fl_auto[f] == 1:
			task = "EXPLORING"
		b.text = "%-14s %-13s %-10s %5d %5d" % [st.fl_name[f].substr(0, 14), st.galaxy.star_name[st.fl_star[f]].substr(0, 13), task, st.ships_of(f).size(), st.fleet_attack(f)]
		b.pressed.connect(open_fleet.bind(f))
		_list.add_child(b)
	UI.clear(_detail)
	if _fleet < 0:
		_detail.add_child(UI.para("No fleets. Lay down ships at a shipyard from its system chart.", 600, 15, Pal.DIM))
		return
	_detail_for(_fleet)


func _queued() -> int:
	var n := 0
	for q in session.st.bq_owner.size():
		if session.st.bq_owner[q] == 0:
			n += 1
	return n


func _detail_for(f: int) -> void:
	var st := session.st
	var g := st.galaxy
	_detail.add_child(UI.heading(st.fl_name[f], 24))
	var where := "at %s" % g.star_name[st.fl_star[f]]
	if st.fl_next[f] >= 0:
		where = "between %s and %s" % [g.star_name[st.fl_star[f]], g.star_name[st.fl_next[f]]]
	var rows: Array = [["Position", where]]
	if st.fl_dest[f] >= 0 and session.eta(f) > 0:
		rows.append(["Course", "to %s, %d cycle%s" % [g.star_name[st.fl_dest[f]], session.eta(f), "" if session.eta(f) == 1 else "s"], Pal.ORANGE])
	rows.append(["Speed", "%.1f LY per cycle" % st.fleet_speed(f)])
	var supplied := st.supplied[st.idx(0, st.fl_star[f])] == 1
	rows.append(["Supply", "%d of %d cycles%s" % [st.fl_supply[f], st.fleet_max_supply(f), "" if supplied else ", OUT OF SUPPLY"], Pal.CREAM if supplied else Pal.ALERT])
	rows.append(["Attack", "%d per round" % st.fleet_attack(f)])
	rows.append(["Strength", "%.0f" % st.fleet_strength(f)])
	rows.append(["Sensors", "%d lane%s" % [st.fleet_sensor(f), "" if st.fleet_sensor(f) == 1 else "s"]])
	_detail.add_child(Sheet.facts(rows, 100))
	var orders := UI.hbox(8)
	orders.add_child(UI.button("SHOW ON CHART", _act.bind("show", f, -1)))
	if st.fleet_ship_with(f, "survey") >= 0:
		orders.add_child(UI.button("STOP EXPLORING" if st.fl_auto[f] == 1 else "EXPLORE", _act.bind("explore", f, -1)))
		var sv := UI.button("SURVEY HERE", _act.bind("survey", f, -1))
		sv.disabled = not st.fleet_docked(f) or st.known[st.idx(0, st.fl_star[f])] >= GameState.K_SURVEYED
		orders.add_child(sv)
	_detail.add_child(orders)
	var rn := UI.hbox(8)
	_rename = LineEdit.new()
	_rename.max_length = Orders.NAME_MAX
	_rename.placeholder_text = "NEW NAME"
	_rename.custom_minimum_size.x = 240
	_rename.text_submitted.connect(_on_rename)
	rn.add_child(_rename)
	rn.add_child(UI.button("RENAME", _act.bind("rename", f, -1), "FlatButton"))
	_detail.add_child(rn)
	_detail.add_child(UI.hline())
	_detail.add_child(UI.caption("Ships"))
	var ships := st.ships_of(f)
	for h in ships:
		var d := st.design(st.sh_design[h])
		var line := UI.hbox(8)
		var l := UI.label("%-20s %-10s HULL %3d/%-3d ATK %2d" % [st.ship_label(h), d.role(), int(st.sh_hp[h]), d.hp, d.attack], 13, Pal.CREAM)
		l.custom_minimum_size.x = 420
		line.add_child(l)
		var sp := UI.button("DETACH", _act.bind("split", f, h), "FlatButton")
		sp.disabled = ships.size() < 2 or not st.fleet_docked(f)
		sp.tooltip_text = "Form a new fleet with this ship (at a star only)."
		line.add_child(sp)
		var sc := UI.button("SCRAP", _act.bind("scrap", f, h), "FlatButton")
		sc.tooltip_text = "Scrap the ship: a quarter of its ore comes back."
		line.add_child(sc)
		_detail.add_child(line)
	var others := PackedInt32Array()
	if st.fleet_docked(f):
		for o in st.fleets_at(st.fl_star[f]):
			if o != f and st.fl_owner[o] == 0 and st.fleet_docked(o):
				others.append(o)
	if not others.is_empty():
		_detail.add_child(UI.hline())
		_detail.add_child(UI.caption("Other fleets here"))
		for o in others:
			_detail.add_child(UI.button("JOIN %s TO THIS FLEET" % st.fl_name[o], _act.bind("merge", f, o), "FlatButton"))


func _on_rename(_text: String) -> void:
	_act("rename", _fleet, -1)


func _act(what: String, f: int, arg: int) -> void:
	var st := session.st
	match what:
		"show":
			show_fleet.emit(f)
			return
		"explore":
			session.order(Orders.set_explore(st, 0, f, st.fl_auto[f] == 0))
		"survey":
			session.order(Orders.survey(st, 0, f))
		"rename":
			session.order(Orders.rename_fleet(st, 0, f, _rename.text))
		"split":
			session.order(Orders.split_ship(st, 0, f, arg))
		"scrap":
			session.order(Orders.scrap_ship(st, 0, arg))
		"merge":
			session.order(Orders.merge_fleets(st, 0, f, arg))
	Sound.play("click")
	refresh()
