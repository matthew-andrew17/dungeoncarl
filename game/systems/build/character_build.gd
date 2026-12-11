class_name CharacterBuild
extends RefCounted
## Everything that makes one contestant's build (pure; unit tested; saved in the run record as
## "build"): race, class, skills and ranks, slotted skills, trained attributes, perks, banked
## level-up picks and attribute points, the open offer, and items. `apply_to` turns it into stat
## modifiers. The equipped weapon decides the basic attack (the class may swap in a signature
## version); every weapon attack shares one rank (`basic_rank`), and the class dodge has its own.

const SLOT_COUNT := 4
const BAG_SIZE := 12
## Diablo 2 style: every level banks one skill pick (cards) and this many attribute points.
const STAT_POINTS_PER_LEVEL := 2
## Extra "increased" damage for a weapon of one of the class's families.
const WEAPON_AFFINITY := "damage +10%"

var race: StringName = GameContent.DEFAULT_RACE
## The contestant's body (ContestantLook.BODY_TYPES): which sprite rig draws them. Looks only.
var body_type: StringName = &"male"
var klass: StringName = GameContent.UNCLASSED
## skill id -> rank for slottable skills (weapon attacks and the dodge rank separately below).
var skills: Dictionary = {}
## Rank of whatever weapon attack you're using ("weapon training").
var basic_rank: int = 1
## Rank of the class dodge.
var dodge_rank: int = 1
## Attribute points banked by levelling and not yet spent.
var stat_points: int = 0
## Slotted skills (skill_1..skill_4); &"" is empty.
var slots: Array[StringName] = [&"", &"", &"", &""]
## attribute -> points bought with level-up cards.
var trained: Dictionary = {}
## perk id -> times taken.
var perks: Dictionary = {}
## Level-up picks banked and not yet spent.
var picks: int = 0
## Highest level whose pick has been banked.
var levels_banked: int = 1
## The open level-up offer (cards stay the same if the picker is closed and reopened).
var offer: Array = []
## Level-up cards banished for the rest of the season (LevelUpOffers.card_key: "skill:fireball"); they
## are never offered again. Banishes and rerolls left this season (playtest 2026-12-07).
var banished: Array[String] = []
var banishes_left: int = 0
var rerolls_left: int = 0
## slot -> Item.
var equipment: Dictionary = {}
var bag: Array[Item] = []
## Special ammo: id -> rounds left. Plain arrows (&"") are free and never run out.
var ammo: Dictionary = {}
## The ammo the next bow shot uses (&"" = plain).
var ammo_selected: StringName = &""
## Season-long modifiers from outside the build (ModifierText strings): the Tavern's dish of the season.
var boons: PackedStringArray = PackedStringArray()


static func create(p_race: StringName = GameContent.DEFAULT_RACE) -> CharacterBuild:
	var build := CharacterBuild.new()
	build.race = p_race if GameContent.races().has(p_race) else GameContent.DEFAULT_RACE
	var kit := GameContent.get_class_def(GameContent.UNCLASSED)
	build._grant_kit(kit)
	var race_weapon := build.race_def().starting_weapon if build.race_def() else &""
	build._grant_weapon(race_weapon if race_weapon != &"" else kit.starting_weapon)
	return build


func race_def() -> RaceDefinition:
	return GameContent.race(race)


func class_def() -> ClassDefinition:
	return GameContent.get_class_def(klass)


func has_class() -> bool:
	return klass != GameContent.UNCLASSED


## The attack button: the class's signature attack for the weapon's family, else the weapon's own
## attack, else bare fists.
func basic_attack() -> StringName:
	var weapon := equipped(&"weapon")
	if weapon == null:
		return GameContent.UNARMED
	var sig := class_def().signature_for(weapon.family)
	if sig != &"" and GameContent.skill(sig) != null:
		return sig
	return plain_attack()


## The weapon's own attack, ignoring class signatures (fists with nothing equipped). A signature
## that costs mana falls back to this when the mana runs out.
func plain_attack() -> StringName:
	var weapon := equipped(&"weapon")
	var base := GameContent.item_bases().get(weapon.base) as ItemBaseDefinition if weapon else null
	if base and GameContent.skill(base.basic_attack) != null:
		return base.basic_attack
	return GameContent.UNARMED


func dodge_skill() -> StringName:
	var id := class_def().dodge_skill
	return id if GameContent.skill(id) != null else GameContent.DEFAULT_DODGE


func rank(skill: StringName) -> int:
	var def := GameContent.skill(skill)
	if def and def.basic:
		return basic_rank
	if def and def.is_movement():
		return dodge_rank if skill == dodge_skill() else 0
	return int(skills.get(skill, 0))


func knows(skill: StringName) -> bool:
	return rank(skill) > 0


func free_slot() -> int:
	return slots.find(&"")


## Picks a class at the Casting Call: teaches the starting skill, hands over the class weapon and
## the class dodge. Weapon training and dodge ranks carry over.
func set_class(id: StringName) -> bool:
	var def := GameContent.classes().get(id) as ClassDefinition
	if def == null or not def.selectable:
		return false
	klass = id
	_grant_kit(def)
	_grant_weapon(def.starting_weapon)
	return true


func _grant_kit(def: ClassDefinition) -> void:
	if def.starting_skill == &"" or GameContent.skill(def.starting_skill) == null:
		return
	# Only a freshly granted skill is slotted, so a starting skill the player un-slotted stays off.
	if not knows(def.starting_skill):
		learn(def.starting_skill)


## Wears a plain copy of the class weapon; the old weapon goes into the bag. With a full bag the
## class weapon is skipped (nothing the contestant owns is ever destroyed).
func _grant_weapon(base_id: StringName) -> void:
	var base := GameContent.item_bases().get(base_id) as ItemBaseDefinition
	if base == null:
		return
	var weapon := LootRoller.make_basic(base)
	var old := equipped(&"weapon")
	if old == null:
		equipment[&"weapon"] = weapon
	elif bag.size() < BAG_SIZE:
		equipment[&"weapon"] = weapon
		bag.append(old)


## Skills the offers may teach: the class pool plus generic skills, not already known and with
## their tree requirement met.
func learnable_skills() -> Array[StringName]:
	var out: Array[StringName] = []
	for s in class_def().skill_pool:
		if not knows(s) and requirement_met(s):
			out.append(s)
	for s in GameContent.generic_skills():
		if not knows(s) and not out.has(s) and requirement_met(s):
			out.append(s)
	return out


func requirement_met(skill: StringName) -> bool:
	var def := GameContent.skill(skill)
	return def != null and (def.requires == &"" or rank(def.requires) >= def.requires_rank)


## Slotted skills only (not weapon attacks or dodges).
func is_slottable(skill: StringName) -> bool:
	var def := GameContent.skill(skill)
	return def != null and not def.basic and not def.is_movement()


## Learns a skill: into the first free slot, or the skill book (known, unslotted) when all are full.
func learn(skill: StringName) -> bool:
	if knows(skill) or not is_slottable(skill):
		return false
	skills[skill] = 1
	var free := free_slot()
	if free >= 0:
		slots[free] = skill
	return true


## Known skills that can go in a slot but aren't in one (the skill book), sorted by id.
func unslotted_skills() -> Array[StringName]:
	var out: Array[StringName] = []
	for s: StringName in skills:
		if is_slottable(s) and not slots.has(s):
			out.append(s)
	out.sort()
	return out


## Puts a known skill in a slot (index -1 = first free). A skill already slotted elsewhere trades
## places with whatever is in the target slot.
func slot_skill(skill: StringName, index: int = -1) -> bool:
	if not knows(skill) or not is_slottable(skill):
		return false
	if index < 0:
		index = free_slot()
	if index < 0 or index >= SLOT_COUNT:
		return false
	var from := slots.find(skill)
	if from >= 0:
		return swap_slots(from, index)
	slots[index] = skill
	return true


func swap_slots(a: int, b: int) -> bool:
	if a < 0 or b < 0 or a >= SLOT_COUNT or b >= SLOT_COUNT:
		return false
	var held := slots[a]
	slots[a] = slots[b]
	slots[b] = held
	return true


## Empties a slot; the skill stays known in the skill book.
func unslot(index: int) -> bool:
	if index < 0 or index >= SLOT_COUNT or slots[index] == &"":
		return false
	slots[index] = &""
	return true


func rank_up(skill: StringName) -> bool:
	var def := GameContent.skill(skill)
	if def == null or not knows(skill) or rank(skill) >= def.max_rank:
		return false
	if def.basic:
		basic_rank += 1
	elif def.is_movement():
		dodge_rank += 1
	else:
		skills[skill] = rank(skill) + 1
	return true


func train(attribute: StringName, amount: int) -> void:
	trained[attribute] = int(trained.get(attribute, 0)) + amount


## Spends one banked attribute point.
func spend_stat(attribute: StringName) -> bool:
	if stat_points <= 0 or not Attributes.ALL.has(attribute):
		return false
	train(attribute, 1)
	stat_points -= 1
	return true


## Anything waiting on the level-up screen (a card pick or attribute points).
func has_level_up() -> bool:
	return picks > 0 or stat_points > 0


func perk_count(id: StringName) -> int:
	return int(perks.get(id, 0))


func add_perk(id: StringName) -> bool:
	var p := Perks.find(id)
	if p.is_empty() or perk_count(id) >= int(p.max):
		return false
	perks[id] = perk_count(id) + 1
	return true


## Banks one pick and STAT_POINTS_PER_LEVEL attribute points per level gained. Returns how many
## levels were added.
func on_level(level: int) -> int:
	var gained := maxi(0, level - levels_banked)
	picks += gained
	stat_points += gained * STAT_POINTS_PER_LEVEL
	levels_banked = maxi(levels_banked, level)
	return gained


## Rolls the offer if a pick is banked and none is open. Returns the open offer.
func open_offer(rng: RandomNumberGenerator) -> Array:
	if picks > 0 and offer.is_empty():
		offer = LevelUpOffers.deal(self, rng)
	return offer


## Throws the open offer away and deals a fresh one (one reroll). False with none left or no offer.
func reroll_offer(rng: RandomNumberGenerator) -> bool:
	if rerolls_left <= 0 or picks <= 0 or offer.is_empty():
		return false
	rerolls_left -= 1
	offer = LevelUpOffers.deal(self, rng)
	return true


## Banishes one card of the open offer: it never comes up again this season, and a new card (not one
## already on the table) takes its place when the pool has one. False with no banishes left.
func banish(index: int, rng: RandomNumberGenerator) -> bool:
	if banishes_left <= 0 or picks <= 0 or index < 0 or index >= offer.size():
		return false
	banishes_left -= 1
	banished.append(LevelUpOffers.card_key(offer[index]))
	var rest := offer.duplicate()
	rest.remove_at(index)
	var fresh := LevelUpOffers.roll(self, rng, 1, rest, LevelUpOffers.row_of(offer[index]))
	offer = rest
	if not fresh.is_empty():
		offer.insert(index, fresh[0])
	return true


func choose(index: int) -> bool:
	if picks <= 0 or index < 0 or index >= offer.size():
		return false
	if not LevelUpOffers.apply(self, offer[index]):
		return false
	picks -= 1
	offer = []
	return true


# --- Items -------------------------------------------------------------------------------------

func equipped(slot: StringName) -> Item:
	return equipment.get(slot) as Item


## A new item: worn at once if the slot is empty, otherwise into the bag. Returns "equipped",
## "bagged" or "full".
func take(item: Item) -> String:
	if equipped(item.slot) == null:
		equipment[item.slot] = item
		return "equipped"
	if bag.size() < BAG_SIZE:
		bag.append(item)
		return "bagged"
	return "full"


## Wears a bag item; whatever was in that slot goes back into the bag in its place.
func equip_from_bag(index: int) -> bool:
	if index < 0 or index >= bag.size():
		return false
	var item := bag[index]
	var old := equipped(item.slot)
	equipment[item.slot] = item
	if old:
		bag[index] = old
	else:
		bag.remove_at(index)
	return true


func unequip(slot: StringName) -> bool:
	var item := equipped(slot)
	if item == null or bag.size() >= BAG_SIZE:
		return false
	equipment.erase(slot)
	bag.append(item)
	return true


## Removes a bag item and returns its sale value (0 if the index is bad).
func sell_from_bag(index: int) -> int:
	if index < 0 or index >= bag.size():
		return 0
	var item := bag[index]
	bag.remove_at(index)
	return item.sell_value()


# --- Ammo --------------------------------------------------------------------------------------

func ammo_count(id: StringName) -> int:
	return int(ammo.get(id, 0))


func add_ammo(id: StringName, rounds: int) -> void:
	if GameContent.ammo().has(id) and rounds > 0:
		ammo[id] = ammo_count(id) + rounds


## The loaded special ammo, or null for plain arrows (also when the loaded kind ran out).
func loaded_ammo() -> AmmoDefinition:
	if ammo_selected == &"" or ammo_count(ammo_selected) <= 0:
		return null
	return GameContent.ammo().get(ammo_selected) as AmmoDefinition


## Spends one round of the loaded ammo and returns it (null = a plain arrow, nothing spent).
func use_ammo() -> AmmoDefinition:
	var def := loaded_ammo()
	if def:
		ammo[def.id] = ammo_count(def.id) - 1
		if ammo_count(def.id) <= 0:
			ammo.erase(def.id)
			ammo_selected = &""
	return def


## Loads the next kind you hold any of, wrapping through plain arrows. Returns the new selection.
func cycle_ammo() -> StringName:
	var order: Array[StringName] = [&""]
	for def: AmmoDefinition in GameContent.ammo_list():
		if ammo_count(def.id) > 0:
			order.append(def.id)
	var at := order.find(ammo_selected)
	ammo_selected = order[(at + 1) % order.size()]
	return ammo_selected


func select_ammo(id: StringName) -> bool:
	if id != &"" and ammo_count(id) <= 0:
		return false
	ammo_selected = id
	return true


func weapon_affinity() -> bool:
	var weapon := equipped(&"weapon")
	return weapon != null and class_def().weapon_families.has(weapon.family)


# --- Stats -------------------------------------------------------------------------------------

## Rebuilds the race, class, growth, training, perk and item modifiers on a stat block, then
## the attribute-derived stats. Call after Experience.apply_to.
func apply_to(stats: StatBlock, level: int) -> void:
	var r := race_def()
	var c := class_def()
	var race_mods := ModifierText.parse_all(r.modifiers)
	var class_mods := ModifierText.parse_all(c.modifiers)
	var growth_mods: Array[Modifier] = []
	var trained_mods: Array[Modifier] = []
	for stat in Attributes.ALL:
		race_mods.append(Modifier.new(stat, Modifier.Kind.FLAT, r.attribute(stat) - Attributes.BASELINE))
		if c.attribute_bonus(stat) != 0:
			class_mods.append(Modifier.new(stat, Modifier.Kind.FLAT, c.attribute_bonus(stat)))
		var grown := floorf(c.growth(stat) * maxi(0, level - 1))
		if grown > 0.0:
			growth_mods.append(Modifier.new(stat, Modifier.Kind.FLAT, grown))
		if int(trained.get(stat, 0)) != 0:
			trained_mods.append(Modifier.new(stat, Modifier.Kind.FLAT, int(trained[stat])))
	var perk_mods: Array[Modifier] = []
	for id: StringName in perks:
		for _i in perk_count(id):
			perk_mods.append_array(Perks.modifiers(id, &""))
	var item_mods: Array[Modifier] = []
	for slot: StringName in equipment:
		item_mods.append_array((equipment[slot] as Item).modifiers(&""))
	if weapon_affinity():
		item_mods.append(ModifierText.parse(WEAPON_AFFINITY))
	stats.replace_source(&"race", race_mods)
	stats.replace_source(&"class", class_mods)
	stats.replace_source(&"class_growth", growth_mods)
	stats.replace_source(&"training", trained_mods)
	stats.replace_source(&"perks", perk_mods)
	stats.replace_source(&"items", item_mods)
	stats.replace_source(&"boons", ModifierText.parse_all(boons))
	Attributes.refresh(stats)


# --- Persistence -------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	var eq := {}
	for slot: StringName in equipment:
		eq[String(slot)] = (equipment[slot] as Item).to_dict()
	var bag_out: Array = []
	for item in bag:
		bag_out.append(item.to_dict())
	var skill_out := {}
	for s: StringName in skills:
		skill_out[String(s)] = int(skills[s])
	var trained_out := {}
	for a: StringName in trained:
		trained_out[String(a)] = int(trained[a])
	var perk_out := {}
	for p: StringName in perks:
		perk_out[String(p)] = int(perks[p])
	var slot_out: Array = []
	for s in slots:
		slot_out.append(String(s))
	var ammo_out := {}
	for a: StringName in ammo:
		ammo_out[String(a)] = int(ammo[a])
	return {"race": String(race), "body_type": String(body_type), "class": String(klass), "skills": skill_out, "slots": slot_out,
		"trained": trained_out, "perks": perk_out, "picks": picks, "levels_banked": levels_banked,
		"basic_rank": basic_rank, "dodge_rank": dodge_rank, "stat_points": stat_points,
		"offer": offer.duplicate(true), "equipment": eq, "bag": bag_out, "ammo": ammo_out,
		"ammo_selected": String(ammo_selected), "banished": Array(banished), "banishes_left": banishes_left,
		"rerolls_left": rerolls_left, "boons": Array(boons)}


static func from_dict(d: Dictionary) -> CharacterBuild:
	if d.is_empty():
		return CharacterBuild.create()
	var build := CharacterBuild.new()
	build.race = StringName(str(d.get("race", GameContent.DEFAULT_RACE)))
	if not GameContent.races().has(build.race):
		build.race = GameContent.DEFAULT_RACE
	build.body_type = ContestantLook.body_or_default(d.get("body_type", ""))
	build.klass = StringName(str(d.get("class", GameContent.UNCLASSED)))
	if not GameContent.classes().has(build.klass):
		build.klass = GameContent.UNCLASSED
	build.basic_rank = maxi(1, int(d.get("basic_rank", 1)))
	build.dodge_rank = maxi(1, int(d.get("dodge_rank", 1)))
	build.stat_points = maxi(0, int(d.get("stat_points", 0)))
	var stored_skills: Dictionary = d.get("skills", {})
	for s: Variant in stored_skills:
		var def := GameContent.skill(StringName(str(s)))
		if def == null:
			continue
		if def.basic:
			# Saves from before weapon-driven attacks ranked the class basic attack as a skill.
			build.basic_rank = maxi(build.basic_rank, int(stored_skills[s]))
		elif not def.is_movement():
			build.skills[def.id] = int(stored_skills[s])
	var stored_slots: Array = d.get("slots", [])
	for i in mini(SLOT_COUNT, stored_slots.size()):
		var s := StringName(str(stored_slots[i]))
		build.slots[i] = s if build.knows(s) else &""
	var stored_trained: Dictionary = d.get("trained", {})
	for a: Variant in stored_trained:
		build.trained[StringName(str(a))] = int(stored_trained[a])
	var stored_perks: Dictionary = d.get("perks", {})
	for p: Variant in stored_perks:
		build.perks[StringName(str(p))] = int(stored_perks[p])
	for key: Variant in d.get("banished", []):
		build.banished.append(str(key))
	build.banishes_left = maxi(0, int(d.get("banishes_left", 0)))
	build.rerolls_left = maxi(0, int(d.get("rerolls_left", 0)))
	for text: Variant in d.get("boons", []):
		build.boons.append(str(text))
	build.picks = maxi(0, int(d.get("picks", 0)))
	build.levels_banked = maxi(1, int(d.get("levels_banked", 1)))
	for card: Variant in d.get("offer", []):
		if card is Dictionary:
			var clean: Dictionary = (card as Dictionary).duplicate()
			if clean.has("amount"):
				clean["amount"] = int(clean["amount"])  # JSON stores numbers as floats
			build.offer.append(clean)
	var stored_eq: Dictionary = d.get("equipment", {})
	for slot: Variant in stored_eq:
		build.equipment[StringName(str(slot))] = Item.from_dict(stored_eq[slot])
	for item_d: Variant in d.get("bag", []):
		build.bag.append(Item.from_dict(item_d))
	var stored_ammo: Dictionary = d.get("ammo", {})
	for a: Variant in stored_ammo:
		build.add_ammo(StringName(str(a)), int(stored_ammo[a]))
	build.select_ammo(StringName(str(d.get("ammo_selected", ""))))
	# Old saves or retuned data: make sure the class kit is intact.
	build._grant_kit(build.class_def())
	return build
