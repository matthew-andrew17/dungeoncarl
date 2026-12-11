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


func test_difficulty_scales_contestant_damage_only_in_a_played_game() -> void:
	Settings.path = ""
	Settings.reset_to_defaults()
	Settings.set_value("difficulty", 0.52)
	assert_eq(Settings.get_value("difficulty"), 0.5, "snaps to a level")
	Settings.set_value("aim_assist", "aimbot")
	assert_eq(Settings.get_value("aim_assist"), "light")
	var player := HealthComponent.new()
	player.player = true
	player.max_health = 100
	player.current = 100
	var enemy := HealthComponent.new()
	enemy.max_health = 100
	enemy.current = 100
	var hit := func(health: HealthComponent, amount: int) -> int:
		var result := DamageResult.new()
		result.amount = amount
		health.apply_damage(result)
		return result.amount
	assert_eq(hit.call(player, 20), 20, "automated runs and tests ignore the setting")
	Settings.gameplay_live = true
	assert_eq(hit.call(player, 20), 10, "Story halves the damage taken")
	assert_eq(hit.call(player, 1), 1, "a hit always does at least 1")
	assert_eq(hit.call(enemy, 20), 20, "enemies take full damage")
	assert_eq(Settings.aim_assist(), "light")
	Settings.gameplay_live = false
	assert_eq(Settings.aim_assist(), "off")
	player.free()
	enemy.free()
	Settings.reset_to_defaults()


func test_aim_assist_bends_toward_the_enemy_nearest_the_aim() -> void:
	var targets: Array[Vector2] = [Vector2(100, 15), Vector2(0, 100), Vector2(1000, 0)]
	var bent := AimAssist.bend(Vector2.RIGHT, Vector2.ZERO, targets, "strong")
	assert_true(bent.is_equal_approx(Vector2(100, 15).normalized()), "strong snaps onto the target in the cone")
	var light := AimAssist.bend(Vector2.RIGHT, Vector2.ZERO, targets, "light")
	assert_true(light.angle() > 0.0 and light.angle() < Vector2(100, 15).angle(), "light only nudges")
	assert_eq(AimAssist.bend(Vector2.RIGHT, Vector2.ZERO, targets, "off"), Vector2.RIGHT)
	var far: Array[Vector2] = [Vector2(1000, 0), Vector2(50, 60)]
	assert_eq(AimAssist.bend(Vector2.RIGHT, Vector2.ZERO, far, "strong"), Vector2.RIGHT, "out of range or cone: untouched")
