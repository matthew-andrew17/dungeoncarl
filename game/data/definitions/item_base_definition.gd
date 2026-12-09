class_name ItemBaseDefinition
extends Resource
## An item base ("Rusty Longsword", "Hi-Vis Vest"): the slot, family and implicit modifiers every
## copy has. Rarity adds random affixes on top (LootRoller). Text is the System AI's.

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var slot: StringName = &"weapon"
## Weapon family (sword, staff, bow, blunt...) or armor family; smart loot and class affinity use it.
@export var family: StringName = &""
## The class kits this item belongs to (by class id): smart loot and the shop's gear stock lean
## toward them for a contestant playing that class. Empty = generic.
@export var class_affinity: Array[StringName] = []
## ModifierText strings every copy has.
@export var implicits: PackedStringArray = []
## Weapons: how fast the basic attack swings or shoots (x1.0 normal; the ATTACK_SPEED stat multiplies it).
@export_range(0.5, 1.6, 0.05) var attack_speed: float = 1.0
## Weapons: the basic attack (a SkillDefinition marked basic) this weapon performs for anyone who
## wields it. Classes can swap in a signature attack for a family (ClassDefinition.signature_attacks).
@export var basic_attack: StringName = &""
## Doesn't drop above shallower depths than this.
@export var min_depth: int = 1
## False for kit-only bases (class starting weapons nobody should find twice).
@export var drops: bool = true
@export var color: Color = Color.WHITE


## skills (id -> SkillDefinition) also checks basic_attack when given.
func validate(skills: Dictionary = {}) -> PackedStringArray:
	var errors := PackedStringArray()
	var who := String(id) if id != &"" else resource_path
	if id == &"" or display_name.strip_edges() == "" or description.strip_edges() == "":
		errors.append("%s: id, display_name and description are required" % who)
	if not Item.SLOTS.has(slot):
		errors.append("%s: unknown slot '%s' (known: %s)" % [who, slot, Item.SLOTS])
	if family == &"":
		errors.append("%s: family is required" % who)
	if implicits.is_empty():
		errors.append("%s: needs at least one implicit modifier" % who)
	for bad in ModifierText.invalid(implicits):
		errors.append("%s: bad implicit '%s'" % [who, bad])
	if slot == &"weapon" and (attack_speed < 0.5 or attack_speed > 1.6):
		errors.append("%s: attack_speed must be 0.5-1.6" % who)
	if slot != &"weapon" and not is_equal_approx(attack_speed, 1.0):
		errors.append("%s: only weapons have an attack_speed" % who)
	if slot == &"weapon" and not skills.is_empty():
		var basic := skills.get(basic_attack) as SkillDefinition
		if basic == null or not basic.basic:
			errors.append("%s: basic_attack '%s' is not a basic attack skill" % [who, basic_attack])
		elif basic.params.has("charge_time") or not basic.breakpoints.is_empty() or basic.mana_cost > 0.0:
			# Anything past a plain swing or shot (charging, rank breakpoints) is a class signature or an earned skill.
			errors.append("%s: basic_attack '%s' must be plain (no charge_time, breakpoints or mana_cost)" % [who, basic_attack])
	if slot != &"weapon" and basic_attack != &"":
		errors.append("%s: only weapons have a basic_attack" % who)
	if min_depth < 1:
		errors.append("%s: min_depth must be at least 1" % who)
	return errors
