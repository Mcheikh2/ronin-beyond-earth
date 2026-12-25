class_name PauseMenu
extends Overlay
## The pause menu (Esc): resume, save, load, settings, the mission brief, and the ways out.

signal chosen(what: String)


func _init() -> void:
	super(420.0)


func build(st: GameState) -> void:
	UI.clear(box)
	box.add_child(UI.caption("Cycle %03d   seed %d   %s galaxy" % [st.turn, st.seed_value, str(Galaxy.SIZE_NAMES[st.size_class]).to_lower()]))
	box.add_child(UI.heading("PAUSED", 30))
	box.add_child(UI.gap(4))
	for item in [["RESUME", "resume", "AccentButton"], ["SAVE GAME", "save", ""], ["LOAD GAME", "load", ""], ["SETTINGS", "settings", ""],
			["MISSION BRIEF  F1", "brief", ""], ["QUIT TO TITLE", "title", "FlatButton"], ["QUIT TO DESKTOP", "quit", "FlatButton"]]:
		var b := UI.button(str(item[0]), _pick.bind(str(item[1])), str(item[2]))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		box.add_child(b)
	box.add_child(UI.label("The game autosaves at the end of every cycle.", 12, Pal.DIM))


func _pick(what: String) -> void:
	Sound.play("click")
	chosen.emit(what)
