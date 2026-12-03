class_name BalanceSim
extends RefCounted
## Paper DPS of each class kit versus enemy health per depth (pure; unit tested; `dev.gd balance`
## prints the table). Not a combat sim: it answers "is any kit wildly ahead or behind?" and "does
## time-to-kill stay in a sane band as depth rises?".

const CHARACTER: CharacterDefinition = preload("res://data/characters/contestant.tres")
const CURVE: LevelCurve = preload("res://data/progression/contestant_curve.tres")
## Share of a fight spent actually hitting things (walking, dodging and repositioning eat the rest).
const UPTIME := 0.6


## Rough player level on arrival at a depth (the season bot arrives at levels 1, 2, 3, 4, 5).
static func expected_level(depth: int) -> int:
	return [1, 1, 2, 3, 4, 5][clampi(depth, 0, 5)] + maxi(0, depth - 5)


static func stats_for(class_id: StringName, level: int, race_id: StringName = GameContent.DEFAULT_RACE) -> Dictionary:
	var build := CharacterBuild.create(race_id)
	if class_id != GameContent.UNCLASSED:
		build.set_class(class_id)
		# Level-up attribute points, all into the main attribute (what the bots do).
		build.train(build.class_def().main_attribute(), (level - 1) * CharacterBuild.STAT_POINTS_PER_LEVEL)
	var stats := StatBlock.new(CHARACTER.to_stats())
	stats.replace_source(LevelCurve.SOURCE, CURVE.modifiers(level))
	build.apply_to(stats, level)
	return {"stats": stats, "build": build}


## Hit damage before armor for a skill at a rank with these stats (crit averaged in).
static func hit_damage(def: SkillDefinition, rank: int, base_damage: float, stats: StatBlock) -> float:
	var crit := 1.0 + clampf(stats.get_value(StatBlock.CRIT_CHANCE), 0.0, 1.0) * (stats.get_value(StatBlock.CRIT_MULTIPLIER) - 1.0)
	return base_damage * def.damage_factor(rank) * stats.get_value(StatBlock.DAMAGE) * Attributes.scaling(stats, def.scaling) * crit


## weapon_speed: the equipped weapon's attack_speed (PlayerCharacter.basic_attack_speed does the same).
static func basic_dps(def: SkillDefinition, rank: int, stats: StatBlock, weapon_speed: float = 1.0) -> float:
	var speed := maxf(0.1, weapon_speed * stats.get_value(StatBlock.ATTACK_SPEED))
	var p := def.params_at(rank)
	match def.delivery:
		&"melee_combo":
			var total := 0.0
			var time := 0.0
			for step: Dictionary in p.combo:
				total += hit_damage(def, rank, float(step.damage), stats)
				time += (float(step.windup) + float(step.active) + float(step.recovery)) / speed
			return total / maxf(0.05, time)
		&"projectile":
			return hit_damage(def, rank, def.damage, stats) * float(p.get("count", 1)) / maxf(0.05, float(p.interval) / speed)
	return 0.0


## Sustained DPS of a slotted skill: limited by its cooldown and by mana regeneration.
static func skill_dps(def: SkillDefinition, rank: int, stats: StatBlock) -> float:
	var p := def.params_at(rank)
	var per_cast := hit_damage(def, rank, def.damage, stats) * float(p.get("count", 1))
	var casts := INF
	if def.cooldown > 0.0:
		casts = stats.get_value(StatBlock.COOLDOWN_RATE) / def.cooldown
	if def.mana_cost > 0.0:
		casts = minf(casts, stats.get_value(StatBlock.MANA_REGEN) / def.mana_cost)
	return 0.0 if casts == INF else per_cast * casts


static func kit_dps(class_id: StringName, level: int, race_id: StringName = GameContent.DEFAULT_RACE) -> float:
	var s := stats_for(class_id, level, race_id)
	var stats: StatBlock = s.stats
	var build: CharacterBuild = s.build
	var weapon := build.equipped(&"weapon")
	var speed := weapon.attack_speed if weapon else 1.0
	var basic := GameContent.skill(build.basic_attack())
	var dps := basic_dps(basic, 1, stats, speed)
	if basic.mana_cost > 0.0:
		# A mana-costing signature only keeps up as far as regeneration pays; the rest is the plain attack.
		var shots := maxf(0.1, speed * stats.get_value(StatBlock.ATTACK_SPEED)) / float(basic.params.interval)
		var paid := clampf(stats.get_value(StatBlock.MANA_REGEN) / (shots * basic.mana_cost), 0.0, 1.0)
		dps = dps * paid + basic_dps(GameContent.skill(build.plain_attack()), 1, stats, speed) * (1.0 - paid)
	for slot in build.slots:
		if slot != &"":
			dps += skill_dps(GameContent.skill(slot), build.rank(slot), stats)
	return dps * UPTIME


static func effective_health(enemy: EnemyDefinition, depth: int, org: OrgDefinition) -> float:
	return enemy.max_health * org.enemy_health_scale(depth) / (Damage.ARMOR_CONSTANT / (Damage.ARMOR_CONSTANT + enemy.armor))


static func time_to_kill(class_id: StringName, enemy: EnemyDefinition, depth: int, org: OrgDefinition) -> float:
	return effective_health(enemy, depth, org) / maxf(0.01, kit_dps(class_id, expected_level(depth)))


## Rows for the balance table: one per class per depth.
static func table(enemies: Array, org: OrgDefinition, depths: int) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var ids: Array[StringName] = [GameContent.UNCLASSED]
	for c: ClassDefinition in GameContent.selectable_classes():
		ids.append(c.id)
	for depth in range(1, depths + 1):
		for id in ids:
			var row := {"depth": depth, "class": String(id), "level": expected_level(depth),
				"dps": kit_dps(id, expected_level(depth))}
			for e: EnemyDefinition in enemies:
				row[String(e.id)] = time_to_kill(id, e, depth, org)
			rows.append(row)
	return rows
