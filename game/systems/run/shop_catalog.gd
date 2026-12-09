class_name ShopCatalog
extends RefCounted
## Green Room shop stock: services and consumables (ITEMS), skill licenses for the generic skills,
## and a few rolled pieces of gear per floor (roll_stock). Selling pays Item.sell_value in full.
## Pure data plus price maths. Names and descriptions are the System AI's (it stocks the shop).

## max: the most a contestant can hold (0 = no limit / instant service).
const ITEMS: Array[Dictionary] = [
	{"id": "potion", "name": "Sponsored Health Potion", "base": 12, "per_depth": 2, "max": 3,
		"text": "Restores 50% health. Drink with F / D-pad up. Tastes of regret and a brand partnership."},
	{"id": "mana_potion", "name": "Off-Brand Mana Potion", "base": 10, "per_depth": 2, "max": 3,
		"text": "Restores 60% mana. Drink with T / D-pad down. Blue raspberry, allegedly. Raspberries aren't blue."},
	{"id": "patch_up", "name": "Full-Service Patch-Up", "base": 10, "per_depth": 4, "max": 0,
		"text": "Restores all health, right now. The medic went to a weekend course. Most of one."},
	{"id": "extension", "name": "Contractual Extension", "base": 15, "per_depth": 3, "max": 0,
		"text": "+60 seconds on the strike timer. The crew is paid by the hour; I am not."},
	{"id": "insurance", "name": "Bailout Insurance", "base": 120, "per_depth": 25, "max": 2,
		"text": "+1 Sponsor Bailout: one more revive when you inevitably die. Premiums are non-refundable."},
	{"id": "reroll", "name": "Focus Group Reroll", "base": 20, "per_depth": 5, "max": LevelUpOffers.MAX_REROLLS,
		"text": "+1 reroll: at your next level-up, throw out the whole hand and get a new one. The focus group hated the first one too."},
	{"id": "banish", "name": "Standards & Practices Ban", "base": 30, "per_depth": 5, "max": LevelUpOffers.MAX_BANISHES,
		"text": "+1 banish: strike one level-up card from the rest of the season and draw a replacement. Legal has the paperwork."},
]
const POTION_HEAL := 0.5
## Share of max mana a Mana Potion restores.
const MANA_POTION_RESTORE := 0.6
const EXTENSION_SECONDS := 60.0
## Gear costs this many times what the Concierge pays for it.
const GEAR_MARKUP := 4.0
const GEAR_STOCK := 6
## The first few stock slots are weapons (leaning to the party's families); the rest is anything.
const GEAR_WEAPONS := 2
## Skill license price: base + per_depth * (depth - 1).
const LICENSE_BASE := 45
const LICENSE_PER_DEPTH := 10


static func find(id: String) -> Dictionary:
	for item in ITEMS:
		if item.id == id:
			return item
	return {}


static func price(item: Dictionary, depth: int, mult: float = 1.0) -> int:
	return maxi(1, roundi((int(item.base) + int(item.per_depth) * maxi(0, depth - 1)) * mult))


static func gear_price(item: Item, mult: float = 1.0) -> int:
	return maxi(1, roundi(item.sell_value() * GEAR_MARKUP * mult))


static func license_price(depth: int, mult: float = 1.0) -> int:
	return maxi(1, roundi((LICENSE_BASE + LICENSE_PER_DEPTH * maxi(0, depth - 1)) * mult))


## The floor's gear: GEAR_STOCK items, every other one Uncommon or better, the first GEAR_WEAPONS
## of them weapons. `klasses` are the party's class ids: bases tagged with one of them (class_affinity)
## are twice as likely to be stocked, so each class's kit items show up in the shop more often.
static func roll_stock(rng: RandomNumberGenerator, depth: int, bases: Array, affixes: Array, families: Array,
		klasses: Array = []) -> Array[Item]:
	var weapons := bases.filter(func(b: ItemBaseDefinition) -> bool: return b.slot == &"weapon")
	var out: Array[Item] = []
	for i in GEAR_STOCK:
		var pool := weapons if i < GEAR_WEAPONS else bases
		var item := LootRoller.roll(rng, depth, _weighted_pool(rng, pool, klasses), affixes, families, 0.0,
			Item.Rarity.UNCOMMON if i % 2 == 0 else Item.Rarity.COMMON)
		if item:
			out.append(item)
	return out


## The stock pool with each class's own kit items duplicated (so they roll twice as often).
static func _weighted_pool(rng: RandomNumberGenerator, pool: Array, klasses: Array) -> Array:
	if klasses.is_empty():
		return pool
	var out: Array = pool.duplicate()
	for b: ItemBaseDefinition in pool:
		for k in klasses:
			if b.class_affinity.has(StringName(str(k))) and rng.randf() < 0.5:
				out.append(b)
	return out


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
