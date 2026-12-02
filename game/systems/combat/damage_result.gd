class_name DamageResult
extends RefCounted
## The outcome of a resolved hit.

var amount: int = 0
var is_crit: bool = false
## Landed on an unaware target with an ambush multiplier.
var is_ambush: bool = false
var damage_type: StringName = &"physical"
var knockback: Vector2 = Vector2.ZERO
var killed: bool = false
var position: Vector2 = Vector2.ZERO
