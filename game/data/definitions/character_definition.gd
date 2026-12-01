class_name CharacterDefinition
extends Resource
## Base stats for a playable character archetype (races/classes extend this in M3).

@export var id: StringName = &"contestant"
@export var display_name: String = "Contestant"
@export var max_health: float = 100.0
@export var move_speed: float = 110.0
@export var armor: float = 0.0
@export var damage: float = 1.0
@export var crit_chance: float = 0.05
@export var crit_multiplier: float = 1.75


func to_stats() -> Dictionary:
	return {
		StatBlock.MAX_HEALTH: max_health,
		StatBlock.MOVE_SPEED: move_speed,
		StatBlock.ARMOR: armor,
		StatBlock.DAMAGE: damage,
		StatBlock.CRIT_CHANCE: crit_chance,
		StatBlock.CRIT_MULTIPLIER: crit_multiplier,
	}
