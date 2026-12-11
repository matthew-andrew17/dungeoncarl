class_name ModifierText
extends RefCounted
## Modifiers written as short strings so data files stay readable (pure; unit tested):
##   "armor +5"      FLAT +5
##   "damage +12%"   INCREASED +0.12
##   "move_speed x-20%"  MORE -0.20
## Races, classes, perks, item implicits and affixes all use this format.

const LABELS := {
	&"max_health": "max health", &"move_speed": "move speed", &"armor": "armor", &"damage": "damage",
	&"crit_chance": "crit chance", &"crit_multiplier": "crit damage", &"might": "Might", &"agility": "Agility",
	&"intellect": "Intellect", &"vitality": "Vitality", &"charisma": "Charisma", &"max_mana": "max mana",
	&"mana_regen": "mana/s", &"attack_speed": "attack speed", &"gold_find": "gold find",
	&"shop_discount": "shop discount", &"cooldown_rate": "cooldown recovery",
	&"resist_fire": "fire resistance", &"resist_arcane": "arcane resistance", &"resist_acid": "acid resistance",
}
## Stats whose FLAT values are fractions and read better as percentages.
const PERCENT_FLAT := [&"crit_chance", &"crit_multiplier", &"attack_speed", &"gold_find", &"shop_discount",
	&"cooldown_rate", &"damage", &"resist_fire", &"resist_arcane", &"resist_acid"]


static func is_known_stat(stat: StringName) -> bool:
	return LABELS.has(stat)


## Parses one modifier string; returns null if it's malformed or names an unknown stat.
static func parse(text: String, source: StringName = &"") -> Modifier:
	var parts := text.strip_edges().split(" ", false)
	if parts.size() != 2:
		return null
	var stat := StringName(parts[0])
	if not is_known_stat(stat):
		return null
	var amount := parts[1]
	var kind := Modifier.Kind.FLAT
	if amount.begins_with("x"):
		kind = Modifier.Kind.MORE
		amount = amount.substr(1)
	if amount.ends_with("%"):
		if kind == Modifier.Kind.FLAT:
			kind = Modifier.Kind.INCREASED
		amount = amount.trim_suffix("%")
	elif kind == Modifier.Kind.MORE:
		return null
	if not amount.is_valid_float():
		return null
	var value := amount.to_float()
	if kind != Modifier.Kind.FLAT:
		value /= 100.0
	return Modifier.new(stat, kind, value, source)


static func parse_all(texts: PackedStringArray, source: StringName = &"") -> Array[Modifier]:
	var out: Array[Modifier] = []
	for t in texts:
		var m := parse(t, source)
		if m:
			out.append(m)
	return out


## Returns the strings that don't parse (for validators).
static func invalid(texts: PackedStringArray) -> PackedStringArray:
	var bad := PackedStringArray()
	for t in texts:
		if parse(t) == null:
			bad.append(t)
	return bad


## Player-facing text, e.g. "+3 Might", "+12% damage", "20% less move speed".
static func describe(m: Modifier) -> String:
	var label: String = LABELS.get(m.stat, String(m.stat))
	match m.kind:
		Modifier.Kind.INCREASED:
			return "%s%d%% %s" % ["+" if m.value >= 0.0 else "", roundi(m.value * 100.0), label]
		Modifier.Kind.MORE:
			return "%d%% %s %s" % [absi(roundi(m.value * 100.0)), "more" if m.value >= 0.0 else "less", label]
	if PERCENT_FLAT.has(m.stat):
		return "%s%d%% %s" % ["+" if m.value >= 0.0 else "", roundi(m.value * 100.0), label]
	var shown := str(roundi(m.value)) if is_equal_approx(m.value, roundf(m.value)) else "%.1f" % m.value
	return "%s%s %s" % ["+" if m.value >= 0.0 else "", shown, label]


static func describe_text(text: String) -> String:
	var m := parse(text)
	return describe(m) if m else text
