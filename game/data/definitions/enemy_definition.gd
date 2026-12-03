class_name EnemyDefinition
extends Resource
## Data for one enemy type. Behavior lives in the enemy script; numbers live here.

@export var id: StringName = &""
@export var display_name: String = ""
## Bestiary / target-frame blurb, written in the System AI's voice.
@export_multiline var description: String = ""
## Which AI script drives this enemy ("grunt" melee lunger, "spitter" ranged lobber). See EnemyFactory.
@export var behavior: StringName = &"grunt"

## Behaviours EnemyFactory can build. Kept here (not in the factory) so pure-logic validators and
## tests can check data without loading scene scripts.
const KNOWN_BEHAVIORS: Array[StringName] = [&"grunt", &"spitter", &"boss", &"generator"]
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
## Chance to drop an item (bosses always drop LootDropper.BOSS_ITEMS).
@export_range(0.0, 1.0) var item_drop_chance: float = 0.06
## XP dropped as orbs on death (before the org's xp_mult).
@export var xp_value: int = 3

@export_group("Encounters")
## Points this enemy costs from a floor's encounter budget.
@export var budget_cost: int = 1


func to_stats() -> Dictionary:
	return {
		StatBlock.MAX_HEALTH: max_health,
		StatBlock.MOVE_SPEED: move_speed,
		StatBlock.ARMOR: armor,
	}


## Returns a list of data problems; empty means valid. Encodes the design rules: every attack is
## telegraphed (so it can be dodged on reaction) and an enemy can always notice what it can hit.
func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	var who := String(id) if id != &"" else resource_path
	if id == &"":
		errors.append("%s: missing id" % who)
	if display_name.strip_edges() == "" or description.strip_edges() == "":
		errors.append("%s: display_name and description are required (bestiary)" % who)
	if not KNOWN_BEHAVIORS.has(behavior):
		errors.append("%s: unknown behavior '%s' (known: %s)" % [who, behavior, KNOWN_BEHAVIORS])
	for field: String in ["max_health", "move_speed", "body_radius", "attack_range", "attack_time", "recover_time"]:
		if float(get(field)) <= 0.0:
			errors.append("%s: %s must be > 0" % [who, field])
	if telegraph_time < 0.25:
		errors.append("%s: telegraph_time %.2fs is too short to react to (min 0.25s)" % [who, telegraph_time])
	if damage < 0.0 or armor < 0.0 or attack_cooldown < 0.0:
		errors.append("%s: damage, armor and attack_cooldown can't be negative" % who)
	if aggro_radius < attack_range:
		errors.append("%s: aggro_radius %.0f is below attack_range %.0f" % [who, aggro_radius, attack_range])
	if gold_min < 0 or gold_min > gold_max:
		errors.append("%s: gold range %d..%d is invalid" % [who, gold_min, gold_max])
	if budget_cost < 1:
		errors.append("%s: budget_cost must be at least 1" % who)
	if xp_value < 0:
		errors.append("%s: xp_value can't be negative" % who)
	return errors
