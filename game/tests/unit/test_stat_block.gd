extends TestCase


func test_base_value_without_modifiers() -> void:
	var stats := StatBlock.new({StatBlock.MAX_HEALTH: 100})
	assert_almost(stats.get_value(StatBlock.MAX_HEALTH), 100.0)
	assert_almost(stats.get_value(StatBlock.ARMOR), 0.0, 0.0001, "missing stats default to 0")


func test_flat_increased_and_more_stack_in_order() -> void:
	var stats := StatBlock.new({StatBlock.MAX_HEALTH: 100})
	stats.add_modifier(Modifier.new(StatBlock.MAX_HEALTH, Modifier.Kind.FLAT, 20))
	stats.add_modifier(Modifier.new(StatBlock.MAX_HEALTH, Modifier.Kind.INCREASED, 0.25))
	stats.add_modifier(Modifier.new(StatBlock.MAX_HEALTH, Modifier.Kind.INCREASED, 0.25))
	stats.add_modifier(Modifier.new(StatBlock.MAX_HEALTH, Modifier.Kind.MORE, 0.5))
	stats.add_modifier(Modifier.new(StatBlock.MAX_HEALTH, Modifier.Kind.MORE, 0.1))
	# (100 + 20) * (1 + 0.5) * 1.5 * 1.1
	assert_almost(stats.get_value(StatBlock.MAX_HEALTH), 297.0, 0.001)


func test_modifiers_only_affect_their_stat() -> void:
	var stats := StatBlock.new({StatBlock.MAX_HEALTH: 100, StatBlock.ARMOR: 10})
	stats.add_modifier(Modifier.new(StatBlock.ARMOR, Modifier.Kind.FLAT, 5))
	assert_almost(stats.get_value(StatBlock.MAX_HEALTH), 100.0)
	assert_almost(stats.get_value(StatBlock.ARMOR), 15.0)


func test_increased_below_minus_one_clamps_to_zero() -> void:
	var stats := StatBlock.new({StatBlock.MOVE_SPEED: 100})
	stats.add_modifier(Modifier.new(StatBlock.MOVE_SPEED, Modifier.Kind.INCREASED, -1.5))
	assert_almost(stats.get_value(StatBlock.MOVE_SPEED), 0.0)


func test_remove_modifiers_by_source() -> void:
	var stats := StatBlock.new({StatBlock.ARMOR: 0})
	stats.add_modifier(Modifier.new(StatBlock.ARMOR, Modifier.Kind.FLAT, 10, &"helmet"))
	stats.add_modifier(Modifier.new(StatBlock.ARMOR, Modifier.Kind.FLAT, 5, &"boots"))
	assert_eq(stats.remove_modifiers_from(&"helmet"), 1)
	assert_almost(stats.get_value(StatBlock.ARMOR), 5.0)
	assert_eq(stats.remove_modifiers_from(&"helmet"), 0)
