extends SceneTree
## Headless test runner.
##
##   godot --headless --path . -s res://tests/run_tests.gd [-- --suite=economy --only=test_name]
##
## Runs every test_* method of every suite below. A test fails when one of its checks fails or when the
## engine logs an error or warning while it runs (caught through a Logger), so a script error inside the
## simulation cannot pass silently. The exit code is the number of failed tests (capped at 125).

const SUITES := [
	"res://tests/suites/test_galaxy.gd",
	"res://tests/suites/test_ships.gd",
	"res://tests/suites/test_economy.gd",
	"res://tests/suites/test_combat.gd",
	"res://tests/suites/test_diplomacy.gd",
	"res://tests/suites/test_events.gd",
	"res://tests/suites/test_orders.gd",
	"res://tests/suites/test_victory.gd",
	"res://tests/suites/test_save.gd",
	"res://tests/suites/test_autoplay.gd",
	"res://tests/suites/test_audio.gd",
	"res://tests/suites/test_settings.gd",
	"res://tests/suites/test_ui.gd",
]


class Catcher extends Logger:
	var lines: PackedStringArray = PackedStringArray()
	var lock := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool,
			error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		var kind := "WARNING" if error_type == ERROR_TYPE_WARNING else "ERROR"
		lock.lock()
		lines.append("%s %s (%s:%d %s) %s" % [kind, code, file, line, function, rationale])
		lock.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass

	func take() -> PackedStringArray:
		lock.lock()
		var out := lines.duplicate()
		lines.clear()
		lock.unlock()
		return out


var _catcher := Catcher.new()


func _initialize() -> void:
	OS.add_logger(_catcher)
	_run.call_deferred()


func _arg(name: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.substr(name.length() + 3)
	return ""


func _run() -> void:
	var only_suite := _arg("suite")
	var only_test := _arg("only")
	var passed := 0
	var failed := 0
	var total_checks := 0
	var failed_names := PackedStringArray()
	var t_all := Time.get_ticks_msec()
	print("Ronin: Beyond Earth tests, Godot %s, %s" % [Engine.get_version_info()["string"], Time.get_datetime_string_from_system(true)])
	for path in SUITES:
		var suite_name: String = path.get_file().get_basename().trim_prefix("test_")
		if only_suite != "" and suite_name != only_suite:
			continue
		var script: GDScript = load(path)
		if script == null:
			print("FAIL  %s: the suite did not load" % suite_name)
			failed += 1
			failed_names.append(suite_name)
			continue
		var names: Array = []
		for m in script.get_script_method_list():
			var n: String = m["name"]
			if n.begins_with("test_") and not names.has(n):
				names.append(n)
		names.sort()
		print("\n== %s (%d tests)" % [suite_name, names.size()])
		for n in names:
			if only_test != "" and n != only_test:
				continue
			var suite: RefCounted = script.new()
			suite.set("tree", self)
			_catcher.take()
			var t0 := Time.get_ticks_usec()
			await suite.call(n)
			var ms := (Time.get_ticks_usec() - t0) / 1000.0
			var logged := _catcher.take()
			var failures: PackedStringArray = suite.get("failures")
			var allowed: int = suite.get("expected_errors")
			total_checks += int(suite.get("checks"))
			var bad := failures.size() > 0 or logged.size() > allowed
			if bad:
				failed += 1
				failed_names.append("%s.%s" % [suite_name, n])
				print("FAIL  %s  (%.0f ms)" % [n, ms])
				for f in failures:
					print("      - " + f)
				if logged.size() > allowed:
					for line in logged:
						print("      ! " + line)
			else:
				passed += 1
				print("ok    %s  (%.0f ms, %d checks)" % [n, ms, int(suite.get("checks"))])
				if logged.size() > 0:
					print("      > %d engine error(s) printed above were expected: this test feeds a damaged file on purpose" % logged.size())
			for line in (suite.get("notes") as PackedStringArray):
				print("      > " + line)
	var secs := (Time.get_ticks_msec() - t_all) / 1000.0
	print("\nRESULT: %d passed, %d failed, %d checks, %.1f s" % [passed, failed, total_checks, secs])
	if failed > 0:
		print("FAILED: " + ", ".join(failed_names))
	OS.remove_logger(_catcher)
	quit(mini(failed, 125))
