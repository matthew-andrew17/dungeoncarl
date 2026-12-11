class_name FloorBuilder
## Scene side of generation: turns a FloorPlan into nodes (the map itself is built by ArenaMap).
## Kept separate from FloorGenerator so generation stays pure and testable.
##
## The org (optional) applies the season's difficulty ramp to every enemy by its level (each pack
## rolls one around the depth, see EnemyLevel; the boss is the floor's level). A resumed
## checkpoint skips enemies and props that were already dealt with (by spawn key / "x,y" cell key).
## Packs of two or more get a leader with the org's elite_chance (hashed from the floor seed and pack
## id, so it never shifts an RNG stream): its toughest member, promoted (EnemyBase.make_leader).

## The checkpoint's "broken" key for a floor's story prop once it's picked up (so a resume doesn't respawn it).
const STORY_KEY := "story"


## Index of the pack member that leads it, or -1 (pure; unit tested).
static func pack_leader(plan: FloorPlan, pack: Dictionary, biome: BiomeDefinition, elite_chance: float) -> int:
	var members: Array = pack.enemies
	if members.size() < 2 or elite_chance <= 0.0:
		return -1
	var roll := float(absi(hash("leader:%d:%d" % [plan.floor_seed, int(pack.id)])) % 10000) / 10000.0
	if roll >= elite_chance:
		return -1
	var best := 0
	var best_cost := -1
	for i in members.size():
		var def := biome.enemies.get(members[i].kind) as EnemyDefinition
		var cost := def.budget_cost if def else 0
		if cost > best_cost:
			best = i
			best_cost = cost
	return best


## Returns {stairs: Stairs, boss: Boss or null, green_room: GreenRoom or null, terminal: ShopTerminal or null}.
static func populate(plan: FloorPlan, biome: BiomeDefinition, map: ArenaMap, world: Node2D, decals: Node2D,
		org: OrgDefinition = null, checkpoint: Dictionary = {}, story: StoryBook = null) -> Dictionary:
	var dead: Array = checkpoint.get("dead", [])
	var broken: Array = checkpoint.get("broken", [])
	# The story season makes the whole show harder (StoryBook difficulty, plus the rerun ramp).
	var season_health := story.health_mult() if story else 1.0
	var season_damage := story.damage_mult() if story else 1.0
	var level_bonus := story.level_bonus() if story else 0
	var health_scale := (org.enemy_health_scale(plan.depth + level_bonus, plan.depth) if org else 1.0) * season_health
	var damage_scale := (org.enemy_damage_scale(plan.depth + level_bonus, plan.depth) if org else 1.0) * season_damage
	var out := {"stairs": null, "boss": null, "green_room": null, "terminal": null, "guild": null, "story": null}

	if biome.floor_decor != &"":
		var decor := FloorDecor.new().setup(plan, biome.floor_decor, map)
		decals.add_child(decor)
		decals.move_child(decor, 0)  # under lamp pools, traps and everything else on the floor

	var stairs := Stairs.new().setup(map.cell_to_world(plan.stairs_cell), plan.depth)
	stairs.final = not plan.boss.is_empty() and bool(plan.boss.get("finale", true))
	stairs.theme = biome.exit_theme
	if plan.exit_style != "":
		stairs.style = plan.exit_style
		if plan.exit_style == "door" and plan.door_wall.x >= 0:
			stairs.wall_offset = (map.cell_to_world(plan.door_wall) - map.cell_to_world(plan.stairs_cell)) * 0.5
	elif not biome.exit_styles.is_empty():
		stairs.style = biome.exit_styles[absi(plan.stairs_cell.x * 7 + plan.stairs_cell.y * 13 + plan.depth) % biome.exit_styles.size()]
	if org:
		stairs.up = story.exit_goes_up(org, plan.depth) if story else StoryBook.new().exit_goes_up(org, plan.depth)
	decals.add_child(stairs)
	if stairs.needs_leaf():
		world.add_child(stairs.make_door_leaf())
	out.stairs = stairs
	if plan.green_room >= 0:
		var room := GreenRoom.new().setup(plan.rooms[plan.green_room].rect, map)
		room.rug_center = plan.terminal_cell
		decals.add_child(room)
		var terminal := ShopTerminal.new().setup(map.cell_to_world(plan.terminal_cell))
		world.add_child(terminal)
		out.green_room = room
		out.terminal = terminal
	if plan.guild_room >= 0:
		var hall := GuildHall.new()
		hall.setup(plan.rooms[plan.guild_room].rect, map)
		hall.rug_center = plan.guild_cell
		decals.add_child(hall)
		var coach := GuildCoach.new().setup_coach(map.cell_to_world(plan.guild_cell))
		world.add_child(coach)
		hall.coach = coach
		out.guild = hall
	for f in plan.furniture:
		world.add_child(Furniture.new().setup(f.kind, f.cell, map, bool(f.get("flip", false))))
	for prop in plan.props:
		if broken.has(prop_key(prop.cell)):
			continue
		match prop.kind:
			&"trap":
				decals.add_child(SpikeTrap.new().setup(map.cell_to_world(prop.cell)))
			&"crate", &"chest", &"desk", &"plant", &"cooler", &"copier":
				world.add_child(Breakable.new().setup(prop.kind, prop.cell, map, world, prop_skin(biome, prop)))
	if story and plan.story_cell.x >= 0 and not broken.has(STORY_KEY):
		if story.has_chapter(plan.depth):
			var prop: Dictionary = story.chapter(plan.depth).get("prop", {})
			out.story = StoryProp.new().setup(map.cell_to_world(plan.story_cell), story.org, plan.depth, str(prop.get("kind", "memo")),
				str(prop.get("title", "")))
			world.add_child(out.story)
	if story and plan.npc_cell.x >= 0:
		var npc := story.floor_npc(plan.depth)
		if not npc.is_empty():
			world.add_child(StoryNpc.new().setup(map.cell_to_world(plan.npc_cell), npc))
	for cells in plan.doors:
		world.add_child(Door.new().setup(cells, map))
	for cells in plan.secrets:
		var wall := SecretWall.new().setup(cells, map, world)
		world.add_child(wall)
		if broken.has(wall.key()):
			wall.open_cells(false)
			wall.queue_free()
	for pack in plan.packs:
		var members: Array = pack.enemies
		var level := int(pack.get("level", plan.depth)) + level_bonus
		var leader_index := pack_leader(plan, pack, biome, org.elite_chance if org else 0.0)
		var spawned: Array[EnemyBase] = []
		var leader: EnemyBase = null
		for i in members.size():
			var e: Dictionary = members[i]
			var key := "%d:%d" % [pack.id, i]
			if dead.has(key):
				continue
			var def := biome.enemies.get(e.kind) as EnemyDefinition
			if def == null:
				push_error("FloorBuilder: unknown enemy kind %s" % e.kind)
				continue
			var enemy := EnemyFactory.create(def, world, map, map.cell_to_world(e.cell))
			enemy.pack_id = pack.id
			enemy.spawn_key = key
			world.add_child(enemy)
			enemy.set_level(level, level - plan.depth)
			if org:
				enemy.scale_for_depth(org.enemy_health_scale(level, plan.depth) * season_health,
					org.enemy_damage_scale(level, plan.depth) * season_damage)
			enemy.pack_size = members.size()
			spawned.append(enemy)
			if i == leader_index:
				enemy.make_leader()
				leader = enemy
		for enemy in spawned:
			enemy.leader = leader
	if not plan.boss.is_empty() and biome.boss and not dead.has("boss"):
		var boss := EnemyFactory.create(biome.boss, world, map, map.cell_to_world(plan.boss.cell)) as Boss
		boss.spawn_key = "boss"
		boss.minion_def = biome.enemies.get(&"grunt") as EnemyDefinition
		boss.minion_scale = Vector2(health_scale, damage_scale)
		world.add_child(boss)
		boss.set_level(plan.depth + level_bonus, level_bonus)
		boss.scale_for_depth(health_scale, damage_scale)
		stairs.locked_by = boss
		out.boss = boss
		if not plan.boss_gates.is_empty():
			world.add_child(BossArena.new().setup(plan.boss_arena, plan.boss_gates, map, world, boss))
	return out


static func prop_key(cell: Vector2i) -> String:
	return "%d,%d" % [cell.x, cell.y]


## The painted sprite for a plan prop: the biome's skin for its kind, turned round ("<skin>_back")
## when the prop faces away from the camera (-y: a desk on the far side of a cubicle spine) and
## such a sprite exists. Empty for code-drawn props.
static func prop_skin(biome: BiomeDefinition, prop: Dictionary) -> StringName:
	var skin := StringName(biome.prop_skins.get(prop.kind, &""))
	if skin != &"" and (prop.get("facing", Vector2i.ZERO) as Vector2i).y < 0:
		var back := StringName("%s_back" % skin)
		if SpriteMeta.PROPS.has(back):
			return back
	return skin
