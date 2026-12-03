class_name EnemyFactory
## Creates the right enemy node for a definition (behavior is data; numbers live in the definition).


static func create(definition: EnemyDefinition, world: Node2D, map: ArenaMap, position: Vector2) -> EnemyBase:
	if not EnemyDefinition.KNOWN_BEHAVIORS.has(definition.behavior):
		push_error("EnemyFactory: unknown behavior '%s' for %s; using grunt" % [definition.behavior, definition.id])
	var enemy: EnemyBase
	match definition.behavior:
		&"spitter":
			enemy = Spitter.new()
		&"boss":
			enemy = Boss.new()
		&"generator":
			enemy = Generator.new()
		_:
			enemy = Grunt.new()
	enemy.setup(definition, world, map, position)
	return enemy
