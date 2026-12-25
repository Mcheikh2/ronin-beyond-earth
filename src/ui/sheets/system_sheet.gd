class_name SystemSheet
extends Sheet
## One star system: the orbit chart on the left; on the right the planet table, what can be done with
## the selected planet or belt (colonise, set up an outpost), the shipyard and the fleets in orbit.

var star := -1
var chart: SystemChart
var _side: VBoxContainer
var _sel_kind := -1
var _sel_index := -1


func _ready() -> void:
	var row := UI.hbox(18)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(row)
	chart = SystemChart.new()
	chart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chart.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chart.picked.connect(_pick)
	row.add_child(chart)
	_side = UI.vbox(8)
	_side.custom_minimum_size.x = 600
	row.add_child(UI.scroll(_side))
	(_side.get_parent() as ScrollContainer).custom_minimum_size.x = 610
	(_side.get_parent() as ScrollContainer).size_flags_horizontal = Control.SIZE_SHRINK_END


func open_star(s: int) -> void:
	star = s
	_sel_kind = -1
	_sel_index = -1
	var st := session.st
	var planets := st.galaxy.planets_of(s)
	# Preselect the most useful planet: our colony, else the most habitable.
	var best := -1
	var best_h := 0.0
	for p in planets:
		if st.planet_colony[p] >= 0 and st.col_owner[st.planet_colony[p]] == 0:
			best = p
			break
		var h := st.habitability(0, p)
		if h > best_h:
			best_h = h
			best = p
	if best >= 0 and st.known[st.idx(0, s)] >= GameState.K_SURVEYED:
		_sel_kind = 0
		_sel_index = best
	chart.show_star(session, s)
	chart.select(_sel_kind, _sel_index)
	refresh()


func _pick(kind: int, index: int) -> void:
	_sel_kind = kind
	_sel_index = index
	chart.select(kind, index)
	Sound.play("click")
	refresh()


## An own fleet docked at the star that carries a ship for [param role] ("colony", "extract", "survey").
func fleet_for(role: String) -> int:
	var st := session.st
	for f in st.fleets_at(star):
		if st.fl_owner[f] == 0 and st.fleet_docked(f) and st.fleet_ship_with(f, role) >= 0:
			return f
	return -1


func refresh() -> void:
	if star < 0 or session == null:
		return
	var st := session.st
	var g := st.galaxy
	var k := st.known[st.idx(0, star)]
	var cls: String = Rules.STAR_CLASSES[g.star_class[star]]
	set_heading(g.star_name[star], "CLASS %s  %d K  LUMINOSITY %.2f  %s" % [cls, g.star_temp[star], Rules.luminosity(g.star_temp[star]), ["UNCHARTED", "CHARTED", "VISITED", "SURVEYED"][k]])
	chart.queue_redraw()
	UI.clear(_side)
	var o := session.owner_shown(star)
	if o >= 0:
		_side.add_child(UI.label("HELD BY THE %s" % st.empire_name(o), 14, Pal.civ(st, o)))
	if st.guarded(star):
		_side.add_child(UI.para("Sentinels guard this system. Nothing can be founded here until they are destroyed.", 580, 14, Pal.ALERT))
	if k >= GameState.K_SURVEYED:
		_side.add_child(UI.caption("Planets  (type, size, habitability for us, ore/volatiles/isotopes)"))
		for p in g.planets_of(star):
			_side.add_child(_planet_row(p))
		for b in g.belts_of(star):
			_side.add_child(_belt_row(b))
		_side.add_child(UI.hline())
		_selection_block()
	else:
		var sv := fleet_for("survey")
		if sv >= 0:
			_side.add_child(UI.button("SURVEY WITH %s" % st.fl_name[sv], _act.bind("survey", sv, 0, 0), "AccentButton"))
		else:
			_side.add_child(UI.para("Not surveyed. Send a fleet with a survey lab here and order SURVEY, or give it the EXPLORE standing order.", 580, 14, Pal.DIM))
	if st.is_yard(0, star):
		_side.add_child(UI.hline())
		_yard_block()
	var mine := PackedInt32Array()
	for f in st.fleets_at(star):
		if st.fl_owner[f] == 0:
			mine.append(f)
	if not mine.is_empty():
		_side.add_child(UI.hline())
		_side.add_child(UI.caption("Our fleets in orbit"))
		for f in mine:
			var b2 := UI.button("%s  (%d ships)" % [st.fl_name[f], st.ships_of(f).size()], _act.bind("select", f, 0, 0), "FlatButton")
			b2.alignment = HORIZONTAL_ALIGNMENT_LEFT
			_side.add_child(b2)


## Every button on the sheet lands here: one order, then the sheet redraws.
func _act(what: String, a: int, kind: int, target: int) -> void:
	var st := session.st
	match what:
		"survey":
			session.order(Orders.survey(st, 0, a))
		"select":
			session.select_fleet(a)
			closed.emit()
			return
		"colonise":
			if session.order(Orders.colonise(st, 0, a, target)):
				Sound.play("research")
		"outpost":
			session.order(Orders.build_outpost(st, 0, a, kind, target))
		"build":
			if session.order(Orders.queue_build(st, 0, a, star)):
				Sound.play("click")
		"cancel":
			session.order(Orders.cancel_build(st, 0, a))
	refresh()


func _planet_row(p: int) -> Button:
	var st := session.st
	var g := st.galaxy
	var status := "FREE"
	var col := Pal.CREAM
	var c := st.planet_colony[p]
	var o := st.planet_outpost[p]
	if c >= 0:
		status = "%s %.1f" % [st.empire_short(st.col_owner[c]), st.col_pop[c]]
		col = Pal.civ(st, st.col_owner[c])
	elif o >= 0:
		status = "OUTPOST %s" % st.empire_short(st.out_owner[o])
		col = Pal.civ(st, st.out_owner[o])
	var roman := g.planet_name[p].get_slice(" ", g.planet_name[p].get_slice_count(" ") - 1)
	var b := Button.new()
	b.theme_type_variation = "FlatButton"
	b.toggle_mode = true
	b.button_pressed = _sel_kind == 0 and _sel_index == p
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.text = "%-5s %-10s %-7s %4.2f  %d/%d/%d   %s" % [roman, Rules.PLANET_TYPES[g.planet_type[p]], Rules.SIZE_NAMES[g.planet_size[p]],
		st.habitability(0, p), g.planet_ore[p], g.planet_vol[p], g.planet_iso[p], status]
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", col)
	b.pressed.connect(_pick.bind(0, p))
	return b


func _belt_row(bi: int) -> Button:
	var st := session.st
	var o := st.belt_outpost[bi]
	var b := Button.new()
	b.theme_type_variation = "FlatButton"
	b.toggle_mode = true
	b.button_pressed = _sel_kind == 1 and _sel_index == bi
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.text = "%-5s %-10s %-7s %4s  %d/0/0   %s" % ["BELT", "ASTEROIDS", "", "", st.galaxy.belt_ore[bi], "OUTPOST %s" % st.empire_short(st.out_owner[o]) if o >= 0 else "FREE"]
	b.add_theme_font_size_override("font_size", 13)
	b.pressed.connect(_pick.bind(1, bi))
	return b


func _selection_block() -> void:
	var st := session.st
	var g := st.galaxy
	if _sel_kind == 0 and _sel_index >= 0:
		var p := _sel_index
		_side.add_child(UI.heading(g.planet_name[p], 20))
		var c := st.planet_colony[p]
		if c >= 0:
			var rows: Array = [["Holder", st.empire_name(st.col_owner[c]), Pal.civ(st, st.col_owner[c])],
				["Population", "%.2f of %.1f" % [st.col_pop[c], st.max_pop(st.col_owner[c], p)]],
				["Founded", "cycle %d" % st.col_founded[c]]]
			if st.col_plague[c] > 0:
				rows.append(["Hollow Fever", "%d cycles left" % st.col_plague[c], Pal.ALERT])
			if st.col_flare[c] > 0:
				rows.append(["Stellar flare", "output halved, %d cycles" % st.col_flare[c], Pal.ALERT])
			if st.col_siege[c] > 0:
				rows.append(["Under siege", "%d of %d cycles by the %s" % [st.col_siege[c], Rules.SIEGE_CYCLES, st.empire_short(st.col_siege_by[c])], Pal.ALERT])
			if st.col_owner[c] == 0:
				rows.append(["Shipyard", "yes" if st.col_home[c] == 0 or st.col_pop[c] >= 3.0 else "from population 3.0"])
			_side.add_child(Sheet.facts(rows))
			return
		var rows2: Array = [["Type", "%s, %s" % [Rules.PLANET_TYPES[g.planet_type[p]], Rules.SIZE_NAMES[g.planet_size[p]]]],
			["Orbit", "%.2f AU" % g.planet_orbit[p]],
			["Habitability", "%.2f for humans" % st.habitability(0, p), Pal.ORANGE if st.habitability(0, p) >= 0.5 else Pal.CREAM],
			["Colony size", "up to %.1f" % st.max_pop(0, p)],
			["Resources", "ore %d  volatiles %d  isotopes %d" % [g.planet_ore[p], g.planet_vol[p], g.planet_iso[p]]]]
		_side.add_child(Sheet.facts(rows2))
		var why := st.colonise_blocker(0, p)
		var cf := fleet_for("colony")
		var row := UI.hbox(8)
		if why == "" and cf >= 0:
			row.add_child(UI.button("COLONISE WITH %s" % st.fl_name[cf], _act.bind("colonise", cf, 0, p), "AccentButton"))
		else:
			row.add_child(UI.label("Colony: " + (why if why != "" else "bring a colony ship here."), 12, Pal.DIM))
		_side.add_child(row)
		var why2 := st.outpost_blocker(0, 0, p)
		var ef := fleet_for("extract")
		if why2 == "" and ef >= 0:
			_side.add_child(UI.button("OUTPOST WITH %s" % st.fl_name[ef], _act.bind("outpost", ef, 0, p)))
		else:
			_side.add_child(UI.label("Outpost: " + (why2 if why2 != "" else "bring an extractor ship here."), 12, Pal.DIM))
	elif _sel_kind == 1 and _sel_index >= 0:
		var b := _sel_index
		_side.add_child(UI.heading("%s BELT" % g.star_name[star], 20))
		_side.add_child(Sheet.facts([["Orbit", "%.2f AU" % g.belt_orbit[b]], ["Ore", "%d (outposts mine belts at x2.5)" % g.belt_ore[b]]]))
		var why3 := st.outpost_blocker(0, 1, b)
		var ef2 := fleet_for("extract")
		if why3 == "" and ef2 >= 0:
			_side.add_child(UI.button("OUTPOST WITH %s" % st.fl_name[ef2], _act.bind("outpost", ef2, 1, b), "AccentButton"))
		else:
			_side.add_child(UI.label("Outpost: " + (why3 if why3 != "" else "bring an extractor ship here."), 12, Pal.DIM))


func _yard_block() -> void:
	var st := session.st
	_side.add_child(UI.caption("Shipyard: ships are paid for when laid down"))
	for d in st.designs_of(0):
		var sd := st.design(d)
		var row := UI.hbox(8)
		var l := UI.label("%-16s %-11s %s, %d CYCLE%s" % [st.des_name[d], sd.role(), Orders.cost_text(sd.cost), sd.build_cycles, "" if sd.build_cycles == 1 else "S"], 13, Pal.CREAM)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.clip_text = true
		row.add_child(l)
		var why := Orders.build_blocker(st, 0, d, star)
		var b := UI.button("BUILD", _act.bind("build", d, 0, 0))
		b.disabled = why != ""
		b.tooltip_text = why if why != "" else "Lay down a %s" % st.des_name[d]
		row.add_child(b)
		_side.add_child(row)
	for q in st.bq_owner.size():
		if st.bq_owner[q] != 0 or st.bq_star[q] != star:
			continue
		var row2 := UI.hbox(8)
		var l2 := UI.label("ON THE SLIP  %s  %d cycle%s left" % [st.des_name[st.bq_design[q]], st.bq_left[q], "" if st.bq_left[q] == 1 else "s"], 13, Pal.ORANGE)
		l2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row2.add_child(l2)
		row2.add_child(UI.button("CANCEL", _act.bind("cancel", q, 0, 0), "FlatButton"))
		_side.add_child(row2)
