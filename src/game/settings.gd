extends Node
## Player settings (autoload "Settings"), kept in user://settings.cfg: master, music and effects volume,
## window mode, window size and interface scale. Values read from the file are checked and clamped; a
## missing or damaged file gives the defaults.

signal applied

const PATH := "user://settings.cfg"
const RESOLUTIONS := [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]
const WINDOW_MODES := ["WINDOWED", "FULLSCREEN", "EXCLUSIVE FULLSCREEN"]
const UI_SCALES := [0.85, 1.0, 1.15, 1.3, 1.5]
const BUSES := ["Music", "SFX"]

var master := 0.8
var music := 0.55
var sfx := 0.8
var window_mode := 0
var resolution := 1
var ui_scale_index := 1
var tutorial := true
var path := PATH


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	ensure_buses()
	load_settings()
	apply()


static func ensure_buses() -> void:
	for name in BUSES:
		if AudioServer.get_bus_index(name) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, name)
			AudioServer.set_bus_send(i, "Master")


func reset() -> void:
	master = 0.8
	music = 0.55
	sfx = 0.8
	window_mode = 0
	resolution = 1
	ui_scale_index = 1
	tutorial = true


## Read the file. Returns "" when it was read, or why the defaults are in use.
func load_settings(from: String = "") -> String:
	var p := from if from != "" else path
	reset()
	if not FileAccess.file_exists(p):
		return "No settings file yet: defaults."
	var cf := ConfigFile.new()
	var err := cf.load(p)
	if err != OK:
		return "The settings file could not be read (error %d): defaults." % err
	master = _unit(cf.get_value("audio", "master", master), master)
	music = _unit(cf.get_value("audio", "music", music), music)
	sfx = _unit(cf.get_value("audio", "sfx", sfx), sfx)
	window_mode = _index(cf.get_value("display", "window_mode", window_mode), WINDOW_MODES.size(), window_mode)
	resolution = _index(cf.get_value("display", "resolution", resolution), RESOLUTIONS.size(), resolution)
	ui_scale_index = _index(cf.get_value("display", "ui_scale", ui_scale_index), UI_SCALES.size(), ui_scale_index)
	var tut: Variant = cf.get_value("game", "tutorial", tutorial)
	tutorial = bool(tut) if typeof(tut) == TYPE_BOOL else true
	return ""


func save_settings(to: String = "") -> int:
	var cf := ConfigFile.new()
	cf.set_value("audio", "master", master)
	cf.set_value("audio", "music", music)
	cf.set_value("audio", "sfx", sfx)
	cf.set_value("display", "window_mode", window_mode)
	cf.set_value("display", "resolution", resolution)
	cf.set_value("display", "ui_scale", ui_scale_index)
	cf.set_value("game", "tutorial", tutorial)
	return cf.save(to if to != "" else path)


static func _unit(v: Variant, fallback: float) -> float:
	if typeof(v) != TYPE_FLOAT and typeof(v) != TYPE_INT:
		return fallback
	var f := float(v)
	if is_nan(f) or is_inf(f):
		return fallback
	return clampf(f, 0.0, 1.0)


## A list index read from the file: anything that is not a whole number in range gives the default
## (a damaged file must not switch the window to exclusive fullscreen, for example).
static func _index(v: Variant, count: int, fallback: int) -> int:
	if typeof(v) != TYPE_INT or int(v) < 0 or int(v) >= count:
		return fallback
	return int(v)


func ui_scale() -> float:
	return float(UI_SCALES[ui_scale_index])


func apply() -> void:
	ensure_buses()
	_set_volume("Master", master)
	_set_volume("Music", music)
	_set_volume("SFX", sfx)
	if is_inside_tree():
		get_tree().root.content_scale_factor = ui_scale()
	var capturing := false
	if is_inside_tree():
		var capture: Node = get_node_or_null("/root/RoninCapture")
		capturing = capture != null and bool(capture.get("enabled"))
	if DisplayServer.get_name() != "headless" and not capturing:
		match window_mode:
			0:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
				var size: Vector2i = RESOLUTIONS[resolution]
				var screen := DisplayServer.screen_get_usable_rect()
				size = Vector2i(mini(size.x, screen.size.x), mini(size.y, screen.size.y))
				DisplayServer.window_set_size(size)
				DisplayServer.window_set_position(screen.position + (screen.size - size) / 2)
			1:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
			2:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
	applied.emit()


func _set_volume(bus: String, v: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i < 0:
		return
	AudioServer.set_bus_mute(i, v <= 0.001)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.001)))
