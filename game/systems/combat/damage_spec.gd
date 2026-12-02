class_name DamageSpec
extends RefCounted
## What an attack wants to do, before the target's defenses are applied.

var amount: float = 0.0
var damage_type: StringName = &"physical"
var crit_chance: float = 0.0
var crit_multiplier: float = 1.5
var knockback: float = 0.0
var hitstop: float = 0.0
var shake: float = 0.0
## Damage multiplier against targets that haven't noticed anyone yet (sneak attacks); 1 = none.
var ambush_multiplier: float = 1.0
## Status effects applied on hit (Actor.apply_status keys: burn_dps/burn_time, slow/slow_time, root_time).
var status: Dictionary = {}
## Attacker credited for the hit (may be freed later; check with is_instance_valid).
var source: Node = null


func _init(p_amount: float = 0.0, p_knockback: float = 0.0) -> void:
	amount = p_amount
	knockback = p_knockback
