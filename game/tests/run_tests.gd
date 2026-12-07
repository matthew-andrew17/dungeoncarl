extends SceneTree
## Headless test runner:
##   godot --headless --path game -s res://tests/run_tests.gd
## Runs every test_* method in res://tests/unit/test_*.gd. Exit code 1 on any failure.
## `-- --only=builds,show` runs only the files whose names contain one of those words (quick reruns).

const TEST_DIR := "res://tests/unit"


func _initialize() -> void:
	var total := 0
	var failed: PackedStringArray = []
	var files := DirAccess.get_files_at(TEST_DIR)
	files.sort()
	var only := PackedStringArray()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",", false)
	for file in files:
		if not (file.begins_with("test_") and file.ends_with(".gd")):
			continue
		if not only.is_empty() and not Array(only).any(func(w: String) -> bool: return file.contains(w)):
			continue
		var script: GDScript = load("%s/%s" % [TEST_DIR, file])
		for method in script.get_script_method_list():
			var method_name: String = method.name
			if not method_name.begins_with("test_"):
				continue
			var instance: TestCase = script.new()
			instance.current_test = "%s::%s" % [file.get_basename(), method_name]
			var t0 := Time.get_ticks_msec()
			instance.call(method_name)
			var ms := Time.get_ticks_msec() - t0
			total += 1
			if instance.failures.is_empty():
				print("  PASS %s (%d ms)" % [instance.current_test, ms])
			else:
				for f in instance.failures:
					print("  FAIL %s" % f)
				failed.append(instance.current_test)
	print("\n%d tests, %d failed" % [total, failed.size()])
	quit(1 if not failed.is_empty() or total == 0 else 0)
