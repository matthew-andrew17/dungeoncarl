extends TestCase


func test_armor_mitigation_has_diminishing_returns() -> void:
	assert_almost(Damage.mitigate(100.0, 0.0), 100.0)
	assert_almost(Damage.mitigate(100.0, 100.0), 50.0)
	assert_almost(Damage.mitigate(100.0, 300.0), 25.0)


func test_crit_applies_when_roll_below_chance() -> void:
	var spec := DamageSpec.new(10.0)
	spec.crit_chance = 0.25
	spec.crit_multiplier = 2.0
	var crit := Damage.resolve(spec, 0.0, 0.1)
	assert_true(crit.is_crit)
	assert_eq(crit.amount, 20)
	var normal := Damage.resolve(spec, 0.0, 0.25)
	assert_false(normal.is_crit, "roll equal to chance is not a crit")
	assert_eq(normal.amount, 10)


func test_ambush_multiplier_applies_only_to_unaware_targets() -> void:
	var spec := DamageSpec.new(10.0)
	spec.ambush_multiplier = 2.5
	var ambush := Damage.resolve(spec, 0.0, 0.99, true)
	assert_true(ambush.is_ambush)
	assert_eq(ambush.amount, 25)
	var aware := Damage.resolve(spec, 0.0, 0.99, false)
	assert_false(aware.is_ambush)
	assert_eq(aware.amount, 10)
	var no_bonus := Damage.resolve(DamageSpec.new(10.0), 0.0, 0.99, true)
	assert_false(no_bonus.is_ambush, "attacks without an ambush multiplier never count as ambushes")


func test_damage_is_at_least_one_after_mitigation() -> void:
	var result := Damage.resolve(DamageSpec.new(1.0), 10000.0, 0.99)
	assert_eq(result.amount, 1)


func test_zero_damage_spec_deals_nothing() -> void:
	var result := Damage.resolve(DamageSpec.new(0.0, 100.0), 0.0, 0.0)
	assert_eq(result.amount, 0)
	assert_false(result.is_crit)


func test_health_component_grace_blocks_followup_hits() -> void:
	var health := HealthComponent.new()
	health.set_max(30, true)
	health.grace_period = 0.5
	var hit := DamageResult.new()
	hit.amount = 10
	assert_true(health.apply_damage(hit))
	assert_false(health.apply_damage(hit), "second hit during grace is ignored")
	assert_eq(health.current, 20)
	health.free()


func test_health_component_death_and_revive() -> void:
	var health := HealthComponent.new()
	health.set_max(10, true)
	var hit := DamageResult.new()
	hit.amount = 25
	assert_true(health.apply_damage(hit))
	assert_true(hit.killed)
	assert_eq(health.current, 0)
	assert_false(health.is_alive())
	health.revive()
	assert_eq(health.current, 10)
	health.free()
