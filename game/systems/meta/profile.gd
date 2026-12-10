class_name Profile
extends RefCounted
## The player's career across seasons (M5, GAME_DESIGN §8), saved apart from the run save as
## user://profile.json with a versioned migration. Holds the Field Notes (bestiary, notebook, armory,
## skills seen, career achievements; they used to live in user://field_notes.json), Residuals, per-series
## progress, the cross-series key ledger (central thread), bought unlocks, Training Guild drills, Merch
## Store orders and the retirees standing in The Lot. Fame is derived, never stored.
## Pure apart from file IO; unit tested with temporary paths.

const DEFAULT_PATH := "user://profile.json"
const LEGACY_NOTES_PATH := FieldNotes.DEFAULT_PATH
const VERSION := 1

## The profile for this session (main / the title screen load it; null before that).
static var active: Profile = null

var path := DEFAULT_PATH
## False for bots, smoke tests and scenarios: track in memory, never write.
var persist := true
## Profiles made from pre-M5 field notes (and automated runs) have every species and show unlocked,
## so nobody who played before The Lot existed gets locked out.
var grandfathered := false
var notes := FieldNotes.new()
var residuals := 0
var residuals_total := 0
var seasons := 0
## org id -> {"played", "victories", "best_floor"}
var series: Dictionary = {}
## cross-series key id -> true (central thread)
var ledger: Dictionary = {}
## UnlockDefinition id -> true
var unlocks: Dictionary = {}
## attribute -> drill level (Training Guild)
var training: Dictionary = {}
## A generic skill every new contestant starts with (Training Guild tier 2; "" = none).
var starting_skill := ""
## A pre-ordered replica (Item.to_dict) for P1's next season; {} = none.
var preorder: Dictionary = {}
## Starting consumables for the next season: MetaRules.LOADOUT id -> count.
var loadout: Dictionary = {}
## The Tavern dish ordered for the next season (a MetaRules.TAVERN_MENU id; "" = none): one per season.
var tavern_order := ""
## Retired contestants: {name, race, class, facility, stars, org, level, item (Item.to_dict or {}), season}
var retirees: Array[Dictionary] = []
## Orientation tips already shown (tip id -> true): each appears once per career.
var tips_seen: Dictionary = {}


func _init() -> void:
	_bind_notes()


## An in-memory profile for automated runs: nothing saved, nothing locked, no bonuses bought.
static func automated() -> Profile:
	var profile := Profile.new()
	profile.persist = false
	profile.grandfathered = true
	profile.notes.persist = false
	return profile


## Loads the session's profile on first use (automated runs get an in-memory one) and points the
## Field Notes at it.
static func ensure(automated_run: bool) -> Profile:
	if active == null:
		active = automated() if automated_run else load_from()
		FieldNotes.active = active.notes
	return active


## A sample career for screenshots and scenarios (--demo-profile): money, a run of seasons, one retiree
## staffing the Merch Store and one looking for work, and the Velocorp key. In memory only.
static func demo() -> Profile:
	var p := automated()
	p.grandfathered = false
	p.residuals = 640
	p.residuals_total = 1310
	p.seasons = 7
	p.series = {"velocorp": {"played": 5, "victories": 2, "best_floor": 5}, "gravemark": {"played": 2, "victories": 0, "best_floor": 3}}
	p.ledger = {"velocorp_lanyard": true}
	p.unlocks = {"goblin": true}
	var axe := LootRoller.make_basic(GameContent.item_bases().values()[0], 4)
	axe.rarity = Item.Rarity.RARE
	p.retirees.append({"name": "Brenda the Adequate", "race": "human", "class": "fighter", "facility": "", "stars": 2,
		"org": "velocorp", "level": 9, "item": axe.to_dict(), "season": 3})
	p.retirees.append({"name": "Snikt No Relation", "race": "goblin", "class": "hunter", "facility": "merch_store", "stars": 1,
		"org": "velocorp", "level": 8, "item": axe.to_dict(), "season": 6})
	return p


# --- Fame -------------------------------------------------------------------------------------

## Best floor reached per show, +3 per season won, +1 per rerun level won on it, +2 per retirement
## star, +1 per 4 career achievements, and a bonus for opening the Network Door.
func fame() -> int:
	var total := 0
	for org: String in series:
		var s: Dictionary = series[org]
		total += int(s.best_floor) + 3 * int(s.victories) + int(s.get("best_rerun", 0))
	for r in retirees:
		total += 2 * int(r.get("stars", 1))
	total += notes.career.unlocked.size() / 4
	if has_key(MetaRules.NETWORK_OPENED):
		total += MetaRules.NETWORK_FAME
	return total


func fame_title() -> String:
	return MetaRules.fame_title(fame())


func series_stats(org: StringName) -> Dictionary:
	return series.get(String(org), {"played": 0, "victories": 0, "best_floor": 0})


## The season of a show's storyline the next run plays: one past every season won, but no further than
## the last written one (StoryBook); once they're all won, the last one airs as a rerun.
func story_season(org: StringName) -> int:
	return clampi(int(series_stats(org).victories) + 1, 1, maxi(1, StoryBook.season_count(org)))


## The hardest rerun of a season this profile may pick: one rerun per win at or past that season
## (win season 1 once and Rerun 1 opens; win again and Rerun 2 opens), up to StoryBook.MAX_RERUN.
func rerun_cap(org: StringName, season: int) -> int:
	return clampi(int(series_stats(org).victories) - season + 1, 0, StoryBook.MAX_RERUN)


## The rerun the next run defaults to: a first airing of a new season, else the hardest rerun open.
func default_rerun(org: StringName) -> int:
	var season := story_season(org)
	return 0 if int(series_stats(org).victories) < season else rerun_cap(org, season)


# --- Unlocks ------------------------------------------------------------------------------------

## The unlock that gates a species or show (null: nothing gates it, so it's always available).
static func gate_for(kind: StringName, target: StringName) -> UnlockDefinition:
	for def: UnlockDefinition in GameContent.unlock_list():
		if def.kind == kind and def.target == target:
			return def
	return null


func is_bought(def: UnlockDefinition) -> bool:
	return def != null and (grandfathered and def.kind != &"perk" or unlocks.has(String(def.id)))


func is_available(kind: StringName, target: StringName) -> bool:
	var gate := gate_for(kind, target)
	return gate == null or is_bought(gate)


func has_perk(id: StringName) -> bool:
	var def := gate_for(&"perk", id)
	return def != null and unlocks.has(String(def.id))


## Ids of the races (or orgs) on offer, in picker order.
func available_races() -> Array[StringName]:
	var out: Array[StringName] = []
	for r: RaceDefinition in GameContent.race_list():
		if is_available(&"race", r.id):
			out.append(r.id)
	return out


func available_orgs() -> Array[StringName]:
	var out: Array[StringName] = []
	for o: OrgDefinition in GameContent.org_list():
		if is_available(&"org", o.id):
			out.append(o.id)
	return out


## Classes the Casting Call offers, in its order (never empty: the first class is the fallback).
func available_classes() -> Array:
	var all := GameContent.selectable_classes()
	var out: Array = all.filter(func(c: ClassDefinition) -> bool: return is_available(&"class", c.id))
	return out if not out.is_empty() else all.slice(0, 1)


## Whether the career has met a MetaRules.CHALLENGES goal.
func challenge_met(id: StringName) -> bool:
	match id:
		&"win_season":
			for org: String in series:
				if int(series[org].get("victories", 0)) > 0:
					return true
			return false
		&"win_gravemark":
			return int(series_stats(&"gravemark").victories) > 0
		&"retire_two":
			return retirees.size() >= 2
		&"fan_favourite":
			return fame() >= 12
	return false


## Grants every earned unlock whose challenge is now met. Returns the newly granted definitions
## (the run summary and The Lot announce them).
func claim_challenges() -> Array[UnlockDefinition]:
	var out: Array[UnlockDefinition] = []
	for def: UnlockDefinition in GameContent.unlock_list():
		if def.is_earned() and not unlocks.has(String(def.id)) and challenge_met(def.challenge):
			unlocks[String(def.id)] = true
			out.append(def)
	return out


## Why an unlock can't be bought right now ("" = it can).
func unlock_blocker(def: UnlockDefinition) -> String:
	if is_bought(def):
		return "Already yours."
	if def.is_earned():
		return "Earned, not sold: %s" % MetaRules.challenge_text(def.challenge)
	if fame() < def.fame:
		return "Needs %d Fame (%s)." % [def.fame, MetaRules.fame_title(def.fame)]
	if facility_tier(&"accounts_payable") < def.staff_tier:
		return "The temp kiosk doesn't sell this. Hire a retiree at Accounts Payable's Help Wanted sign." \
			if facility_tier(&"accounts_payable") == 0 else "Needs Accounts Payable at tier %d (staff stars)." % def.staff_tier
	if residuals < def.cost:
		return "Needs R%d." % def.cost
	return ""


## One line on what to do next in the meta (The Lot's banner): the first season, an unlock you can
## afford or are saving for, then retiring. "" once there's nothing obvious left.
func next_step() -> String:
	return str(_next_step()[0])


## The Lot booth the next step happens at (LotHub's guide beacon): stage_door, accounts_payable, a
## "help_" + a staffed facility's id (its Help Wanted sign: help_accounts_payable, help_merch_store,
## help_craft_services), or "".
func next_step_booth() -> String:
	return str(_next_step()[1])


func _next_step() -> Array:
	if seasons == 0:
		return ["Next: start a season at the Stage Door.", "stage_door"]
	var idle := looking_for_work()
	if not idle.is_empty():
		for facility in MetaRules.STAFFED:
			if retirees_at(facility).is_empty():
				return ["%s is looking for work: hire them at the Help Wanted sign by %s." % [retirees[idle[0]].get("name", "A retiree"),
					MetaRules.facility_name(facility)], "help_" + String(facility)]
	var saving: UnlockDefinition = null
	for def: UnlockDefinition in GameContent.unlock_list():
		if is_bought(def) or def.is_earned() or fame() < def.fame or facility_tier(&"accounts_payable") < def.staff_tier:
			continue
		if residuals >= def.cost:
			return ["You can afford %s at Accounts Payable (R%d)." % [def.display_name, def.cost], "accounts_payable"]
		if saving == null or def.cost < saving.cost:
			saving = def
	if saving:
		return ["Saving for %s: R%d of R%d." % [saving.display_name, residuals, saving.cost], "stage_door"]
	if retirees.is_empty():
		return ["Next: win a season and retire. Retirees staff the Lot and open their class's Guild Hall.", "stage_door"]
	return ["", ""]


func buy_unlock(def: UnlockDefinition) -> bool:
	if unlock_blocker(def) != "":
		return false
	residuals -= def.cost
	unlocks[String(def.id)] = true
	return true


func spend(amount: int) -> bool:
	if amount < 0 or residuals < amount:
		return false
	residuals -= amount
	return true


func has_key(key: StringName) -> bool:
	return ledger.has(String(key))


func grant_key(key: StringName) -> bool:
	if key == &"" or has_key(key):
		return false
	ledger[String(key)] = true
	return true


# --- Seasons ------------------------------------------------------------------------------------

## Books a finished season: pays Residuals, updates the series record and grants the show's key on a
## first win. Returns {residuals, fame_before, fame_after, key_name ("" if none was new)}.
## A rerun pays more (StoryBook.RERUN_REWARD per rerun) and a won rerun counts toward Fame.
func record_season(org: OrgDefinition, floors: int, kills: int, achievements: int, level: int, victory: bool,
		rerun: int = 0) -> Dictionary:
	var before := fame()
	var pay := MetaRules.residuals(floors, kills, achievements, level, victory,
		org.residuals_mult * (1.0 + StoryBook.RERUN_REWARD * maxi(0, rerun)))
	residuals += pay
	residuals_total += pay
	seasons += 1
	var s := series_stats(org.id).duplicate()
	s.played = int(s.played) + 1
	s.victories = int(s.victories) + (1 if victory else 0)
	s.best_floor = maxi(int(s.best_floor), floors)
	if victory:
		s.best_rerun = maxi(int(s.get("best_rerun", 0)), rerun)
	series[String(org.id)] = s
	var key_name := ""
	if victory and grant_key(org.victory_key):
		key_name = org.victory_key_name
	return {"residuals": pay, "fame_before": before, "fame_after": fame(), "key_name": key_name,
		"earned": claim_challenges()}


## Turns a winning contestant (a RunState player record) into a Lot NPC. Returns the retiree.
func retire(record: Dictionary, org: OrgDefinition, bailouts_used: int, stage_name: String, level: int) -> Dictionary:
	var build := CharacterBuild.from_dict(record.get("build", {}))
	var best: Item = null
	var wear := {}
	for slot: StringName in build.equipment:
		var item := build.equipment[slot] as Item
		wear[String(slot)] = String(item.base)
		if best == null or item.score() > best.score():
			best = item
	# A new retiree is looking for work: the player hires them at a Help Wanted sign in The Lot.
	var retiree := {"name": stage_name, "race": String(build.race), "class": String(build.klass),
		"facility": "", "stars": MetaRules.retirement_stars(org, bailouts_used),
		"org": String(org.id), "level": level, "item": best.to_dict() if best else {}, "season": seasons, "wear": wear}
	retirees.append(retiree)
	claim_challenges()
	return retiree


## A facility's tier: the stars of everyone retired there, capped (0 = not open yet).
## (Accounts Payable stays open at tier 0 with nobody hired: see MetaRules.TEMP_DESK.)
func facility_tier(facility: StringName) -> int:
	var stars := 0
	for r in retirees:
		if StringName(str(r.get("facility", ""))) == facility:
			stars += int(r.get("stars", 1))
	return mini(MetaRules.MAX_TIER, stars)


## A class's Guild Hall tier: the stars of every retiree of that class, capped (0 = still closed).
func guild_tier(klass: StringName) -> int:
	var stars := 0
	for r in retirees:
		if StringName(str(r.get("class", ""))) == klass:
			stars += int(r.get("stars", 1))
	return mini(MetaRules.MAX_TIER, stars)


## The first retiree of a class (the Guild Hall's coach), or {}.
func guild_coach(klass: StringName) -> Dictionary:
	for r in retirees:
		if StringName(str(r.get("class", ""))) == klass:
			return r
	return {}


func retirees_at(facility: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r in retirees:
		if StringName(str(r.get("facility", ""))) == facility:
			out.append(r)
	return out


# --- Staffing (Help Wanted) ---------------------------------------------------------------------

## The staffed Lot facility retiree i works at, or &"" while they're looking for work (older saves'
## "training_guild" retirees count as looking: Guild Halls open by class, not by posting).
func post_of(index: int) -> StringName:
	if index < 0 or index >= retirees.size():
		return &""
	var post := StringName(str(retirees[index].get("facility", "")))
	return post if MetaRules.STAFFED.has(post) else &""


## Indices of retirees who aren't staffing anything.
func looking_for_work() -> Array[int]:
	var out: Array[int] = []
	for i in retirees.size():
		if post_of(i) == &"":
			out.append(i)
	return out


## Why retiree i can't be hired at facility ("" = they can).
func hire_blocker(index: int, facility: StringName) -> String:
	if not MetaRules.STAFFED.has(facility):
		return "Nobody is hiring there."
	if index < 0 or index >= retirees.size():
		return "No such retiree."
	if post_of(index) == facility:
		return "Already works here."
	if retirees_at(facility).size() >= MetaRules.MAX_STAFF:
		return "Fully staffed (%d)." % MetaRules.MAX_STAFF
	return ""


## Puts retiree i to work at a staffed facility (moving them from another one). The facility opens with
## its first hire; its tier is its staff's stars.
func hire(index: int, facility: StringName) -> bool:
	if hire_blocker(index, facility) != "":
		return false
	retirees[index]["facility"] = String(facility)
	return true


## Lets retiree i go: back to looking for work. A facility whose last staffer leaves closes again.
func dismiss(index: int) -> bool:
	if post_of(index) == &"":
		return false
	retirees[index]["facility"] = ""
	return true


# --- Facilities ---------------------------------------------------------------------------------

func drill_level(attribute: StringName) -> int:
	return int(training.get(String(attribute), 0))


## Why the next drill level can't be bought ("" = it can).
func drill_blocker(attribute: StringName) -> String:
	var tier := facility_tier(&"training_guild")
	if tier <= 0:
		return "The Training Guild isn't open. Retire a Fighter or Pyromancer."
	if drill_level(attribute) >= tier:
		return "Tier %d caps drills at +%d. Retire more students to raise it." % [tier, tier]
	if residuals < MetaRules.drill_cost(drill_level(attribute) + 1):
		return "Needs R%d." % MetaRules.drill_cost(drill_level(attribute) + 1)
	return ""


func buy_drill(attribute: StringName) -> bool:
	if not Attributes.ALL.has(attribute) or drill_blocker(attribute) != "":
		return false
	residuals -= MetaRules.drill_cost(drill_level(attribute) + 1)
	training[String(attribute)] = drill_level(attribute) + 1
	return true


func starting_skill_blocker(skill: StringName) -> String:
	if facility_tier(&"training_guild") < MetaRules.STARTING_SKILL_TIER:
		return "Needs a tier %d Training Guild." % MetaRules.STARTING_SKILL_TIER
	if String(skill) == starting_skill:
		return "Already taught."
	if not GameContent.generic_skills().has(skill):
		return "Not a general skill."
	if residuals < MetaRules.STARTING_SKILL_COST:
		return "Needs R%d." % MetaRules.STARTING_SKILL_COST
	return ""


func buy_starting_skill(skill: StringName) -> bool:
	if starting_skill_blocker(skill) != "":
		return false
	residuals -= MetaRules.STARTING_SKILL_COST
	starting_skill = String(skill)
	return true


## Why a replica of retiree i's signature item can't be ordered ("" = it can).
func preorder_blocker(index: int) -> String:
	var tier := facility_tier(&"merch_store")
	if tier <= 0:
		return "The Merch Store isn't open. Hire a retiree at its Help Wanted sign."
	if index < 0 or index >= retirees.size() or (retirees[index].get("item", {}) as Dictionary).is_empty():
		return "Nothing to copy."
	if not preorder.is_empty():
		return "One pre-order per season."
	var item := MetaRules.replica(Item.from_dict(retirees[index].item), tier)
	if residuals < MetaRules.replica_cost(item.rarity):
		return "Needs R%d." % MetaRules.replica_cost(item.rarity)
	return ""


func buy_preorder(index: int) -> bool:
	if preorder_blocker(index) != "":
		return false
	var item := MetaRules.replica(Item.from_dict(retirees[index].item), facility_tier(&"merch_store"))
	residuals -= MetaRules.replica_cost(item.rarity)
	preorder = item.to_dict()
	return true


func loadout_blocker(id: StringName) -> String:
	var entry: Dictionary = MetaRules.LOADOUT.get(id, {})
	if entry.is_empty():
		return "Not stocked."
	var facility := StringName(entry.get("facility", &"merch_store"))
	if facility_tier(facility) < int(entry.tier):
		return "Needs %s at tier %d." % [MetaRules.facility_name(facility), int(entry.tier)] if facility_tier(facility) > 0 \
			else "%s isn't open. Hire a retiree at its Help Wanted sign." % MetaRules.facility_name(facility)
	if int(loadout.get(String(id), 0)) >= int(entry.max):
		return "Limit %d per season." % int(entry.max)
	if residuals < int(entry.cost):
		return "Needs R%d." % int(entry.cost)
	return ""


func buy_loadout(id: StringName) -> bool:
	if loadout_blocker(id) != "":
		return false
	residuals -= int(MetaRules.LOADOUT[id].cost)
	loadout[String(id)] = int(loadout.get(String(id), 0)) + 1
	return true


## Why a Tavern dish can't be ordered ("" = it can): the barman's tier, one order a season, Residuals.
func tavern_blocker(id: StringName) -> String:
	var dish: Dictionary = MetaRules.TAVERN_MENU.get(id, {})
	if dish.is_empty():
		return "Not on the menu."
	var tier := facility_tier(&"tavern")
	if tier < int(dish.tier):
		return "Needs the %s at tier %d." % [MetaRules.facility_name(&"tavern"), int(dish.tier)] if tier > 0 \
			else "The %s has no barman. Hire a retiree at its Help Wanted sign." % MetaRules.facility_name(&"tavern")
	if tavern_order == String(id):
		return "On order for your next season."
	if tavern_order != "":
		return "One order per season. You already have %s coming." % MetaRules.TAVERN_MENU.get(StringName(tavern_order), {}).get("name", "something")
	if residuals < int(dish.cost):
		return "Needs R%d." % int(dish.cost)
	return ""


func buy_tavern(id: StringName) -> bool:
	if tavern_blocker(id) != "":
		return false
	residuals -= int(MetaRules.TAVERN_MENU[id].cost)
	tavern_order = String(id)
	return true


## Kits out a fresh contestant for a new season: drills and the starting skill go on the build; perks
## and (for player 1 only, used up) the pre-order and loadout come back as extras for the player:
## {gold, bailouts, potions, mana_potions, items: Array[Item]}. Ammo goes straight on the build.
func outfit(build: CharacterBuild, first: bool) -> Dictionary:
	var extras := {"gold": 0, "bailouts": 0, "potions": 0, "mana_potions": 0, "items": []}
	for attr: String in training:
		if int(training[attr]) > 0:
			build.train(StringName(attr), int(training[attr]))
	if starting_skill != "":
		build.learn(StringName(starting_skill))
	if has_perk(&"signing_bonus"):
		extras.gold += MetaRules.SIGNING_BONUS_GOLD
	if has_perk(&"union_rep"):
		extras.bailouts += 1
	if has_perk(&"writers_room"):
		build.rerolls_left += MetaRules.WRITERS_ROOM_CHARGES
		build.banishes_left += MetaRules.WRITERS_ROOM_CHARGES
	if not first:
		return extras
	if not preorder.is_empty():
		(extras.items as Array).append(Item.from_dict(preorder))
		preorder = {}
	for id: String in loadout:
		var count := int(loadout[id])
		match StringName(id):
			&"potion": extras.potions += count
			&"mana_potion": extras.mana_potions += count
			_:
				var rounds := int(MetaRules.LOADOUT.get(StringName(id), {}).get("rounds", 0))
				if GameContent.ammo_def(StringName(id)) and rounds > 0:
					build.add_ammo(StringName(id), rounds * count)
	loadout = {}
	var dish: Dictionary = MetaRules.TAVERN_MENU.get(StringName(tavern_order), {})
	if not dish.is_empty():
		build.boons.append_array(PackedStringArray(dish.get("mods", [])))
		extras.bailouts += int(dish.get("bailouts", 0))
	tavern_order = ""
	return extras


## Concierge price multiplier from profile perks.
func price_mult() -> float:
	return MetaRules.GREEN_ROOM_DISCOUNT if has_perk(&"green_room_discount") else 1.0


# --- Orientation --------------------------------------------------------------------------------

## Marks an Orientation tip as shown; false if it already was.
func see_tip(id: String) -> bool:
	if tips_seen.has(id):
		return false
	tips_seen[id] = true
	return true


## Options > Video > "Show tips again": every tip may appear once more.
func reset_tips() -> void:
	tips_seen.clear()


# --- Central thread -----------------------------------------------------------------------------

func prop_master_open() -> bool:
	return int(series_stats(MetaRules.PROP_MASTER_ORG).best_floor) >= MetaRules.PROP_MASTER_FLOOR


func network_ready() -> bool:
	for key in MetaRules.NETWORK_KEYS:
		if not has_key(key):
			return false
	return true


## Opens the Network Door once (pays out); false if a key is missing or it's already open.
func open_network() -> bool:
	if not network_ready() or has_key(MetaRules.NETWORK_OPENED):
		return false
	grant_key(MetaRules.NETWORK_OPENED)
	residuals += MetaRules.NETWORK_REWARD
	residuals_total += MetaRules.NETWORK_REWARD
	return true


# --- Persistence --------------------------------------------------------------------------------

func _bind_notes() -> void:
	notes.persist = persist
	notes.owner_save = save


func to_dict() -> Dictionary:
	return {"version": VERSION, "grandfathered": grandfathered, "notes": notes.to_dict(), "residuals": residuals,
		"residuals_total": residuals_total, "seasons": seasons, "series": series, "ledger": ledger, "unlocks": unlocks,
		"training": training, "starting_skill": starting_skill, "preorder": preorder, "loadout": loadout, "tavern_order": tavern_order,
		"retirees": retirees, "tips_seen": tips_seen}


## Brings older save data up to VERSION. Version 0 is the pre-M5 field_notes.json itself.
static func migrate(data: Dictionary) -> Dictionary:
	var d := data.duplicate(true)
	var version := int(d.get("version", 0)) if d.has("notes") or d.has("residuals") else 0
	if version == 0:
		d = {"version": 1, "grandfathered": true, "notes": data.duplicate(true)}
	return d


static func from_dict(data: Dictionary) -> Profile:
	var d := migrate(data)
	var p := Profile.new()
	p.grandfathered = bool(d.get("grandfathered", false))
	p.notes = FieldNotes.from_dict(d.get("notes", {}) if d.get("notes", {}) is Dictionary else {})
	p.residuals = maxi(0, int(d.get("residuals", 0)))
	p.residuals_total = maxi(p.residuals, int(d.get("residuals_total", 0)))
	p.seasons = maxi(0, int(d.get("seasons", 0)))
	var raw_series: Dictionary = d.get("series", {})
	for org: Variant in raw_series:
		var s: Dictionary = raw_series[org]
		p.series[str(org)] = {"played": int(s.get("played", 0)), "victories": int(s.get("victories", 0)),
			"best_floor": int(s.get("best_floor", 0))}
	for key: Variant in d.get("ledger", {}):
		p.ledger[str(key)] = true
	for key: Variant in d.get("unlocks", {}):
		p.unlocks[str(key)] = true
	var raw_training: Dictionary = d.get("training", {})
	for attr: Variant in raw_training:
		p.training[str(attr)] = clampi(int(raw_training[attr]), 0, MetaRules.MAX_TIER)
	p.starting_skill = str(d.get("starting_skill", ""))
	p.preorder = d.get("preorder", {}) if d.get("preorder", {}) is Dictionary else {}
	var raw_loadout: Dictionary = d.get("loadout", {})
	for id: Variant in raw_loadout:
		p.loadout[str(id)] = int(raw_loadout[id])
	p.tavern_order = str(d.get("tavern_order", ""))
	if not MetaRules.TAVERN_MENU.has(StringName(p.tavern_order)):
		p.tavern_order = ""
	for r: Variant in d.get("retirees", []):
		if r is Dictionary:
			p.retirees.append(r)
	var raw_tips: Variant = d.get("tips_seen", {})
	if raw_tips is Dictionary:
		for id: Variant in raw_tips:
			p.tips_seen[str(id)] = true
	p._bind_notes()
	return p


## Loads the profile, or migrates the pre-M5 field notes into a new (grandfathered) one, or starts fresh.
static func load_from(p_path: String = DEFAULT_PATH, legacy_path: String = LEGACY_NOTES_PATH) -> Profile:
	var profile := Profile.new()
	var source := p_path if FileAccess.file_exists(p_path) else (legacy_path if legacy_path != "" and FileAccess.file_exists(legacy_path) else "")
	if source != "":
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(source)) == OK and json.data is Dictionary:
			profile = from_dict(json.data)
		else:
			push_warning("Profile: %s is unreadable; starting fresh" % source)
	profile.path = p_path
	return profile


## Options > Game > Reset career. In-memory profiles (bots, scenarios) are replaced without touching disk.
static func reset_career() -> Profile:
	if active == null or active.persist:
		return wipe()
	RunState.delete_save()
	RunState.current = null
	active = Profile.new()
	active.persist = false
	active._bind_notes()
	FieldNotes.active = active.notes
	return active


## Deletes the profile, the pre-M5 field notes and the saved season,
## then makes a fresh (not grandfathered) profile the active one and saves it. Settings and key
## bindings are left alone.
static func wipe(p_path: String = DEFAULT_PATH, legacy_path: String = LEGACY_NOTES_PATH, run_path: String = "") -> Profile:
	for file: String in [p_path, legacy_path]:
		if file != "" and FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	RunState.delete_save(run_path)
	RunState.current = null
	var profile := Profile.new()
	profile.path = p_path
	active = profile
	FieldNotes.active = profile.notes
	profile.save()
	return profile


func save() -> bool:
	if not persist:
		return false
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_warning("Profile: can't write %s" % path)
		return false
	file.store_string(JSON.stringify(to_dict(), "\t"))
	return true
