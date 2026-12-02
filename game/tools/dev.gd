extends SceneTree
## One entry point for developers, AI agents and CI. Every run is error-checked (see checked_run.gd):
## any SCRIPT ERROR / ERROR line, a timeout, a non-zero exit or missing expected output fails it.
##
##   godot --headless --path game -s res://tools/dev.gd -- <command> [args]
##
## Commands:
##   setup            import the project (first run after cloning, and after adding class_name scripts)
##   test             unit tests
##   smoke [suite..]  bot smoke tests; suites: floor, floors3, coop, arena (default: all)
##   ci               setup + test + every smoke suite (what CI runs)
##   run <args..>     any game run, error-checked (e.g. run --seed=7 --smoke-test --players=4)
##   dump <args..>    print a generated floor (forwards to tools/dump_floor.gd)
##   help             this text

const CheckedRun = preload("res://tools/checked_run.gd")

const HEADLESS_GAME: Array[String] = ["--headless", "--fixed-fps", "60", "--disable-vsync", "--"]
## name: [game args, timeout seconds, expected output regex]
const SMOKE_SUITES := {
	"floor": [["--smoke-test", "--seed=42"], 300.0, "\\[smoke\\] result=descended"],
	"floors3": [["--smoke-test", "--seed=7", "--floors=3"], 600.0, "\\[smoke\\] result=descended .*floors=3"],
	"coop": [["--smoke-test", "--seed=11", "--players=2"], 300.0, "\\[smoke\\] result=descended"],
	"arena": [["--smoke-test", "--seed=42", "--arena"], 300.0, "\\[smoke\\] result=cleared"],
}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var command := args[0] if not args.is_empty() else "help"
	var rest := args.slice(1)
	var ok := true
	match command:
		"setup":
			ok = _setup()
		"test":
			ok = _test()
		"smoke":
			ok = _smoke(rest)
		"ci":
			ok = _setup() and _test() and _smoke(PackedStringArray())
		"run":
			var game_args := PackedStringArray(HEADLESS_GAME)
			game_args.append_array(rest)
			ok = CheckedRun.new().run("run", game_args, 900.0, "", true)
		"dump":
			var dump_args := PackedStringArray(["--headless", "-s", "res://tools/dump_floor.gd", "--"])
			dump_args.append_array(rest)
			ok = CheckedRun.new().run("dump", dump_args, 300.0, "", true)
		_:
			print(_help())
			ok = command == "help"
	print("[dev] %s: %s" % [command, "OK" if ok else "FAILED"])
	quit(0 if ok else 1)


func _setup() -> bool:
	return CheckedRun.new().run("import", PackedStringArray(["--headless", "--import"]), 300.0)


func _test() -> bool:
	return CheckedRun.new().run("unit tests", PackedStringArray(["--headless", "-s", "res://tests/run_tests.gd"]),
		600.0, "\\d+ tests, 0 failed")


func _smoke(names: PackedStringArray) -> bool:
	if names.is_empty():
		names = PackedStringArray(SMOKE_SUITES.keys())
	var ok := true
	for suite_name in names:
		if not SMOKE_SUITES.has(suite_name):
			print("[dev] unknown smoke suite '%s' (known: %s)" % [suite_name, ", ".join(SMOKE_SUITES.keys())])
			return false
		var suite: Array = SMOKE_SUITES[suite_name]
		var game_args := PackedStringArray(HEADLESS_GAME)
		game_args.append_array(suite[0])
		ok = CheckedRun.new().run("smoke " + suite_name, game_args, suite[1], suite[2]) and ok
	return ok


func _help() -> String:
	var lines := PackedStringArray()
	var source := (get_script() as Script).source_code
	for line in source.split("\n"):
		if line.begins_with("##"):
			lines.append(line.substr(3) if line.length() > 2 else "")
		elif not lines.is_empty():
			break
	return "\n".join(lines)
