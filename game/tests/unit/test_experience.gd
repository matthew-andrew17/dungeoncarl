extends TestCase
## XP and levels v0: the curve, the Experience component and its stat growth.

const CURVE := "res://data/progression/contestant_curve.tres"


func _curve() -> LevelCurve:
	return load(CURVE)


func test_curve_data_is_valid_and_monotonic() -> void:
	var curve := _curve()
	assert_eq(curve.validate(), PackedStringArray())
	for level in range(1, curve.max_level - 1):
		assert_true(curve.xp_to_next(level + 1) >= curve.xp_to_next(level), "level %d costs no less than %d" % [level + 1, level])
		assert_true(curve.total_for(level + 1) > curve.total_for(level), "total grows at level %d" % level)
	assert_eq(curve.xp_to_next(curve.max_level), 0, "no XP needed at the cap")


func test_experience_levels_up_and_carries_overflow() -> void:
	var curve := _curve()
	var xp := Experience.new(curve)
	assert_eq(xp.level, 1)
	var need := curve.xp_to_next(1)
	assert_eq(xp.add(need - 1), 0)
	assert_almost(xp.progress(), float(need - 1) / need)
	assert_eq(xp.add(1 + curve.xp_to_next(2) + 3), 2, "one big orb can grant two levels")
	assert_eq(xp.level, 3)
	assert_eq(xp.into_level, 3)
	assert_eq(xp.add(0), 0)
	assert_eq(xp.add(-50), 0, "negative XP is ignored")


func test_experience_is_rebuilt_from_its_total() -> void:
	var curve := _curve()
	var a := Experience.new(curve)
	a.add(137)
	var b := Experience.new(curve, a.total)
	assert_eq([b.level, b.into_level], [a.level, a.into_level])
	var capped := Experience.new(curve, 100000000)
	assert_eq(capped.level, curve.max_level)
	assert_almost(capped.progress(), 1.0)


func test_levels_grant_flat_stat_growth() -> void:
	var curve := _curve()
	var stats := StatBlock.new({StatBlock.MAX_HEALTH: 100.0, StatBlock.DAMAGE: 1.0})
	var xp := Experience.new(curve, curve.total_for(5))
	assert_eq(xp.level, 5)
	xp.apply_to(stats)
	xp.apply_to(stats)
	assert_almost(stats.get_value(StatBlock.MAX_HEALTH), 100.0 + 4 * curve.health_per_level, 0.001, "re-applying replaces, not stacks")
	assert_almost(stats.get_value(StatBlock.DAMAGE), 1.0 + 4 * curve.damage_per_level)


func test_curve_validator_reports_problems() -> void:
	var curve := LevelCurve.new()
	curve.first_level_xp = 0
	curve.growth = 0.9
	curve.max_level = 1
	curve.health_per_level = -1.0
	var text := " | ".join(curve.validate())
	for expected: String in ["first_level_xp", "growth", "max_level", "can't be negative"]:
		assert_true(text.contains(expected), "expected '%s' in: %s" % [expected, text])
