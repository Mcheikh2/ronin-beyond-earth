extends "res://tests/test_case.gd"
## Settings persist to a config file and come back the same; a missing, damaged or tampered file gives
## safe values instead of an error.

const PATH := "user://test_settings.cfg"
const SCRIPT := preload("res://src/game/settings.gd")


func _fresh() -> Node:
	var s: Node = SCRIPT.new()
	return s


func _remove() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)


func test_round_trip() -> void:
	_remove()
	var a := _fresh()
	a.set("master", 0.35)
	a.set("music", 0.1)
	a.set("sfx", 0.95)
	a.set("window_mode", 1)
	a.set("resolution", 3)
	a.set("ui_scale_index", 4)
	a.set("tutorial", false)
	eq(a.call("save_settings", PATH), OK, "settings saved")
	var b := _fresh()
	eq(b.call("load_settings", PATH), "", "settings read back without complaint")
	for key in ["master", "music", "sfx", "window_mode", "resolution", "ui_scale_index", "tutorial"]:
		eq(b.get(key), a.get(key), "%s survives the round trip" % key)
	near(float(b.call("ui_scale")), 1.5, 1e-6, "interface scale index 4 is 150%")
	a.free()
	b.free()
	_remove()


func test_missing_file_gives_defaults() -> void:
	_remove()
	var s := _fresh()
	s.set("master", 0.2)
	var why: String = s.call("load_settings", PATH)
	has_text(why, "defaults", "a missing file says the defaults are used")
	near(float(s.get("master")), 0.8, 1e-6, "default master volume")
	eq(s.get("window_mode"), 0, "default window mode is windowed")
	eq(s.get("resolution"), 1, "default resolution is 1600 x 900")
	s.free()


func test_damaged_file_gives_defaults() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string("[audio\nmaster = = 0.4\n\u0007\u0007 not a config file")
	f.close()
	var s := _fresh()
	var why: String = s.call("load_settings", PATH)
	has_text(why, "could not be read", "a damaged file is reported")
	near(float(s.get("master")), 0.8, 1e-6, "defaults after a damaged file")
	s.free()
	_remove()
	# ConfigFile reports the parse error through the engine log: that one error is expected.
	expected_errors = 1


func test_wrong_types_and_ranges_are_cleaned() -> void:
	var cf := ConfigFile.new()
	cf.set_value("audio", "master", "loud")
	cf.set_value("audio", "music", 7.5)
	cf.set_value("audio", "sfx", -3)
	cf.set_value("display", "window_mode", 99)
	cf.set_value("display", "resolution", -1)
	cf.set_value("display", "ui_scale", "big")
	cf.set_value("game", "tutorial", 3)
	cf.save(PATH)
	var s := _fresh()
	eq(s.call("load_settings", PATH), "", "a readable file loads")
	near(float(s.get("master")), 0.8, 1e-6, "a text volume falls back to the default")
	near(float(s.get("music")), 1.0, 1e-6, "a volume above 1 is clamped to 1")
	near(float(s.get("sfx")), 0.0, 1e-6, "a negative volume is clamped to 0")
	eq(s.get("window_mode"), 0, "an unknown window mode falls back to windowed")
	eq(s.get("resolution"), 1, "a negative resolution index falls back to the default")
	eq(s.get("ui_scale_index"), 1, "a text interface scale falls back to 100%")
	eq(s.get("tutorial"), true, "a non-boolean tutorial flag falls back to on")
	s.free()
	_remove()


func test_apply_sets_bus_volumes() -> void:
	var s := _fresh()
	s.set("master", 0.5)
	s.set("music", 0.0)
	s.set("sfx", 1.0)
	s.call("apply")
	var m := AudioServer.get_bus_index("Music")
	var x := AudioServer.get_bus_index("SFX")
	check(m >= 0 and x >= 0, "the Music and SFX buses exist")
	near(AudioServer.get_bus_volume_db(0), linear_to_db(0.5), 0.01, "master bus volume follows the setting")
	check(AudioServer.is_bus_mute(m), "music at 0 mutes the Music bus")
	check(not AudioServer.is_bus_mute(x), "effects at 1 leave the SFX bus on")
	s.free()
	# Put the real settings back.
	Settings.apply()
