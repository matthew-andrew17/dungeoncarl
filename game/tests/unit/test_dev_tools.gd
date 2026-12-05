extends TestCase
## Dev tools: god mode only shields contestants, and the level jump lands exactly on the level asked for.


func test_god_mode_blocks_damage_to_contestants_only() -> void:
	var was := DevTools.god_mode
	var player := HealthComponent.new()
	player.player = true
	var enemy := HealthComponent.new()
	var hit := DamageResult.new()
	hit.amount = 10
	DevTools.god_mode = true
	assert_false(player.apply_damage(hit), "contestant ignores the hit")
	assert_eq(player.current, player.max_health)
	assert_true(enemy.apply_damage(hit), "monsters still get hurt")
	DevTools.god_mode = false
	assert_true(player.apply_damage(hit), "off again: mortal")
	DevTools.god_mode = was
	player.free()
	enemy.free()


func test_xp_to_level_reaches_the_target_level_exactly() -> void:
	var xp := Experience.new(PlayerCharacter.LEVEL_CURVE, 37)
	for target in [2, 5, 9]:
		xp.add(DevTools.xp_to_level(xp, target))
		assert_eq(xp.level, target)
	assert_eq(DevTools.xp_to_level(xp, 3), 0, "never negative when already past it")
	assert_eq(DevTools.xp_to_level(xp, 999) >= 0, true)
