class_name DiplomacySheet
extends Sheet
## Relations with the civilisations we have met: a dossier per civilisation (who they are, what they
## think of us and why), treaties to propose or cancel, war and peace, and gifts.

var _list: VBoxContainer
var _dossier: VBoxContainer
var _civ := -1
var _confirm_war := -1


func _ready() -> void:
	var row := UI.hbox(22)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(row)
	_list = UI.vbox(6)
	_list.custom_minimum_size.x = 330
	row.add_child(_list)
	_dossier = UI.vbox(8)
	row.add_child(UI.scroll(_dossier))


func open_civ(e: int) -> void:
	_civ = e
	_confirm_war = -1
	refresh()


func refresh() -> void:
	if session == null or _list == null:
		return
	var st := session.st
	var met := 0
	for e in range(1, st.empire_count):
		if st.met(0, e):
			met += 1
	if _civ < 0 or not st.met(0, _civ):
		_civ = -1
		for e in range(1, st.empire_count):
			if st.met(0, e):
				_civ = e
				break
	set_heading("DIPLOMACY", "%d OF %d CIVILISATIONS CONTACTED" % [met, st.empire_count - 1])
	_refresh_list()
	UI.clear(_dossier)
	if _civ < 0:
		_dossier.add_child(UI.heading("No contact yet", 22))
		_dossier.add_child(UI.para("Our survey ships have not yet met another civilisation. Contact happens when our fleets or colonies see one of theirs. Then their dossier opens here, with treaties, trade and the road to a concord.", 640, 15, Pal.DIM))
		return
	_dossier_for(_civ)


func _refresh_list() -> void:
	var st := session.st
	UI.clear(_list)
	_list.add_child(UI.caption("Civilisations"))
	for e in range(1, st.empire_count):
		var line := UI.hbox(10)
		if st.met(0, e):
			var sp := st.emp_species[e]
			line.add_child(Emblem.new(sp, Pal.civ(st, e), 36.0))
			var b := Button.new()
			b.theme_type_variation = "FlatButton"
			b.toggle_mode = true
			b.button_pressed = e == _civ
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var state: String = "GONE" if st.emp_alive[e] == 0 else str(Rules.STATE_NAMES[st.dstate(0, e)])
			b.text = "%s\n%s   OPINION %+d" % [st.empire_name(e), state, Diplomacy.opinion(st, e, 0)]
			for key in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
				b.add_theme_color_override(key, Pal.civ(st, e))
			b.add_theme_font_size_override("font_size", 13)
			b.pressed.connect(open_civ.bind(e))
			line.add_child(b)
		else:
			line.add_child(Emblem.new(-1, Pal.FAINT, 36.0))
			line.add_child(UI.label("UNKNOWN CIVILISATION\nNO CONTACT", 13, Pal.FAINT))
		_list.add_child(line)
	_list.add_child(UI.hline())
	_list.add_child(UI.para("Treaties need their opinion of us to reach their threshold. Gifts, common enemies and kept treaties raise it; broken treaties, border pressure and our growing power lower it.", 320, 13, Pal.DIM))


func _dossier_for(e: int) -> void:
	var st := session.st
	var sp := st.emp_species[e]
	var info: Dictionary = Rules.SPECIES[sp]
	var p := st.personality(e)
	var head := UI.hbox(16)
	head.add_child(Emblem.new(sp, Pal.civ(st, e), 64.0))
	var hv := UI.vbox(2)
	hv.add_child(UI.heading(st.empire_name(e), 26, Pal.civ(st, e)))
	hv.add_child(UI.caption("The %s.  Temperament: %s" % [info["people"], Rules.PERSONALITIES[p]["name"] if p >= 0 else "-"]))
	head.add_child(hv)
	_dossier.add_child(head)
	_dossier.add_child(UI.para(str(info["blurb"]), 820, 15, Pal.CREAM))
	if st.emp_alive[e] == 0:
		_dossier.add_child(UI.label("This civilisation is gone: its last world has fallen.", 14, Pal.DIM))
		return
	var cols := UI.hbox(28)
	_dossier.add_child(cols)
	# Left column: standing and opinion.
	var a := UI.vbox(6)
	a.custom_minimum_size.x = 420
	cols.add_child(a)
	var k := e  # the pair (0, e) in the empire-by-empire tables
	var state := st.dstate(0, e)
	var since := st.dip_since[k] if k < st.dip_since.size() else 0
	var rows: Array = [["Relation", "%s since cycle %d" % [Rules.STATE_NAMES[state], since], Pal.ALERT if state == Rules.D_WAR else Pal.CREAM]]
	if st.dip_truce[k] > st.turn:
		rows.append(["Truce", "until cycle %d" % st.dip_truce[k]])
	var mine := st.military(0)
	var theirs := st.military(e)
	var ratio := theirs / maxf(1.0, mine)
	rows.append(["Their fleets", "WEAKER THAN OURS" if ratio < 0.7 else ("COMPARABLE" if ratio <= 1.4 else "STRONGER THAN OURS"), Pal.ALERT if ratio > 1.4 else Pal.CREAM])
	rows.append(["Their worlds", "%d colonies" % st.colonies_of(e).size()])
	rows.append(["Technologies", "%d of %d" % [st.tech_count(e), Rules.TECHS.size()]])
	if st.emp_array[e] >= 0:
		rows.append(["Their Array", "%d of %d cycles" % [st.emp_array[e], Rules.ARRAY_CYCLES], Pal.ALERT])
	a.add_child(Sheet.facts(rows, 120))
	a.add_child(UI.gap(6))
	var op := Diplomacy.opinion(st, e, 0)
	a.add_child(UI.caption("Their opinion of us: %+d" % op, Pal.CREAM))
	var g := UI.grid(2, 18, 2)
	for item in Diplomacy.opinion_breakdown(st, e, 0):
		var v := int(item[1])
		var l := UI.label(str(item[0]), 13, Pal.DIM)
		l.custom_minimum_size.x = 330
		g.add_child(l)
		g.add_child(UI.label("%+d" % v, 13, Pal.ALERT if v < 0 else Pal.CREAM))
	a.add_child(g)
	# Right column: treaties, war and peace, gifts.
	var b := UI.vbox(8)
	b.custom_minimum_size.x = 440
	cols.add_child(b)
	b.add_child(UI.caption("Treaties"))
	for i in 4:
		var bit: int = Rules.TREATY_BITS[i]
		var line := UI.hbox(8)
		var name_l := UI.label(Rules.TREATY_NAMES[i], 13, Pal.CREAM)
		name_l.custom_minimum_size.x = 150
		line.add_child(name_l)
		if st.has_treaty(0, e, bit):
			line.add_child(UI.label("IN FORCE", 13, Pal.ORANGE))
			line.add_child(UI.spacer())
			var c := UI.button("CANCEL", _treaty.bind("cancel", bit), "FlatButton")
			c.tooltip_text = "Cancelling costs opinion."
			line.add_child(c)
		else:
			var need := int(Rules.PERSONALITIES[p]["accept"][i]) if p >= 0 else 0
			var lab := UI.label("they need %+d" % need, 12, Pal.DIM)
			line.add_child(lab)
			line.add_child(UI.spacer())
			var why := Diplomacy.proposal_blocker(st, 0, e, bit)
			var pb := UI.button("PROPOSE", _treaty.bind("propose", bit))
			pb.disabled = why != ""
			pb.tooltip_text = why if why != "" else "Their opinion %+d; they need %+d." % [op, need]
			line.add_child(pb)
			if why != "":
				lab.text = why
		b.add_child(line)
	b.add_child(UI.hline())
	if state == Rules.D_WAR:
		var why2 := Diplomacy.peace_blocker(st, 0, e)
		var peace := UI.button("PROPOSE PEACE", _war_peace.bind("peace"), "AccentButton")
		peace.disabled = why2 != ""
		b.add_child(peace)
		if why2 != "":
			b.add_child(UI.label(why2, 12, Pal.DIM))
	elif _confirm_war == e:
		b.add_child(UI.label("War cancels every treaty with them, and their allies join them.", 13, Pal.ALERT))
		var row2 := UI.hbox(8)
		row2.add_child(UI.button("CONFIRM: DECLARE WAR", _war_peace.bind("war"), "AccentButton"))
		row2.add_child(UI.button("KEEP THE PEACE", _war_peace.bind("keep"), "FlatButton"))
		b.add_child(row2)
	else:
		var why3 := Diplomacy.war_blocker(st, 0, e)
		var war := UI.button("DECLARE WAR", _war_peace.bind("ask"), "FlatButton")
		war.disabled = why3 != ""
		war.tooltip_text = why3
		b.add_child(war)
	b.add_child(UI.hline())
	b.add_child(UI.caption("Gifts (credits)"))
	var gifts := UI.hbox(8)
	for amount in [25, 100, 250]:
		var gb := UI.button("GIFT %d" % amount, _gift.bind(int(amount)))
		gb.disabled = st.stock(0, Rules.R_CREDITS) < int(amount)
		gifts.add_child(gb)
	b.add_child(gifts)
	var trade := 0
	for t in st.trade_last:
		var td: Dictionary = t
		if int(td.get("partner", -9)) == e and int(td["to"]) == 0:
			trade += int(td["cr"])
	if st.has_treaty(0, e, Rules.TR_TRADE):
		b.add_child(UI.label("Trade revenue last cycle: %d credits" % trade, 13, Pal.CREAM))


func _treaty(what: String, bit: int) -> void:
	var st := session.st
	if what == "propose":
		if session.order(Orders.propose_treaty(st, 0, _civ, bit)):
			Sound.play("contact")
	else:
		session.order(Orders.cancel_treaty(st, 0, _civ, bit))
	refresh()


func _war_peace(what: String) -> void:
	var st := session.st
	match what:
		"ask":
			_confirm_war = _civ
		"keep":
			_confirm_war = -1
		"war":
			_confirm_war = -1
			if session.order(Orders.declare_war(st, 0, _civ)):
				Sound.play("battle")
		"peace":
			if session.order(Orders.propose_peace(st, 0, _civ)):
				Sound.play("contact")
	refresh()


func _gift(amount: int) -> void:
	if session.order(Orders.gift(session.st, 0, _civ, amount)):
		Sound.play("click")
	refresh()
