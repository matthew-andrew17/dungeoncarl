class_name FloorBuilder
## Scene side of generation: turns a FloorPlan into nodes (the map itself is built by ArenaMap).
## Kept separate from FloorGenerator so generation stays pure and testable.
##
## The org (optional) applies the season's difficulty ramp to every enemy by its level (each pack
## rolls one around the depth, see EnemyLevel; the boss is the floor's level). A resumed
## checkpoint skips enemies and props that were already dealt with (by spawn key / "x,y" cell key).


## Returns {stairs: Stairs, boss: Boss or null, green_room: GreenRoom or null, terminal: ShopTerminal or null}.
static func populate(plan: FloorPlan, biome: BiomeDefinition, map: ArenaMap, world: Node2D, decals: Node2D,
		org: OrgDefinition = null, checkpoint: Dictionary = {}) -> Dictionary:
	var dead: Array = checkpoint.get("dead", [])
	var broken: Array = checkpoint.get("broken", [])
	var health_scale := org.enemy_health_scale(plan.depth) if org else 1.0
	var damage_scale := org.enemy_damage_scale(plan.depth) if org else 1.0
	var out := {"stairs": null, "boss": null, "green_room": null, "terminal": null}

	var stairs := Stairs.new().setup(map.cell_to_world(plan.stairs_cell), plan.depth)
	stairs.final = not plan.boss.is_empty()
	decals.add_child(stairs)
	out.stairs = stairs
	if plan.green_room >= 0:
		var room := GreenRoom.new().setup(plan.rooms[plan.green_room].rect, map)
		decals.add_child(room)
		var terminal := ShopTerminal.new().setup(map.cell_to_world(plan.terminal_cell))
		world.add_child(terminal)
		out.green_room = room
		out.terminal = terminal
	for prop in plan.props:
		if broken.has(prop_key(prop.cell)):
			continue
		match prop.kind:
			&"trap":
				decals.add_child(SpikeTrap.new().setup(map.cell_to_world(prop.cell)))
			&"crate", &"chest":
				world.add_child(Breakable.new().setup(prop.kind, prop.cell, map, world))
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
		var level := int(pack.get("level", plan.depth))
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
				enemy.scale_for_depth(org.enemy_health_scale(level), org.enemy_damage_scale(level))
	if not plan.boss.is_empty() and biome.boss and not dead.has("boss"):
		var boss := EnemyFactory.create(biome.boss, world, map, map.cell_to_world(plan.boss.cell)) as Boss
		boss.spawn_key = "boss"
		boss.minion_def = biome.enemies.get(&"grunt") as EnemyDefinition
		boss.minion_scale = Vector2(health_scale, damage_scale)
		world.add_child(boss)
		boss.set_level(plan.depth, 0)
		boss.scale_for_depth(health_scale, damage_scale)
		stairs.locked_by = boss
		out.boss = boss
	return out


static func prop_key(cell: Vector2i) -> String:
	return "%d,%d" % [cell.x, cell.y]
