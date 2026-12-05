class_name MetaRules
extends RefCounted
## The numbers behind M5 meta progression (GAME_DESIGN §8): Residuals per season, Fame titles,
## retirement stars and facility tiers, Training Guild and Merch Store prices, retiree names and
## barks. Pure; unit tested. Profile holds the state, these hold the rules.

const MAX_TIER := 3
## Facilities a retiree can open (ClassDefinition.retire_facility). Tier = the stars of everyone retired there.
const FACILITIES := {
	&"training_guild": {"name": "Training Guild", "blurb": "Permanent drills: every new contestant starts with a few extra attribute points. Tier 2 teaches a starting skill."},
	&"merch_store": {"name": "Merch Store", "blurb": "Pre-order replicas of retired contestants' signature gear and starting consumables for your next season."},
}
## Fame needed for each title, lowest first.
const FAME_TITLES := [[0, "Background Extra"], [5, "Recurring Guest"], [12, "Fan Favourite"], [25, "Household Name"],
	[45, "Legend of Syndication"]]
const SIGNING_BONUS_GOLD := 40
const GREEN_ROOM_DISCOUNT := 0.9

## Training Guild: the next drill level costs this much per level (40, 80, 120); a tier allows that many levels.
const DRILL_COST := 40
const STARTING_SKILL_COST := 120
const STARTING_SKILL_TIER := 2
## Merch Store: a replica costs base + per rarity, and the store's tier caps the rarity (1 Uncommon .. 3 Epic).
const REPLICA_BASE_COST := 60
const REPLICA_RARITY_COST := 50
## Starting consumables, bought for the next season only. tier: the store tier that stocks it.
const LOADOUT := {
	&"potion": {"name": "Health Potion", "cost": 15, "max": 3, "tier": 1},
	&"mana_potion": {"name": "Mana Potion", "cost": 15, "max": 3, "tier": 1},
	&"flaming_arrows": {"name": "10 Flaming Arrows", "cost": 20, "max": 2, "tier": 2, "rounds": 10},
}

## Central thread (GAME_DESIGN §3): the Network Door needs every key; one comes from a vendor in The Lot.
const NETWORK_KEYS: Array[StringName] = [&"velocorp_lanyard", &"gravemark_script"]
const NETWORK_OPENED := &"network_door"
const NETWORK_REWARD := 150
const NETWORK_FAME := 5
const PROP_MASTER_KEY := &"gravemark_script"
const PROP_MASTER_KEY_NAME := "Gravemark Shooting Script (Final Draft 9)"
const PROP_MASTER_COST := 150
## The Prop Master sets up in The Lot once a Gravemark season reaches this floor.
const PROP_MASTER_FLOOR := 3
const PROP_MASTER_ORG := &"gravemark"

const FIRST_NAMES := {
	&"human": ["Dave", "Brenda", "Kyle", "Linda", "Gary", "Tamsin", "Doug", "Sheila"],
	&"goblin": ["Grub", "Snikt", "Mollo", "Zib", "Nettle", "Gorp", "Skiv", "Bindle"],
	&"hill_dwarf": ["Bruni", "Thordis", "Gimble", "Hrolf", "Dagna", "Brokk", "Ysolde", "Ottar"],
}
const EPITHETS := ["the Unwashed", "the Adequate", "Who Lived", "the Twice-Renewed", "of Floor Five", "the Overpaid",
	"the Merch-Worthy", "the Problematic", "No Relation", "the Syndicated", "the Contractually Obliged", "the Spin-Off"]
## Retirees' barks in The Lot (their own voices: they're NPCs now, not the System AI).
const BARKS := {
	&"training_guild": ["Lift with your legs. Then lift with your rage.", "Drills are free. Kidding. Nothing here is free.",
		"I survived a whole season on fundamentals. And luck. Mostly luck."],
	&"merch_store": ["Signed replicas! Barely used! Lightly haunted!", "Everything I wore is for sale, including the attitude.",
		"Pre-order now and get it before the dungeon gets you."],
	&"": ["They gave me a parking space. It's in the pit.", "Retirement is great. The residuals are a rounding error.",
		"Don't look the producers in the eye."],
}


## Residuals for one season, win or lose: floors cleared, kills, run achievements, level and a win
## bonus, times the show's pay rate.
static func residuals(floors: int, kills: int, achievements: int, level: int, victory: bool, mult: float = 1.0) -> int:
	var base := 10 * floors + kills / 3 + 5 * achievements + 2 * level + (50 if victory else 0)
	return maxi(0, roundi(base * mult))


static func fame_title(fame: int) -> String:
	var title: String = FAME_TITLES[0][1]
	for entry: Array in FAME_TITLES:
		if fame >= int(entry[0]):
			title = entry[1]
	return title


## Fame needed for the next title (-1 at the top).
static func next_title_at(fame: int) -> int:
	for entry: Array in FAME_TITLES:
		if int(entry[0]) > fame:
			return int(entry[0])
	return -1


## Stars a retirement is worth: 1, +1 on a show that pays above base (Gravemark), +1 without a Bailout.
static func retirement_stars(org: OrgDefinition, bailouts_used: int) -> int:
	return mini(MAX_TIER, 1 + (1 if org and org.residuals_mult > 1.0 else 0) + (1 if bailouts_used == 0 else 0))


static func facility_name(facility: StringName) -> String:
	return String(FACILITIES.get(facility, {"name": String(facility).capitalize()}).name)


static func drill_cost(next_level: int) -> int:
	return DRILL_COST * maxi(1, next_level)


static func replica_rarity_cap(tier: int) -> int:
	return clampi(tier, 0, Item.Rarity.EPIC)


static func replica_cost(rarity: int) -> int:
	return REPLICA_BASE_COST + REPLICA_RARITY_COST * clampi(rarity, 0, Item.Rarity.LEGENDARY)


## A store-bought copy of a signature item: level 1, its rarity capped by the store tier (extra
## affixes trimmed from the end), "Replica" in the name.
static func replica(source: Item, tier: int) -> Item:
	var copy := Item.from_dict(source.to_dict())
	var base := GameContent.item_bases().get(copy.base) as ItemBaseDefinition
	var implicits := base.implicits.size() if base else 0
	copy.rarity = mini(copy.rarity, replica_rarity_cap(tier))
	var keep := implicits + int(Item.AFFIX_COUNT[copy.rarity])
	if copy.mods.size() > keep:
		copy.mods = copy.mods.slice(0, keep)
	copy.item_level = 1
	if not copy.name.begins_with("Replica "):
		copy.name = "Replica %s" % copy.name
	return copy


## A stage name for a retiree; the same seed gives the same name.
static func retiree_name(race: StringName, name_seed: int) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = name_seed
	var firsts: Array = FIRST_NAMES.get(race, FIRST_NAMES[&"human"])
	return "%s %s" % [firsts[rng.randi_range(0, firsts.size() - 1)], EPITHETS[rng.randi_range(0, EPITHETS.size() - 1)]]


static func bark(facility: StringName, index: int) -> String:
	var lines: Array = BARKS.get(facility, BARKS[&""])
	return String(lines[posmod(index, lines.size())])
