class_name EnemyDefinition
extends Resource
## Data for one enemy type. Behavior lives in the enemy script; numbers live here.

@export var id: StringName = &""
@export var display_name: String = ""
@export var color: Color = Color.WHITE
@export var body_radius: float = 6.0

@export_group("Stats")
@export var max_health: float = 30.0
@export var move_speed: float = 60.0
@export var armor: float = 0.0

@export_group("Attack")
@export var damage: float = 10.0
@export var knockback: float = 100.0
@export var aggro_radius: float = 120.0
@export var attack_range: float = 30.0
@export var telegraph_time: float = 0.5
@export var attack_time: float = 0.2
@export var recover_time: float = 0.6
@export var attack_cooldown: float = 0.5

@export_group("Drops")
@export var gold_min: int = 1
@export var gold_max: int = 2
@export_range(0.0, 1.0) var health_orb_chance: float = 0.1


func to_stats() -> Dictionary:
	return {
		StatBlock.MAX_HEALTH: max_health,
		StatBlock.MOVE_SPEED: move_speed,
		StatBlock.ARMOR: armor,
	}
