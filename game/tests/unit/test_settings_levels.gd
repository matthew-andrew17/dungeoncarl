extends TestCase


func test_settings_are_clamped_and_unknown_keys_ignored() -> void:
	Settings.path = ""
	Settings.reset_to_defaults()
	Settings.set_value("master_volume", 3.0)
	assert_eq(Settings.get_value("master_volume"), 1.0)
	Settings.set_value("screen_shake", -1.0)
	assert_eq(Settings.get_value("screen_shake"), 0.0)
	assert_eq(GameFeel.shake_scale, 0.0, "applied to GameFeel")
	Settings.set_value("window_mode", "hologram")
	assert_eq(Settings.get_value("window_mode"), "fullscreen")
	Settings.set_value("fov", 120)
	assert_eq(Settings.get_value("fov"), null)
	Settings.reset_to_defaults()
	assert_eq(GameFeel.shake_scale, 1.0)


func test_enemy_levels_spread_around_the_depth_and_scale_xp() -> void:
	var total := 0
	for v in 400:
		var level := EnemyLevel.roll(4, v)
		assert_true(level >= 3 and level <= 5)
		total += level
	assert_eq(total, 1600, "the spread averages out to the floor's level")
	assert_eq(EnemyLevel.roll(1, 0), 1, "never below 1")
	assert_eq(EnemyLevel.xp_mult(1), 1.25)
	assert_eq(EnemyLevel.xp_mult(-1), 0.75)
	assert_eq(EnemyLevel.xp_mult(-10), 0.25)