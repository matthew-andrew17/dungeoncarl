class_name LevelCurve
extends Resource
## XP needed per level and the flat stat growth each level grants (GAME_DESIGN §4 "Experience & levels").
## Pure data plus maths, so Experience and the tests can use it without a scene.

const SOURCE := &"level"

@export var id: StringName = &"contestant"
## XP from level 1 to level 2; each later level costs `growth` times the previous one.
@export var first_level_xp: int = 22
@export var growth: float = 1.45
@export var max_level: int = 30

@export_group("Growth per level")
@export var health_per_level: float = 8.0
## "Increased" damage per level (0.04 = +4% per level, additive).
@export var damage_per_level: float = 0.04
## Fraction of max health restored on level-up (a small reward, not a full heal).
@export_range(0.0, 1.0) var heal_on_level: float = 0.25


## XP needed to go from `level` to `level + 1` (0 at the level cap).
func xp_to_next(level: int) -> int:
	if level >= max_level:
		return 0
	return maxi(1, roundi(first_level_xp * pow(growth, level - 1)))


## Total XP needed to reach `level` from level 1.
func total_for(level: int) -> int:
	var total := 0
	for l in range(1, mini(level, max_level)):
		total += xp_to_next(l)
	return total


func modifiers(level: int) -> Array[Modifier]:
	var gained := float(clampi(level, 1, max_level) - 1)
	var out: Array[Modifier] = []
	if gained > 0.0:
		out.append(Modifier.new(StatBlock.MAX_HEALTH, Modifier.Kind.FLAT, health_per_level * gained, SOURCE))
		out.append(Modifier.new(StatBlock.DAMAGE, Modifier.Kind.INCREASED, damage_per_level * gained, SOURCE))
	return out


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	var who := String(id) if id != &"" else resource_path
	if first_level_xp < 1:
		errors.append("%s: first_level_xp must be at least 1" % who)
	if growth < 1.0:
		errors.append("%s: growth %.2f must be >= 1 (the curve must not get cheaper)" % [who, growth])
	if max_level < 2:
		errors.append("%s: max_level must be at least 2" % who)
	if health_per_level < 0.0 or damage_per_level < 0.0:
		errors.append("%s: per-level growth can't be negative" % who)
	return errors
