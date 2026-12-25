class_name GameOver
extends Overlay
## The end of a campaign: victory or defeat, how it came, and the record of the game.

signal chosen(what: String)


func _init() -> void:
	super(660.0)


func build(st: GameState) -> void:
	UI.clear(box)
	var won := st.outcome == GameState.OUT_VICTORY
	var col := Pal.ORANGE if won else Pal.ALERT
	box.add_child(UI.caption("Cycle %03d   seed %d" % [st.turn, st.seed_value], col))
	box.add_child(UI.heading("VICTORY" if won else "DEFEAT", 46, col))
	box.add_child(UI.heading(st.outcome_kind, 22, Pal.WHITE))
	box.add_child(UI.para(st.outcome_text, 620, 17, Pal.CREAM))
	var battles := 0
	for rep in st.reports:
		var r: Dictionary = rep
		if str(r.get("type", "")) != "battle":
			continue
		for side in r.get("sides", []):
			if int((side as Dictionary)["owner"]) == 0:
				battles += 1
	var met := 0
	for e in range(1, st.empire_count):
		if st.met(0, e):
			met += 1
	var known := 0
	for s in st.galaxy.star_count:
		if st.known[st.idx(0, s)] >= GameState.K_VISITED:
			known += 1
	box.add_child(Sheet.facts([
		["Colonies", "%d (%d settled worlds in the galaxy)" % [st.colonies_of(0).size(), st.col_owner.size()]],
		["Outposts", "%d" % st.outposts_of(0).size()],
		["Technologies", "%d of %d" % [st.tech_count(0), Rules.TECHS.size()]],
		["Stars visited", "%d of %d" % [known, st.galaxy.star_count]],
		["Civilisations met", "%d of %d" % [met, st.empire_count - 1]],
		["Battles on file", "%d (the last 120 reports are kept)" % battles],
	], 160))
	var row := UI.hbox(8)
	row.add_child(UI.button("NEW CAMPAIGN", _pick.bind("new"), "AccentButton"))
	row.add_child(UI.button("VIEW THE CHART", _pick.bind("view")))
	row.add_child(UI.button("TITLE", _pick.bind("title"), "FlatButton"))
	box.add_child(row)


func _pick(what: String) -> void:
	Sound.play("click")
	chosen.emit(what)
