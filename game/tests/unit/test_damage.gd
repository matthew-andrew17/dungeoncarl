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


func test_type_chart_super_effective_and_resisted() -> void:
	var spec := DamageSpec.new(20.0)
	spec.damage_type = &"fire"
	var undead := Damage.resolve(spec, 0.0, 1.0, false, &"undead")
	assert_eq(undead.amount, 30, "fire is super effective on undead")
	assert_almost(undead.effectiveness, 1.5)
	var construct := Damage.resolve(spec, 0.0, 1.0, false, &"construct")
	assert_eq(construct.amount, 10, "constructs resist fire")
	var player := Damage.resolve(spec, 0.0, 1.0, false)
	assert_eq(player.amount, 20, "no creature type = normal damage")
	assert_almost(player.effectiveness, 1.0)
	spec.damage_type = &"physical"
	assert_almost(Damage.resolve(spec, 0.0, 1.0, false, &"undead").effectiveness, 1.0, 0.0001, "physical is neutral")


func test_every_creature_type_has_a_weakness_and_chart_keys_are_valid() -> void:
	for ct: StringName in EnemyDefinition.CREATURE_TYPES:
		if ct == &"flesh":
			continue
		assert_false(Damage.types_against(ct, true).is_empty(), "%s needs a weakness" % ct)
	for dt: StringName in Damage.TYPE_CHART:
		assert_true(EnemyDefinition.DAMAGE_TYPE_NAMES.has(dt), "chart damage type %s needs a name" % dt)
		for ct: StringName in Damage.TYPE_CHART[dt]:
			assert_true(EnemyDefinition.CREATURE_TYPES.has(ct), "chart creature type %s is unknown" % ct)


func test_blunt_tagged_skills_deal_blunt_damage() -> void:
	var hammer: SkillDefinition = load("res://data/skills/bludgeon.tres")
	assert_eq(hammer.damage_type_in({}), &"blunt")
	var sword: SkillDefinition = load("res://data/skills/sword_slash.tres")
	assert_eq(sword.damage_type_in({}), &"physical")
	assert_eq(sword.damage_type_in({"damage_type": "fire"}), &"fire")
	var undead: EnemyDefinition = load("res://data/enemies/rehired_intern.tres")
	assert_true(undead.type_text().begins_with("Undead."), undead.type_text())
	assert_true(undead.type_text().contains("blunt"), undead.type_text())


func test_resistance_cuts_only_its_own_damage_type_and_is_capped() -> void:
	var spec := DamageSpec.new(100.0)
	spec.crit_chance = 0.0
	spec.damage_type = &"fire"
	var stats := StatBlock.new()
	stats.set_base(StatBlock.RESIST_FIRE, 0.25)
	var resisted := Damage.resolve(spec, 0.0, 0.5, false, &"", stats.get_value(Damage.resist_stat(spec.damage_type)))
	assert_eq(resisted.amount, 75)
	spec.damage_type = &"physical"
	assert_eq(Damage.resist_stat(spec.damage_type), &"", "nothing resists physical")
	assert_eq(Damage.resist(100.0, 2.0), 25.0, "resistance caps at RESIST_CAP")
	assert_eq(Damage.resolve(spec, 0.0, 0.5, false, &"", 0.99).amount, 25)