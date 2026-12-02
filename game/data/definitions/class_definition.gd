class_name ClassDefinition
extends Resource
## A class kit (GAME_DESIGN §4 "Classes"): a basic attack, a starting skill, a pool of skills the
## level-up offers draw from, attribute bonuses and per-level growth. Chosen at the Casting Call.
## "contestant" is the unclassed kit everyone starts with (selectable = false).

@export var id: StringName = &""
@export var display_name: String = ""
## Position in pickers (lowest first).
@export var order: int = 0
@export_multiline var description: String = ""
## Shown on the Casting Call card.
@export var role_text: String = ""
@export var selectable: bool = true

@export_group("Kit")
@export var basic_attack: StringName = &""
## Slotted on taking the class; may be empty (the unclassed contestant starts with just a chair).
@export var starting_skill: StringName = &""
## Item base worn on taking the class (a plain Common copy), so every class looks and hits different.
@export var starting_weapon: StringName = &""
## Class skills the level-up offers can teach (generic skills are open to everyone).
@export var skill_pool: Array[StringName] = []
## Item families this class prefers: smart loot leans toward them and weapons of these families
## get the affinity bonus.
@export var weapon_families: Array[StringName] = []

@export_group("Attributes")
## Flat attribute bonus on choosing the class.
@export var might: int = 0
@export var agility: int = 0
@export var intellect: int = 0
@export var vitality: int = 0
@export var charisma: int = 0
## Attributes gained automatically per level after the first (fractions accumulate).
@export var might_growth: float = 0.0
@export var agility_growth: float = 0.0
@export var intellect_growth: float = 0.0
@export var vitality_growth: float = 0.0
@export var charisma_growth: float = 0.0

@export_group("Passives")
@export var modifiers: PackedStringArray = []

@export_group("Look")
@export var accent: Color = Color.WHITE


func attribute_bonus(stat: StringName) -> int:
	return int(get(String(stat)))


func growth(stat: StringName) -> float:
	return float(get(String(stat) + "_growth"))


## The attribute this class grows fastest in (weights attribute offer cards).
func main_attribute() -> StringName:
	var best := StatBlock.VITALITY
	var best_v := -1.0
	for stat in Attributes.ALL:
		var v := growth(stat) + attribute_bonus(stat) * 0.1
		if v > best_v:
			best_v = v
			best = stat
	return best


## item_bases (id -> ItemBaseDefinition) also checks starting_weapon when given.
func validate(skills: Dictionary, item_bases: Dictionary = {}) -> PackedStringArray:
	var errors := PackedStringArray()
	var who := String(id) if id != &"" else resource_path
	if id == &"" or display_name.strip_edges() == "" or description.strip_edges() == "" or role_text.strip_edges() == "":
		errors.append("%s: id, display_name, description and role_text are required" % who)
	var basic := skills.get(basic_attack) as SkillDefinition
	if basic == null:
		errors.append("%s: basic_attack '%s' is not a known skill" % [who, basic_attack])
	elif not basic.basic:
		errors.append("%s: basic_attack '%s' is not marked basic" % [who, basic_attack])
	var start := skills.get(starting_skill) as SkillDefinition
	if starting_skill != &"" and start == null:
		errors.append("%s: starting_skill '%s' is not a known skill" % [who, starting_skill])
	elif start and start.basic:
		errors.append("%s: starting_skill '%s' can't be a basic attack" % [who, starting_skill])
	for s in skill_pool:
		var def := skills.get(s) as SkillDefinition
		if def == null:
			errors.append("%s: skill_pool has unknown skill '%s'" % [who, s])
		elif def.basic or def.generic:
			errors.append("%s: skill_pool '%s' must be a class skill (not basic or generic)" % [who, s])
	var growth_total := 0.0
	for stat in Attributes.ALL:
		growth_total += growth(stat)
		if attribute_bonus(stat) < 0 or growth(stat) < 0.0:
			errors.append("%s: attribute bonuses and growth can't be negative" % who)
	if growth_total < 1.0 or growth_total > 3.0:
		errors.append("%s: total growth %.2f per level is outside 1..3" % [who, growth_total])
	for bad in ModifierText.invalid(modifiers):
		errors.append("%s: bad modifier '%s'" % [who, bad])
	if selectable and weapon_families.is_empty():
		errors.append("%s: selectable classes need weapon_families (smart loot)" % who)
	if not item_bases.is_empty():
		var weapon := item_bases.get(starting_weapon) as ItemBaseDefinition
		if weapon == null or weapon.slot != &"weapon":
			errors.append("%s: starting_weapon '%s' is not a weapon item base" % [who, starting_weapon])
		elif not weapon_families.has(weapon.family):
			errors.append("%s: starting_weapon '%s' isn't one of the class's weapon_families" % [who, starting_weapon])
	return errors
