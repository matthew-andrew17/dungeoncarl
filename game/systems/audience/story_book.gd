class_name StoryBook
extends RefCounted
## A show's season storyline (data/stories/<org>.json): one chapter per floor, told by the
## show-runner. Each floor opens with "Previously on..." (the last floor's cliffhanger: the stairs
## reload the scene, so the cliffhanger waits for the next intro) and the chapter's intro, and hides
## one story prop (a memo, a script page) that files the chapter in the Notebook and pays a little
## hype. Beating the boss plays the finale. Pure apart from reading the file; unit tested.

const DIR := "res://data/stories"
const PROP_KINDS: Array[String] = ["memo", "script", "letter", "report", "ledger", "slide", "timesheet", "deed"]
## Seconds a story line stays on air: long enough to read, at least the HUD's usual banner time.
const READ_BASE := 3.5
const READ_CHARS_PER_SECOND := 16.0

var org: StringName = &""
var title := ""
var blurb := ""
var finale := ""
## [{title, intro, prop: {kind, title, text}, found, cliffhanger}]
var chapters: Array[Dictionary] = []


static func load_for(org_id: StringName, dir: String = DIR) -> StoryBook:
	var path := "%s/%s.json" % [dir, org_id]
	if org_id == &"" or not FileAccess.file_exists(path):
		return StoryBook.new()
	return from_file(path)


static func from_file(path: String) -> StoryBook:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not (json.data is Dictionary):
		push_warning("StoryBook: %s is unreadable" % path)
		return StoryBook.new()
	return from_dict(json.data)


static func from_dict(data: Dictionary) -> StoryBook:
	var book := StoryBook.new()
	book.org = StringName(str(data.get("org", "")))
	book.title = str(data.get("title", ""))
	book.blurb = str(data.get("blurb", ""))
	book.finale = str(data.get("finale", ""))
	for c: Variant in data.get("chapters", []):
		if c is Dictionary:
			book.chapters.append(c)
	return book


## Every story in the folder, sorted by org id (the Notebook lists them in this order).
static func all(dir: String = DIR) -> Array[StoryBook]:
	var out: Array[StoryBook] = []
	var files := Array(DirAccess.get_files_at(dir))
	files.sort()
	for f: String in files:
		if f.ends_with(".json"):
			out.append(from_file("%s/%s" % [dir, f]))
	return out


func is_empty() -> bool:
	return chapters.is_empty()


func has_chapter(depth: int) -> bool:
	return depth >= 1 and depth <= chapters.size()


func chapter(depth: int) -> Dictionary:
	return chapters[depth - 1] if has_chapter(depth) else {}


## The floor's opening lines: "Previously on..." (from the second floor on) and the intro.
func intro_lines(depth: int) -> Array[String]:
	var out: Array[String] = []
	if not has_chapter(depth):
		return out
	var before := str(chapter(depth - 1).get("cliffhanger", "")) if depth > 1 else ""
	if before != "":
		out.append("Previously on %s: %s" % [title, before])
	out.append(str(chapter(depth).get("intro", "")))
	return out


## The Notebook id of a chapter's prop ("story_<org>_<depth>"); the finale is "story_<org>_finale".
func entry_id(depth: int) -> String:
	return "story_%s_%d" % [org, depth]


func finale_id() -> String:
	return "story_%s_finale" % org


static func read_time(text: String) -> float:
	return maxf(READ_BASE, 1.5 + text.length() / READ_CHARS_PER_SECOND)


func validate(season_floors: int = -1) -> PackedStringArray:
	var errors := PackedStringArray()
	var who := "story %s" % org
	if org == &"":
		errors.append("story: missing org")
	if title == "":
		errors.append("%s: missing title" % who)
	if finale == "":
		errors.append("%s: missing finale" % who)
	if chapters.size() < 3:
		errors.append("%s: needs at least 3 chapters, has %d" % [who, chapters.size()])
	if season_floors > 0 and chapters.size() != season_floors:
		errors.append("%s: %d chapters for a %d-floor season (one per floor)" % [who, chapters.size(), season_floors])
	for i in chapters.size():
		var c := chapters[i]
		var at := "%s chapter %d" % [who, i + 1]
		for key: String in ["title", "intro", "found"]:
			if str(c.get(key, "")) == "":
				errors.append("%s: missing %s" % [at, key])
		var last := i == chapters.size() - 1
		if not last and str(c.get("cliffhanger", "")) == "":
			errors.append("%s: missing cliffhanger (every chapter but the last has one)" % at)
		if last and str(c.get("cliffhanger", "")) != "":
			errors.append("%s: the last chapter ends in the finale, not a cliffhanger" % at)
		var prop: Variant = c.get("prop", null)
		if not (prop is Dictionary):
			errors.append("%s: missing prop" % at)
			continue
		if not PROP_KINDS.has(str(prop.get("kind", ""))):
			errors.append("%s: prop kind must be one of %s" % [at, PROP_KINDS])
		if str(prop.get("title", "")) == "" or str(prop.get("text", "")) == "":
			errors.append("%s: prop needs a title and text" % at)
	return errors
