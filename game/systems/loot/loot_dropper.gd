class_name LootDropper
extends Node
## Rolls drops when enemies die (listens to the event bus; enemies know nothing about loot).

const HEALTH_ORB_AMOUNT := 20

var world: Node2D


func _ready() -> void:
	EventBus.entity_died.connect(_on_entity_died)


func _on_entity_died(entity: Node, _killer: Node) -> void:
	var enemy := entity as EnemyBase
	if enemy == null or enemy.definition == null or world == null:
		return
	var rng := Rng.stream(&"loot")
	var def := enemy.definition
	var pos := enemy.global_position
	for i in rng.randi_range(def.gold_min, def.gold_max):
		world.add_child.call_deferred(Pickup.new().setup(Pickup.GOLD, 1, pos, rng))
	if rng.randf() < def.health_orb_chance:
		world.add_child.call_deferred(Pickup.new().setup(Pickup.HEALTH, HEALTH_ORB_AMOUNT, pos, rng))
