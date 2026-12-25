extends "res://tests/test_case.gd"
## The interface, run headless on the real main scene: the title, a new campaign, every sheet and
## overlay, orders given through the screens and the keyboard, cycles with autosave, save and load
## through the panels (a damaged file refused with its reason), decisions and the end of a game.
## Saves go to a test folder, never to the player's own.

const TEST_DIR := "user://test_ui_saves"

var main: Node


func _start() -> void:
	SaveIO.save_dir = TEST_DIR
	DirAccess.make_dir_recursive_absolute(TEST_DIR)
	for f in DirAccess.get_files_at(TEST_DIR):
		DirAccess.remove_absolute(TEST_DIR + "/" + f)
	var scene: PackedScene = load("res://scenes/main.tscn")
	main = scene.instantiate()
	tree.root.add_child(main)
	await _frames(2)


func _stop() -> void:
	if main != null:
		main.queue_free()
		await _frames(2)
	main = null
	SaveIO.save_dir = SaveIO.SAVE_DIR


func _frames(n: int) -> void:
	for i in n:
		await tree.process_frame


func _campaign(seed_value: int = 77) -> GameState:
	main.call("_on_title", "new")
	await _frames(1)
	var overlays: Array = main.get("overlays")
	var panel: NewGamePanel = overlays[overlays.size() - 1]
	panel.set_seed(seed_value)
	panel.begin()
	await _frames(2)
	var s: Session = main.get("session")
	return s.st


func _key(code: Key, shift: bool = false) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	ev.shift_pressed = shift
	main.call("_unhandled_input", ev)


func test_title_and_new_campaign() -> void:
	await _start()
	check(main.get("title") != null, "the title screen shows first")
	main.call("_on_title", "new")
	await _frames(1)
	var overlays: Array = main.get("overlays")
	var panel: NewGamePanel = overlays[overlays.size() - 1]
	panel._seed.text = "not a number"
	panel.begin()
	check(main.get("session") == null, "a seed that is not a number starts nothing")
	has_text(panel._msg.text, "whole number", "and says why")
	panel.set_seed(77)
	panel.begin()
	await _frames(2)
	var s: Session = main.get("session")
	check(s != null, "BEGIN starts a campaign")
	eq(s.st.seed_value, 77, "with the chosen seed")
	eq(s.st.turn, 1, "at cycle 1")
	check(main.get("title") == null, "the title is gone")
	eq((main.get("overlays") as Array).size(), 0, "no overlay left open")
	var hud: Hud = main.get("hud")
	eq(hud._cycle.text, "001", "the top bar shows the cycle")
	await _stop()


func test_every_sheet_and_overlay_opens() -> void:
	await _start()
	await _campaign()
	for name in ["system", "fleets", "designer", "research", "diplomacy", "ledger", "reports", "log"]:
		main.call("open_sheet", name)
		await _frames(2)
		eq(main.get("sheet_name"), name, "the %s sheet opens" % name)
		main.call("close_sheet")
		await _frames(1)
		check(main.get("sheet") == null, "and closes")
	# Keys: R opens research, R again closes it, Esc closes a sheet, Esc with nothing open pauses.
	_key(KEY_R)
	eq(main.get("sheet_name"), "research", "R opens research")
	_key(KEY_R)
	eq(main.get("sheet_name"), "", "R again closes it")
	_key(KEY_D)
	eq(main.get("sheet_name"), "designer", "D opens the designer")
	_key(KEY_ESCAPE)
	eq(main.get("sheet_name"), "", "Esc closes the sheet")
	_key(KEY_ESCAPE)
	var overlays: Array = main.get("overlays")
	check(overlays.size() == 1 and overlays[0] is PauseMenu, "Esc on the chart opens the pause menu")
	(overlays[0] as PauseMenu)._pick("settings")
	await _frames(1)
	check((main.get("overlays") as Array).back() is SettingsPanel, "settings open from the pause menu")
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)
	eq((main.get("overlays") as Array).size(), 0, "Esc closes the overlays one by one")
	main.call("open_saves", true)
	await _frames(1)
	check((main.get("overlays") as Array).back() is SavePanel, "the save panel opens")
	_key(KEY_ESCAPE)
	await _frames(1)
	await _stop()


func test_orders_through_the_interface() -> void:
	await _start()
	var st := await _campaign()
	var s: Session = main.get("session")
	# Tab selects a fleet; X gives the survey fleet the explore order.
	var survey := -1
	for f in st.fleets_of(0):
		if st.fl_name[f] == "SURVEY 1":
			survey = f
	for i in 3:
		if s.selected_fleet == survey:
			break
		_key(KEY_TAB)
	eq(s.selected_fleet, survey, "Tab reaches the survey fleet")
	_key(KEY_X)
	eq(st.fl_auto[survey], 1, "X sets it exploring")
	# The research sheet sets research.
	main.call("open_sheet", "research")
	var rs: ResearchSheet = main.get("sheet")
	rs._research(Rules.T_OPTICS)
	eq(st.emp_research[0], Rules.T_OPTICS, "research chosen on the research sheet")
	main.call("close_sheet")
	# The designer saves a new class.
	main.call("open_sheet", "designer")
	var ds: DesignerSheet = main.get("sheet")
	ds._set_hull(Rules.H_FRIGATE)
	ds.mods = PackedInt32Array([Rules.M_CHEM, Rules.M_CHEM, Rules.M_DRIVER, Rules.M_DRIVER, Rules.M_ARMOUR, Rules.M_PILE])
	ds._name.text = "Test Frigate"
	var before := st.designs_of(0).size()
	ds._save()
	eq(st.designs_of(0).size(), before + 1, "the designer saved a class")
	eq(st.des_name[st.designs_of(0)[before]], "TEST FRIGATE", "named as typed, in capitals")
	main.call("close_sheet")
	# The system sheet lays down a ship at Sol's yard.
	main.call("open_system", st.galaxy.home_star[0])
	var sy: SystemSheet = main.get("sheet")
	sy._act("build", st.designs_of(0)[0], 0, 0)
	var queued := 0
	for q in st.bq_owner.size():
		if st.bq_owner[q] == 0:
			queued += 1
	eq(queued, 1, "a ship is on the slip")
	main.call("close_sheet")
	# Right-click course: select the guard fleet and send it to a neighbouring star.
	var guard := -1
	for f in st.fleets_of(0):
		if st.fl_name[f] == "GUARD 1":
			guard = f
	s.select_fleet(guard)
	var next := st.galaxy.neighbours(st.galaxy.home_star[0])[0]
	main.call("_move_selected", next)
	eq(st.fl_dest[guard], next, "the guard fleet has a course")
	var brief: Brief = main.get("brief")
	check(brief.done(0) and brief.done(1) and brief.done(3), "the brief ticks off exploring, research and the yard")
	await _stop()


func test_cycles_autosave_save_and_load() -> void:
	await _start()
	var st := await _campaign(91)
	for i in 3:
		main.call("end_cycle")
		await _frames(1)
		var overlays: Array = main.get("overlays")
		while not overlays.is_empty():
			main.call("_close_top")
			overlays = main.get("overlays")
	eq(st.turn, 4, "three cycles ended")
	eq(SaveIO.describe(SaveIO.autosave_path()).substr(0, 9), "CYCLE 004", "the autosave holds the latest cycle")
	var panel: SavePanel = main.call("open_saves", true)
	panel._save(SaveIO.slot_path(1))
	has_text(panel._msg.text, "Saved", "the save panel confirms")
	check(FileAccess.file_exists(SaveIO.slot_path(1)), "slot 1 written")
	var digest := st.digest()
	main.call("_close_top")
	main.call("end_cycle")
	main.call("end_cycle")
	await _frames(1)
	var later: Session = main.get("session")
	check(later.st.turn > 4, "play went on")
	main.call("_load_path", SaveIO.slot_path(1))
	await _frames(1)
	var loaded: Session = main.get("session")
	eq(loaded.st.turn, 4, "loading slot 1 returns to cycle 4")
	eq(loaded.st.digest(), digest, "the loaded game is the saved one, field for field")
	# A damaged file in slot 2 is refused in the load panel with its reason; the game stays.
	var f := FileAccess.open(SaveIO.slot_path(2), FileAccess.WRITE)
	f.store_string("RBESAVE1 this is not really a save")
	f.close()
	var lp: SavePanel = main.call("open_saves", false)
	main.call("_load_path", SaveIO.slot_path(2))
	await _frames(1)
	check(main.get("session") == loaded, "the running game is kept")
	check(lp._msg.text != "", "the load panel shows why: %s" % lp._msg.text)
	check(SaveIO.describe(SaveIO.slot_path(2)) == "NOT A SAVE" or SaveIO.describe(SaveIO.slot_path(2)) == "DAMAGED", "and listed as unusable")
	await _stop()


func test_decision_cards_and_the_end() -> void:
	await _start()
	var st := await _campaign(93)
	var home := st.galaxy.home_star[0]
	Events.add_pending(st, Events.EV_MIGRANTS, 0, home, 0, -1)
	main.call("show_decisions")
	await _frames(1)
	var overlays: Array = main.get("overlays")
	check(not overlays.is_empty() and overlays.back() is EventCard, "a decision card opens")
	var pop_before := st.total_pop(0)
	var card: EventCard = overlays.back()
	var ev: Dictionary = Events.pending_for(st, 0)[0]
	card._choose(int(ev["id"]), 0)
	await _frames(1)
	eq(Events.pending_for(st, 0).size(), 0, "the choice is made")
	check(st.total_pop(0) > pop_before, "settling the migrants adds population")
	eq((main.get("overlays") as Array).size(), 0, "the card closes when nothing else waits")
	# Bankruptcy: deep debt for the last allowed cycles ends the game with a defeat card.
	st.set_stock(0, Rules.R_CREDITS, -100000)
	st.emp_debt_cycles[0] = Rules.BANKRUPT_CYCLES - 1
	main.call("end_cycle")
	await _frames(1)
	eq(st.outcome, GameState.OUT_DEFEAT, "bankruptcy is a defeat")
	eq(st.outcome_kind, "BANKRUPTCY", "named as such")
	overlays = main.get("overlays")
	check(not overlays.is_empty() and overlays.back() is GameOver, "the end-of-game card shows")
	(overlays.back() as GameOver)._pick("title")
	await _frames(1)
	check(main.get("title") != null and main.get("session") == null, "back to the title")
	await _stop()


func _mouse(view: GalaxyView, button: MouseButton, pos: Vector2, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.position = pos
	ev.pressed = pressed
	view._unhandled_input(ev)


func test_mouse_on_the_chart() -> void:
	await _start()
	var st := await _campaign()
	var view: GalaxyView = main.get("view")
	var s: Session = main.get("session")
	var home := st.galaxy.home_star[0]
	var next := st.galaxy.neighbours(home)[0]
	# The wheel zooms in around the cursor.
	var z0 := view.camera.zoom.x
	_mouse(view, MOUSE_BUTTON_WHEEL_UP, view.world_to_screen(st.galaxy.star_pos[home]), true)
	check(view.camera.zoom.x > z0, "the wheel zooms in (%.3f to %.3f)" % [z0, view.camera.zoom.x])
	await _frames(2)
	# A click selects the star under the cursor; a second click on it opens its system chart.
	var p := view.world_to_screen(st.galaxy.star_pos[next])
	_mouse(view, MOUSE_BUTTON_LEFT, p, true)
	_mouse(view, MOUSE_BUTTON_LEFT, p, false)
	eq(s.selected_star, next, "a click selects the star under the cursor")
	_mouse(view, MOUSE_BUTTON_LEFT, p, true)
	_mouse(view, MOUSE_BUTTON_LEFT, p, false)
	eq(str(main.get("sheet_name")), "system", "a double click opens its system chart")
	main.call("close_sheet")
	await _frames(1)
	# Our fleets are docked at home. A double click on the star itself still opens its chart, and a click
	# on a fleet's marker, drawn above the star, selects that fleet (found in review, wave 2).
	check(not st.fleets_at(home).is_empty(), "our fleets start docked at home")
	var hp := view.world_to_screen(st.galaxy.star_pos[home])
	for i in 2:
		_mouse(view, MOUSE_BUTTON_LEFT, hp, true)
		_mouse(view, MOUSE_BUTTON_LEFT, hp, false)
	eq(str(main.get("sheet_name")), "system", "a double click on a star with docked fleets opens its chart")
	main.call("close_sheet")
	await _frames(1)
	var mp := view.world_to_screen(view.marker_position(st.fleets_at(home)[0]))
	_mouse(view, MOUSE_BUTTON_LEFT, mp, true)
	_mouse(view, MOUSE_BUTTON_LEFT, mp, false)
	check(st.fleets_at(home).has(s.selected_fleet), "a click on a docked fleet's marker selects a fleet there")
	# Dragging with the left button pans the chart.
	var c0 := view.camera.position
	_mouse(view, MOUSE_BUTTON_LEFT, Vector2(800, 450), true)
	var mm := InputEventMouseMotion.new()
	mm.position = Vector2(860, 450)
	mm.relative = Vector2(60, 0)
	view._unhandled_input(mm)
	_mouse(view, MOUSE_BUTTON_LEFT, Vector2(860, 450), false)
	check(view.camera.position.x < c0.x, "a drag to the right moves the chart with the cursor")
	await _frames(2)
	# A right click gives the selected fleet a course to the star under the cursor.
	var guard := -1
	for f in st.fleets_of(0):
		if st.fl_name[f] == "GUARD 1":
			guard = f
	s.select_fleet(guard)
	_mouse(view, MOUSE_BUTTON_RIGHT, view.world_to_screen(st.galaxy.star_pos[next]), true)
	eq(st.fl_dest[guard], next, "a right click sets the course")
	await _stop()


## An order refused on a sheet is explained on the sheet (the chart's messages are hidden under it), and
## the END CYCLE button, which stays in view above a sheet, closes the sheet and ends the cycle (found in
## review, wave 2).
func test_a_sheet_answers_orders_and_end_cycle_works_over_it() -> void:
	await _start()
	var st := await _campaign(95)
	main.call("open_sheet", "designer")
	await _frames(1)
	var ds: DesignerSheet = main.get("sheet")
	var taken := st.des_name[st.designs_of(0)[0]]
	ds._name.text = taken
	ds._save()
	has_text(ds._note.text, "already exists", "a refused design is explained on the sheet")
	var turn := st.turn
	var end: Button = null
	for b in (main.get("hud") as Node).find_children("*", "Button", true, false):
		if (b as Button).text == "END CYCLE":
			end = b
	check(end != null and end.is_visible_in_tree(), "the END CYCLE button is shown")
	if end != null:
		end.pressed.emit()
	await _frames(1)
	check(main.get("sheet") == null, "END CYCLE closes the sheet")
	eq(st.turn, turn + 1, "and ends the cycle")
	await _stop()


## A gift through the diplomacy sheet: the credits move and the gift is remembered. Contact is forced as
## set-up, as test_diplomacy does (added in review, wave 2; the order was listed as untested).
func test_a_gift_through_the_diplomacy_sheet() -> void:
	await _start()
	var st := await _campaign(97)
	Diplomacy.first_contact(st, 0, 1)
	main.call("open_sheet", "diplomacy", 1)
	await _frames(1)
	var sh: Sheet = main.get("sheet")
	var gift: Button = null
	for b in sh.find_children("*", "Button", true, false):
		if (b as Button).text == "GIFT 25":
			gift = b
	check(gift != null and not gift.disabled, "the diplomacy sheet offers a gift of 25 credits")
	var ours := st.stock(0, Rules.R_CREDITS)
	var theirs := st.stock(1, Rules.R_CREDITS)
	if gift != null:
		gift.pressed.emit()
	await _frames(1)
	eq(st.stock(0, Rules.R_CREDITS), ours - 25, "25 credits leave our stock")
	eq(st.stock(1, Rules.R_CREDITS), theirs + 25, "and reach theirs")
	var memory := 0.0
	for m in st.mem_kind.size():
		if st.mem_from[m] == 1 and st.mem_to[m] == 0 and st.mem_kind[m] == Diplomacy.MEM_GIFT:
			memory += st.mem_amount[m]
	check(memory > 0.0, "they remember the gift (+%.1f)" % memory)
	has_text((main.get("sheet") as Sheet)._note.text, "25 credits sent", "the sheet says so")
	await _stop()
