class_name AffixDefinition
extends Resource
## A random item modifier. Prefixes and suffixes also name the item ("Sturdy Hi-Vis Vest of the Gym").

@export var id: StringName = &""
@export var prefix: bool = true
## Name fragment: an adjective for prefixes ("Sturdy"), "of ..." for suffixes.
@export var label: String = ""
@export var stat: StringName = &"armor"
## INCREASED (+N%) instead of FLAT.
@export var percent: bool = false
## Roll range at depth 1, plus per_depth for each floor deeper.
@export var min_value: float = 1.0
@export var max_value: float = 3.0
@export var per_depth: float = 0.0
## Slots it can roll on; empty = any.
@export var slots: PackedStringArray = []
@export var weight: int = 10


func allows(slot: StringName) -> bool:
	return slots.is_empty() or slots.has(String(slot))


## The modifier text for a roll in 0..1 at a depth.
func roll_text(t: float, depth: int) -> String:
	var v := lerpf(min_value, max_value, clampf(t, 0.0, 1.0)) + per_depth * maxi(0, depth - 1)
	if percent:
		return "%s +%d%%" % [stat, maxi(1, roundi(v))]
	if absf(max_value) < 1.0:
		return "%s +%s" % [stat, String.num(v, 3)]
	return "%s +%d" % [stat, maxi(1, roundi(v))]


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	var who := String(id) if id != &"" else resource_path
	if id == &"" or label.strip_edges() == "":
		errors.append("%s: id and label are required" % who)
	if not prefix and not label.begins_with("of "):
		errors.append("%s: suffix labels start with 'of '" % who)
	if not ModifierText.is_known_stat(stat):
		errors.append("%s: unknown stat '%s'" % [who, stat])
	if min_value <= 0.0 or max_value < min_value or per_depth < 0.0:
		errors.append("%s: need 0 < min_value <= max_value and per_depth >= 0" % who)
	for s in slots:
		if not Item.SLOTS.has(StringName(s)):
			errors.append("%s: unknown slot '%s'" % [who, s])
	if weight < 1:
		errors.append("%s: weight must be at least 1" % who)
	if ModifierText.parse(roll_text(0.5, 1)) == null:
		errors.append("%s: rolls an unparseable modifier '%s'" % [who, roll_text(0.5, 1)])
	return errors
