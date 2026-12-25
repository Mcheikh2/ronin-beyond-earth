class_name ReportsSheet
extends Sheet
## Encounter reports: every battle we fought or watched and every first contact, newest first. A battle
## report has the sides, a hull-points chart by round, the round summaries and the full fire log with
## each shot's roll against its chance to hit, so a result can be checked by hand.

var _list: VBoxContainer
var _detail: VBoxContainer
var _chosen := -1


func _ready() -> void:
	var row := UI.hbox(22)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(row)
	_list = UI.vbox(2)
	var sc := UI.scroll(_list)
	sc.custom_minimum_size.x = 390
	sc.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.add_child(sc)
	_detail = UI.vbox(8)
	row.add_child(UI.scroll(_detail))


## Reports the player may read: its own battles, battles it can see and its first contacts.
func visible_reports() -> Array:
	var st := session.st
	var out: Array = []
	for i in range(st.reports.size() - 1, -1, -1):
		var rep: Dictionary = st.reports[i]
		if str(rep.get("type", "")) == "contact":
			out.append(i)
			continue
		var mine := false
		for side in rep.get("sides", []):
			if int((side as Dictionary)["owner"]) == 0:
				mine = true
		var s := int(rep.get("star", -1))
		if mine or (s >= 0 and st.visible[st.idx(0, s)] == 1):
			out.append(i)
	return out


func open_report(i: int) -> void:
	_chosen = i
	refresh()


## Open the newest report the player took part in (used after a cycle with a battle).
func open_latest_battle() -> bool:
	var st := session.st
	for i in visible_reports():
		var rep: Dictionary = st.reports[i]
		if str(rep.get("type", "")) == "battle":
			for side in rep.get("sides", []):
				if int((side as Dictionary)["owner"]) == 0:
					open_report(i)
					return true
	return false


func refresh() -> void:
	if session == null or _list == null:
		return
	var st := session.st
	var shown := visible_reports()
	if (_chosen < 0 or _chosen >= st.reports.size()) and not shown.is_empty():
		_chosen = shown[0]
	set_heading("ENCOUNTER REPORTS", "%d ON FILE" % shown.size())
	UI.clear(_list)
	for i in shown:
		var rep: Dictionary = st.reports[i]
		var b := Button.new()
		b.theme_type_variation = "FlatButton"
		b.toggle_mode = true
		b.button_pressed = i == _chosen
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 12)
		b.text = row_text(st, rep)
		b.add_theme_color_override("font_color", row_color(st, rep))
		b.pressed.connect(open_report.bind(i))
		_list.add_child(b)
	UI.clear(_detail)
	if _chosen < 0 or _chosen >= st.reports.size():
		_detail.add_child(UI.heading("Nothing on file", 22))
		_detail.add_child(UI.para("Battles and first contacts are written up here. Fleets fight when hostile ships share a star at the end of a cycle.", 640, 15, Pal.DIM))
		return
	var r: Dictionary = st.reports[_chosen]
	if str(r.get("type", "")) == "contact":
		_contact(r)
	else:
		_battle(r)


static func row_text(st: GameState, rep: Dictionary) -> String:
	var s := int(rep.get("star", -1))
	var star := st.galaxy.star_name[s] if s >= 0 and s < st.galaxy.star_count else "DEEP SPACE"
	if str(rep.get("type", "")) == "contact":
		return "C%03d  CONTACT  %s" % [int(rep["turn"]), st.empire_short(int(rep["other"]))]
	var w := int(rep.get("winner", -2))
	var res := "DRAWN"
	var mine := false
	for side in rep.get("sides", []):
		if int((side as Dictionary)["owner"]) == 0:
			mine = true
	if mine:
		res = "WON" if w == 0 else ("LOST" if w >= -1 else "DRAWN")
	else:
		res = "HELD BY %s" % st.empire_short(w) if w >= -1 else "DRAWN"
	return "C%03d  BATTLE   %-12s %s" % [int(rep["turn"]), star, res]


static func row_color(st: GameState, rep: Dictionary) -> Color:
	if str(rep.get("type", "")) == "contact":
		return Pal.civ(st, int(rep["other"]))
	var w := int(rep.get("winner", -2))
	if w == 0:
		return Pal.ORANGE
	for side in rep.get("sides", []):
		if int((side as Dictionary)["owner"]) == 0 and w >= -1:
			return Pal.ALERT
	return Pal.CREAM


func _contact(r: Dictionary) -> void:
	var st := session.st
	var e := int(r["other"])
	var s := int(r.get("star", -1))
	var head := UI.hbox(16)
	head.add_child(Emblem.new(st.emp_species[e], Pal.civ(st, e), 72.0))
	var v := UI.vbox(2)
	v.add_child(UI.caption("First contact, cycle %d%s" % [int(r["turn"]), (" at " + st.galaxy.star_name[s]) if s >= 0 else ""]))
	v.add_child(UI.heading(st.empire_name(e), 28, Pal.civ(st, e)))
	head.add_child(v)
	_detail.add_child(head)
	_detail.add_child(UI.para(str(Rules.SPECIES[st.emp_species[e]]["blurb"]), 760, 16, Pal.CREAM))
	_detail.add_child(UI.para("Their dossier is open in Diplomacy (P): what they think of us, the treaties they would sign and what they need first.", 760, 14, Pal.DIM))


func _battle(r: Dictionary) -> void:
	var st := session.st
	var s := int(r["star"])
	_detail.add_child(UI.caption("Engagement, cycle %d, %d round%s" % [int(r["turn"]), int(r["rounds"]), "" if int(r["rounds"]) == 1 else "s"]))
	_detail.add_child(UI.heading("BATTLE AT %s" % st.galaxy.star_name[s], 28))
	_detail.add_child(UI.para(str(r["outcome"]), 900, 16, Pal.WHITE))
	var g := UI.grid(6, 22, 4)
	for h in ["SIDE", "SHIPS", "LOST", "HULL BEFORE", "HULL AFTER", "DAMAGE DEALT"]:
		g.add_child(UI.caption(h))
	for side in r["sides"]:
		var sd: Dictionary = side
		var col := Pal.civ(st, int(sd["owner"]))
		var nm := str(sd["name"]) + (" + COLONY" if bool(sd["colony"]) else "")
		g.add_child(UI.label(nm, 14, col))
		g.add_child(UI.label("%d" % int(sd["ships"]), 14, Pal.CREAM))
		g.add_child(UI.label("%d" % int(sd["lost"]), 14, Pal.ALERT if int(sd["lost"]) > 0 else Pal.CREAM))
		g.add_child(UI.label("%d" % int(round(float(sd["hp0"]))), 14, Pal.CREAM))
		g.add_child(UI.label("%d" % int(round(float(sd["hp1"]))), 14, Pal.CREAM))
		g.add_child(UI.label("%d" % int(round(float(sd["dealt"]))), 14, Pal.CREAM))
	_detail.add_child(g)
	var chart := BattleChart.new()
	_detail.add_child(chart)
	chart.custom_minimum_size = Vector2(760, 220)
	chart.show_report(st, r)
	_detail.add_child(UI.caption("Rounds"))
	for line in r["summary"]:
		_detail.add_child(UI.label(str(line), 13, Pal.CREAM))
	_detail.add_child(UI.caption("Fire log: every shot, its roll and its chance to hit"))
	var fire := RichTextLabel.new()
	fire.fit_content = true
	fire.scroll_active = false
	fire.custom_minimum_size.x = 900
	fire.add_theme_font_override("normal_font", Pal.mono())
	fire.add_theme_font_size_override("normal_font_size", 12)
	fire.add_theme_color_override("default_color", Pal.DIM)
	var lines: PackedStringArray = r["lines"]
	var cap := mini(lines.size(), 240)
	fire.text = "\n".join(lines.slice(0, cap)) + ("\n... %d more shots" % (lines.size() - cap) if lines.size() > cap else "")
	_detail.add_child(fire)
