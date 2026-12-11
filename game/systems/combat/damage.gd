class_name Damage
## Pure damage math (unit tested). No scene or autoload access.

const ARMOR_CONSTANT := 100.0
## Super effective / resisted hits (GAME_DESIGN §12): damage type -> enemy creature type -> multiplier.
## Anything not listed is 1. Fire cooks the dead and boils ooze but bounces off machinery; blunt cracks
## constructs and bones but splashes through ooze; arcane shorts out constructs and the dead shrug it off.
const SUPER := 1.5
const RESISTED := 0.5
## Damage types armour can resist (StatBlock resist_*), and the most any resistance takes off.
const RESIST_STATS := {&"fire": &"resist_fire", &"arcane": &"resist_arcane", &"acid": &"resist_acid"}
const RESIST_CAP := 0.75
const TYPE_CHART := {
	&"fire": {&"undead": SUPER, &"ooze": SUPER, &"construct": RESISTED},
	&"blunt": {&"construct": SUPER, &"undead": SUPER, &"ooze": RESISTED},
	&"arcane": {&"construct": SUPER, &"undead": RESISTED},
}


## How well a damage type works on a creature type (1 = normal; empty creature type = 1).
static func effectiveness(damage_type: StringName, creature_type: StringName) -> float:
	var row: Dictionary = TYPE_CHART.get(damage_type, {})
	return float(row.get(creature_type, 1.0))


## Damage types that are super effective (mult > 1) or resisted (mult < 1) against a creature type.
static func types_against(creature_type: StringName, super_effective: bool) -> Array[StringName]:
	var out: Array[StringName] = []
	for dt: StringName in TYPE_CHART:
		var m := effectiveness(dt, creature_type)
		if (m > 1.0 and super_effective) or (m < 1.0 and not super_effective):
			out.append(dt)
	return out


## The resistance stat for a damage type (&"" when nothing resists it, e.g. physical).
static func resist_stat(damage_type: StringName) -> StringName:
	return RESIST_STATS.get(damage_type, &"")


## A resistance (0..RESIST_CAP) takes that fraction off; negative resistance isn't a thing yet.
static func resist(amount: float, resistance: float) -> float:
	return amount * (1.0 - clampf(resistance, 0.0, RESIST_CAP))


## Armor reduces damage with diminishing returns: 100 armor halves damage.
static func mitigate(amount: float, armor: float) -> float:
	if armor <= 0.0:
		return amount
	return amount * ARMOR_CONSTANT / (ARMOR_CONSTANT + armor)


## crit_roll is a uniform value in [0, 1) supplied by the caller so this stays deterministic.
## ambush: the target hasn't noticed anyone, so spec.ambush_multiplier applies. creature_type: the
## target's EnemyDefinition.creature_type (empty for players), for TYPE_CHART.
## resistance: the target's resist stat for spec.damage_type (players' armour; Damage.resist).
static func resolve(spec: DamageSpec, armor: float, crit_roll: float, ambush: bool = false, creature_type: StringName = &"",
		resistance: float = 0.0) -> DamageResult:
	var result := DamageResult.new()
	result.damage_type = spec.damage_type
	result.effectiveness = effectiveness(spec.damage_type, creature_type)
	if spec.amount <= 0.0:
		return result
	result.is_crit = crit_roll < spec.crit_chance
	result.is_ambush = ambush and spec.ambush_multiplier > 1.0
	var raw := spec.amount * (spec.crit_multiplier if result.is_crit else 1.0)
	if result.is_ambush:
		raw *= spec.ambush_multiplier
	raw *= result.effectiveness
	result.amount = maxi(1, roundi(resist(mitigate(raw, armor), resistance)))
	return result
