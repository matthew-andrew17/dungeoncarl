class_name ClassDefinition
extends Resource
## A class kit (GAME_DESIGN §4 "Classes"): a starting weapon and skill, signature attacks, a dodge,
## a pool of skills the level-up offers draw from (a small tree via SkillDefinition.requires),
## attribute bonuses and per-level growth. Chosen at the Casting Call. The weapon decides the basic
## attack (a Fighter with a bow shoots arrows); the class adds its signature version for its families.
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
## Slotted on taking the class; may be empty (the unclassed contestant starts with just a chair).
@export var starting_skill: StringName = &""
## Item base worn on taking the class (a plain Common copy), so every class looks and hits different.
@export var starting_weapon: StringName = &""
## Class skills the level-up offers can teach (generic skills are open to everyone).
@export var skill_pool: Array[StringName] = []
## Item families this class prefers: smart loot leans toward them and weapons of these families
## get the affinity bonus.
@export var weapon_families: Array[StringName] = []
## Weapon family -> basic attack skill that replaces the weapon's own attack for this class (the
## Hunter's drawn bow shot, the Pyromancer's fire bolt).
@export var signature_attacks: Dictionary = {}
## The dodge button's skill (category "movement"); ranked by level-up cards like any skill.
@export var dodge_skill: StringName = &"dodge_roll"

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

@export_group("Retirement")
## Unused since retirees are hired at Help Wanted signs (Profile.hire); kept so older data loads.
@export var retire_facility: StringName = &"merch_store"
## The class's Guild Hall, met as a safe room on floors from the Casting Call on. It opens once a
## contestant of this class has retired (their stars set its tier); its coach sells skill ranks for gold.
@export var guild_name: String = ""
## The coach's greeting (their own voice: a retiree, not the System AI).
@export var guild_line: String = ""
## The finisher's style at full hype (FINISHERS; drawn by the Finisher effect) and the name the show gives it.
const FINISHERS: Array[StringName] = [&"confetti", &"slam", &"arrow_rain", &"fireworks"]
@export var finisher: StringName = &"confetti"
@export var finisher_name: String = "Season Finale"

@export_group("Look")
@export var accent: Color = Color.WHITE


func attribute_bonus(stat: StringName) -> int:
	return int(get(String(stat)))


## The signature attack this class uses with a weapon family (&"" = the weapon's own attack).
func signature_for(family: StringName) -> StringName:
	for f: Variant in signature_attacks:
		if String(f) == String(family):
			return StringName(str(signature_attacks[f]))
	return &""


## The attack the class starts with (its starting weapon, signature version if it has one).
func starting_attack(item_bases: Dictionary) -> StringName:
	var base := item_bases.get(starting_weapon) as ItemBaseDefinition
	if base == null:
		return GameContent.UNARMED
	var sig := signature_for(base.family)
	return sig if sig != &"" else base.basic_attack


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
	if selectable and (guild_name.strip_edges() == "" or guild_line.strip_edges() == ""):
		errors.append("%s: a selectable class needs a guild_name and guild_line" % who)
	if not FINISHERS.has(finisher) or finisher_name.strip_edges() == "":
		errors.append("%s: finisher '%s' is not one of %s (and needs a finisher_name)" % [who, finisher, FINISHERS])
	for family: Variant in signature_attacks:
		var sig := skills.get(StringName(str(signature_attacks[family]))) as SkillDefinition
		if sig == null or not sig.basic:
			errors.append("%s: signature attack '%s' is not a basic attack skill" % [who, signature_attacks[family]])
		if not weapon_families.has(StringName(str(family))):
			errors.append("%s: signature attack family '%s' isn't one of weapon_families" % [who, family])
	var dodge := skills.get(dodge_skill) as SkillDefinition
	if dodge == null or not dodge.is_movement():
		errors.append("%s: dodge_skill '%s' is not a movement skill" % [who, dodge_skill])
	var start := skills.get(starting_skill) as SkillDefinition
	if starting_skill != &"" and start == null:
		errors.append("%s: starting_skill '%s' is not a known skill" % [who, starting_skill])
	elif start and start.basic:
		errors.append("%s: starting_skill '%s' can't be a basic attack" % [who, starting_skill])
	for s in skill_pool:
		var def := skills.get(s) as SkillDefinition
		if def == null:
			errors.append("%s: skill_pool has unknown skill '%s'" % [who, s])
		elif def.basic or def.generic or def.is_movement():
			errors.append("%s: skill_pool '%s' must be a class skill (not basic, generic or movement)" % [who, s])
		elif def.requires != &"" and def.requires != starting_skill and not skill_pool.has(def.requires):
			errors.append("%s: skill_pool '%s' requires '%s', which this class can't learn" % [who, s, def.requires])
	var growth_total := 0.0
	for stat in Attributes.ALL:
		growth_total += growth(stat)
		if attribute_bonus(stat) < 0 or growth(stat) < 0.0:
			errors.append("%s: attribute bonuses and growth can't be negative" % who)
	if growth_total < 0.3 or growth_total > 2.0:
		errors.append("%s: total growth %.2f per level is outside 0.3..2" % [who, growth_total])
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
