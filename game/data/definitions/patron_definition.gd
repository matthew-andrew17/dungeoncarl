class_name PatronDefinition
extends Resource
## A patron (GAME_DESIGN §4): a sponsor in the audience a contestant signs with at the Green Room.
## They watch for tagged moments they like (favour up) or hate (favour down); favour tiers grant
## cumulative powers (ModifierText lines) and a loot box each time a new tier is reached.
## Their lines are their own voice (they care about their brand, not you).

## Moments a patron can react to (PatronWatcher emits them; validate() checks likes/dislikes).
const TAGS: Array[StringName] = [&"kill_physical", &"kill_fire", &"kill_frost", &"kill_blast", &"kill_poison",
	&"crit_kill", &"ambush", &"trap_kill", &"leader_kill", &"flee_kill", &"ghoul_kill", &"low_hp_kill",
	&"potion", &"green_room", &"finisher", &"bailout", &"secret", &"boss_kill", &"item_bought", &"sneak_kill"]

@export var id: StringName = &""
@export var display_name: String = ""
## What they are famous for ("Celebrity Chef").
@export var title: String = ""
@export_multiline var description: String = ""
@export var color: Color = Color(1, 0.8, 0.4)
## Tag -> favour gained (likes) or lost (dislikes, positive numbers).
@export var likes: Dictionary = {}
@export var dislikes: Dictionary = {}
## Favour needed for tier 1, 2, 3...
@export var tier_thresholds: PackedInt32Array = PackedInt32Array([15, 40, 80])
## One ModifierText line per tier (cumulative: tier 2 has powers 1 and 2).
@export var tier_powers: PackedStringArray = PackedStringArray()
## Short plain-English text of each power (sponsor tab).
@export var tier_power_text: PackedStringArray = PackedStringArray()
@export var like_lines: PackedStringArray = PackedStringArray()
@export var dislike_lines: PackedStringArray = PackedStringArray()
@export var signed_line: String = ""


## Favour change for a moment (0 if they don't care).
func points_for(tag: StringName) -> int:
	return int(likes.get(tag, 0)) - int(dislikes.get(tag, 0))


func tier_for(favour: int) -> int:
	var t := 0
	for i in tier_thresholds.size():
		if favour >= tier_thresholds[i]:
			t = i + 1
	return t


## ModifierText lines active at a tier.
func powers_at(tier: int) -> PackedStringArray:
	return tier_powers.slice(0, clampi(tier, 0, tier_powers.size()))


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	var who := String(id) if id != &"" else resource_path
	if id == &"" or display_name.strip_edges() == "" or description.strip_edges() == "":
		errors.append("%s: id, display_name and description are required" % who)
	for table: Dictionary in [likes, dislikes]:
		for tag: Variant in table:
			if not TAGS.has(StringName(str(tag))):
				errors.append("%s: unknown tag '%s' (known: %s)" % [who, tag, TAGS])
			elif int(table[tag]) <= 0:
				errors.append("%s: favour for '%s' must be positive (dislikes subtract)" % [who, tag])
	if likes.is_empty() or dislikes.is_empty():
		errors.append("%s: a patron needs at least one like and one dislike" % who)
	if tier_powers.size() != tier_thresholds.size() or tier_power_text.size() != tier_thresholds.size():
		errors.append("%s: one power and power text per tier threshold" % who)
	for i in tier_thresholds.size():
		if tier_thresholds[i] <= (tier_thresholds[i - 1] if i > 0 else 0):
			errors.append("%s: tier thresholds must rise" % who)
	for p in tier_powers:
		if ModifierText.parse(p) == null:
			errors.append("%s: power '%s' is not valid ModifierText" % [who, p])
	if like_lines.is_empty() or dislike_lines.is_empty() or signed_line.strip_edges() == "":
		errors.append("%s: like_lines, dislike_lines and signed_line are required (their voice)" % who)
	return errors
