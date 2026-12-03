class_name EnemyLevel
extends RefCounted
## Enemy levels (pure; unit tested). Every floor pack rolls a level around the floor's depth, so the
## same enemy type comes in weaker and tougher packs. The org's difficulty ramp scales health and
## damage by level (OrgDefinition.enemy_health_scale), and XP follows the gap to the floor: a pack
## above the floor pays more, one below pays less, and the average stays where the curve expects it.

## Level offsets from the depth, picked evenly (so mostly the floor's own level).
const SPREAD: Array[int] = [-1, 0, 0, 1]
## XP change per level above (or below) the floor.
const XP_PER_LEVEL := 0.25


## Deterministic pack level from any integer roll (a hash of seed and pack id).
static func roll(depth: int, value: int) -> int:
	return maxi(1, depth + SPREAD[absi(value) % SPREAD.size()])


static func xp_mult(level_gap: int) -> float:
	return maxf(0.25, 1.0 + XP_PER_LEVEL * level_gap)


## Name-tag colour: hotter for packs above the floor, greyed for packs below it.
static func tag_color(level_gap: int) -> Color:
	if level_gap > 0:
		return Color(1.0, 0.55, 0.35)
	if level_gap < 0:
		return Color(0.7, 0.72, 0.75)
	return Color(1.0, 0.85, 0.75)
