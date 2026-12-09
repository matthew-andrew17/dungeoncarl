class_name LootRoller
extends RefCounted
## Rolls items (pure; unit tested). Rarity leans up with depth and the source's bonus; smart loot
## leans toward the class's families so a Pyromancer mostly finds staves rather than everyone's
## swords. Names are built from affix labels, plus a System AI "brand" on Epic and Legendary drops.

const RARITY_WEIGHTS := [70.0, 22.0, 6.5, 1.3, 0.2]
## Each depth (and each point of bonus) moves this much weight from Common to the better tiers.
const DEPTH_SHIFT := 3.0
## Depth at which Epic / Legendary drops reach full weight; they are off on floor 1 (Epic) and up to
## floor 2 (Legendary) unless a source guarantees them (min_rarity: boxes, bosses).
const EPIC_FULL_AT := 4
const LEGENDARY_FULL_AT := 6
## Chance a drop is picked from the class's families (when there are any).
const SMART_LOOT := 0.4
const BRANDS := ["Sponsored", "Limited-Edition", "Influencer's", "Prototype", "Recalled", "Artisanal",
	"Executive", "Off-Brand"]


static func roll_rarity(rng: RandomNumberGenerator, depth: int, bonus: float = 0.0, min_rarity: int = 0) -> int:
	var weights: Array[float] = []
	var shift := minf(DEPTH_SHIFT * (maxi(1, depth) - 1 + bonus), 45.0)
	var gain := [-1.0, 0.5, 0.33, 0.13, 0.04]
	var reach := maxf(0.0, depth - 1 + bonus)
	var gate: Array[float] = [1.0, 1.0, 1.0, clampf(reach / (EPIC_FULL_AT - 1), 0.0, 1.0),
		clampf((reach - 1.0) / (LEGENDARY_FULL_AT - 2), 0.0, 1.0)]
	for i in RARITY_WEIGHTS.size():
		var w: float = maxf(0.0, RARITY_WEIGHTS[i] + shift * gain[i]) * gate[i]
		weights.append(w if i >= min_rarity else 0.0)
	if weights.max() <= 0.0:
		return min_rarity
	var total := 0.0
	for w in weights:
		total += w
	var r := rng.randf() * total
	for i in weights.size():
		r -= weights[i]
		if r < 0.0:
			return i
	return weights.size() - 1


static func pick_base(rng: RandomNumberGenerator, depth: int, bases: Array, families: Array, classes: Array = []) -> ItemBaseDefinition:
	var open: Array = bases.filter(func(b: ItemBaseDefinition) -> bool: return b.drops and b.min_depth <= depth)
	if open.is_empty():
		return null
	if not families.is_empty() and rng.randf() < SMART_LOOT:
		var favoured: Array = open.filter(func(b: ItemBaseDefinition) -> bool: return families.has(b.family))
		if not favoured.is_empty():
			return favoured[rng.randi_range(0, favoured.size() - 1)]
	if not classes.is_empty() and rng.randf() < SMART_LOOT:
		# The party's class kit items (class_affinity) show up more often for its players.
		var kit: Array = open.filter(func(b: ItemBaseDefinition) -> bool:
			return b.class_affinity.any(func(k: StringName) -> bool: return classes.has(k)))
		if not kit.is_empty():
			return kit[rng.randi_range(0, kit.size() - 1)]
	return open[rng.randi_range(0, open.size() - 1)]


## A plain Common copy of a base (no affixes): class starting weapons and shop basics.
static func make_basic(base: ItemBaseDefinition, depth: int = 1) -> Item:
	var item := Item.new()
	item.base = base.id
	item.slot = base.slot
	item.family = base.family
	item.item_level = maxi(1, depth)
	item.rarity = Item.Rarity.COMMON
	item.mods = base.implicits.duplicate()
	item.name = base.display_name
	item.attack_speed = base.attack_speed
	return item


static func roll(rng: RandomNumberGenerator, depth: int, bases: Array, affixes: Array, families: Array = [],
		bonus: float = 0.0, min_rarity: int = 0, classes: Array = []) -> Item:
	var base := pick_base(rng, depth, bases, families, classes)
	if base == null:
		return null
	var item := Item.new()
	item.base = base.id
	item.slot = base.slot
	item.family = base.family
	item.item_level = maxi(1, depth)
	item.rarity = roll_rarity(rng, depth, bonus, min_rarity)
	item.mods = base.implicits.duplicate()
	item.attack_speed = base.attack_speed
	var want: int = Item.AFFIX_COUNT[item.rarity]
	var prefix_label := ""
	var suffix_label := ""
	var used := {}
	var prefixes := 0
	var suffixes := 0
	for _i in want:
		var pool: Array = affixes.filter(func(a: AffixDefinition) -> bool:
			return a.allows(base.slot) and not used.has(a.stat) and (prefixes < 3 if a.prefix else suffixes < 3))
		var affix := _weighted(rng, pool)
		if affix == null:
			break
		used[affix.stat] = true
		item.mods.append(affix.roll_text(rng.randf(), depth))
		if affix.prefix:
			prefixes += 1
			if prefix_label == "":
				prefix_label = affix.label
		else:
			suffixes += 1
			if suffix_label == "":
				suffix_label = affix.label
	var parts := PackedStringArray()
	if item.rarity >= Item.Rarity.EPIC:
		parts.append(BRANDS[rng.randi_range(0, BRANDS.size() - 1)])
	if prefix_label != "":
		parts.append(prefix_label)
	parts.append(base.display_name)
	if suffix_label != "":
		parts.append(suffix_label)
	item.name = " ".join(parts)
	return item


static func _weighted(rng: RandomNumberGenerator, pool: Array) -> AffixDefinition:
	var total := 0
	for a: AffixDefinition in pool:
		total += a.weight
	if total <= 0:
		return null
	var r := rng.randi_range(0, total - 1)
	for a: AffixDefinition in pool:
		r -= a.weight
		if r < 0:
			return a
	return null
