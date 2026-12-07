class_name CombatEffects
extends Node
## Presentation-only reactions to combat events (damage numbers). Pure event-bus listener.

var effects_root: Node2D


func _ready() -> void:
	EventBus.damage_dealt.connect(_on_damage_dealt)


func _on_damage_dealt(target: Node, result: DamageResult, _source: Node) -> void:
	if effects_root == null:
		return
	var hurts_player := target is PlayerCharacter
	effects_root.add_child(DamageNumber.new().setup(result.position + Vector2(0, -16), result.amount, result.is_crit, hurts_player, result.effectiveness))
