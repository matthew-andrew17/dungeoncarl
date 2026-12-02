class_name CharacterDefinition
extends Resource
## Base stats every contestant starts from. Races and classes add modifiers on top (CharacterBuild).

@export var id: StringName = &"contestant"
@export var display_name: String = "Contestant"
@export var max_health: float = 100.0
@export var move_speed: float = 110.0
@export var armor: float = 0.0
@export var damage: float = 1.0
@export var crit_chance: float = 0.05
@export var crit_multiplier: float = 1.75
@export var max_mana: float = 30.0
@export var mana_regen: float = 1.0


func to_stats() -> Dictionary:
	return {
		StatBlock.MAX_HEALTH: max_health,
		StatBlock.MOVE_SPEED: move_speed,
		StatBlock.ARMOR: armor,
		StatBlock.DAMAGE: damage,
		StatBlock.CRIT_CHANCE: crit_chance,
		StatBlock.CRIT_MULTIPLIER: crit_multiplier,
		StatBlock.MAX_MANA: max_mana,
		StatBlock.MANA_REGEN: mana_regen,
		StatBlock.ATTACK_SPEED: 1.0,
		StatBlock.GOLD_FIND: 1.0,
		StatBlock.COOLDOWN_RATE: 1.0,
		StatBlock.MIGHT: Attributes.BASELINE,
		StatBlock.AGILITY: Attributes.BASELINE,
		StatBlock.INTELLECT: Attributes.BASELINE,
		StatBlock.VITALITY: Attributes.BASELINE,
		StatBlock.CHARISMA: Attributes.BASELINE,
	}
