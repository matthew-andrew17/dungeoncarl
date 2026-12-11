class_name StoryBook
extends RefCounted
## One season of a show's storyline (data/stories/<org>.json holds every season, in order). Seasons
## are persistent per show: you play season N+1 once you've won season N (Profile.story_season), and
## each season can make the show harder (difficulty: enemy health / damage / level) and shoot on a
## different mix of sets (biomes). A season you've won can be aired again as a rerun ("Season 1:
## Hostile Takeover (Rerun 2)"): same story, a notch harder per rerun (RERUN_*), and it pays more XP,
## Residuals and Fame (reward_mult). Players pick the rerun on the title screen (Profile.rerun_cap
## says how far they may go); past the last written season the career defaults to the hardest rerun
## until the writers catch up.
##
## A season opens with a premiere splash (SeasonPremiere: the show, the season title, the cast), then
## has one chapter per floor, told by the show-runner. Each floor opens with one story beat (floor_beat:
## the chapter's intro and its goal), and hides one story prop (a memo, a script page) that is shown as a document, filed
## in the pause menu's Quests page and the Notebook, and pays a little hype; finding it plays the reaction and teases the next
## floor (found_beat, from the cliffhanger). Beating the boss plays the finale. Pure apart from reading the file; unit tested.

const DIR := "res://data/stories"
const BIOME_DIR := "res://data/biomes"
const PROP_KINDS: Array[String] = ["memo", "script", "letter", "report", "ledger", "slide", "timesheet", "deed"]
## Seconds a story line stays on air: long enough to read, at least the HUD's usual banner time.
const READ_BASE := 3.5
const READ_CHARS_PER_SECOND := 16.0
## Each rerun past the last written season: enemy health / damage up by these shares, levels up by one.
const RERUN_HEALTH := 0.15
const RERUN_DAMAGE := 0.1
const RERUN_LEVEL := 1
## Each rerun: XP and Residuals up by this share (Profile.record_season, LootDropper.xp_mult).
const RERUN_REWARD := 0.25
## The hardest rerun a show offers.
const MAX_RERUN := 5
## Code-drawn cast portraits (CastPortrait) a cast member can name as "look" instead of a "sprite".
const PORTRAIT_LOOKS: Array[String] = ["corporate_bro", "system_ai", "auteur", "missing_poster", "contestant", "intern"]
## Costumes a chapter's story character can wear on the floor (StoryNpc.OUTFITS).
const NPC_OUTFITS: Array[String] = ["intern"]
## The System AI can butt into any season's dialogue, cast list or not (it runs every floor).
const SYSTEM_AI := {"name": "The System AI", "role": "Runs the dungeon", "look": "system_ai",
	"line": "Administers every floor for whoever pays the bills. Has opinions about you."}
## Story dialogue (StoryDialogue): lines per exchange and characters per speech bubble.
const DIALOGUE_MAX_LINES := 5
const DIALOGUE_MAX_CHARS := 200

static var _cache := {}

var org: StringName = &""
## The written season (1 = the first) and how many times it has been rerun (0 = its first airing).
var written := 1
var rerun := 0
var title := ""
## The logline, and the premise: two or three sentences that explain who everyone is and what's going on.
var blurb := ""
var premise := ""
var finale := ""
## The finale as a dialogue ([{speaker, text}]); empty: the host says `finale`.
var finale_dialogue: Array[Dictionary] = []
## The cast member who hosts (the show-runner: Chad, Viktor). Speaks every line nobody else was given.
var host := ""
## [{name, role, line, sprite or look}] for the premiere splash and the pause menu's Cast tab. sprite is
## an ActorSprite sheet; look is one of PORTRAIT_LOOKS, drawn in code.
var cast: Array[Dictionary] = []
## Multipliers and level offset for every enemy this season (before the rerun ramp).
var enemy_health := 1.0
var enemy_damage := 1.0
var enemy_level := 0
## Biome ids this season is shot on, in order (empty: the org's own sets).
var biome_ids: Array[String] = []
## [{title, set, objective, intro, dialogue, prop: {kind, title, text}, found, found_dialogue, cliffhanger}].
## set is the biome the floor is shot on (the validator checks it against biome_for, so the story follows
## the floors), and objective says what the episode asks of you ("Infiltrate the Sewers and find...").
## dialogue / found_dialogue ([{speaker, text}], speaker a cast name or SYSTEM_AI) are the floor's plot
## beat and the prop reaction as played in the pop-up dialogue box (StoryDialogue); intro / found +
## cliffhanger are the same beats as one ON AIR banner line (automated runs) and the Quests tab.
## Optional boss_dialogue: the exchange when a set's boss falls on that (non-final) floor, so a mid-season
## boss is part of the plot; the finale covers the last floor.
var chapters: Array[Dictionary] = []


## The given season of a show's story (1-based) on its given rerun. A season past the last written one
## (older saves counted reruns that way) is the last one, rerun once more per season past it. An empty
## book when the show has no story file.
static func load_for(org_id: StringName, season: int = 1, p_rerun: int = 0, dir: String = DIR) -> StoryBook:
	var seasons := _seasons(org_id, dir)
	if seasons.is_empty():
		return StoryBook.new()
	var n := maxi(1, season)
	var book := from_dict(seasons[mini(n, seasons.size()) - 1], org_id)
	book.rerun = clampi(maxi(0, p_rerun) + maxi(0, n - seasons.size()), 0, MAX_RERUN)
	return book


## The story of a run (its show, season and rerun); cached.
static func for_run(run: RunState) -> StoryBook:
	if run == null:
		return StoryBook.new()
	var key := "%s:%d:%d" % [run.org_id, run.story_season, run.story_rerun]
	if not _cache.has(key):
		_cache[key] = load_for(run.org_id, run.story_season, run.story_rerun)
	return _cache[key]


## How many seasons are written for a show.
static func season_count(org_id: StringName, dir: String = DIR) -> int:
	return _seasons(org_id, dir).size()


static func _seasons(org_id: StringName, dir: String) -> Array:
	var path := "%s/%s.json" % [dir, org_id]
	if org_id == &"" or not FileAccess.file_exists(path):
		return []
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not (json.data is Dictionary):
		push_warning("StoryBook: %s is unreadable" % path)
		return []
	return (json.data as Dictionary).get("seasons", [])


## One written season (the "seasons" entry of a story file).
static func from_dict(data: Dictionary, org_id: StringName = &"") -> StoryBook:
	var book := StoryBook.new()
	book.org = org_id if org_id != &"" else StringName(str(data.get("org", "")))
	book.written = int(data.get("season", 1))
	book.title = str(data.get("title", ""))
	book.blurb = str(data.get("blurb", ""))
	book.premise = str(data.get("premise", ""))
	book.finale = str(data.get("finale", ""))
	book.finale_dialogue = _lines(data.get("finale_dialogue", []))
	book.host = str(data.get("host", ""))
	for c: Variant in data.get("cast", []):
		if c is Dictionary:
			book.cast.append(c)
	var diff: Dictionary = data.get("difficulty", {}) if data.get("difficulty", {}) is Dictionary else {}
	book.enemy_health = float(diff.get("enemy_health", 1.0))
	book.enemy_damage = float(diff.get("enemy_damage", 1.0))
	book.enemy_level = int(diff.get("enemy_level", 0))
	for b: Variant in data.get("biomes", []):
		book.biome_ids.append(str(b))
	for c: Variant in data.get("chapters", []):
		if c is Dictionary:
			book.chapters.append(c)
	if book.host == "" and not book.cast.is_empty():
		book.host = str(book.cast[0].get("name", ""))
	return book


static func _lines(raw: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if raw is Array:
		for l: Variant in raw:
			if l is Dictionary:
				out.append(l)
	return out


## Every written season of every show, by org id then season (the Notebook lists them in this order).
static func all(dir: String = DIR) -> Array[StoryBook]:
	var out: Array[StoryBook] = []
	var files := Array(DirAccess.get_files_at(dir))
	files.sort()
	for f: String in files:
		if f.ends_with(".json"):
			var org_id := StringName(f.get_basename())
			for i in season_count(org_id, dir):
				out.append(load_for(org_id, i + 1, 0, dir))
	return out


func reruns() -> int:
	return rerun


func is_rerun() -> bool:
	return rerun > 0


## "Season 1: Hostile Takeover", or "Season 1: Hostile Takeover (Rerun 2)".
func season_label() -> String:
	return "Season %d: %s%s" % [written, title, rerun_tag()]


## " (Rerun 2)", or "" on a first airing.
func rerun_tag() -> String:
	return " (Rerun %d)" % rerun if is_rerun() else ""


## XP and Residuals on this airing: x1.25 per rerun.
func reward_mult() -> float:
	return 1.0 + RERUN_REWARD * rerun


func health_mult() -> float:
	return enemy_health * (1.0 + RERUN_HEALTH * reruns())


func damage_mult() -> float:
	return enemy_damage * (1.0 + RERUN_DAMAGE * reruns())


func level_bonus() -> int:
	return enemy_level + RERUN_LEVEL * reruns()


## The set a floor is shot on this season: its own biome mix, else the org's.
func biome_for(p_org: OrgDefinition, depth: int) -> BiomeDefinition:
	if biome_ids.is_empty():
		return p_org.biome_for(depth)
	var i := clampi((maxi(1, depth) - 1) * biome_ids.size() / maxi(1, p_org.season_floors), 0, biome_ids.size() - 1)
	return load("%s/%s.tres" % [BIOME_DIR, biome_ids[i]]) as BiomeDefinition


## Whether a floor ends with a boss guarding the exit: the last floor of every set (its biome's
## boss; playtest 2026-12-07: the first set's boss never appeared) and the season's final floor.
func is_boss_floor(p_org: OrgDefinition, depth: int) -> bool:
	return depth >= p_org.season_floors or biome_for(p_org, depth + 1) != biome_for(p_org, depth)


## Whether a floor has a Green Room: every OrgDefinition.green_room_every floors from floor 1 (2: floors
## 1, 3, 5), so the first floor's gold is spent before floor 2 and a shop is never more than a floor back.
func has_green_room(p_org: OrgDefinition, depth: int) -> bool:
	return (depth - 1) % maxi(1, p_org.green_room_every) == 0


## Whether a floor has a Guild Hall: one per set, on its first floor from the Casting Call on that
## isn't a boss floor (playtest 2026-12-07: one on every floor was too many). Depends only on the
## show and the season, so a seed still gives the same floor whatever the career has unlocked.
func has_guild(p_org: OrgDefinition, depth: int) -> bool:
	if depth < p_org.casting_call_floor or is_boss_floor(p_org, depth):
		return false
	var here := biome_for(p_org, depth)
	for d in range(p_org.casting_call_floor, depth):
		if biome_for(p_org, d) == here and not is_boss_floor(p_org, d):
			return false
	return true


## Whether the way out of a floor leads up (BiomeDefinition.elevation): toward the next floor's set
## when it sits higher or lower; within one set, the way the season is heading overall (the sewers'
## floors climb toward the office); down when the whole season is on one level.
func exit_goes_up(p_org: OrgDefinition, depth: int) -> bool:
	var here := biome_for(p_org, depth).elevation
	if depth < p_org.season_floors:
		var next := biome_for(p_org, depth + 1).elevation
		if next != here:
			return next > here
	var first := biome_for(p_org, 1).elevation
	var last := biome_for(p_org, p_org.season_floors).elevation
	return last > first


## The season's levels in order, one entry per run of floors on the same set: [{from, to, biome}].
## The premiere and the Quests tab show it ("Floors 1-3: The Sewers, 4-5: The Cubicle Farm").
func route(p_org: OrgDefinition) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for d in range(1, p_org.season_floors + 1):
		var b := biome_for(p_org, d)
		if not out.is_empty() and out[-1].biome == b:
			out[-1].to = d
		else:
			out.append({"from": d, "to": d, "biome": b})
	return out


## Every set this season is shot on, in order.
func biomes(p_org: OrgDefinition) -> Array[BiomeDefinition]:
	var out: Array[BiomeDefinition] = []
	for d in range(1, p_org.season_floors + 1):
		var b := biome_for(p_org, d)
		if not out.has(b):
			out.append(b)
	return out


func is_empty() -> bool:
	return chapters.is_empty()


func has_chapter(depth: int) -> bool:
	return depth >= 1 and depth <= chapters.size()


func chapter(depth: int) -> Dictionary:
	return chapters[depth - 1] if has_chapter(depth) else {}


## The show-runner's one story beat when a floor starts: the chapter's intro and its goal
## ("GOAL: Infiltrate the Sewers and find..."). One beat per floor, so the plot moves once.
func floor_beat(depth: int) -> String:
	if not has_chapter(depth):
		return ""
	var text := str(chapter(depth).get("intro", ""))
	if objective(depth) != "":
		text += "\nGOAL: " + objective(depth)
	return text


## The reaction when a floor's story prop is picked up, with a tease of what's next (the cliffhanger).
func found_beat(depth: int) -> String:
	if not has_chapter(depth):
		return ""
	var text := str(chapter(depth).get("found", ""))
	var next := str(chapter(depth).get("cliffhanger", ""))
	if next != "":
		text += "\nNEXT: " + next.substr(0, 1).to_upper() + next.substr(1)
	return text


## The floor's plot beat as a dialogue ([{speaker, text}]): the chapter's `dialogue`, or the host
## reading the intro.
func floor_dialogue(depth: int) -> Array[Dictionary]:
	if not has_chapter(depth):
		return []
	var lines := _lines(chapter(depth).get("dialogue", []))
	if lines.is_empty():
		lines.append({"speaker": host, "text": str(chapter(depth).get("intro", ""))})
	return lines


## The reaction to the floor's story prop as a dialogue: `found_dialogue`, or the host saying found_beat.
func found_dialogue(depth: int) -> Array[Dictionary]:
	if not has_chapter(depth):
		return []
	var lines := _lines(chapter(depth).get("found_dialogue", []))
	if lines.is_empty():
		lines.append({"speaker": host, "text": found_beat(depth)})
	# Each line carries the item, so the dialogue box holds the document up beside the talk about it.
	var item := found_item(depth)
	if not item.is_empty():
		for i in lines.size():
			lines[i] = lines[i].duplicate()
			lines[i]["item"] = item
	return lines


## The floor's story prop as the dialogue box shows it: {kind, title, text, chapter}; {} without one.
func found_item(depth: int) -> Dictionary:
	if not has_chapter(depth):
		return {}
	var prop: Dictionary = chapter(depth).get("prop", {})
	if str(prop.get("title", "")) == "":
		return {}
	return {"kind": str(prop.get("kind", "memo")), "title": str(prop.title), "text": str(prop.get("text", "")),
		"chapter": str(chapter(depth).get("title", ""))}


## The story character standing on a floor, met in person (StoryNpc): the chapter's `npc`, {label,
## outfit, lines: [{speaker, text}]}; {} when the floor has none.
func floor_npc(depth: int) -> Dictionary:
	if not has_chapter(depth):
		return {}
	var npc: Variant = chapter(depth).get("npc", {})
	if not (npc is Dictionary) or _lines((npc as Dictionary).get("lines", [])).is_empty():
		return {}
	var out := (npc as Dictionary).duplicate()
	out["lines"] = _lines(npc.get("lines", []))
	return out


## The fall of a set's boss on a mid-season floor as a dialogue: the chapter's `boss_dialogue` (may be empty).
func boss_dialogue(depth: int) -> Array[Dictionary]:
	if not has_chapter(depth):
		return []
	return _lines(chapter(depth).get("boss_dialogue", []))


## The boss's fall on the last floor as a dialogue.
func finale_lines() -> Array[Dictionary]:
	if not finale_dialogue.is_empty():
		return finale_dialogue.duplicate()
	var lines: Array[Dictionary] = []
	if finale != "":
		lines.append({"speaker": host, "text": finale})
	return lines


## The cast entry for a speaker's name (SYSTEM_AI for the System AI); {} when nobody by that name.
func speaker(named: String) -> Dictionary:
	for c in cast:
		if str(c.get("name", "")) == named:
			return c
	return SYSTEM_AI if named == str(SYSTEM_AI.name) else {}


## What a floor's episode asks of you ("Infiltrate the Sewers and find...").
func objective(depth: int) -> String:
	return str(chapter(depth).get("objective", ""))


## The Notebook id of a chapter's prop ("story_<org>_<depth>"); the finale is "story_<org>_finale".
## Season 1 keeps the original ids; later seasons add "s<n>_" (by written season, so reruns share them).
func entry_id(depth: int) -> String:
	return "story_%s_%s%d" % [org, _season_tag(), depth]


func finale_id() -> String:
	return "story_%s_%sfinale" % [org, _season_tag()]


func _season_tag() -> String:
	return "" if written <= 1 else "s%d_" % written


static func read_time(text: String) -> float:
	return maxf(READ_BASE, 1.5 + text.length() / READ_CHARS_PER_SECOND)


## season_floors: one chapter per floor. p_org: each chapter's set must be the floor's set.
func validate(season_floors: int = -1, p_org: OrgDefinition = null) -> PackedStringArray:
	var errors := PackedStringArray()
	var who := "story %s season %d" % [org, written]
	if org == &"":
		errors.append("story: missing org")
	if title == "":
		errors.append("%s: missing title" % who)
	if finale == "":
		errors.append("%s: missing finale" % who)
	if premise == "":
		errors.append("%s: missing premise (who everyone is, for the premiere)" % who)
	if cast.is_empty():
		errors.append("%s: needs a cast for the premiere" % who)
	for c in cast:
		var named := str(c.get("name", ""))
		if named == "" or str(c.get("role", "")) == "" or str(c.get("line", "")) == "":
			errors.append("%s: every cast member needs a name, role and line" % who)
		var sprite := str(c.get("sprite", ""))
		var look := str(c.get("look", ""))
		if (sprite == "") == (look == ""):
			errors.append("%s: %s needs a portrait: a sprite or a look (not both)" % [who, named])
		elif sprite != "" and not SpriteMeta.SHEETS.has(StringName(sprite)):
			errors.append("%s: %s has an unknown sprite %s" % [who, named, sprite])
		elif look != "" and not PORTRAIT_LOOKS.has(look):
			errors.append("%s: %s look must be one of %s" % [who, named, PORTRAIT_LOOKS])
	if enemy_health < 0.5 or enemy_health > 5.0 or enemy_damage < 0.5 or enemy_damage > 5.0:
		errors.append("%s: difficulty multipliers must be 0.5..5" % who)
	if enemy_level < 0 or enemy_level > 10:
		errors.append("%s: enemy_level must be 0..10" % who)
	for b in biome_ids:
		if not ResourceLoader.exists("%s/%s.tres" % [BIOME_DIR, b]):
			errors.append("%s: unknown biome %s" % [who, b])
	if chapters.size() < 3:
		errors.append("%s: needs at least 3 chapters, has %d" % [who, chapters.size()])
	if season_floors > 0 and chapters.size() != season_floors:
		errors.append("%s: %d chapters for a %d-floor season (one per floor)" % [who, chapters.size(), season_floors])
	if speaker(host).is_empty():
		errors.append("%s: host %s must be a cast member" % [who, host])
	errors.append_array(_validate_lines(finale_dialogue, "%s finale_dialogue" % who))
	for i in chapters.size():
		var c := chapters[i]
		var at := "%s chapter %d" % [who, i + 1]
		var said := _lines(c.get("dialogue", []))
		if said.is_empty():
			errors.append("%s: missing dialogue (the floor's beat, played in the dialogue box)" % at)
		errors.append_array(_validate_lines(said, "%s dialogue" % at))
		errors.append_array(_validate_lines(_lines(c.get("found_dialogue", [])), "%s found_dialogue" % at))
		var boss_said := _lines(c.get("boss_dialogue", []))
		errors.append_array(_validate_lines(boss_said, "%s boss_dialogue" % at))
		if not boss_said.is_empty():
			if i == chapters.size() - 1:
				errors.append("%s: the last floor's boss plays the finale_dialogue, not a boss_dialogue" % at)
			elif p_org and not is_boss_floor(p_org, i + 1):
				errors.append("%s: boss_dialogue on floor %d, which has no boss" % [at, i + 1])
		for key: String in ["title", "set", "objective", "intro", "found"]:
			if str(c.get(key, "")) == "":
				errors.append("%s: missing %s" % [at, key])
		if p_org and str(c.get("set", "")) != "":
			var shot_on := biome_for(p_org, i + 1)
			if shot_on and String(shot_on.id) != str(c.get("set", "")):
				errors.append("%s: set %s, but floor %d is shot on %s (the story must follow the floors)" % [at, c.get("set", ""), i + 1, shot_on.id])
		var last := i == chapters.size() - 1
		if not last and str(c.get("cliffhanger", "")) == "":
			errors.append("%s: missing cliffhanger (every chapter but the last has one)" % at)
		if last and str(c.get("cliffhanger", "")) != "":
			errors.append("%s: the last chapter ends in the finale, not a cliffhanger" % at)
		var npc: Variant = c.get("npc", null)
		if npc != null:
			if not (npc is Dictionary) or str(npc.get("label", "")) == "" or _lines(npc.get("lines", [])).is_empty():
				errors.append("%s: npc needs a label and lines" % at)
			else:
				if not NPC_OUTFITS.has(str(npc.get("outfit", "intern"))):
					errors.append("%s: npc outfit must be one of %s" % [at, NPC_OUTFITS])
				errors.append_array(_validate_lines(_lines(npc.get("lines", [])), "%s npc" % at))
		var prop: Variant = c.get("prop", null)
		if not (prop is Dictionary):
			errors.append("%s: missing prop" % at)
			continue
		if not PROP_KINDS.has(str(prop.get("kind", ""))):
			errors.append("%s: prop kind must be one of %s" % [at, PROP_KINDS])
		if str(prop.get("title", "")) == "" or str(prop.get("text", "")) == "":
			errors.append("%s: prop needs a title and text" % at)
	return errors


## Every line has a known speaker and fits a speech bubble; an exchange is short.
func _validate_lines(lines: Array[Dictionary], at: String) -> PackedStringArray:
	var errors := PackedStringArray()
	if lines.size() > DIALOGUE_MAX_LINES:
		errors.append("%s: %d lines; keep an exchange to %d" % [at, lines.size(), DIALOGUE_MAX_LINES])
	for l in lines:
		var who := str(l.get("speaker", ""))
		var text := str(l.get("text", ""))
		if speaker(who).is_empty():
			errors.append("%s: speaker '%s' isn't in the cast" % [at, who])
		if text == "":
			errors.append("%s: a line from %s has no text" % [at, who])
		elif text.length() > DIALOGUE_MAX_CHARS:
			errors.append("%s: a line from %s is %d characters (max %d per bubble)" % [at, who, text.length(), DIALOGUE_MAX_CHARS])
		var look := str(l.get("look", ""))
		if look != "" and not PORTRAIT_LOOKS.has(look):
			errors.append("%s: a line's look must be one of %s" % [at, PORTRAIT_LOOKS])
	return errors
