extends Node
## The root of Ronin: Beyond Earth. It builds the theme and the screen layers, switches between the title
## and a campaign, routes keys and buttons to sheets and orders, autosaves after every cycle, and plays the
## screenshot tour when the game is started with RoninCapture's --ronin-shots argument.

## Keyboard actions, added to the InputMap at start-up (README lists them).
const KEYS := {
	"pan_left": [KEY_LEFT], "pan_right": [KEY_RIGHT], "pan_up": [KEY_UP], "pan_down": [KEY_DOWN],
	"end_cycle": [KEY_ENTER, KEY_KP_ENTER], "zoom_in": [KEY_EQUAL, KEY_KP_ADD], "zoom_out": [KEY_MINUS, KEY_KP_SUBTRACT],
	"sheet_fleets": [KEY_F], "sheet_designer": [KEY_D], "sheet_research": [KEY_R], "sheet_diplomacy": [KEY_P],
	"sheet_ledger": [KEY_L], "sheet_reports": [KEY_E], "sheet_log": [KEY_O], "system_chart": [KEY_V],
	"explore": [KEY_X], "survey": [KEY_S], "next_fleet": [KEY_TAB], "home": [KEY_H, KEY_HOME], "brief": [KEY_F1],
	"decisions": [KEY_N], "frame_known": [KEY_G],
}
const SHEET_KEYS := {"sheet_fleets": "fleets", "sheet_designer": "designer", "sheet_research": "research",
	"sheet_diplomacy": "diplomacy", "sheet_ledger": "ledger", "sheet_reports": "reports", "sheet_log": "log"}
const TOUR_SEED := 2026

var theme: Theme
var session: Session
var view: GalaxyView
var labels: MapLabels
var hud: Hud
var brief: Brief
var title: TitleScreen
var sheet: Sheet
var sheet_name := ""
var overlays: Array[Overlay] = []
var _chart_root: Control
var _sheet_root: Control
var _overlay_root: Control
var _title_root: Control
var _quiet := false
## Frame times in microseconds, recorded only while the tour measures them.
var _frame_log := PackedInt64Array()
var _last_frame_us := 0
var _measuring := false
var _panning := false


func _ready() -> void:
	ensure_actions()
	theme = ThemeBuilder.build()
	_chart_root = _layer(1)
	_title_root = _layer(2)
	_sheet_root = _layer(3)
	_overlay_root = _layer(4)
	show_title()
	if RoninCapture.enabled:
		_tour.call_deferred()


func _layer(n: int) -> Control:
	var cl := CanvasLayer.new()
	cl.layer = n
	add_child(cl)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = theme
	cl.add_child(root)
	return root


static func ensure_actions() -> void:
	for action: String in KEYS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for k in KEYS[action]:
			var ev := InputEventKey.new()
			ev.keycode = k
			InputMap.action_add_event(action, ev)


# --- title and campaigns -------------------------------------------------------------------------

func show_title() -> void:
	_close_all_overlays()
	_end_game()
	title = TitleScreen.new()
	_title_root.add_child(title)
	title.chosen.connect(_on_title)
	title.focus_first.call_deferred()


func _on_title(what: String) -> void:
	match what:
		"continue":
			_load_path(SaveIO.autosave_path())
		"new":
			open_new_game()
		"load":
			open_saves(false)
		"settings":
			open_overlay(SettingsPanel.new())
		"quit":
			get_tree().quit()


func open_new_game() -> NewGamePanel:
	var p := NewGamePanel.new()
	open_overlay(p)
	p.start_requested.connect(_on_start)
	return p


func _on_start(seed_value: int, size_class: int, civs: int, victories: int, show_brief: bool) -> void:
	start_game(GameState.new_game(seed_value, size_class, civs, victories), show_brief)


## Start playing a state (new or loaded).
func start_game(st: GameState, show_brief: bool) -> void:
	_end_game()
	_close_all_overlays()
	session = Session.new(st)
	view = GalaxyView.new()
	add_child(view)
	view.setup(session)
	labels = MapLabels.new()
	_chart_root.add_child(labels)
	labels.bind(view, session)
	hud = Hud.new()
	_chart_root.add_child(hud)
	hud.bind(session, view)
	brief = Brief.new()
	brief.session = session
	_chart_root.add_child(brief)
	brief.visible = show_brief
	brief.refresh()
	view.star_picked.connect(_on_star_picked)
	view.star_opened.connect(open_system)
	view.fleet_picked.connect(_on_fleet_picked)
	view.move_requested.connect(_move_selected)
	hud.sheet_requested.connect(open_sheet)
	hud.end_cycle_requested.connect(end_cycle)
	hud.menu_requested.connect(open_pause)
	hud.system_requested.connect(open_system)
	hud.decisions_requested.connect(show_decisions)
	session.changed.connect(_on_changed)
	session.cycle_ended.connect(_after_cycle)
	var home := st.galaxy.home_star[0]
	view.center_on(st.galaxy.star_pos[home], view.fit_zoom() * 3.2)
	session.select_star(home)
	Sound.play("open")
	if st.outcome != GameState.OUT_NONE:
		_show_game_over()
	elif not Events.pending_for(st, 0).is_empty():
		show_decisions()


func _end_game() -> void:
	close_sheet(true)
	for n in [view, labels, hud, brief, title]:
		if n != null and is_instance_valid(n):
			var node: Node = n
			node.queue_free()
			if node.get_parent() != null:
				node.get_parent().remove_child(node)
	view = null
	labels = null
	hud = null
	brief = null
	title = null
	session = null


func _load_path(path: String) -> void:
	var res := SaveIO.load_file(path)
	if bool(res["ok"]):
		var st: GameState = res["state"]
		start_game(st, false)
		if hud != null:
			hud.toast(str(res["msg"]), true)
		return
	Sound.play("error")
	var panel: SavePanel = null
	for o in overlays:
		if o is SavePanel:
			panel = o
	if panel == null:
		panel = open_saves(false)
	panel.show_message(str(res["msg"]), false)


# --- play ------------------------------------------------------------------------------------------

func _on_star_picked(s: int) -> void:
	session.select_star(s)
	Sound.play("click")


func _on_fleet_picked(f: int) -> void:
	session.select_fleet(f)
	Sound.play("click")


func _move_selected(s: int) -> void:
	var f := session.selected_fleet
	if not session.own_fleet(f):
		hud.toast("Select one of our fleets first (Tab steps through them).", false)
		return
	if session.order(Orders.move_fleet(session.st, 0, f, s)):
		Sound.play("click")
		view.refresh()


func _on_changed() -> void:
	if view != null:
		view.refresh()
	if brief != null:
		brief.refresh()


## Resolve the cycle. The END CYCLE button stays in view above an open sheet, so a click on it closes the
## sheet first; the Enter key does nothing while a sheet is open (see _do).
func end_cycle() -> void:
	if session == null or not overlays.is_empty():
		return
	if sheet != null:
		close_sheet(true)
	if session.st.outcome != GameState.OUT_NONE:
		_show_game_over()
		return
	Sound.play("cycle")
	session.end_cycle()


func _after_cycle(reports: Array) -> void:
	var st := session.st
	var res := SaveIO.save(st, SaveIO.autosave_path())
	if not bool(res["ok"]) and hud != null:
		hud.toast("Autosave failed: %s" % res["msg"], false)
	var battles := 0
	var contacts := 0
	for r in reports:
		var rep: Dictionary = r
		if str(rep.get("type", "")) == "contact":
			contacts += 1
		else:
			for side in rep.get("sides", []):
				if int((side as Dictionary)["owner"]) == 0:
					battles += 1
	if _quiet:
		return
	if contacts > 0:
		Sound.play("contact")
	elif battles > 0:
		Sound.play("battle")
	var parts: PackedStringArray = ["Cycle %d" % (st.turn - 1)]
	if battles > 0:
		parts.append("%d battle%s (E for reports)" % [battles, "" if battles == 1 else "s"])
	if contacts > 0:
		parts.append("first contact (P for diplomacy)")
	if hud != null and parts.size() > 1:
		hud.toast(", ".join(parts), true)
	if st.outcome != GameState.OUT_NONE:
		_show_game_over()
	elif not Events.pending_for(st, 0).is_empty():
		show_decisions()


func show_decisions() -> void:
	if session == null:
		return
	var card := EventCard.new()
	if card.show_next(session):
		open_overlay(card)
		Sound.play("event")
	else:
		card.free()


func _show_game_over() -> void:
	for o in overlays:
		if o is GameOver:
			return
	var g := GameOver.new()
	g.build(session.st)
	g.chosen.connect(_on_game_over)
	open_overlay(g)
	Sound.play("victory" if session.st.outcome == GameState.OUT_VICTORY else "defeat")


func _on_game_over(what: String) -> void:
	match what:
		"new":
			_close_all_overlays()
			open_new_game()
		"view":
			_close_all_overlays()
		"title":
			show_title()


# --- sheets ----------------------------------------------------------------------------------------

func open_system(s: int) -> void:
	if session == null or s < 0:
		return
	if session.st.known[session.st.idx(0, s)] == GameState.K_UNKNOWN:
		hud.toast("Uncharted: nothing is known about that star yet.", false)
		return
	open_sheet("system", s)


func open_sheet(sheet_kind: String, arg: int = -1) -> void:
	if session == null:
		return
	close_sheet(true)
	var sh: Sheet
	var heading := ""
	match sheet_kind:
		"system":
			sh = SystemSheet.new()
			heading = "SYSTEM CHART"
		"fleets":
			sh = FleetsSheet.new()
			heading = "FLEETS"
		"designer":
			sh = DesignerSheet.new()
			heading = "SHIP DESIGNER"
		"research":
			sh = ResearchSheet.new()
			heading = "RESEARCH PROGRAMME"
		"diplomacy":
			sh = DiplomacySheet.new()
			heading = "DIPLOMACY"
		"ledger":
			sh = LedgerSheet.new()
			heading = "LEDGER"
		"reports":
			sh = ReportsSheet.new()
			heading = "ENCOUNTER REPORTS"
		"log":
			sh = LogSheet.new()
			heading = "LOG"
		_:
			return
	sh.setup(session, heading, "HULLS, SLOTS AND MODULES" if sheet_kind == "designer" else "")
	_sheet_root.add_child(sh)
	sheet = sh
	sheet_name = sheet_kind
	sh.closed.connect(close_sheet)
	match sheet_kind:
		"system":
			var star := arg if arg >= 0 else session.selected_star
			if star < 0:
				star = session.st.galaxy.home_star[0]
			(sh as SystemSheet).open_star(star)
		"diplomacy":
			if arg >= 0:
				(sh as DiplomacySheet).open_civ(arg)
			else:
				sh.refresh()
		"reports":
			if arg >= 0:
				(sh as ReportsSheet).open_report(arg)
			else:
				sh.refresh()
		"fleets":
			(sh as FleetsSheet).show_fleet.connect(_show_fleet)
			sh.refresh()
		"log":
			(sh as LogSheet).show_star.connect(_show_star)
			sh.refresh()
		_:
			sh.refresh()
	if view != null:
		view.set_process(false)
	Sound.play("open")


func close_sheet(silent: bool = false) -> void:
	if sheet == null:
		return
	if is_instance_valid(sheet):
		sheet.queue_free()
		_sheet_root.remove_child(sheet)
	sheet = null
	sheet_name = ""
	if view != null:
		view.set_process(true)
		view.refresh()
	if hud != null:
		hud.refresh()
	if brief != null:
		brief.refresh()
	if not silent:
		Sound.play("close")


func _show_fleet(f: int) -> void:
	close_sheet()
	session.select_fleet(f)
	view.center_on(view.fleet_position(f))


func _show_star(s: int) -> void:
	close_sheet()
	session.select_star(s)
	view.center_on(session.st.galaxy.star_pos[s])


# --- overlays --------------------------------------------------------------------------------------

func open_overlay(o: Overlay) -> void:
	_overlay_root.add_child(o)
	overlays.append(o)
	o.closed.connect(_close_overlay.bind(o))
	if view != null:
		view.set_process(false)
	o.focus_first.call_deferred()


func _close_overlay(o: Overlay) -> void:
	overlays.erase(o)
	if is_instance_valid(o):
		o.queue_free()
		if o.get_parent() != null:
			o.get_parent().remove_child(o)
	if overlays.is_empty() and view != null and sheet == null:
		view.set_process(true)
	if sheet != null:
		sheet.refresh()
	if hud != null:
		hud.refresh()
	if title != null:
		title.build_menu()


func _close_all_overlays() -> void:
	for o in overlays.duplicate():
		_close_overlay(o)


func open_pause() -> void:
	if session == null:
		return
	for o in overlays:
		if o is PauseMenu:
			return
	var p := PauseMenu.new()
	p.build(session.st)
	p.chosen.connect(_on_pause)
	open_overlay(p)


func _on_pause(what: String) -> void:
	match what:
		"resume":
			_close_top()
		"save":
			open_saves(true)
		"load":
			open_saves(false)
		"settings":
			open_overlay(SettingsPanel.new())
		"brief":
			_close_top()
			toggle_brief()
		"title":
			show_title()
		"quit":
			get_tree().quit()


func open_saves(for_save: bool) -> SavePanel:
	var p := SavePanel.new()
	p.build(for_save, session)
	p.load_chosen.connect(_load_path)
	open_overlay(p)
	return p


func _close_top() -> void:
	if not overlays.is_empty():
		_close_overlay(overlays[overlays.size() - 1])


func toggle_brief() -> void:
	if brief != null:
		brief.visible = not brief.visible
		brief.refresh()


# --- keys ------------------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if event.is_action_pressed("ui_cancel"):
		_escape()
		get_viewport().set_input_as_handled()
		return
	if session == null or not overlays.is_empty():
		return
	for action: String in KEYS:
		if action.begins_with("pan_") or not event.is_action_pressed(action):
			continue
		get_viewport().set_input_as_handled()
		_do(action, key.shift_pressed)
		return


func _escape() -> void:
	if not overlays.is_empty():
		_close_top()
	elif sheet != null:
		close_sheet()
	elif session != null:
		open_pause()


func _do(action: String, shift: bool) -> void:
	var st := session.st
	if SHEET_KEYS.has(action):
		var want: String = SHEET_KEYS[action]
		if sheet_name == want:
			close_sheet()
		else:
			open_sheet(want)
		return
	if action == "brief":
		toggle_brief()
		return
	if sheet != null:
		if action == "system_chart" and sheet_name == "system":
			close_sheet()
		return
	match action:
		"end_cycle":
			end_cycle()
		"zoom_in":
			view.zoom_at(view.get_viewport_rect().size * 0.5, 1.25)
		"zoom_out":
			view.zoom_at(view.get_viewport_rect().size * 0.5, 0.8)
		"home":
			view.center_on(st.galaxy.star_pos[st.galaxy.home_star[0]])
			session.select_star(st.galaxy.home_star[0])
		"frame_known":
			view.frame_rect(view.known_rect())
		"system_chart":
			var s := session.selected_star
			if session.fleet_alive(session.selected_fleet):
				s = st.fl_star[session.selected_fleet]
			if s >= 0 and st.known[st.idx(0, s)] != GameState.K_UNKNOWN:
				open_system(s)
		"next_fleet":
			_step_fleet(-1 if shift else 1)
		"explore":
			var f := session.selected_fleet
			if session.own_fleet(f):
				session.order(Orders.set_explore(st, 0, f, st.fl_auto[f] == 0))
		"survey":
			var f2 := session.selected_fleet
			if session.own_fleet(f2):
				session.order(Orders.survey(st, 0, f2))
		"decisions":
			show_decisions()


func _step_fleet(dir: int) -> void:
	var mine := session.my_fleets()
	if mine.is_empty():
		return
	var at := mine.find(session.selected_fleet)
	var next := 0 if at < 0 else posmod(at + dir, mine.size())
	var f := mine[next]
	session.select_fleet(f)
	view.center_on(view.fleet_position(f))
	Sound.play("click")


# --- frame timing ----------------------------------------------------------------------------------

func _process(_delta: float) -> void:
	if not _measuring:
		return
	var now := Time.get_ticks_usec()
	if _last_frame_us > 0:
		_frame_log.append(now - _last_frame_us)
	_last_frame_us = now
	if _panning and view != null:
		# Drift the camera so every layer and the labels redraw each frame.
		view.center_on(view.camera.position + Vector2(3.0 / view.zoom_level(), 0.0))


func _measure(frames: int, pan: bool = false) -> String:
	_frame_log = PackedInt64Array()
	_last_frame_us = 0
	_measuring = true
	_panning = pan
	await RoninCapture.frames(frames + 1)
	_measuring = false
	_panning = false
	var sorted := Array(_frame_log)
	sorted.sort()
	var total := 0
	for v in sorted:
		total += int(v)
	var n := maxi(1, sorted.size())
	var p95 := int(sorted[mini(sorted.size() - 1, int(sorted.size() * 0.95))]) if not sorted.is_empty() else 0
	return "mean %.2f ms, p95 %.2f ms, worst %.2f ms over %d frames" % [float(total) / n / 1000.0, p95 / 1000.0, (int(sorted[sorted.size() - 1]) if not sorted.is_empty() else 0) / 1000.0, sorted.size()]


# --- screenshot tour -------------------------------------------------------------------------------

## Drives the real game through its own handlers and saves frames (see docs/screenshots/README.md).
func _tour() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await RoninCapture.frames(40)
	await RoninCapture.shot("01-title", 30)
	var panel := open_new_game()
	panel.set_seed(TOUR_SEED)
	await RoninCapture.shot("02-new-campaign")
	panel.begin()
	await RoninCapture.frames(20)
	await RoninCapture.shot("03-galaxy-fog")
	var st := session.st
	var home := st.galaxy.home_star[0]
	open_system(home)
	await RoninCapture.shot("04-system-chart")
	close_sheet()
	open_sheet("designer")
	(sheet as DesignerSheet).load_design(st.designs_of(0)[3])
	await RoninCapture.shot("05-ship-designer")
	close_sheet()
	# Play the Directorate with the autopilot (its own Orders) until other civilisations are met and
	# battles have been fought; stop for the first decision card that comes up.
	_quiet = true
	var card_done := false
	for i in 70:
		Autopilot.play(session.st)
		session.end_cycle()
		if not card_done and not Events.pending_for(session.st, 0).is_empty() and session.st.turn > 12:
			card_done = true
			_quiet = false
			show_decisions()
			await RoninCapture.shot("10-event-card")
			_close_all_overlays()
			_quiet = true
		if session.st.outcome != GameState.OUT_NONE:
			break
	_quiet = false
	await RoninCapture.frames(10)
	open_sheet("research")
	await RoninCapture.shot("06-research")
	close_sheet()
	open_sheet("diplomacy", _first_met(session.st))
	await RoninCapture.shot("07-diplomacy")
	close_sheet()
	open_sheet("reports")
	(sheet as ReportsSheet).open_latest_battle()
	await RoninCapture.shot("08-encounter-report")
	close_sheet()
	view.frame_rect(view.known_rect())
	session.select_star(-1)
	await RoninCapture.frames(10)
	await RoninCapture.shot("09-late-galaxy")
	var m1: String = await _measure(240)
	print("[perf] standard galaxy, cycle %d, charted region framed, still: %s" % [session.st.turn, m1])
	var m1p: String = await _measure(240, true)
	print("[perf] standard galaxy, cycle %d, camera panning every frame: %s" % [session.st.turn, m1p])
	view.center_on(session.st.galaxy.star_pos[home], view.fit_zoom() * 4.0)
	var m2: String = await _measure(240, true)
	print("[perf] standard galaxy, zoomed on Sol, panning: %s" % m2)
	open_pause()
	await RoninCapture.shot("11-pause-menu")
	_close_all_overlays()
	# A huge galaxy for the star-count requirement: 2,400 stars in one MultiMesh.
	start_game(GameState.new_game(TOUR_SEED, Galaxy.SIZE_HUGE, 3), false)
	view.fit()
	await RoninCapture.frames(20)
	await RoninCapture.shot("12-huge-galaxy")
	var m3: String = await _measure(240)
	print("[perf] huge galaxy (%d stars), fitted view, still: %s" % [session.st.galaxy.star_count, m3])
	var m4: String = await _measure(240, true)
	print("[perf] huge galaxy (%d stars), fitted view, panning: %s" % [session.st.galaxy.star_count, m4])
	RoninCapture.finish()


func _first_met(st: GameState) -> int:
	for e in range(1, st.empire_count):
		if st.met(0, e):
			return e
	return -1
