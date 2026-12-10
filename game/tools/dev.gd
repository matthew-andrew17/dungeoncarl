extends SceneTree
## One entry point for developers, AI agents and CI. Every run is error-checked (see checked_run.gd):
## any SCRIPT ERROR / ERROR line, a timeout, a non-zero exit or missing expected output fails it.
##
##   godot --headless --path game -s res://tools/dev.gd -- <command> [args]
##
## Commands:
##   setup            import the project (first run after cloning, and after adding class_name scripts)
##   test             unit tests
##   smoke [suite..]  bot smoke tests; suites: floor, floors3, coop, arena, season, classes, gravemark
##                    (default: all)
##   scenario [name..] in-game scripted UI / system checks; scenarios: menus, show, title, lot, dev (default: all)
##   ci               setup + test + every scenario + every smoke suite (what CI runs)
##   bench [N]        difficulty benchmark: the bot plays N full seasons (default 3) and prints the
##                    average damage taken, time and level per floor (should rise gently)
##   balance [N]      M3 balance table: expected level, kit DPS and seconds-to-kill per class and enemy
##                    for depths 1..N (default 5), from the data (no game run)
##   run <args..>     any game run, error-checked (e.g. run --seed=7 --smoke-test --players=4)
##   dump <args..>    print a generated floor (forwards to tools/dump_floor.gd)
##   help             this text

const CheckedRun = preload("res://tools/checked_run.gd")

const HEADLESS_GAME: Array[String] = ["--headless", "--fixed-fps", "60", "--disable-vsync", "--"]
## name: [game args, timeout seconds, expected output regex]
const SMOKE_SUITES := {
	# Bailouts: seasons start with none, and the unclassed folding-chair bot can lose a fight on floor 1.
	# Bot runs are frame-exact (the bot's coin flips are seeded, hit-stop counts frames), so a seed plays
	# the same every time, but any gameplay change can still tip one fight. These suites check
	# generate / play / descend, not balance.
	"floor": [["--smoke-test", "--seed=43", "--bailouts=2"], 300.0, "\\[smoke\\] result=descended"],
	"floors3": [["--smoke-test", "--seed=8", "--floors=3", "--bailouts=2"], 600.0, "\\[smoke\\] result=descended .*floors=3"],
	"coop": [["--smoke-test", "--seed=11", "--players=2", "--bailouts=2"], 300.0, "\\[smoke\\] result=descended"],
	"arena": [["--smoke-test", "--seed=42", "--arena"], 300.0, "\\[smoke\\] result=cleared"],
	# The whole Velocorp mini-season with the boss. Also checks the XP target: the bot ends floor 4
	# (i.e. reaches floor 5) at level 4-6 (M3 feedback rebalance; was 6-8). Three bailouts: since the
	# post-tutorial difficulty step (fifth M4 playtest) the bot often needs two, and bot combat isn't
	# frame-exact. This suite checks the season loop and XP pace, not balance; use bench for that.
	"season": [["--smoke-test", "--seed=5", "--floors=99", "--bailouts=3"], 900.0, "\\[smoke\\] result=victory .*levels=\\d+,\\d+,\\d+,[4-6],\\d+"],
	# Three bots with one class each (skills, mana, items and level-up offers all exercised).
	"classes": [["--smoke-test", "--seed=21", "--players=3", "--floors=2", "--class=fighter,pyromancer,hunter"], 600.0,
		"\\[smoke\\] result=descended .*floors=2 .*casts=[1-9]\\d* .*classes=fighter,pyromancer,hunter"],
	# Gravemark (M4): dark floors with lamps, pack leaders, HR reps raising ghouls from depth 2.
	"gravemark": [["--smoke-test", "--seed=13", "--floors=3", "--org=gravemark", "--class=hunter", "--bailouts=2"], 600.0,
		"\\[smoke\\] result=descended .*floors=3"],
}
## In-game scripted checks (world/scenario_runner.gd): they drive real UI buttons and systems that the
## bots never touch. Same format as SMOKE_SUITES.
const SCENARIO_SUITES := {
	# Every button on every Concierge tab and pause page, every loot box tier opened through its
	# button, then the level-up picker (M4 crash: a box row freed itself mid-press).
	"menus": [["--seed=7", "--class=hunter", "--items=10", "--ranks=2", "--scenario=menus"], 300.0,
		"\\[scenario\\] menus result=pass"],
	# Hype + finisher, patron tiers, box opening, and an HR rep raising ghouls up to its cap (M4 crash:
	# ghoul list prune).
	"show": [["--seed=13", "--org=gravemark", "--class=hunter", "--scenario=show"], 300.0,
		"\\[scenario\\] show result=pass"],
	# Title screen (pickers, every Options tab and button) -> New Season -> Casting Call -> in play.
	# Saves, settings and controls are redirected to user://scenario_* files.
	"title": [["--scenario=title"], 300.0, "\\[scenario\\] title result=pass"],
	# The Lot (M5): every booth, purchases, Stage Door -> outfitted season -> won -> Residuals ->
	# Retire -> back in The Lot. The career profile is in memory only.
	"lot": [["--scenario=lot"], 300.0, "\\[scenario\\] lot result=pass"],
	# Options > Game: Dev tools, Reset career (in memory), launcher -> floor 3 -> Dev Tools page -> floor 4.
	"dev": [["--scenario=dev"], 300.0, "\\[scenario\\] dev result=pass"],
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
		"scenario":
			ok = _scenario(rest)
		"ci":
			ok = _setup() and _test() and _scenario(PackedStringArray()) and _smoke(PackedStringArray())
		"bench":
			ok = _bench(int(rest[0]) if not rest.is_empty() and rest[0].is_valid_int() else 3)
		"balance":
			_balance(int(rest[0]) if not rest.is_empty() and rest[0].is_valid_int() else 5)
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


func _balance(depths: int) -> void:
	var enemies: Array = []
	for file in DirAccess.get_files_at("res://data/enemies"):
		if file.ends_with(".tres"):
			enemies.append(load("res://data/enemies/" + file))
	var org: OrgDefinition = load("res://data/orgs/velocorp.tres")
	var header := "depth  lvl  class          dps"
	for e: EnemyDefinition in enemies:
		header += "  %16s" % String(e.id)
	print(header + "   (seconds to kill)")
	for row in BalanceSim.table(enemies, org, depths):
		var line := "%5d  %3d  %-12s %5.1f" % [row.depth, row.level, row["class"], row.dps]
		for e: EnemyDefinition in enemies:
			line += "  %16.1f" % float(row[String(e.id)])
		print(line)


func _setup() -> bool:
	return CheckedRun.new().run("import", PackedStringArray(["--headless", "--import"]), 300.0)


func _test() -> bool:
	return CheckedRun.new().run("unit tests", PackedStringArray(["--headless", "-s", "res://tests/run_tests.gd"]),
		600.0, "\\d+ tests, 0 failed")


func _smoke(names: PackedStringArray) -> bool:
	return _suites("smoke", SMOKE_SUITES, names)


func _scenario(names: PackedStringArray) -> bool:
	return _suites("scenario", SCENARIO_SUITES, names)


func _suites(kind: String, table: Dictionary, names: PackedStringArray) -> bool:
	if names.is_empty():
		names = PackedStringArray(table.keys())
	var ok := true
	for suite_name in names:
		if not table.has(suite_name):
			print("[dev] unknown %s suite '%s' (known: %s)" % [kind, suite_name, ", ".join(table.keys())])
			return false
		var suite: Array = table[suite_name]
		var game_args := PackedStringArray(HEADLESS_GAME)
		game_args.append_array(suite[0])
		ok = CheckedRun.new().run(kind + " " + suite_name, game_args, suite[1], suite[2]) and ok
	return ok


func _bench(seasons: int) -> bool:
	var re := RegEx.create_from_string("\\[bench\\] depth=(\\d+) time=([\\d.]+)s damage_taken=(\\d+) kills=(\\d+) level=(\\d+) potions_used=\\d+ gold_earned=(\\d+)")
	var totals := {}
	var wins := 0
	for i in seasons:
		var game_args := PackedStringArray(HEADLESS_GAME)
		game_args.append_array(["--smoke-test", "--seed=%d" % (100 + i), "--floors=99"])
		var check := CheckedRun.new()
		var ok := check.run("bench season %d" % (i + 1), game_args, 900.0, "\\[smoke\\] result=victory")
		if not ok and not check.errors.is_empty():
			return false
		wins += 1 if ok else 0
		for m in re.search_all(check.output):
			var depth := int(m.get_string(1))
			var t: Array = totals.get(depth, [0, 0.0, 0.0, 0.0, 0.0])
			totals[depth] = [t[0] + 1, t[1] + float(m.get_string(2)), t[2] + float(m.get_string(3)), t[3] + float(m.get_string(5)),
				t[4] + float(m.get_string(6))]
	print("[bench] %d/%d seasons won" % [wins, seasons])
	print("[bench] depth | runs | avg time | avg damage taken | avg level at exit | avg gold earned so far")
	var depths := totals.keys()
	depths.sort()
	for depth: int in depths:
		var t: Array = totals[depth]
		print("[bench] %5d | %4d | %7.1fs | %16.1f | %17.1f | %6.0f" % [depth, t[0], t[1] / t[0], t[2] / t[0], t[3] / t[0], t[4] / t[0]])
	return true


func _help() -> String:
	var lines := PackedStringArray()
	var source := (get_script() as Script).source_code
	for line in source.split("\n"):
		if line.begins_with("##"):
			lines.append(line.substr(3) if line.length() > 2 else "")
		elif not lines.is_empty():
			break
	return "\n".join(lines)
