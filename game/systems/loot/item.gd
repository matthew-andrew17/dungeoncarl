class_name Item
extends RefCounted
## One rolled item. Self-contained (the rolled modifier strings are stored, not re-derived), so a
## saved item keeps its stats even if the data is retuned later. Pure; unit tested.

const SLOTS: Array[StringName] = [&"weapon", &"head", &"body", &"hands", &"feet", &"ring", &"amulet"]
const SLOT_LABELS := {&"weapon": "Weapon", &"head": "Head", &"body": "Body", &"hands": "Hands",
	&"feet": "Feet", &"ring": "Ring", &"amulet": "Amulet"}
enum Rarity { COMMON, UNCOMMON, RARE, EPIC, LEGENDARY }
const RARITY_NAMES := ["Common", "Uncommon", "Rare", "Epic", "Legendary"]
const RARITY_COLORS: Array[Color] = [Color("c8c8c8"), Color("6fdc6f"), Color("5fa8ff"), Color("c77dff"), Color("ffb347")]
## Random affixes per rarity.
const AFFIX_COUNT := [0, 1, 2, 3, 5]

var base: StringName = &""
var slot: StringName = &"weapon"
var family: StringName = &""
var rarity: int = Rarity.COMMON
var name: String = ""
## ModifierText strings: implicits first, then affixes.
var mods: PackedStringArray = []
## Depth it dropped at (sell price, comparisons).
var item_level: int = 1


func modifiers(source: StringName) -> Array[Modifier]:
	return ModifierText.parse_all(mods, source)


func sell_value() -> int:
	return 3 + 2 * item_level + [0, 4, 10, 22, 45][clampi(rarity, 0, 4)]


func rarity_name() -> String:
	return RARITY_NAMES[clampi(rarity, 0, 4)]


func color() -> Color:
	return RARITY_COLORS[clampi(rarity, 0, 4)]


## Rough worth for auto-equip and comparisons: rarity first, then depth.
func score() -> float:
	return rarity * 10.0 + item_level * 2.0 + mods.size()


func describe_lines() -> PackedStringArray:
	var out := PackedStringArray()
	for t in mods:
		out.append(ModifierText.describe_text(t))
	return out


## What changes if this item replaces `other` (null = an empty slot): one Modifier per stat and kind
## whose total differs, gains and losses alike, in this item's mod order then the other's.
func compare_to(other: Item) -> Array[Modifier]:
	var totals := {}
	var order: Array[String] = []
	for pair: Array in [[modifiers(&""), 1.0], [other.modifiers(&"") if other else ([] as Array[Modifier]), -1.0]]:
		for m: Modifier in pair[0]:
			var key := "%s|%d" % [m.stat, m.kind]
			if not totals.has(key):
				totals[key] = Modifier.new(m.stat, m.kind, 0.0)
				order.append(key)
			(totals[key] as Modifier).value += m.value * float(pair[1])
	var out: Array[Modifier] = []
	for key in order:
		var m: Modifier = totals[key]
		if not is_zero_approx(m.value):
			out.append(m)
	return out


func to_dict() -> Dictionary:
	return {"base": String(base), "slot": String(slot), "family": String(family), "rarity": rarity,
		"name": name, "mods": Array(mods), "level": item_level}


static func from_dict(d: Dictionary) -> Item:
	var item := Item.new()
	item.base = StringName(str(d.get("base", "")))
	item.slot = StringName(str(d.get("slot", "weapon")))
	item.family = StringName(str(d.get("family", "")))
	item.rarity = clampi(int(d.get("rarity", 0)), 0, Rarity.LEGENDARY)
	item.name = str(d.get("name", "Unlabelled Thing"))
	item.mods = PackedStringArray(d.get("mods", []))
	item.item_level = maxi(1, int(d.get("level", 1)))
	return item
