class_name Attributes
extends RefCounted
## Turns the five attributes into derived stats (pure; unit tested). Every point above or below the
## baseline of 10 counts. Skill damage also scales with the skill's attribute; see `scaling`.

const SOURCE := &"attributes"
const BASELINE := 10.0
const ALL: Array[StringName] = [StatBlock.MIGHT, StatBlock.AGILITY, StatBlock.INTELLECT, StatBlock.VITALITY, StatBlock.CHARISMA]
const SHORT := {&"might": "MIG", &"agility": "AGI", &"intellect": "INT", &"vitality": "VIT", &"charisma": "CHA"}
## What a point does, shown on the character sheet. The System AI wrote these.
const BLURBS := {
	&"might": "+4% damage per point on Might skills (swings, throws, explosives). Lift with your back.",
	&"agility": "+0.5% crit and +2% attack speed per point; +4% damage on Agility skills. Bend, don't break. Or do.",
	&"intellect": "+5 max mana and +0.05 mana/s per point; +4% damage on Intellect skills. Rare in contestants.",
	&"vitality": "+6 max health per point. Being harder to kill is a personality, technically.",
	&"charisma": "2% off shop prices (max 30%) and +3% gold find per point. Sponsors love a face.",
}

## Per point above the baseline.
const SKILL_SCALING := 0.04
const AGILITY_CRIT := 0.005
const AGILITY_ATTACK_SPEED := 0.02
const INTELLECT_MANA := 5.0
const INTELLECT_REGEN := 0.05
const VITALITY_HEALTH := 6.0
const CHARISMA_DISCOUNT := 0.02
const CHARISMA_GOLD := 0.03
const MAX_DISCOUNT := 0.3
## Attack speed can't drop below this however low Agility goes.
const MIN_ATTACK_SPEED := 0.5


static func points(stats: StatBlock, attribute: StringName) -> float:
	return stats.get_value(attribute) - BASELINE


## The derived modifiers for the current attribute values. Attributes never modify each other, so
## this can't feed back into itself.
static func derive(stats: StatBlock) -> Array[Modifier]:
	var agi := points(stats, StatBlock.AGILITY)
	var intel := points(stats, StatBlock.INTELLECT)
	var cha := points(stats, StatBlock.CHARISMA)
	var out: Array[Modifier] = [
		Modifier.new(StatBlock.MAX_HEALTH, Modifier.Kind.FLAT, points(stats, StatBlock.VITALITY) * VITALITY_HEALTH),
		Modifier.new(StatBlock.CRIT_CHANCE, Modifier.Kind.FLAT, agi * AGILITY_CRIT),
		Modifier.new(StatBlock.ATTACK_SPEED, Modifier.Kind.FLAT, maxf(agi * AGILITY_ATTACK_SPEED, MIN_ATTACK_SPEED - 1.0)),
		Modifier.new(StatBlock.MAX_MANA, Modifier.Kind.FLAT, intel * INTELLECT_MANA),
		Modifier.new(StatBlock.MANA_REGEN, Modifier.Kind.FLAT, intel * INTELLECT_REGEN),
		Modifier.new(StatBlock.GOLD_FIND, Modifier.Kind.FLAT, cha * CHARISMA_GOLD),
		Modifier.new(StatBlock.SHOP_DISCOUNT, Modifier.Kind.FLAT, cha * CHARISMA_DISCOUNT),
	]
	return out


static func refresh(stats: StatBlock) -> void:
	stats.replace_source(SOURCE, derive(stats))


## Damage multiplier a skill gets from its scaling attribute (never below 0.25).
static func scaling(stats: StatBlock, attribute: StringName) -> float:
	if attribute == &"":
		return 1.0
	return maxf(0.25, 1.0 + SKILL_SCALING * points(stats, attribute))


## Multiplier on shop prices (Charisma, Goblin haggling and the like), clamped.
static func price_multiplier(stats: StatBlock) -> float:
	return 1.0 - clampf(stats.get_value(StatBlock.SHOP_DISCOUNT), -0.5, MAX_DISCOUNT)
