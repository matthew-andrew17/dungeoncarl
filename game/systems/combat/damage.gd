class_name Damage
## Pure damage math (unit tested). No scene or autoload access.

const ARMOR_CONSTANT := 100.0


## Armor reduces damage with diminishing returns: 100 armor halves damage.
static func mitigate(amount: float, armor: float) -> float:
	if armor <= 0.0:
		return amount
	return amount * ARMOR_CONSTANT / (ARMOR_CONSTANT + armor)


## crit_roll is a uniform value in [0, 1) supplied by the caller so this stays deterministic.
## ambush: the target hasn't noticed anyone, so spec.ambush_multiplier applies.
static func resolve(spec: DamageSpec, armor: float, crit_roll: float, ambush: bool = false) -> DamageResult:
	var result := DamageResult.new()
	result.damage_type = spec.damage_type
	if spec.amount <= 0.0:
		return result
	result.is_crit = crit_roll < spec.crit_chance
	result.is_ambush = ambush and spec.ambush_multiplier > 1.0
	var raw := spec.amount * (spec.crit_multiplier if result.is_crit else 1.0)
	if result.is_ambush:
		raw *= spec.ambush_multiplier
	result.amount = maxi(1, roundi(mitigate(raw, armor)))
	return result
