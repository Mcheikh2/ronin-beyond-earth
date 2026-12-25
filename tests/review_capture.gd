extends SceneTree
## The reviewer's captures (independent review, wave 2). Not a test suite and not part of the game: it
## runs the real main scene in a window, sends clicks and keys through Input.parse_input_event (so they go
## through Godot's own GUI routing, as a player's would) and saves two frames:
##
##   review-double-click-sol.png  Sol's system chart, opened by a double click on the star while our three
##                                fleets are docked there (before the review fix the click picked a fleet).
##   review-sheet-refusal.png     the ship designer after SAVE CLASS with the name of a class we already
##                                have: the refusal is written in the sheet's title line (before the fix it
##                                was only heard, as the error sound, its text hidden under the sheet).
##
## Headless mode has no renderer, so run it in a window, from the project folder:
##   bash "$GODOT_ISO" --path . --resolution 1600x900 -s res://tests/review_capture.gd -- --out="<absolute folder>"
## Project classes are reached through get() and call() only, so that this script compiles before the
## autoloads (Settings, Sound) exist.

const SEED := 2026

var main: Node
var out := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6).strip_edges().trim_prefix("\"").trim_suffix("\"")
	if out == "":
		printerr("review_capture: give --out=<absolute folder>")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(shot_name: String) -> void:
	await _frames(12)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := out.path_join(shot_name + ".png")
	var err := img.save_png(path)
	print("review_capture: %s %s (%dx%d)" % ["saved" if err == OK else "could not save", path, img.get_width(), img.get_height()])


## A press and release of the left button at a point of the window, after moving the pointer there.
func _click(pos: Vector2) -> void:
	var mv := InputEventMouseMotion.new()
	mv.position = pos
	mv.global_position = pos
	Input.parse_input_event(mv)
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.position = pos
		ev.global_position = pos
		ev.pressed = pressed
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		await process_frame


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = pressed
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		await process_frame


func _find(n: Node, cls: String, text: String = "") -> Control:
	for c in n.find_children("*", cls, true, false):
		if text == "" or str(c.get("text")) == text:
			return c
	return null


func _center(c: Control) -> Vector2:
	return root.get_final_transform() * c.get_global_rect().get_center()


func _run() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(4)
	# A new campaign on the tour's seed, through the title's own handler and the charter card.
	main.call("_on_title", "new")
	await _frames(2)
	var panel: Node = (main.get("overlays") as Array).back()
	panel.call("set_seed", SEED)
	panel.call("begin")
	await _frames(6)
	var session: Object = main.get("session")
	var st: Object = session.get("st")
	var view: Node = main.get("view")
	var home: int = (st.get("galaxy").get("home_star") as PackedInt32Array)[0]
	var sol: Vector2 = (st.get("galaxy").get("star_pos") as PackedVector2Array)[home]
	var docked: int = (st.call("fleets_at", home) as PackedInt32Array).size()
	# Two clicks on Sol itself, where our fleets are docked: the second opens the system chart.
	var p: Vector2 = root.get_final_transform() * (view.call("world_to_screen", sol) as Vector2)
	await _click(p)
	await _click(p)
	print("review_capture: %d fleets docked at Sol; after the double click the open sheet is '%s'" % [docked, main.get("sheet_name")])
	await _shot("review-double-click-sol")
	await _key(KEY_ESCAPE)
	# The designer: a class name we already have, then a click on SAVE CLASS.
	await _key(KEY_D)
	await _frames(2)
	var sheet: Node = main.get("sheet")
	var field := _find(sheet, "LineEdit") as LineEdit
	await _click(_center(field))
	var designs: PackedInt32Array = st.call("designs_of", 0)
	field.text = (st.get("des_name") as PackedStringArray)[designs[0]]  # as if typed or pasted
	await _click(_center(_find(sheet, "Button", "SAVE CLASS")))
	var note := ""
	for l in sheet.find_children("*", "Label", true, false):
		if str(l.get("text")).contains("already exists"):
			note = str(l.get("text"))
	print("review_capture: the designer's title line says \"%s\"" % note)
	await _shot("review-sheet-refusal")
	main.queue_free()
	main = null
	await _frames(2)
	# Quit once this function has returned and dropped its references to the game.
	quit.call_deferred(0)
