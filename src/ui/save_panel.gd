class_name SavePanel
extends Overlay
## Save and load: three slots and the autosave. Each row says what the file holds, read from its header
## and checksum; a damaged, truncated or newer file is refused with the reason, and the backup kept
## beside each save can be loaded instead.

signal load_chosen(path: String)

const SLOTS := 3

var saving := true
var session: Session
var _rows: VBoxContainer
var _msg: Label


func _init() -> void:
	super(720.0)


func build(for_save: bool, s: Session) -> void:
	saving = for_save
	session = s
	UI.clear(box)
	box.add_child(UI.caption("Saves live in user://saves"))
	box.add_child(UI.heading("SAVE GAME" if saving else "LOAD GAME", 30))
	_rows = UI.vbox(6)
	box.add_child(_rows)
	_msg = UI.label("", 14, Pal.CREAM)
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_msg.custom_minimum_size.x = 680
	box.add_child(_msg)
	box.add_child(UI.button("BACK", close, "FlatButton"))
	_refresh_rows()


func _refresh_rows() -> void:
	UI.clear(_rows)
	var paths: Array = []
	for i in range(1, SLOTS + 1):
		paths.append(["SLOT %d" % i, SaveIO.slot_path(i)])
	if not saving:
		paths.append(["AUTOSAVE", SaveIO.autosave_path()])
	for item in paths:
		var path := str(item[1])
		var line := UI.hbox(10)
		var name_l := UI.label(str(item[0]), 14, Pal.WHITE, Pal.mono_bold())
		name_l.custom_minimum_size.x = 100
		line.add_child(name_l)
		var what := SaveIO.describe(path)
		var ok := what.begins_with("CYCLE")
		var d := UI.label(what, 14, Pal.CREAM if ok else (Pal.DIM if what == "EMPTY" else Pal.ALERT))
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(d)
		if saving:
			line.add_child(UI.button("SAVE HERE", _save.bind(path), "AccentButton" if what == "EMPTY" else ""))
		else:
			var b := UI.button("LOAD", _load.bind(path), "AccentButton")
			b.disabled = what == "EMPTY"
			line.add_child(b)
			if FileAccess.file_exists(SaveIO.backup_path(path)):
				var bk := UI.button("BACKUP", _load.bind(SaveIO.backup_path(path)), "FlatButton")
				bk.tooltip_text = "Load the save as it was before its last write: %s" % SaveIO.describe(SaveIO.backup_path(path))
				line.add_child(bk)
		_rows.add_child(line)


func _save(path: String) -> void:
	var res := SaveIO.save(session.st, path)
	show_message(str(res["msg"]), bool(res["ok"]))
	Sound.play("click" if bool(res["ok"]) else "error")
	_refresh_rows()


func _load(path: String) -> void:
	load_chosen.emit(path)


func show_message(text: String, ok: bool) -> void:
	_msg.text = text
	_msg.add_theme_color_override("font_color", Pal.CREAM if ok else Pal.ALERT)
