class_name Experience
extends RefCounted
## One player's XP and level for the current run (pure logic; unit tested). Only the total is
## stored; the level is derived from the curve, so saves stay valid if the curve is retuned.

var curve: LevelCurve
var total: int = 0
var level: int = 1
## XP gathered inside the current level.
var into_level: int = 0


func _init(p_curve: LevelCurve, p_total: int = 0) -> void:
	curve = p_curve
	set_total(p_total)


func set_total(value: int) -> void:
	total = maxi(0, value)
	level = 1
	into_level = total
	while level < curve.max_level and into_level >= curve.xp_to_next(level):
		into_level -= curve.xp_to_next(level)
		level += 1


## Adds XP and returns how many levels were gained.
func add(amount: int) -> int:
	if amount <= 0:
		return 0
	var before := level
	set_total(total + amount)
	return level - before


## 0..1 progress toward the next level (1 at the cap).
func progress() -> float:
	var need := curve.xp_to_next(level)
	return 1.0 if need <= 0 else float(into_level) / float(need)


## Replaces the level modifiers on a stat block.
func apply_to(stats: StatBlock) -> void:
	stats.remove_modifiers_from(LevelCurve.SOURCE)
	for m in curve.modifiers(level):
		stats.add_modifier(m)
