class_name Hud
extends Control
## The chart-room instruments over the galaxy map: the top bar (cycle, stocks, research, sheets, END
## CYCLE), the selection panel (star or fleet, with its orders), the log feed and short order messages.

signal sheet_requested(name: String)
signal end_cycle_requested
signal menu_requested
signal system_requested(s: int)
signal decisions_requested

const SHEET_BUTTONS := [["FLEETS", "F", "fleets"], ["DESIGN", "D", "designer"], ["RESEARCH", "R", "research"],
	["DIPLOMACY", "P", "diplomacy"], ["LEDGER", "L", "ledger"], ["REPORTS", "E", "reports"], ["LOG", "O", "log"]]

var session: Session
var view: GalaxyView
var _cycle: Label
var _stock_value: Array[Label] = []
var _stock_delta: Array[Label] = []
var _research: Label
var _research_bar: ProgressBar
var _decisions: Button
var _sel: PanelContainer
var _sel_body: VBoxContainer
var _feed: VBoxContainer
var _toast: Label
var _toast_time := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_top()
	_build_index()
	_build_selection()
	_build_feed()
	_toast = UI.label("", 14, Pal.WHITE)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_toast.offset_left = -420
	_toast.offset_right = 420
	_toast.offset_top = -78
	_toast.offset_bottom = -54
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast)


func bind(s: Session, v: GalaxyView) -> void:
	session = s
	view = v
	session.changed.connect(refresh)
	session.selection_changed.connect(_refresh_selection)
	session.said.connect(toast)
	refresh()


func _build_top() -> void:
	var bar := UI.panel("GhostPanel")
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bar.offset_bottom = 58
	add_child(bar)
	var row := UI.hbox(18)
	bar.add_child(row)
	var cyc := UI.vbox(0)
	cyc.add_child(UI.caption("Cycle"))
	_cycle = UI.label("001", 22, Pal.WHITE, Pal.mono_bold())
	cyc.add_child(_cycle)
	row.add_child(cyc)
	row.add_child(VSeparator.new())
	for r in Rules.RES_COUNT:
		var box := UI.vbox(0)
		box.add_child(UI.caption(Rules.RES_NAMES[r]))
		var line := UI.hbox(6)
		var v := UI.label("0", 18, Pal.CREAM)
		var d := UI.label("", 12, Pal.DIM)
		d.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		d.size_flags_vertical = Control.SIZE_SHRINK_END
		line.add_child(v)
		line.add_child(d)
		box.add_child(line)
		box.custom_minimum_size.x = 112
		row.add_child(box)
		_stock_value.append(v)
		_stock_delta.append(d)
	row.add_child(VSeparator.new())
	var rb := UI.vbox(2)
	rb.add_child(UI.caption("Research"))
	_research = UI.label("", 13, Pal.CREAM)
	_research.clip_text = true
	_research.custom_minimum_size.x = 250
	rb.add_child(_research)
	_research_bar = ProgressBar.new()
	_research_bar.show_percentage = false
	_research_bar.custom_minimum_size = Vector2(250, 4)
	rb.add_child(_research_bar)
	row.add_child(rb)
	row.add_child(UI.spacer())
	_decisions = UI.button("DECISIONS", func() -> void: decisions_requested.emit(), "AccentButton")
	_decisions.focus_mode = Control.FOCUS_NONE
	_decisions.visible = false
	row.add_child(_decisions)
	var menu := UI.button("MENU", func() -> void: menu_requested.emit(), "FlatButton")
	menu.focus_mode = Control.FOCUS_NONE
	menu.add_theme_font_size_override("font_size", 13)
	menu.tooltip_text = "Pause menu (Esc)"
	row.add_child(menu)
	var end := UI.button("END CYCLE", func() -> void: end_cycle_requested.emit(), "AccentButton")
	end.focus_mode = Control.FOCUS_NONE
	end.tooltip_text = "Resolve this cycle for every civilisation (Enter)"
	end.custom_minimum_size.x = 140
	row.add_child(end)


## The chart room's index of sheets, down the left edge: one line per sheet with its key.
func _build_index() -> void:
	var p := UI.panel("GhostPanel")
	p.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	p.offset_left = 16
	p.offset_top = 72
	add_child(p)
	var v := UI.vbox(0)
	p.add_child(v)
	for item in SHEET_BUTTONS:
		var b := UI.button("%-10s %s" % [item[0], item[1]], _sheet.bind(str(item[2])), "FlatButton")
		b.focus_mode = Control.FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 13)
		b.custom_minimum_size.x = 150
		b.tooltip_text = "%s (key %s)" % [str(item[0]).capitalize(), item[1]]
		v.add_child(b)


func _sheet(sheet_name: String) -> void:
	sheet_requested.emit(sheet_name)


func _build_selection() -> void:
	_sel = UI.panel("GhostPanel")
	_sel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_sel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_sel.offset_left = 16
	_sel.offset_bottom = -16
	_sel.offset_top = -16
	_sel.offset_right = 16 + 420
	_sel.custom_minimum_size.x = 420
	add_child(_sel)
	_sel_body = UI.vbox(6)
	_sel.add_child(_sel_body)


func _build_feed() -> void:
	var p := UI.panel("GhostPanel")
	p.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	p.offset_right = -16
	p.offset_bottom = -16
	p.offset_left = -16 - 500
	p.offset_top = -16
	p.custom_minimum_size.x = 500
	add_child(p)
	var v := UI.vbox(2)
	p.add_child(v)
	var head := UI.hbox()
	head.add_child(UI.caption("Log"))
	head.add_child(UI.spacer())
	head.add_child(UI.caption("Full log: key O"))
	v.add_child(head)
	_feed = UI.vbox(1)
	v.add_child(_feed)


# --- refresh -----------------------------------------------------------------------------------

func refresh() -> void:
	if session == null:
		return
	var st := session.st
	_cycle.text = "%03d" % st.turn
	var inc := Economy.income(st, 0)
	for r in Rules.RES_COUNT:
		var v := st.stock(0, r)
		_stock_value[r].text = Pal.num(v)
		_stock_value[r].add_theme_color_override("font_color", Pal.ALERT if v < 0 else Pal.CREAM)
		var net := int(round(float(inc["prod"][r]) - float(inc["cons"][r])))
		_stock_delta[r].text = Pal.signed(net) if net != 0 else "0"
		_stock_delta[r].add_theme_color_override("font_color", Pal.ALERT if net < 0 else Pal.DIM)
	var t := st.emp_research[0]
	var rate := st.research_last[0]
	if t >= 0:
		var cost: int = Rules.TECHS[t]["cost"]
		var prog := st.tech_progress[t] + st.emp_research_bank[0]
		_research.text = "%s  %d/%d  +%d" % [Rules.tech_name(t), mini(prog, cost), cost, rate]
		_research_bar.max_value = cost
		_research_bar.value = mini(prog, cost)
		_research.add_theme_color_override("font_color", Pal.CREAM)
	else:
		_research.text = "NOTHING CHOSEN  (R)  banked %d" % st.emp_research_bank[0]
		_research_bar.value = 0
		_research.add_theme_color_override("font_color", Pal.ORANGE)
	var waiting := Events.pending_for(st, 0).size()
	_decisions.visible = waiting > 0
	_decisions.text = "DECISIONS %d" % waiting
	_refresh_feed()
	_refresh_selection()


func _refresh_feed() -> void:
	UI.clear(_feed)
	var st := session.st
	var mine: Array = []
	for i in range(st.log_entries.size() - 1, -1, -1):
		var e: Dictionary = st.log_entries[i]
		if int(e["e"]) == 0:
			mine.append(e)
			if mine.size() >= 7:
				break
	mine.reverse()
	for e in mine:
		var b := Button.new()
		b.theme_type_variation = "FlatButton"
		b.focus_mode = Control.FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.custom_minimum_size.x = 470
		b.text = "%03d  %s" % [int(e["t"]), str(e["x"])]
		b.tooltip_text = str(e["x"])
		b.add_theme_font_size_override("font_size", 12)
		b.add_theme_color_override("font_color", log_color(int(e["k"])))
		var s := int(e["s"])
		if s >= 0:
			b.pressed.connect(_goto_star.bind(s))
		_feed.add_child(b)


func _open_system(s: int) -> void:
	system_requested.emit(s)


func _goto_star(s: int) -> void:
	session.select_star(s)
	view.center_on(session.st.galaxy.star_pos[s])


func _fleet_order(what: String, f: int) -> void:
	var st := session.st
	match what:
		"explore":
			session.order(Orders.set_explore(st, 0, f, st.fl_auto[f] == 0))
		"survey":
			session.order(Orders.survey(st, 0, f))
		"system":
			system_requested.emit(st.fl_star[f])


static func log_color(kind: int) -> Color:
	match kind:
		GameState.LOG_WARNING, GameState.LOG_COMBAT:
			return Pal.ALERT
		GameState.LOG_RESEARCH:
			return Pal.WHITE
		GameState.LOG_DIPLOMACY:
			return Color("b7c4d6")
		GameState.LOG_EVENT:
			return Pal.ORANGE
		GameState.LOG_EXPLORE:
			return Pal.CREAM
	return Pal.DIM


func _refresh_selection() -> void:
	if session == null:
		return
	UI.clear(_sel_body)
	var f := session.selected_fleet
	if session.fleet_alive(f):
		_fleet_panel(f)
	elif session.selected_star >= 0:
		_star_panel(session.selected_star)
	else:
		_sel_body.add_child(UI.caption("Nothing selected"))
		_sel_body.add_child(UI.para("Click a star or a fleet. Tab steps through your fleets. Double-click a star for its system chart.", 390, 13, Pal.DIM))


func _fleet_panel(f: int) -> void:
	var st := session.st
	var g := st.galaxy
	var o := st.fl_owner[f]
	var head := UI.hbox()
	head.add_child(UI.heading(st.fl_name[f], 18, Pal.civ(st, o) if o != 0 else Pal.WHITE))
	head.add_child(UI.spacer())
	head.add_child(UI.caption(st.empire_short(o)))
	_sel_body.add_child(head)
	var where := ""
	if st.fl_next[f] >= 0:
		where = "UNDER WAY  %s > %s" % [g.star_name[st.fl_star[f]], g.star_name[st.fl_next[f]]]
	else:
		where = "AT %s" % g.star_name[st.fl_star[f]]
	if o == 0 and st.fl_dest[f] >= 0 and view.eta(f) > 0:
		where += "   DEST %s  ETA %d" % [g.star_name[st.fl_dest[f]], view.eta(f)]
	_sel_body.add_child(UI.label(where, 13, Pal.CREAM))
	if o != 0:
		_sel_body.add_child(UI.label("%d ships, strength %.0f" % [st.ships_of(f).size(), st.fleet_strength(f)], 13, Pal.DIM))
		return
	var stats := UI.label("SPEED %.1f LY   SUPPLY %d/%d   ATTACK %d   TASK %s%s" % [st.fleet_speed(f), st.fl_supply[f], st.fleet_max_supply(f),
		st.fleet_attack(f), GameState.TASK_NAMES[st.fl_task[f]], "   EXPLORING" if st.fl_auto[f] == 1 else ""], 12, Pal.DIM)
	_sel_body.add_child(stats)
	if st.supplied[st.idx(0, st.fl_star[f])] == 0:
		_sel_body.add_child(UI.label("OUT OF SUPPLY: %d cycles of reserves left" % st.fl_supply[f], 12, Pal.ALERT))
	var ships := UI.vbox(0)
	for h in st.ships_of(f):
		var d := st.design(st.sh_design[h])
		ships.add_child(UI.label("%-18s %-9s HULL %3d/%d" % [st.ship_label(h), d.role(), int(st.sh_hp[h]), d.hp], 12, Pal.CREAM))
	_sel_body.add_child(ships)
	var row := UI.hbox(6)
	if st.fleet_ship_with(f, "survey") >= 0:
		var ex := UI.button("EXPLORE X" if st.fl_auto[f] == 0 else "STOP EXPLORING X", _fleet_order.bind("explore", f))
		ex.focus_mode = Control.FOCUS_NONE
		row.add_child(ex)
		var sv := UI.button("SURVEY S", _fleet_order.bind("survey", f))
		sv.focus_mode = Control.FOCUS_NONE
		sv.disabled = not st.fleet_docked(f) or st.known[st.idx(0, st.fl_star[f])] >= GameState.K_SURVEYED
		row.add_child(sv)
	var sys := UI.button("SYSTEM V", _fleet_order.bind("system", f))
	sys.focus_mode = Control.FOCUS_NONE
	row.add_child(sys)
	_sel_body.add_child(row)
	_sel_body.add_child(UI.label("Right-click a star to set course.", 12, Pal.FAINT))


func _star_panel(s: int) -> void:
	var st := session.st
	var g := st.galaxy
	var k := st.known[st.idx(0, s)]
	var head := UI.hbox()
	head.add_child(UI.heading(g.star_name[s] if k != GameState.K_UNKNOWN else "UNCHARTED STAR", 18))
	head.add_child(UI.spacer())
	head.add_child(UI.caption(["Uncharted", "Charted", "Visited", "Surveyed"][k]))
	_sel_body.add_child(head)
	if k == GameState.K_UNKNOWN:
		_sel_body.add_child(UI.para("Beyond our charts. Survey ships and colonies extend what we can see.", 390, 13, Pal.DIM))
		return
	var cls: String = Rules.STAR_CLASSES[g.star_class[s]]
	_sel_body.add_child(UI.label("CLASS %s   %d K   %d LANE%s" % [cls, g.star_temp[s], g.neighbours(s).size(), "" if g.neighbours(s).size() == 1 else "S"], 13, Pal.CREAM))
	var o := session.owner_shown(s)
	if o >= 0:
		_sel_body.add_child(UI.label("HELD BY THE %s" % st.empire_name(o), 13, Pal.civ(st, o)))
	if st.guarded(s):
		_sel_body.add_child(UI.label("SENTINELS ON GUARD: armed Quiet Builder machines", 12, Pal.ALERT))
	if st.anomaly[s] > 0 and k < GameState.K_SURVEYED:
		_sel_body.add_child(UI.label("ANOMALOUS SIGNAL: a survey will tell", 12, Pal.ORANGE))
	if k >= GameState.K_SURVEYED:
		var best := 0.0
		for p in g.planets_of(s):
			best = maxf(best, st.habitability(0, p))
		_sel_body.add_child(UI.label("%d PLANET%s  %d BELT%s   BEST HABITABILITY %.2f" % [g.star_planet_count[s], "" if g.star_planet_count[s] == 1 else "S", g.star_belt_count[s], "" if g.star_belt_count[s] == 1 else "S", best], 13, Pal.CREAM))
	else:
		_sel_body.add_child(UI.label("Planets unknown until surveyed.", 12, Pal.DIM))
	var here := st.fleets_at(s)
	var shown := 0
	for f in here:
		if st.fl_owner[f] == 0 or view.fleet_shown(f):
			var b := UI.button("%s  %s" % [st.fl_name[f], st.empire_short(st.fl_owner[f])], session.select_fleet.bind(f), "FlatButton")
			b.focus_mode = Control.FOCUS_NONE
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.add_theme_font_size_override("font_size", 12)
			b.add_theme_color_override("font_color", Pal.civ(st, st.fl_owner[f]))
			_sel_body.add_child(b)
			shown += 1
			if shown >= 5:
				break
	var row := UI.hbox(6)
	var open := UI.button("SYSTEM CHART V", _open_system.bind(s))
	open.focus_mode = Control.FOCUS_NONE
	row.add_child(open)
	_sel_body.add_child(row)


func toast(text: String, ok: bool = true) -> void:
	_toast.text = text
	_toast.add_theme_color_override("font_color", Pal.WHITE if ok else Pal.ALERT)
	_toast_time = 4.5
	_toast.modulate.a = 1.0
	if not ok:
		Sound.play("error")


func _process(delta: float) -> void:
	if _toast_time > 0.0:
		_toast_time -= delta
		_toast.modulate.a = clampf(_toast_time / 0.8, 0.0, 1.0)
