extends TestCase

const SEWERS := "res://data/biomes/sewers.tres"


func _sewers() -> BiomeDefinition:
	return load(SEWERS)


func test_sewers_biome_data_is_valid() -> void:
	assert_eq(_sewers().validate(), PackedStringArray(), "sewers data problems")


func test_same_seed_gives_identical_floor() -> void:
	var a := FloorGenerator.new(_sewers()).generate(2, 1234)
	var b := FloorGenerator.new(_sewers()).generate(2, 1234)
	assert_eq(a.fingerprint(), b.fingerprint())


func test_different_seeds_and_depths_differ() -> void:
	var gen := FloorGenerator.new(_sewers())
	var base := gen.generate(1, 1).fingerprint()
	assert_true(base != gen.generate(1, 2).fingerprint(), "seed changes the floor")
	assert_true(base != gen.generate(2, 1).fingerprint(), "depth changes the floor")


## Corner shapes: chamfers, quarter circles and 2:1 slopes, each a staircase the walls smooth out.
func test_corner_cuts_come_in_shapes() -> void:
	var rng := RandomNumberGenerator.new()
	assert_eq(FloorGenerator.corner_cut(0, 3, 4, rng).size(), 6, "a 3-cell chamfer: 3 + 2 + 1")
	# A radius-4 quarter circle: rows of 4, 2, 1, 1, symmetric about the diagonal.
	rng.seed = 1
	var round: Array[Vector2i] = []
	while round.size() != 8:
		round = FloorGenerator.corner_cut(1, 1, 4, rng)
	for c in round:
		assert_true(round.has(Vector2i(c.y, c.x)), "the curve is symmetric at %s" % c)
	assert_false(round.has(Vector2i(1, 1)) and round.has(Vector2i(2, 2)), "the curve bows inwards")
	# A 2:1 slope reaches twice as far along one side as the other.
	var slope := FloorGenerator.corner_cut(2, 2, 4, rng)
	var far := Vector2i.ZERO
	for c in slope:
		far = Vector2i(maxi(far.x, c.x), maxi(far.y, c.y))
	assert_eq(far, Vector2i(4, 2), "five along, three down")
	var other := FloorGenerator.corner_cut(3, 2, 4, rng)
	far = Vector2i.ZERO
	for c in other:
		far = Vector2i(maxi(far.x, c.x), maxi(far.y, c.y))
	assert_eq(far, Vector2i(2, 4), "and the other way round")


## Playtest: rooms felt too square. Dungeon rooms get angled corners (a rect corner that's wall),
## while walls step in along the sides and alcoves bulge out (see FloorGenerator._roughen_rooms).
func test_dungeon_rooms_are_not_plain_rectangles() -> void:
	var gen := FloorGenerator.new(_sewers())
	var rooms := 0
	var cut_corners := 0
	for s in 40:
		var plan := gen.generate(1 + s % 5, s)
		assert_eq(gen.last_errors, PackedStringArray(), "seed %d" % s)
		var lay := plan.layout()
		for room: Dictionary in plan.rooms:
			var r: Rect2i = room.rect
			rooms += 1
			for c: Vector2i in [r.position, Vector2i(r.end.x - 1, r.position.y), Vector2i(r.position.x, r.end.y - 1), r.end - Vector2i.ONE]:
				if lay.is_wall(c):
					cut_corners += 1
					break
	assert_true(cut_corners > rooms / 2, "most rooms lose a corner (%d of %d)" % [cut_corners, rooms])


## The M1 exit criterion: every seed yields a playable floor (reachability, props, roles).
func test_thousand_seeds_are_playable() -> void:
	var gen := FloorGenerator.new(_sewers())
	var failures := PackedStringArray()
	for s in 1000:
		var plan := gen.generate(1 + s % 3, s)
		# generate() already validated the plan; reuse its result instead of validating twice.
		var errors := gen.last_errors.duplicate()
		var start_room := plan.room_at(plan.start_cell)
		var stairs_room := plan.room_at(plan.stairs_cell)
		if start_room < 0 or plan.rooms[start_room].role != "start":
			errors.append("start cell not in the start room")
		if stairs_room < 0 or plan.rooms[stairs_room].role != "stairs":
			errors.append("stairs cell not in the stairs room")
		if plan.critical_path.is_empty() or plan.critical_path[0] != start_room \
				or plan.critical_path[plan.critical_path.size() - 1] != stairs_room:
			errors.append("critical path doesn't run start -> stairs")
		if plan.enemy_count() == 0:
			errors.append("no enemies")
		if not errors.is_empty():
			failures.append("seed %d: %s" % [s, errors])
			if failures.size() >= 5:
				break
	assert_eq(failures, PackedStringArray())


func test_encounter_budget_is_respected_and_grows_with_depth() -> void:
	var gen := FloorGenerator.new(_sewers())
	var shallow := 0
	var deep := 0
	for s in 20:
		var a := gen.generate(1, s)
		var b := gen.generate(5, s)
		assert_true(a.budget_spent <= a.budget and b.budget_spent <= b.budget, "seed %d overspent" % s)
		shallow += a.enemy_count()
		deep += b.enemy_count()
	assert_true(deep > shallow * 1.4, "depth 5 (%d) should field far more enemies than depth 1 (%d)" % [deep, shallow])


## M2: every floor gets an empty Green Room with a reachable shop terminal, roughly mid-floor.
func test_green_room_is_safe_and_reachable() -> void:
	var gen := FloorGenerator.new(_sewers())
	for s in 200:
		var plan := gen.generate(1 + s % 5, s)
		assert_eq(gen.last_errors, PackedStringArray(), "seed %d" % s)
		assert_true(plan.green_room >= 0, "seed %d has a green room" % s)
		if plan.green_room < 0:
			continue
		var room: Dictionary = plan.rooms[plan.green_room]
		assert_eq(room.role, "green_room")
		assert_true((room.rect as Rect2i).has_point(plan.terminal_cell), "seed %d: terminal inside the room" % s)
		assert_true(plan.critical_path[0] != plan.green_room, "seed %d: not the start room" % s)
		for p in plan.props:
			assert_true(plan.room_at(p.cell) != plan.green_room, "seed %d: %s inside the green room" % [s, p.kind])


func test_boss_floor_guards_the_stairs() -> void:
	var biome := _sewers()
	var normal := FloorGenerator.new(biome)
	var gen := FloorGenerator.new(biome)
	gen.boss_floor = true
	for s in 100:
		var plan := gen.generate(5, s)
		assert_eq(gen.last_errors, PackedStringArray(), "seed %d" % s)
		assert_false(plan.boss.is_empty(), "seed %d has a boss" % s)
		if plan.boss.is_empty():
			continue
		var stairs_room := plan.room_at(plan.stairs_cell)
		assert_eq(plan.room_at(plan.boss.cell), stairs_room, "seed %d: boss in the stairs room" % s)
		for pack in plan.packs:
			assert_true(int(pack.room) != stairs_room, "seed %d: no packs crowd the boss arena" % s)
		assert_true(plan.budget < normal.generate(5, s).budget, "seed %d: the boss floor has fewer mobs" % s)
	assert_true(normal.generate(5, 1).boss_gates.is_empty(), "only boss floors have gates")


func test_boss_arenas_are_compact_and_gated_on_every_layout() -> void:
	for path in ["res://data/biomes/sewers.tres", "res://data/biomes/cubicle_farm.tres",
			"res://data/biomes/ossuary_set.tres", "res://data/biomes/hollowmere_manor.tres"]:
		var gen := FloorGenerator.new(load(path) as BiomeDefinition)
		gen.boss_floor = true
		for s in 30:
			var plan := gen.generate(3, s)
			var tag := "%s seed %d" % [path.get_file(), s]
			assert_eq(gen.last_errors, PackedStringArray(), tag)
			var arena := plan.boss_arena
			assert_eq(arena, plan.rooms[plan.room_at(plan.stairs_cell)].rect, tag + ": the arena is the stairs room")
			assert_true(arena.size.x <= FloorGenerator.BOSS_ARENA_MAX and arena.size.y <= FloorGenerator.BOSS_ARENA_MAX,
				tag + ": arena %s is compact" % arena.size)
			assert_true(mini(arena.size.x, arena.size.y) >= FloorGenerator.MIN_ROOM, tag + ": arena %s has room" % arena.size)
			assert_false(plan.boss_gates.is_empty(), tag + ": the arena has a gate")
			var lay := plan.layout()
			for gate in plan.boss_gates:
				for c: Vector2i in gate:
					assert_true(arena.grow(1).has_point(c) and not arena.has_point(c), tag + ": gate %s rings the arena" % c)
			# With the gates shut nothing gets in or out: every way in is gated.
			var gated := {}
			for gate in plan.boss_gates:
				for c: Vector2i in gate:
					gated[c] = true
			for y in range(arena.position.y - 1, arena.end.y + 1):
				for x in range(arena.position.x - 1, arena.end.x + 1):
					var c := Vector2i(x, y)
					var ring := not arena.has_point(c) and (x >= arena.position.x and x < arena.end.x or y >= arena.position.y and y < arena.end.y)
					if ring and lay.is_walkable(c):
						assert_true(gated.has(c), tag + ": opening %s has a gate" % c)


func test_org_scales_floor_size_and_budget() -> void:
	var biome := _sewers()
	var org := OrgDefinition.new()
	org.floor_size_mult = 0.8
	org.budget_mult = 2.0
	var plain := FloorGenerator.new(biome).generate(3, 9)
	var gen := FloorGenerator.new(biome, org)
	var scaled := gen.generate(3, 9)
	assert_eq(gen.last_errors, PackedStringArray())
	assert_eq(scaled.width, roundi(plain.width * 0.8))
	assert_eq(scaled.budget, plain.budget * 2)
	var velocorp: OrgDefinition = load("res://data/orgs/velocorp.tres")
	var vgen := FloorGenerator.new(biome, velocorp)
	for s in 200:
		vgen.generate(1 + s % 5, s)
		assert_eq(vgen.last_errors, PackedStringArray(), "velocorp seed %d" % s)


func test_floor_opens_calmly_near_the_start() -> void:
	var biome := _sewers()
	var gen := FloorGenerator.new(biome)
	for s in 50:
		var plan := gen.generate(1, s)
		for pack in plan.packs:
			var d := Vector2(pack.anchor).distance_to(Vector2(plan.start_cell))
			assert_true(d >= biome.safe_radius, "seed %d: pack anchor %.1f cells from start" % [s, d])
		for cell in plan.props_of(&"trap"):
			assert_true(Vector2(cell).distance_to(Vector2(plan.start_cell)) >= 4.0, "seed %d: trap next to start" % s)


## A biome whose only combat room hides its floor behind a crate: any floor that uses it fails
## validation ("sealed off by props"). The room's size decides how often it fits a BSP leaf.
func _sealed_room_biome(rows: PackedStringArray, keep_sewers_combat: bool) -> BiomeDefinition:
	var sewers := _sewers()
	var biome: BiomeDefinition = sewers.duplicate()
	var sealed := RoomPrefab.new()
	sealed.id = &"sealed_closet"
	sealed.tags = PackedStringArray(["combat"])
	sealed.rows = rows
	sealed.weight = 50.0
	var prefabs: Array[RoomPrefab] = [sealed]
	for p in sewers.prefabs:
		if not p.has_tag("combat") or keep_sewers_combat:
			prefabs.append(p)
	biome.prefabs = prefabs
	biome.prefab_chance = 1.0
	biome.crate_marker_chance = 1.0
	return biome


func test_generator_gives_up_and_reports_errors_when_every_attempt_fails() -> void:
	var biome := _sealed_room_biome(PackedStringArray([
		".......",
		".#####.",
		".#...#.",
		".##b##.",
		".......",
	]), false)
	var gen := FloorGenerator.new(biome)
	var plan := gen.generate(1, 3)
	assert_eq(plan.attempts, FloorGenerator.MAX_ATTEMPTS, "all attempts used")
	assert_false(gen.last_errors.is_empty(), "errors are reported")
	assert_true(" ".join(gen.last_errors).contains("sealed off by props"), str(gen.last_errors))


func test_generator_retries_with_a_new_subseed_until_valid() -> void:
	# The sealed room only fits the biggest leaves, so some attempts fail and a later one succeeds.
	var wide := "." + "#".repeat(16) + "."
	var hall := ".#" + ".".repeat(14) + "#."
	var gate := ".#######b########."
	var open := ".".repeat(18)
	var biome := _sealed_room_biome(PackedStringArray([open, wide, hall, hall, gate, open]), true)
	var gen := FloorGenerator.new(biome)
	var retried := -1
	for s in 60:
		var plan := gen.generate(1, s)
		if plan.attempts > 1 and gen.last_errors.is_empty():
			retried = s
			assert_eq(plan.validate(), PackedStringArray(), "the accepted retry is valid")
			var again := FloorGenerator.new(biome).generate(1, s)
			assert_eq(again.fingerprint(), plan.fingerprint(), "retries are deterministic too")
			assert_eq(again.attempts, plan.attempts)
			break
	assert_true(retried >= 0, "some seed needed a retry and then passed")


func test_plan_validator_reports_problems() -> void:
	var plan := FloorPlan.new()
	plan.rows = PackedStringArray([
		"#########",
		"#P..#...#",
		"#...#...#",
		"#.......#",
		"#########",
	])
	plan.start_cell = Vector2i(1, 1)
	plan.stairs_cell = Vector2i(6, 1)
	plan.rooms = [{"rect": Rect2i(1, 1, 7, 3), "role": "start", "prefab": &"test", "center": Vector2i(4, 2)}]
	plan.props = [
		{"kind": &"crate", "cell": Vector2i(4, 3)},
		{"kind": &"trap", "cell": Vector2i(0, 0)},
		{"kind": &"desk", "cell": Vector2i(2, 2)},
	]
	plan.packs = [{"id": 0, "room": 0, "anchor": Vector2i(6, 2), "enemies": [
		{"kind": &"grunt", "cell": Vector2i(6, 2)},
		{"kind": &"grunt", "cell": Vector2i(2, 2)},
	]}]
	var text := " | ".join(plan.validate())
	for expected: String in ["stairs (6, 1) unreachable", "sealed off by props", "enemy grunt at (6, 2) unreachable",
			"prop trap on non-floor", "overlaps something at (2, 2)", "only 1 rooms"]:
		assert_true(text.contains(expected), "expected '%s' in: %s" % [expected, text])


func test_prefab_transforms() -> void:
	var p := RoomPrefab.new()
	p.rows = PackedStringArray(["ab", "cd", "ef"])
	assert_eq(p.transformed_rows(false, true, false), PackedStringArray(["ba", "dc", "fe"]))
	assert_eq(p.transformed_rows(false, false, true), PackedStringArray(["ef", "cd", "ab"]))
	assert_eq(p.transformed_rows(true, false, false), PackedStringArray(["ace", "bdf"]))


func test_prefab_validator_catches_authoring_mistakes() -> void:
	var p := RoomPrefab.new()
	p.id = &"broken"
	p.tags = PackedStringArray(["combat"])
	p.rows = PackedStringArray([
		"~....",
		".###.",
		".#.#.",
		".###.",
		"...P.",
	])
	var errors := p.validate()
	assert_true(errors.size() >= 2, str(errors))
	assert_true(" ".join(errors).contains("outer ring"), "pit on the ring is reported")
	assert_true(" ".join(errors).contains("'P'"), "start marker outside a start room is reported")
	p.rows = PackedStringArray([".....", ".###.", ".#.#.", ".###.", "....."])
	assert_true(" ".join(p.validate()).contains("not fully connected"), "enclosed floor is reported")


## Every way into the Green Room is a door: with door cells treated as walls (as enemies see them),
## the terminal can't be reached from the start, and each door sits right outside the room.
func test_green_room_is_sealed_by_doors() -> void:
	var gen := FloorGenerator.new(_sewers())
	for s in 200:
		var plan := gen.generate(1 + s % 5, s)
		if plan.green_room < 0:
			continue
		assert_true(plan.doors.size() >= 1, "seed %d: green room has a door" % s)
		var rect: Rect2i = plan.rooms[plan.green_room].rect
		var lay := plan.layout()
		var blocked := {}
		for door: Array in plan.doors:
			assert_true(door.size() <= FloorGenerator.DOOR_MAX_WIDTH, "seed %d: door too wide" % s)
			for c: Vector2i in door:
				assert_true(lay.is_door(c), "seed %d: %s is a door cell" % [s, c])
				assert_false(rect.has_point(c), "seed %d: door %s outside the room" % [s, c])
				assert_true(rect.grow(1).has_point(c), "seed %d: door %s on the room's edge" % [s, c])
				blocked[c] = true
		var reach := FloorPlan._reachable(lay, plan.start_cell, blocked)
		assert_false(reach.has(plan.terminal_cell), "seed %d: green room reachable without a door" % s)


## Hidden vaults: behind '%' cracked walls only (unreachable until smashed), unguarded, and common.
func test_hidden_rooms_sit_behind_cracked_walls() -> void:
	var gen := FloorGenerator.new(_sewers())
	var hidden := 0
	for s in 200:
		var plan := gen.generate(1 + s % 5, s)
		assert_eq(gen.last_errors, PackedStringArray(), "seed %d" % s)
		for i in plan.rooms.size():
			if not plan.rooms[i].get("hidden", false):
				continue
			hidden += 1
			assert_eq(plan.rooms[i].role, "vault", "seed %d: only vaults are hidden" % s)
			assert_eq(plan.secrets.size(), 1, "seed %d: one cracked wall" % s)
			var lay := plan.layout()
			for c: Vector2i in plan.secrets[0]:
				assert_true(lay.is_secret(c) and lay.is_wall(c), "seed %d: %s is a cracked wall" % [s, c])
			var center: Vector2i = plan.rooms[i].center
			var walk := lay.reachable_from(plan.start_cell)
			var cell := lay.nearest_walkable(center)
			assert_true(walk.has(cell), "seed %d: reachable once smashed" % s)
			var strict := FloorPlan._reachable(lay, plan.start_cell, _cells_of(plan.secrets[0]))
			assert_false(strict.has(cell), "seed %d: hidden room reachable without smashing" % s)
			for pack in plan.packs:
				assert_true(int(pack.room) != i, "seed %d: hidden room is unguarded" % s)
	assert_true(hidden >= 40, "hidden rooms should be common (got %d in 200 floors)" % hidden)


func _cells_of(cells: Array) -> Dictionary:
	var out := {}
	for c: Vector2i in cells:
		out[c] = true
	return out


func test_packs_roll_deterministic_levels_around_the_depth() -> void:
	var gen := FloorGenerator.new(_sewers())
	var a := gen.generate(3, 77)
	var b := FloorGenerator.new(_sewers()).generate(3, 77)
	assert_eq(a.packs.map(func(p: Dictionary) -> int: return p.level), b.packs.map(func(p: Dictionary) -> int: return p.level))
	var seen := {}
	for s in 30:
		for pack in gen.generate(3, s).packs:
			assert_true(absi(int(pack.level) - 3) <= 1, "pack level within one of the depth")
			seen[int(pack.level)] = true
	assert_eq(seen.size(), 3, "weaker, even and tougher packs all appear")
	for pack in gen.generate(1, 5).packs:
		assert_true(int(pack.level) >= 1, "never below level 1")


## Second M4 playtest: each set builds its floors its own way. Every style must stay playable (and
## keep the Green Room behind doors and hidden vaults possible), and the styles must really differ.
func test_layout_styles_are_playable_and_distinct() -> void:
	var stats := {}
	for id: String in ["sewers", "cubicle_farm", "ossuary_set", "hollowmere_manor"]:
		var biome := load("res://data/biomes/%s.tres" % id) as BiomeDefinition
		var gen := FloorGenerator.new(biome)
		var open := 0.0
		var outside := 0.0
		var hidden := 0
		var attempts := 0
		var furniture := 0
		for s in 120:
			var plan := gen.generate(1 + s % 5, s)
			assert_eq(gen.last_errors, PackedStringArray(), "%s seed %d" % [id, s])
			attempts += plan.attempts
			var lay := plan.layout()
			var walk := lay.walkable_cells()
			open += float(walk.size()) / (plan.width * plan.height)
			var loose := 0
			for c in walk:
				if plan.room_at(c) < 0:
					loose += 1
			outside += float(loose) / walk.size()
			hidden += plan.secrets.size()
			for p: Dictionary in plan.props:
				if Breakable.FURNITURE.has(p.kind):
					furniture += 1
				if p.kind == &"desk":
					var facing: Vector2i = p.get("facing", Vector2i.ZERO)
					assert_true(facing == Vector2i.UP or facing == Vector2i.DOWN, "%s seed %d: desk %s faces along y" % [id, s, p.cell])
					assert_true(lay.is_wall(p.cell - facing), "%s seed %d: desk %s backs onto its partition, monitor facing away" % [id, s, p.cell])
			if plan.green_room >= 0:
				var blocked := {}
				for door: Array in plan.doors:
					for c: Vector2i in door:
						blocked[c] = true
				assert_false(plan.doors.is_empty(), "%s seed %d: green room has a door" % [id, s])
				assert_false(FloorPlan._reachable(lay, plan.start_cell, blocked).has(plan.terminal_cell),
					"%s seed %d: green room reachable without a door" % [id, s])
		assert_true(hidden >= 20, "%s: hidden vaults still happen (%d in 120)" % [id, hidden])
		assert_true(attempts < 120 * 2, "%s: needs %d attempts for 120 floors" % [id, attempts])
		if biome.layout_style == "open_plan":
			assert_true(furniture >= 120 * 20, "%s: offices are furnished (%d pieces in 120 floors)" % [id, furniture])
		else:
			assert_eq(furniture, 0, "%s: only offices get office furniture" % id)
		stats[biome.layout_style] = {"open": open / 120.0, "outside": outside / 120.0}
	assert_true(stats.open_plan.open > stats.dungeon.open * 1.5, "open plan is open: %s" % stats)
	assert_true(stats.caverns.open > stats.dungeon.open * 1.1, "caverns are roomier than tunnels: %s" % stats)
	assert_true(stats.manor.outside < stats.dungeon.outside * 0.5, "the manor is rooms, not corridors: %s" % stats)


func test_door_exits_sit_against_a_back_wall() -> void:
	var doors := 0
	for id: String in ["cubicle_farm", "hollowmere_manor"]:
		var gen := FloorGenerator.new(load("res://data/biomes/%s.tres" % id) as BiomeDefinition)
		for s in 60:
			var plan := gen.generate(1 + s % 4, s)
			if plan.exit_style != "door":
				continue
			doors += 1
			var lay := plan.layout()
			assert_true(lay.is_wall(plan.door_wall), "%s seed %d: the door is in a wall" % [id, s])
			assert_true(plan.door_wall - plan.stairs_cell in [Vector2i(0, -1), Vector2i(-1, 0)],
				"%s seed %d: the wall is right behind the exit" % [id, s])
			assert_true(lay.is_walkable(plan.stairs_cell), "%s seed %d: the exit mat is floor" % [id, s])
	assert_true(doors > 5, "door exits happen (%d)" % doors)

func test_guild_halls_are_safe_side_rooms_on_every_layout() -> void:
	var with_hall := 0
	for id: String in ["sewers", "cubicle_farm", "hollowmere_manor", "ossuary_set"]:
		var gen := FloorGenerator.new(load("res://data/biomes/%s.tres" % id) as BiomeDefinition)
		gen.with_guild = true
		for s in 60:
			var plan := gen.generate(2 + s % 3, s)
			assert_eq(gen.last_errors, PackedStringArray(), "%s seed %d" % [id, s])
			if plan.guild_room < 0:
				continue
			with_hall += 1
			assert_true(plan.guild_room != plan.green_room, "%s seed %d: its own room" % [id, s])
			assert_true((plan.rooms[plan.guild_room].rect as Rect2i).has_point(plan.guild_cell), "%s seed %d: coach inside" % [id, s])
			for pack in plan.packs:
				assert_true(int(pack.room) != plan.guild_room, "%s seed %d: no pack inside" % [id, s])
		var again := FloorGenerator.new(load("res://data/biomes/%s.tres" % id) as BiomeDefinition)
		again.with_guild = true
		assert_eq(again.generate(3, 5).fingerprint(), gen.generate(3, 5).fingerprint(), "%s: deterministic" % id)
	assert_true(with_hall > 200, "nearly every floor gets a hall (%d of 240)" % with_hall)


func test_safe_rooms_are_furnished_clear_of_doors_and_staff() -> void:
	var furnished := 0
	var rooms := 0
	for id: String in ["sewers", "cubicle_farm", "hollowmere_manor", "ossuary_set"]:
		var gen := FloorGenerator.new(load("res://data/biomes/%s.tres" % id) as BiomeDefinition)
		gen.with_guild = true
		for s in 40:
			var plan := gen.generate(2 + s % 3, 300 + s)
			assert_eq(gen.last_errors, PackedStringArray(), "%s seed %d" % [id, s])
			var lay := plan.layout()
			var per_room := {}
			for f: Dictionary in plan.furniture:
				var cell: Vector2i = f.cell
				var room := plan.room_at(cell)
				assert_true(room == plan.green_room or room == plan.guild_room, "%s seed %d: furniture only in safe rooms" % [id, s])
				assert_true(SpriteMeta.PROPS.has(f.kind), "%s seed %d: %s has a sprite" % [id, s, f.kind])
				var staff := plan.terminal_cell if room == plan.green_room else plan.guild_cell
				assert_true(maxi(absi(cell.x - staff.x), absi(cell.y - staff.y)) >= 2, "%s seed %d: clear of the counter" % [id, s])
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						assert_false(lay.door_cells.has(cell + Vector2i(dx, dy)), "%s seed %d: %s not by a door" % [id, s, cell])
				per_room[room] = int(per_room.get(room, 0)) + 1
			for room: int in [plan.green_room, plan.guild_room]:
				if room >= 0:
					rooms += 1
					if int(per_room.get(room, 0)) >= 3:
						furnished += 1
		var again := FloorGenerator.new(load("res://data/biomes/%s.tres" % id) as BiomeDefinition)
		again.with_guild = true
		assert_eq(str(again.generate(3, 301).furniture), str(gen.generate(3, 301).furniture), "%s: deterministic" % id)
	assert_true(furnished > rooms * 0.8, "most safe rooms get three or more pieces (%d of %d)" % [furnished, rooms])
