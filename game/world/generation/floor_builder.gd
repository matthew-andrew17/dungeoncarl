class_name FloorBuilder
## Scene side of generation: turns a FloorPlan into nodes (the map itself is built by ArenaMap).
## Kept separate from FloorGenerator so generation stays pure and testable.


static func populate(plan: FloorPlan, biome: BiomeDefinition, map: ArenaMap, world: Node2D, decals: Node2D) -> void:
	decals.add_child(Stairs.new().setup(map.cell_to_world(plan.stairs_cell), plan.depth))
	for prop in plan.props:
		match prop.kind:
			&"trap":
				decals.add_child(SpikeTrap.new().setup(map.cell_to_world(prop.cell)))
			&"crate", &"chest":
				world.add_child(Breakable.new().setup(prop.kind, prop.cell, map, world))
	for pack in plan.packs:
		for e: Dictionary in pack.enemies:
			var def := biome.enemies.get(e.kind) as EnemyDefinition
			if def == null:
				push_error("FloorBuilder: unknown enemy kind %s" % e.kind)
				continue
			var enemy := EnemyFactory.create(def, world, map, map.cell_to_world(e.cell))
			enemy.pack_id = pack.id
			world.add_child(enemy)
