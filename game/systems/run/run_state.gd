class_name RunState
extends RefCounted
## The current season (run): everything that survives floor transitions and is saved for
## suspend/resume (GAME_DESIGN §2 "Run length"). Pure data plus JSON; scenes read and write it.
## Saved at every stairs transition (resume at the floor start) and when the party first enters a
## Green Room (resume there, with the floor's explored map, kills and broken props remembered).

const VERSION := 1
const SAVE_PATH := "user://run_save.json"
const STAT_KEYS: Array[String] = ["kills", "deaths", "damage_taken", "floors", "gold", "bailouts_used",
	"potions_used", "items_bought", "bosses", "items_found", "boxes_opened", "patrons_signed", "finishers", "critics_boxes", "express_boxes", "unseen_kills", "clean_exit_xp"]

## The run in progress (null in the M0 arena and before a run starts). Survives scene reloads.
static var current: RunState = null
## Species picked on the title screen; new contestants (empty "build" records) start as it.
static var chosen_race: StringName = &"human"
## Body type picked on the title screen (ContestantLook.BODY_TYPES) for new contestants.
static var chosen_body: StringName = &"male"
## Show-runner picked on the title screen for the next new season.
static var chosen_org: StringName = &"velocorp"
## Season and rerun picked on the title screen for the next new season (-1: the career's default,
## Profile.story_season / default_rerun).
static var chosen_season: int = -1
static var chosen_rerun: int = -1
## Where save / has_save / load_from / delete_save default to (scenarios redirect it).
static var save_path: String = SAVE_PATH

var run_seed: int = 0
var org_id: StringName = &""
var season_floors: int = 5
## Which season of the show's storyline this run plays (StoryBook; 1 = the first). Set from the
## career (Profile.story_season) when the run starts; old saves load as season 1.
var story_season: int = 1
## Which rerun of that season (0 = its first airing): harder enemies, more XP and Residuals.
var story_rerun: int = 0
## Depths whose story prop was picked up this run (the pause menu's Quests tab).
var story_found: Array[int] = []
## The season premiere splash has been shown (once per run, even across a resume).
var premiered := false
var default_bailouts: int = 1
var depth: int = 1
## Game-time seconds played this run.
var elapsed: float = 0.0
var stats: Dictionary = {}
## Per player: {gold, xp, potions, mana_potions, bailouts, health (0..1), alive, source + device
## (PlayerInput), build (CharacterBuild.to_dict; {} = a fresh contestant of chosen_race), boxes (unopened
## loot box tiers), hype (0..100), patron (id or ""), favour (points with that patron)}.
var players: Array[Dictionary] = []
## The run's AchievementBook (to_dict form).
var achievements: Dictionary = {}
## Resume point on the current floor: {depth, spawn ("start" / "green_room"), dead: [enemy keys],
## broken: [prop keys], fog: {size, data}, timer_left, cleared}.
var checkpoint: Dictionary = {}
## One entry per finished floor: {depth, time, damage_taken, kills, level} (difficulty benchmark).
var floor_log: Array[Dictionary] = []
## "" while running, then "victory" or "dead".
var outcome: String = ""
## Automated runs (bots, smoke tests) never write the save file.
var persist: bool = true


static func create(p_seed: int, org: OrgDefinition, p_story_season: int = 1, p_story_rerun: int = 0) -> RunState:
	var run := RunState.new()
	run.run_seed = p_seed
	run.org_id = org.id
	run.story_season = maxi(1, p_story_season)
	run.story_rerun = maxi(0, p_story_rerun)
	run.season_floors = org.season_floors
	run.default_bailouts = org.bailouts
	for key in STAT_KEYS:
		run.stats[key] = 0
	run.begin_floor(1)
	return run


func player(index: int) -> Dictionary:
	while players.size() <= index:
		players.append({"gold": 0, "xp": 0, "potions": 0, "mana_potions": 0, "bailouts": default_bailouts,
			"health": 1.0, "alive": true, "source": -1, "device": 0, "build": {}, "boxes": [], "hype": 0.0,
			"patron": "", "favour": 0, "patron_best": 0})
	return players[index]


func add_stat(key: String, amount: int = 1) -> void:
	stats[key] = int(stats.get(key, 0)) + amount


func begin_floor(p_depth: int) -> void:
	depth = maxi(1, p_depth)
	checkpoint = {"depth": depth, "spawn": "start", "dead": [], "broken": [], "fog": {}, "timer_left": -1.0, "cleared": false, "guild": {}}


func is_final_floor() -> bool:
	return depth >= season_floors


## Compresses an explored-cells array for the checkpoint.
static func pack_bytes(bytes: PackedByteArray) -> Dictionary:
	return {"size": bytes.size(), "data": Marshalls.raw_to_base64(bytes.compress(FileAccess.COMPRESSION_DEFLATE))}


static func unpack_bytes(packed: Dictionary) -> PackedByteArray:
	if not packed.has("data"):
		return PackedByteArray()
	var raw := Marshalls.base64_to_raw(String(packed.data))
	return raw.decompress(int(packed.get("size", 0)), FileAccess.COMPRESSION_DEFLATE)


func to_dict() -> Dictionary:
	return {
		"version": VERSION, "seed": run_seed, "org": String(org_id), "season_floors": season_floors, "story_season": story_season, "story_rerun": story_rerun, "story_found": story_found, "premiered": premiered,
		"default_bailouts": default_bailouts, "depth": depth, "elapsed": elapsed, "stats": stats,
		"players": players, "achievements": achievements, "checkpoint": checkpoint,
		"floor_log": floor_log, "outcome": outcome,
	}


## Returns null (with a warning) if the data is from another version or malformed.
static func from_dict(d: Dictionary) -> RunState:
	if int(d.get("version", -1)) != VERSION or not d.has("seed") or not d.has("checkpoint"):
		push_warning("RunState: save data is from another version or incomplete; ignoring it")
		return null
	var run := RunState.new()
	run.run_seed = int(d.seed)
	run.org_id = StringName(String(d.get("org", "")))
	run.season_floors = int(d.get("season_floors", 5))
	run.story_season = maxi(1, int(d.get("story_season", 1)))
	run.story_rerun = maxi(0, int(d.get("story_rerun", 0)))
	run.premiered = bool(d.get("premiered", false))
	for depth: Variant in d.get("story_found", []):
		run.story_found.append(int(depth))
	run.default_bailouts = int(d.get("default_bailouts", 1))
	run.depth = int(d.get("depth", 1))
	run.elapsed = float(d.get("elapsed", 0.0))
	for key in STAT_KEYS:
		run.stats[key] = int((d.get("stats", {}) as Dictionary).get(key, 0))
	for p: Dictionary in d.get("players", []):
		run.players.append({"gold": int(p.get("gold", 0)), "xp": int(p.get("xp", 0)), "potions": int(p.get("potions", 0)),
			"mana_potions": int(p.get("mana_potions", 0)),
			"bailouts": int(p.get("bailouts", 0)), "health": float(p.get("health", 1.0)), "alive": bool(p.get("alive", true)),
			"source": int(p.get("source", -1)), "device": int(p.get("device", 0)),
			"build": p.get("build", {}) if p.get("build", {}) is Dictionary else {},
			"boxes": Array(p.get("boxes", [])).map(func(t: Variant) -> int: return int(t)),
			"hype": float(p.get("hype", 0.0)), "patron": String(p.get("patron", "")), "favour": int(p.get("favour", 0)),
			"patron_best": int(p.get("patron_best", 0))})
	run.achievements = d.get("achievements", {})
	var cp: Dictionary = d.checkpoint
	run.checkpoint = {"depth": int(cp.get("depth", run.depth)), "spawn": String(cp.get("spawn", "start")),
		"dead": Array(cp.get("dead", [])), "broken": Array(cp.get("broken", [])), "fog": cp.get("fog", {}),
		"timer_left": float(cp.get("timer_left", -1.0)), "cleared": bool(cp.get("cleared", false)),
		"guild": cp.get("guild", {}) if cp.get("guild", {}) is Dictionary else {}}
	for entry: Dictionary in d.get("floor_log", []):
		run.floor_log.append(entry)
	run.outcome = String(d.get("outcome", ""))
	return run


func save(path: String = "") -> bool:
	if not persist:
		return false
	path = path if path != "" else save_path
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_warning("RunState: can't write %s (%s)" % [path, error_string(FileAccess.get_open_error())])
		return false
	file.store_string(JSON.stringify(to_dict()))
	return true


static func has_save(path: String = "") -> bool:
	return FileAccess.file_exists(path if path != "" else save_path)


## Returns null (with a warning) if there's no readable save.
static func load_from(path: String = "") -> RunState:
	path = path if path != "" else save_path
	if not FileAccess.file_exists(path):
		return null
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not (json.data is Dictionary):
		push_warning("RunState: %s is corrupt (%s); ignoring it" % [path, json.get_error_message()])
		return null
	return from_dict(json.data)


static func delete_save(path: String = "") -> void:
	path = path if path != "" else save_path
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
