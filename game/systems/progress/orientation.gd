class_name Orientation
extends RefCounted
## Contestant Orientation: the rule cards that introduce a mechanic the first time it matters, in a run
## and in The Lot (GAME_DESIGN §12, "Onboarding"). The tips are data (data/tips/orientation.json); each
## names the gameplay moment that shows it (`event`, one of EVENTS). TipTracker watches the EventBus
## for those moments; the Profile remembers which tips were shown, so each appears once per career;
## TipCard draws them; the Notebook's Rulebook tab lists the ones seen. Pure; unit tested.
##
## Text may name controls as {action} (any Keybinds action, e.g. {dodge}) or {move} / {aim}; TipCard
## fills them in from the player's bindings (keyboard or controller, by the Prompts setting).

const DEFAULT_PATH := "res://data/tips/orientation.json"
## Voices (GAME_DESIGN §6): the System AI writes the rules; the show-runner only talks about the show.
const VOICES := ["system", "showrunner"]
## Rulebook chapters, in order.
const CHAPTERS := ["Basics", "Combat", "The Show", "Building a Contestant", "Between Seasons"]
## Tokens that aren't Keybinds actions.
const EXTRA_TOKENS := ["move", "aim"]
## The moments TipTracker can report.
const EVENTS := [
	# A season, floor by floor
	"first_floor", "first_floor_late", "floor_two", "dark_floor", "critics_floor", "guild_floor",
	"enemy_seen", "enemy_alerted", "hurt", "death", "pickup_gold", "item", "level_up", "skills",
	"casting_call", "green_room", "strike_warning", "overtime", "boss", "fear", "ghoul", "secret",
	"hype", "finisher", "loot_box", "season_over", "season_won",
	# Menus and The Lot
	"title", "lot", "booth_stage_door", "booth_studio_tour", "booth_accounts_payable", "booth_wall_of_fame",
	"booth_merch_store", "booth_prop_master", "booth_network_door", "booth_guild_coach", "booth_help_wanted",
	"booth_craft_services", "booth_construction",
]

static var _cache: Array[Dictionary] = []


## Every tip, in Rulebook order (cached; the file never changes while the game runs).
static func all() -> Array[Dictionary]:
	if _cache.is_empty():
		_cache = load_tips(DEFAULT_PATH)
	return _cache


static func load_tips(path: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not FileAccess.file_exists(path):
		push_warning("Orientation: %s is missing" % path)
		return out
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (data is Dictionary) or not (data.get("tips") is Array):
		push_warning("Orientation: %s is not {\"tips\": [...]}" % path)
		return out
	for tip: Variant in data.tips:
		if tip is Dictionary:
			out.append(tip)
	return out


static func by_id(id: String, tips: Array[Dictionary] = []) -> Dictionary:
	for tip in (tips if not tips.is_empty() else all()):
		if str(tip.get("id", "")) == id:
			return tip
	return {}


## Tips shown by an event that `seen` (id -> true) hasn't had yet, in file order.
static func unseen_for(event: String, seen: Dictionary, tips: Array[Dictionary] = []) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for tip in (tips if not tips.is_empty() else all()):
		if str(tip.get("event", "")) == event and not seen.has(str(tip.get("id", ""))):
			out.append(tip)
	return out


## The {token} names a text uses.
static func tokens(text: String) -> PackedStringArray:
	var out := PackedStringArray()
	var at := text.find("{")
	while at >= 0:
		var close := text.find("}", at)
		if close < 0:
			break
		out.append(text.substr(at + 1, close - at - 1))
		at = text.find("{", close)
	return out


## Fills every {token} with label_fn.call(token) (a String).
static func format(text: String, label_fn: Callable) -> String:
	var out := text
	for token in tokens(text):
		out = out.replace("{%s}" % token, str(label_fn.call(token)))
	return out


## Problems with a tip list ([] = fine). `actions` are the Keybinds action names tokens may use.
static func validate(tips: Array[Dictionary], actions: Array) -> PackedStringArray:
	var errors := PackedStringArray()
	var ids := {}
	if tips.is_empty():
		errors.append("no tips")
	for tip in tips:
		var id := str(tip.get("id", ""))
		var who := "tip '%s'" % id
		if id == "" or ids.has(id):
			errors.append("%s: missing or duplicate id" % who)
		ids[id] = true
		if not EVENTS.has(str(tip.get("event", ""))):
			errors.append("%s: unknown event '%s'" % [who, tip.get("event", "")])
		if not VOICES.has(str(tip.get("voice", ""))):
			errors.append("%s: voice must be one of %s" % [who, VOICES])
		if not CHAPTERS.has(str(tip.get("chapter", ""))):
			errors.append("%s: chapter must be one of %s" % [who, CHAPTERS])
		var title := str(tip.get("title", ""))
		var text := str(tip.get("text", ""))
		if title == "" or text == "":
			errors.append("%s: needs a title and a text" % who)
		if text.length() > 240:
			errors.append("%s: text is %d characters; keep it under 240 (it's a card, not a manual)" % [who, text.length()])
		for token in tokens(title + text):
			if not actions.has(StringName(token)) and not EXTRA_TOKENS.has(token):
				errors.append("%s: unknown control {%s}" % [who, token])
	return errors
