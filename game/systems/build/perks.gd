class_name Perks
extends RefCounted
## Small passive upgrades offered on level-up cards. Each can be taken up to `max` times.
## Code table (like ShopCatalog): the numbers are tiny and the jokes are the System AI's.

const ALL: Array[Dictionary] = [
	{"id": "thick_skin", "name": "Thick Skin", "max": 3, "mods": ["armor +4"],
		"text": "+4 armor. Not toughness, exactly. More of a callus with ambition."},
	{"id": "cardio", "name": "Mandatory Cardio", "max": 3, "mods": ["move_speed +5%"],
		"text": "+5% move speed. The first rule of the dungeon. The second rule is also cardio."},
	{"id": "bloodlust", "name": "Unhealthy Enthusiasm", "max": 3, "mods": ["damage +6%"],
		"text": "+6% damage. HR has been notified. HR is a skeleton in a filing cabinet."},
	{"id": "lucky", "name": "Statistically Improbable", "max": 3, "mods": ["crit_chance +0.03"],
		"text": "+3% crit chance. I checked the maths twice. You're still not special."},
	{"id": "brutal", "name": "Excessive Force", "max": 2, "mods": ["crit_multiplier +0.25"],
		"text": "+25% crit damage. When it counts, it counts too much."},
	{"id": "big_heart", "name": "Organ Donor Card", "max": 3, "mods": ["max_health +15"],
		"text": "+15 max health. Signing it was optional. Surviving is less so."},
	{"id": "deep_pockets", "name": "Deep Pockets", "max": 2, "mods": ["gold_find +12%"],
		"text": "+12% gold find. Your pockets go all the way down. I didn't ask why."},
	{"id": "focus", "name": "Microdosed Focus", "max": 3, "mods": ["max_mana +10", "mana_regen +0.4"],
		"text": "+10 max mana and +0.4 mana/s. Legal in this jurisdiction, which is mine."},
	{"id": "hustle", "name": "Hustle Culture", "max": 3, "mods": ["cooldown_rate +0.08"],
		"text": "+8% cooldown recovery. Rest is for the cancelled."},
	{"id": "quick_hands", "name": "Quick Hands", "max": 3, "mods": ["attack_speed +0.05"],
		"text": "+5% attack speed. Your hands were always quick. Now they're quick on purpose."},
]


static func find(id: StringName) -> Dictionary:
	for p in ALL:
		if StringName(p.id) == id:
			return p
	return {}


static func modifiers(id: StringName, source: StringName) -> Array[Modifier]:
	var p := find(id)
	return ModifierText.parse_all(PackedStringArray(p.get("mods", [])), source)


static func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	var seen := {}
	for p in ALL:
		for key: String in ["id", "name", "max", "mods", "text"]:
			if not p.has(key):
				errors.append("perk %s: missing %s" % [p.get("id", "?"), key])
		if seen.has(p.get("id")):
			errors.append("perk %s: duplicate id" % p.id)
		seen[p.get("id")] = true
		for bad in ModifierText.invalid(PackedStringArray(p.get("mods", []))):
			errors.append("perk %s: bad modifier '%s'" % [p.get("id"), bad])
		if int(p.get("max", 0)) < 1:
			errors.append("perk %s: max must be at least 1" % p.get("id"))
	return errors
