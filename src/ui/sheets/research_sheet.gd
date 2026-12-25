class_name ResearchSheet
extends Sheet
## The research programme: the PERT chart of all eighteen technologies, the selected one's details and
## the order to research it, the laboratory grants and the Long Baseline Array (the science victory).

var chart: TechChart
var _side: VBoxContainer
var _selected := -1


func _ready() -> void:
	var row := UI.hbox(18)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(row)
	chart = TechChart.new()
	chart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chart.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chart.picked.connect(_pick)
	row.add_child(chart)
	_side = UI.vbox(8)
	var sc := UI.scroll(_side)
	sc.custom_minimum_size.x = 430
	sc.size_flags_horizontal = Control.SIZE_SHRINK_END
	row.add_child(sc)


func refresh() -> void:
	if session == null or chart == null:
		return
	var st := session.st
	if chart.session == null:
		chart.bind(session)
	if _selected < 0:
		_selected = st.emp_research[0]
		if _selected < 0:
			for t in Rules.TECHS.size():
				if st.tech_available(0, t):
					_selected = t
					break
	chart.select(_selected)
	chart.queue_redraw()
	set_heading("RESEARCH PROGRAMME", "%d OF %d TECHNOLOGIES KNOWN   +%d RP LAST CYCLE" % [st.tech_count(0), Rules.TECHS.size(), st.research_last[0]])
	UI.clear(_side)
	if _selected >= 0:
		_tech_block(_selected)
		_side.add_child(UI.hline())
	_grants_block()
	_side.add_child(UI.hline())
	_array_block()


func _pick(t: int) -> void:
	_selected = t
	Sound.play("click")
	refresh()


func _tech_block(t: int) -> void:
	var st := session.st
	var row: Dictionary = Rules.TECHS[t]
	var cost := int(row["cost"])
	_side.add_child(UI.heading(Rules.tech_name(t), 21))
	_side.add_child(UI.caption("%s, tier %d" % [Rules.FIELDS[int(row["field"])], int(row["tier"])]))
	_side.add_child(UI.para(str(row["effect"]), 410, 15, Pal.CREAM))
	var status := "AVAILABLE"
	var status_col := Pal.CREAM
	if st.has_tech(0, t):
		status = "KNOWN"
		status_col = Pal.DIM
	elif st.emp_research[0] == t:
		status = "IN PROGRESS"
		status_col = Pal.ORANGE
	elif not st.tech_available(0, t):
		status = "LOCKED"
		status_col = Pal.DIM
	var reqs: PackedStringArray = []
	for r in row["req"]:
		reqs.append(("%s (known)" if st.has_tech(0, int(r)) else "%s") % Rules.tech_name(int(r)))
	var rows: Array = [["Status", status, status_col], ["Cost", "%d research points" % cost],
		["Needs", ", ".join(reqs) if not reqs.is_empty() else "nothing"]]
	if not st.has_tech(0, t):
		var have := st.tech_progress[t] + (st.emp_research_bank[0] if st.emp_research[0] == t else 0)
		var rate := maxi(1, st.research_last[0])
		var left := maxi(0, cost - have)
		rows.append(["Progress", "%d of %d" % [mini(have, cost), cost]])
		rows.append(["Estimate", "%d cycle%s at +%d a cycle" % [ceili(float(left) / float(rate)), "" if ceili(float(left) / float(rate)) == 1 else "s", st.research_last[0]]])
	_side.add_child(Sheet.facts(rows, 96))
	if st.has_tech(0, t):
		return
	if st.emp_research[0] == t:
		_side.add_child(UI.label("THE LABORATORIES ARE ON IT", 13, Pal.ORANGE))
		return
	var b := UI.button("RESEARCH THIS", _research.bind(t), "AccentButton")
	b.disabled = not st.tech_available(0, t)
	if b.disabled:
		b.tooltip_text = "Research what it needs first."
	_side.add_child(b)
	if st.emp_research[0] < 0 and st.emp_research_bank[0] > 0:
		_side.add_child(UI.label("%d banked points go to the next project." % st.emp_research_bank[0], 12, Pal.DIM))


func _research(t: int) -> void:
	if session.order(Orders.set_research(session.st, 0, t)):
		Sound.play("research")
	refresh()


func _grants_block() -> void:
	var st := session.st
	_side.add_child(UI.caption("Laboratory grants"))
	_side.add_child(UI.para("Each level turns %d%% of colony taxes into research, at %d credits a point." % [int(Rules.FUNDING_SHARE * 100.0), int(Rules.FUNDING_RATE)], 410, 13, Pal.DIM))
	var row := UI.hbox(6)
	for level in Rules.FUNDING_MAX + 1:
		var b := Button.new()
		b.text = "OFF" if level == 0 else "%d%%" % int(level * Rules.FUNDING_SHARE * 100.0)
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.button_pressed = st.emp_funding[0] == level
		b.custom_minimum_size.x = 64
		b.pressed.connect(_fund.bind(level))
		row.add_child(b)
	_side.add_child(row)
	var inc := Economy.income(st, 0)
	var grants := float(inc["grants"])
	if grants > 0.0:
		_side.add_child(UI.label("This cycle: -%d credits, +%d research" % [int(round(grants)), int(grants / Rules.FUNDING_RATE)], 12, Pal.CREAM))


func _fund(level: int) -> void:
	session.order(Orders.set_funding(session.st, 0, level))
	refresh()


func _array_block() -> void:
	var st := session.st
	_side.add_child(UI.caption("The Long Baseline Array"))
	if (st.victory_mask & Rules.VIC_ARCHIVE) == 0:
		_side.add_child(UI.label("The archive race is switched off in this game.", 13, Pal.DIM))
		return
	_side.add_child(UI.para("A telescope the width of a star system, built at the homeworld over %d cycles. The first civilisation to finish it reads the Quiet Builders' archive and wins." % Rules.ARRAY_CYCLES, 410, 13, Pal.DIM))
	if st.emp_array[0] >= 0:
		_side.add_child(UI.label("UNDER CONSTRUCTION: %d OF %d CYCLES" % [st.emp_array[0], Rules.ARRAY_CYCLES], 14, Pal.ORANGE))
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.max_value = Rules.ARRAY_CYCLES
		bar.value = st.emp_array[0]
		bar.custom_minimum_size = Vector2(400, 6)
		_side.add_child(bar)
	else:
		var why := Orders.array_blocker(st, 0)
		var b := UI.button("BEGIN THE ARRAY  (%s)" % Orders.cost_text(PackedInt32Array(Rules.ARRAY_COST)), _array, "AccentButton")
		b.disabled = why != ""
		_side.add_child(b)
		if why != "":
			_side.add_child(UI.label(why, 12, Pal.DIM))
	for e in range(1, st.empire_count):
		if st.emp_alive[e] == 1 and st.met(0, e) and st.emp_array[e] >= 0:
			_side.add_child(UI.label("THE %s ARRAY: %d OF %d CYCLES" % [st.empire_short(e), st.emp_array[e], Rules.ARRAY_CYCLES], 13, Pal.ALERT))


func _array() -> void:
	if session.order(Orders.start_array(session.st, 0)):
		Sound.play("research")
	refresh()
