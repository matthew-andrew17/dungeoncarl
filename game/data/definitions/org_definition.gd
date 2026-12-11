class_name OrgDefinition
extends Resource
## A show-runner org: the production company running the season (GAME_DESIGN §3). Pure data:
## multipliers on floors, mobs, loot, XP, timer and prices, plus the difficulty ramp per depth.
## The text fields are the show-runners' voice (they care about the show, not the dungeon).

const DEFAULT_BIOME := "res://data/biomes/sewers.tres"

@export var id: StringName = &""
@export var display_name: String = ""
## Show-runner pitch shown when picking the season.
@export_multiline var tagline: String = ""
## Show-runner sign-off stamped on the death screen ("CANCELLED") and the victory screen.
@export var cancelled_line: String = ""
@export var renewed_line: String = ""
## Colour of the show-runner's ON AIR banner and picker entry.
@export var accent: Color = Color(1.0, 0.35, 0.35)
## Who speaks for the show-runner on air (bark speaker "showrunner").
@export var showrunner_name: String = "The Producer"
## Genre the show-runner thinks it is making (title-screen picker).
@export var genre: String = ""

@export_group("Season")
@export var season_floors: int = 5
## The show's sets, in order: the season's floors are split evenly across them (biome_for), and the
## final floor's boss comes from the last one.
@export var biomes: Array[BiomeDefinition] = []
## Sponsor Bailouts (revives) each contestant starts the run with.
@export var bailouts: int = 1

@export_group("Floors")
@export var floor_size_mult: float = 1.0
## Encounter budget multiplier (mob density).
@export var budget_mult: float = 1.0
@export var loot_mult: float = 1.0
@export var xp_mult: float = 1.0
@export var shop_price_mult: float = 1.0
## Floor where unclassed contestants get the Casting Call (pick a class).
@export var casting_call_floor: int = 1
## A Green Room (shop + save point) on every Nth floor (StoryBook.has_green_room);
## 1 = every floor. Playtest 2026-12-10: one on every floor was too many.
@export var green_room_every: int = 2
## 0 = fully lit floors. Above 0, unlit floor is this dark: it shrinks contestant vision and enemy
## notice range (LightMap). Lamps light rooms, the start, the Green Room and the stairs.
@export_range(0.0, 0.9) var darkness: float = 0.0
## Chance a pack gets a leader (elite stats, an aura that buffs its pack mates).
@export_range(0.0, 1.0) var elite_chance: float = 0.25
## Extra item rarity shift (in LootRoller depth steps) on top of loot_mult.
@export var rarity_bonus: float = 0.0
## Multiplier on every enemy's item_drop_chance (Gravemark: fewer enemies, so each one drops more often).
@export var item_drop_mult: float = 1.0

@export_group("Stealth")
## See StealthRules. Spotting a contestant alerts unaware enemies this close that can see the spotter.
@export var alarm_radius: float = 0.0
## Multiplier on melee ambush damage, and the minimum ambush multiplier for every other attack.
@export var melee_ambush: float = 1.0
@export var ranged_ambush: float = 1.0
## Extra XP and gold (fraction) for kills on enemies that never noticed anyone.
@export var unseen_bonus: float = 0.0
## Critics' Choice: land this many ambush hits (on enemies that hadn't noticed anyone) on one floor
## and every contestant banks a Silver box at the stairs (0: off).
@export var critics_ambushes: int = 0
## Clean Exit: taking the stairs pays this share of the XP of every living enemy that never noticed
## anyone (0: off). Sneaking past is a real option, not just a slower kill.
@export var clean_exit_xp: float = 0.0

@export_group("Show quest")
## Express Delivery: reach the stairs with at least this share of the strike timer left and every
## contestant banks a Bronze box (0: off). Critics' Choice lives in the Stealth group.
@export_range(0.0, 0.9) var express_fraction: float = 0.0
## Finding the floor's story prop banks a box of this tier (LootBox.Tier) on every contestant (-1: off).
## Playtest 3: Hollowmere reached floor 3 with almost no items; every floor's story beat now pays one.
@export_range(-1, 3) var story_box: int = -1

@export_group("Meta")
## Series format (GAME_DESIGN §3): "season" (roguelike, permadeath) is the only one built; "campaign"
## (persistent character) is reserved for M8.
@export var format: StringName = &"season"
## Residuals paid per season are multiplied by this (harder shows pay better).
@export var residuals_mult: float = 1.0
## Ledger key (Profile.ledger) granted the first time a season with this show is won ("" = none).
@export var victory_key: StringName = &""
## What the key is called on the Wall of Fame and the Network Door.
@export var victory_key_name: String = ""

@export_group("Strike timer")
## Seconds on the strike timer at depth 1 before timer_mult, and the extra per depth.
@export var base_timer: float = 480.0
@export var timer_per_depth: float = 30.0
@export var timer_mult: float = 1.0

@export_group("Difficulty ramp")
@export var enemy_health_mult: float = 1.0
@export var enemy_damage_mult: float = 1.0
## Extra enemy health / damage per level beyond the first (0.15 = +15% per level). An enemy's level is
## the floor's depth give or take one (EnemyLevel), so this is also the per-floor ramp on average.
@export var health_per_depth: float = 0.15
@export var damage_per_depth: float = 0.08
## A step up once the tutorial floor is behind you: extra enemy health / damage on floors 2+ only
## (floor 1, before the class pick, stays as gentle as it is).
@export var post_tutorial_health: float = 0.15
@export var post_tutorial_damage: float = 0.15


## The set a floor is shot on. Depths past the season (debug) stay on the last biome.
func biome_for(depth: int) -> BiomeDefinition:
	if biomes.is_empty():
		return load(DEFAULT_BIOME) as BiomeDefinition
	var i := clampi((maxi(1, depth) - 1) * biomes.size() / maxi(1, season_floors), 0, biomes.size() - 1)
	return biomes[i]


## Every enemy that can appear in this season (bestiary roster), boss included.
func enemy_roster() -> Array[EnemyDefinition]:
	var out: Array[EnemyDefinition] = []
	var sets: Array = Array(biomes) if not biomes.is_empty() else [biome_for(1)]
	for b: BiomeDefinition in sets:
		for def: EnemyDefinition in b.enemies.values():
			if not out.has(def):
				out.append(def)
		if b.boss and not out.has(b.boss):
			out.append(b.boss)
	return out


## Scale for an enemy of this level; floor_depth (0 = same as the level) decides the post-tutorial step.
func enemy_health_scale(depth: int, floor_depth: int = 0) -> float:
	return enemy_health_mult * (1.0 + health_per_depth * maxi(0, depth - 1)) * \
		(1.0 + (post_tutorial_health if _past_tutorial(depth, floor_depth) else 0.0))


func enemy_damage_scale(depth: int, floor_depth: int = 0) -> float:
	return enemy_damage_mult * (1.0 + damage_per_depth * maxi(0, depth - 1)) * \
		(1.0 + (post_tutorial_damage if _past_tutorial(depth, floor_depth) else 0.0))


static func _past_tutorial(depth: int, floor_depth: int) -> bool:
	return (floor_depth if floor_depth > 0 else depth) >= 2


func strike_time(depth: int) -> float:
	return (base_timer + timer_per_depth * maxi(0, depth - 1)) * timer_mult


func scaled_amount(amount: int, mult: float) -> int:
	return maxi(0, roundi(amount * mult))


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	var who := String(id) if id != &"" else resource_path
	if id == &"" or display_name.strip_edges() == "":
		errors.append("%s: id and display_name are required" % who)
	if cancelled_line.strip_edges() == "" or renewed_line.strip_edges() == "":
		errors.append("%s: cancelled_line and renewed_line are required (death/victory screens)" % who)
	if season_floors < 1:
		errors.append("%s: season_floors must be at least 1" % who)
	if bailouts < 0:
		errors.append("%s: bailouts can't be negative" % who)
	if green_room_every < 1:
		errors.append("%s: green_room_every must be at least 1" % who)
	if casting_call_floor < 1:
		errors.append("%s: casting_call_floor must be at least 1" % who)
	for field: String in ["floor_size_mult", "budget_mult", "loot_mult", "xp_mult", "shop_price_mult",
			"timer_mult", "enemy_health_mult", "enemy_damage_mult", "item_drop_mult"]:
		var v := float(get(field))
		if v <= 0.0 or v > 4.0:
			errors.append("%s: %s %.2f is outside (0, 4]" % [who, field, v])
	if floor_size_mult < 0.75:
		errors.append("%s: floor_size_mult below 0.75 makes floors too small for the generator" % who)
	if strike_time(1) < 120.0:
		errors.append("%s: strike timer %.0fs at depth 1 is not generous (min 120s)" % [who, strike_time(1)])
	if residuals_mult <= 0.0 or residuals_mult > 4.0:
		errors.append("%s: residuals_mult %.2f is outside (0, 4]" % [who, residuals_mult])
	if format != &"season":
		errors.append("%s: format '%s' isn't built yet (only 'season')" % [who, format])
	if (victory_key == &"") != (victory_key_name.strip_edges() == ""):
		errors.append("%s: victory_key and victory_key_name go together" % who)
	if darkness < 0.0 or darkness > 0.9:
		errors.append("%s: darkness %.2f is outside [0, 0.9] (players must always see something)" % [who, darkness])
	if elite_chance < 0.0 or elite_chance > 1.0:
		errors.append("%s: elite_chance must be a probability" % who)
	if critics_ambushes < 0 or clean_exit_xp < 0.0 or clean_exit_xp > 1.0:
		errors.append("%s: critics_ambushes must be >= 0 and clean_exit_xp in [0, 1]" % who)
	if alarm_radius < 0.0 or unseen_bonus < 0.0 or melee_ambush < 1.0 or ranged_ambush < 1.0:
		errors.append("%s: stealth fields can only reward stealth (alarm/bonus >= 0, ambush >= 1)" % who)
	if story_box < -1 or story_box > LootBox.Tier.PLATINUM:
		errors.append("%s: story_box %d must be -1 (off) or a LootBox tier up to Platinum" % [who, story_box])
	if biomes.is_empty():
		errors.append("%s: needs at least one biome" % who)
	if biomes.size() > season_floors:
		errors.append("%s: more biomes than floors (some would never be visited)" % who)
	for b in biomes:
		if b == null:
			errors.append("%s: null biome in the list" % who)
	if health_per_depth < 0.0 or damage_per_depth < 0.0:
		errors.append("%s: the difficulty ramp can't go down with depth" % who)
	return errors
