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
## The System AI's appraisal, by rarity.
const APPRAISALS := [
	["Appraised value: sentimental, and only to you.", "Mass-produced in a facility I won't name. Rhymes with 'your fault'.",
		"It's an item. Technically. Legally. Barely.", "Previous owner: deceased. Cause: this, probably.",
		"Smells faintly of the last contestant's optimism."],
	["Slightly better than nothing, which is your usual benchmark.", "Someone enchanted this, lost interest, and left.",
		"A modest upgrade. Like you, but with ambition.", "It glows a little. Don't lick it."],
	["Rare! The viewers will assume you bought it.", "Genuinely useful. I've flagged it for review.",
		"Rare enough to be stolen from you in a later floor. Probably by me.", "This was meant for a better contestant. They died. Enjoy."],
	["Epic. My legal team has questions about how you got this.", "The sponsors want it back. I told them to wait; you won't be using it long.",
		"It hums. That's either magic or a recall notice."],
	["Legendary. I'm required by contract to sound impressed. Wow.", "One of a kind. I checked. I tried to delete the others; it didn't take.",
		"Do not die holding this. The paperwork is unbearable."],
]
## Who signed the appraisal: the System AI, from whichever department lost the coin toss.
const APPRAISAL_AUTHORS := [
	"The System AI, Appraisals Desk", "The System AI, Loss Prevention", "The System AI, Legal Department",
	"The System AI, Customer Disservice", "The System AI, Quality Assurance (pending)", "The System AI, Office of Mild Regret",
	"The System AI, Inventory Shrinkage Unit",
]

var base: StringName = &""
var slot: StringName = &"weapon"
var family: StringName = &""
var rarity: int = Rarity.COMMON
var name: String = ""
## ModifierText strings: implicits first, then affixes.
var mods: PackedStringArray = []
## Depth it dropped at (sell price, comparisons).
var item_level: int = 1
## Weapons: basic attack speed multiplier from the base (1.0 = normal).
var attack_speed: float = 1.0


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


## "Speed x0.85 (Slow)" for weapons, "" for everything else.
func speed_text() -> String:
	if slot != &"weapon":
		return ""
	var word := "Normal"
	if attack_speed <= 0.8:
		word = "Sluggish"
	elif attack_speed < 0.95:
		word = "Slow"
	elif attack_speed >= 1.25:
		word = "Frantic"
	elif attack_speed > 1.05:
		word = "Fast"
	return "Speed x%.2f (%s)" % [attack_speed, word]


## The base's System AI description ("" if the base is gone from the data).
func description() -> String:
	var def := GameContent.item_bases().get(base) as ItemBaseDefinition
	return def.description if def else ""


## A System AI one-liner on this particular copy: picked by rarity, stable for the same item.
func appraisal() -> String:
	var lines: Array = APPRAISALS[clampi(rarity, 0, 4)]
	return lines[absi(hash(name + "|".join(mods))) % lines.size()]


## The appraisal's signature, stable for the same item.
func appraisal_author() -> String:
	return APPRAISAL_AUTHORS[absi(hash("by|" + name + "|".join(mods))) % APPRAISAL_AUTHORS.size()]


## What a weapon's attack button does: "Attack: Sword (melee combo).", plus the class's signature
## version when klass has one for this family. "" for non-weapons.
func attack_text(klass: ClassDefinition = null) -> String:
	if slot != &"weapon":
		return ""
	var def := GameContent.item_bases().get(base) as ItemBaseDefinition
	var text := "Attack: %s." % Item.attack_label(GameContent.skill(def.basic_attack if def else &""))
	var sig := klass.signature_for(family) if klass else &""
	if sig != &"":
		text = "Attack: %s (%s signature)." % [Item.attack_label(GameContent.skill(sig)), klass.display_name]
	return text


## "Sword (melee combo)", "Shortbow (ranged shot, hold to draw)".
static func attack_label(skill: SkillDefinition) -> String:
	if skill == null:
		return "Fists (melee combo)"
	var kind: String = {&"melee_combo": "melee combo", &"projectile": "ranged shot"}.get(skill.delivery, String(skill.delivery))
	if skill.params.has("charge_time"):
		kind += ", hold to draw"
	return "%s (%s)" % [skill.display_name, kind]


## Item details: attack (weapons), speed and the base description, then the appraisal quote on its
## own line and its author on the next.
func flavor_text(klass: ClassDefinition = null) -> String:
	var bits := PackedStringArray()
	if attack_text(klass) != "":
		bits.append(attack_text(klass))
	if speed_text() != "":
		bits.append(speed_text() + ".")
	if description() != "":
		bits.append(description())
	bits = PackedStringArray([" ".join(bits)]) if not bits.is_empty() else PackedStringArray()
	bits.append("\"%s\"" % appraisal())
	bits.append("- %s" % appraisal_author())
	return "\n".join(bits)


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
		"name": name, "mods": Array(mods), "level": item_level, "speed": attack_speed}


static func from_dict(d: Dictionary) -> Item:
	var item := Item.new()
	item.base = StringName(str(d.get("base", "")))
	item.slot = StringName(str(d.get("slot", "weapon")))
	item.family = StringName(str(d.get("family", "")))
	item.rarity = clampi(int(d.get("rarity", 0)), 0, Rarity.LEGENDARY)
	item.name = str(d.get("name", "Unlabelled Thing"))
	item.mods = PackedStringArray(d.get("mods", []))
	item.item_level = maxi(1, int(d.get("level", 1)))
	var def := GameContent.item_bases().get(item.base) as ItemBaseDefinition
	item.attack_speed = float(d.get("speed", def.attack_speed if def else 1.0))
	return item
