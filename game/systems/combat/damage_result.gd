class_name DamageResult
extends RefCounted
## The outcome of a resolved hit.

var amount: int = 0
var is_crit: bool = false
## Landed on an unaware target with an ambush multiplier.
var is_ambush: bool = false
## The target hadn't noticed anyone when this landed (ambush multiplier or not).
var unaware: bool = false
var damage_type: StringName = &"physical"
## Damage.TYPE_CHART multiplier that applied (1.5 super effective, 0.5 resisted).
var effectiveness: float = 1.0
var knockback: Vector2 = Vector2.ZERO
var killed: bool = false
var position: Vector2 = Vector2.ZERO
