extends SceneTree
## Prints generated floors as ASCII (generation is pure logic, so this runs headless and fast).
##   godot --headless -s res://tools/dump_floor.gd -- --seed=42 --depth=1 [--biome=sewers] [--stats=N]
## With --stats=N it generates N seeds and prints size/enemy/attempt statistics instead.

const LEGEND := "P start  S stairs  g intern  s spitter  b crate  c chest  t trap  d desk  f plant  w cooler  x copier  h safe-room furniture  # wall  O pillar  ~ sludge"


func _initialize() -> void:
	var opts := {}
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		opts[parts[0]] = parts[1] if parts.size() > 1 else "1"
	var biome: BiomeDefinition = load("res://data/biomes/%s.tres" % opts.get("biome", "sewers"))
	var depth := int(opts.get("depth", "1"))
	var gen := FloorGenerator.new(biome)
	if opts.has("stats"):
		_stats(gen, depth, int(opts.stats))
		quit(0)
		return
	var floor_seed := int(opts.get("seed", "42"))
	var plan := gen.generate(depth, floor_seed)
	print(plan.to_ascii())
	print(LEGEND)
	print("exit %s at %s (wall %s)" % [plan.exit_style, plan.stairs_cell, plan.door_wall])
	print("seed %d depth %d  %dx%d  rooms %d  packs %d  enemies %d  budget %d/%d  props %d  attempts %d" % [
		floor_seed, depth, plan.width, plan.height, plan.rooms.size(), plan.packs.size(), plan.enemy_count(),
		plan.budget_spent, plan.budget, plan.props.size(), plan.attempts])
	for i in plan.rooms.size():
		var r: Dictionary = plan.rooms[i]
		print("  room %2d %-7s %-22s %s%s" % [i, r.role, r.prefab, r.rect, "  (critical path)" if plan.critical_path.has(i) else ""])
	if not gen.last_errors.is_empty():
		print("ERRORS: %s" % gen.last_errors)
	quit(0 if gen.last_errors.is_empty() else 1)


func _stats(gen: FloorGenerator, depth: int, count: int) -> void:
	var t0 := Time.get_ticks_msec()
	var failures := 0
	var enemies := 0
	var attempts := 0
	var max_attempts := 0
	var rooms := 0
	for s in count:
		var plan := gen.generate(depth, s)
		if not gen.last_errors.is_empty():
			failures += 1
			print("seed %d failed: %s" % [s, gen.last_errors])
		enemies += plan.enemy_count()
		rooms += plan.rooms.size()
		attempts += plan.attempts
		max_attempts = maxi(max_attempts, plan.attempts)
	print("%d floors at depth %d in %d ms: failures %d, avg rooms %.1f, avg enemies %.1f, avg attempts %.2f (max %d)" % [
		count, depth, Time.get_ticks_msec() - t0, failures, rooms / float(count), enemies / float(count),
		attempts / float(count), max_attempts])
