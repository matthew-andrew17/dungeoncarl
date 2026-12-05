class_name RaceDefinition
extends Resource
## A playable species (GAME_DESIGN §4 "Races"): an attribute spread plus a passive or two.
## Picked on the title screen at the start of a season. Text is the System AI's.

@export var id: StringName = &""
@export var display_name: String = ""
## Position in pickers (lowest first).
@export var order: int = 0
@export_multiline var description: String = ""
## One-line summary of the passive for pickers.
@export var passive_text: String = ""

@export_group("Attributes")
@export var might: int = 10
@export var agility: int = 10
@export var intellect: int = 10
@export var vitality: int = 10
@export var charisma: int = 10

@export_group("Passives")
## ModifierText strings, e.g. "armor +4".
@export var modifiers: PackedStringArray = []
## Extra cards in every level-up offer (Humans are adaptable, allegedly).
@export var extra_offer_cards: int = 0
## Weapon item base the species starts a season with ("" = the unclassed folding chair). The Casting
## Call's class weapon replaces it later (the old one goes into the bag).
@export var starting_weapon: StringName = &""

@export_group("Look")
@export var skin_color: Color = Color("e8c39e")
## Drawn height multiplier (dwarves are short; goblins shorter).
@export var height: float = 1.0
## Drawn width multiplier (dwarves are built like filing cabinets).
@export var width: float = 1.0
@export var hair_color: Color = Color("7a4a2a")
## Ear shape drawn on the head: "" (hidden by hair) or "pointed".
@export var ears: StringName = &""
## A beard in the hair colour (front view).
@export var beard: bool = false

const EAR_SHAPES: Array[StringName] = [&"", &"pointed"]


func attribute(stat: StringName) -> int:
	return int(get(String(stat)))


## item_bases (id -> ItemBaseDefinition) also checks starting_weapon when given.
func validate(item_bases: Dictionary = {}) -> PackedStringArray:
	var errors := PackedStringArray()
	var who := String(id) if id != &"" else resource_path
	if id == &"" or display_name.strip_edges() == "" or description.strip_edges() == "" or passive_text.strip_edges() == "":
		errors.append("%s: id, display_name, description and passive_text are required" % who)
	var total := 0
	for stat in Attributes.ALL:
		var v := attribute(stat)
		total += v
		if v < 4 or v > 16:
			errors.append("%s: %s %d is outside 4..16" % [who, stat, v])
	# Races trade points around; none is strictly better (Human's edge is the extra card).
	if total != 50:
		errors.append("%s: attributes sum to %d (must be 50)" % [who, total])
	for bad in ModifierText.invalid(modifiers):
		errors.append("%s: bad modifier '%s'" % [who, bad])
	if extra_offer_cards < 0 or extra_offer_cards > 2:
		errors.append("%s: extra_offer_cards must be 0..2" % who)
	if height < 0.6 or height > 1.3:
		errors.append("%s: height %.2f is outside 0.6..1.3" % [who, height])
	if width < 0.8 or width > 1.3:
		errors.append("%s: width %.2f is outside 0.8..1.3" % [who, width])
	if not EAR_SHAPES.has(ears):
		errors.append("%s: ears '%s' is not one of %s" % [who, ears, EAR_SHAPES])
	if starting_weapon != &"" and not item_bases.is_empty():
		var base := item_bases.get(starting_weapon) as ItemBaseDefinition
		if base == null or base.slot != &"weapon":
			errors.append("%s: starting_weapon '%s' is not a weapon item base" % [who, starting_weapon])
	return errors
