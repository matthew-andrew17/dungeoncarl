class_name ShopCatalog
extends RefCounted
## Green Room shop stock (M2: consumables and services only; items and loot arrive in M3).
## Pure data plus price maths. Names and descriptions are the System AI's (it stocks the shop).

## max: the most a contestant can hold (0 = no limit / instant service).
const ITEMS: Array[Dictionary] = [
	{"id": "potion", "name": "Sponsored Health Potion", "base": 12, "per_depth": 2, "max": 3,
		"text": "Restores 50% health. Drink with F / Back. Tastes of regret and a brand partnership."},
	{"id": "mana_potion", "name": "Off-Brand Mana Potion", "base": 10, "per_depth": 2, "max": 3,
		"text": "Restores 60% mana. Drink with T / R3. Blue raspberry, allegedly. Raspberries aren't blue."},
	{"id": "patch_up", "name": "Full-Service Patch-Up", "base": 10, "per_depth": 4, "max": 0,
		"text": "Restores all health, right now. The medic went to a weekend course. Most of one."},
	{"id": "extension", "name": "Contractual Extension", "base": 15, "per_depth": 3, "max": 0,
		"text": "+60 seconds on the strike timer. The crew is paid by the hour; I am not."},
	{"id": "insurance", "name": "Bailout Insurance", "base": 60, "per_depth": 10, "max": 2,
		"text": "+1 Sponsor Bailout: one more revive when you inevitably die. Premiums are non-refundable."},
]
const POTION_HEAL := 0.5
## Share of max mana a Mana Potion restores.
const MANA_POTION_RESTORE := 0.6
const EXTENSION_SECONDS := 60.0


static func find(id: String) -> Dictionary:
	for item in ITEMS:
		if item.id == id:
			return item
	return {}


static func price(item: Dictionary, depth: int, mult: float = 1.0) -> int:
	return maxi(1, roundi((int(item.base) + int(item.per_depth) * maxi(0, depth - 1)) * mult))


static func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	var seen := {}
	for item in ITEMS:
		for key: String in ["id", "name", "text", "base", "per_depth", "max"]:
			if not item.has(key):
				errors.append("shop item %s: missing %s" % [item.get("id", "?"), key])
		if seen.has(item.get("id")):
			errors.append("shop item %s: duplicate id" % item.id)
		seen[item.get("id")] = true
		if int(item.get("base", 0)) < 1 or int(item.get("per_depth", 0)) < 0:
			errors.append("shop item %s: base price must be >= 1 and per_depth >= 0" % item.get("id"))
	return errors
