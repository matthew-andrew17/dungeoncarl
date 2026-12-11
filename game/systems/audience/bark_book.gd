class_name BarkBook
extends RefCounted
## Barks as data (data/barks/*.json): who says what on which event. Each file is one speaker
## ("system" = the System AI; "showrunner" = an org's show-runner, with "org"); each bark has an
## event, a cooldown (seconds between lines for that event), a spice level (0 mild, 1 snarky,
## 2 crude; Settings "commentary" caps it) and its lines ({biome}, {depth}, {box}, {name}
## placeholders). "ordered": true picks by index (wave n says line n). Pure; unit tested.

const DIR := "res://data/barks"
const SPEAKERS: Array[String] = ["system", "showrunner"]
const EVENTS: Array[String] = ["death", "respawn", "bailout", "level", "boss_phase", "wave", "floor", "alert",
	"trap", "ambush", "secret", "panic", "ghoul", "leader_kill", "box_awarded", "box_opened", "patron_signed",
	"ally", "dark_floor", "hype_viral", "finisher", "boss_kill", "green_room", "low_hp",
	"super_effective", "resisted", "arena_sealed"]

## "speaker:event" -> Array of {lines: Array[String], cooldown: float, spice: int, ordered: bool}
var entries := {}
var _last := {}


## Loads the System AI's barks plus the given org's show-runner barks.
static func load_for(org_id: StringName, dir: String = DIR) -> BarkBook:
	var book := BarkBook.new()
	var files := DirAccess.get_files_at(dir)
	files.sort()
	for file in files:
		if not file.ends_with(".json"):
			continue
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("%s/%s" % [dir, file]))
		if not (data is Dictionary):
			push_warning("BarkBook: %s is not a JSON object" % file)
			continue
		var d: Dictionary = data
		if d.get("speaker", "") == "showrunner" and StringName(String(d.get("org", ""))) != org_id:
			continue
		book.add(d)
	return book


## Adds one speaker file (invalid barks are skipped; validate() reports them).
func add(d: Dictionary) -> void:
	var speaker := String(d.get("speaker", ""))
	for bark: Variant in d.get("barks", []):
		if not (bark is Dictionary) or not EVENTS.has(String(bark.get("event", ""))):
			continue
		var lines: Array = bark.get("lines", [])
		if lines.is_empty():
			continue
		var key := "%s:%s" % [speaker, bark.event]
		if not entries.has(key):
			entries[key] = []
		(entries[key] as Array).append({"lines": lines, "cooldown": float(bark.get("cooldown", 0.0)),
			"spice": int(bark.get("spice", 0)), "ordered": bool(bark.get("ordered", false))})


func has_event(speaker: String, event: String) -> bool:
	return entries.has("%s:%s" % [speaker, event])


## A line for the event, or "" if there is none at this spice or it's still on cooldown. now is a
## clock in seconds; index picks the line of "ordered" barks; vars fill the placeholders.
func line(speaker: String, event: String, now: float, rng: RandomNumberGenerator, max_spice: int = 1,
		index: int = -1, vars: Dictionary = {}) -> String:
	var key := "%s:%s" % [speaker, event]
	var pool: Array[String] = []
	var cooldown := 0.0
	for bark: Dictionary in entries.get(key, []):
		if int(bark.spice) > max_spice:
			continue
		cooldown = maxf(cooldown, float(bark.cooldown))
		if bark.ordered and index >= 0:
			var lines: Array = bark.lines
			pool = [String(lines[mini(index, lines.size() - 1)])]
			break
		for l: Variant in bark.lines:
			pool.append(String(l))
	if pool.is_empty():
		return ""
	if _last.has(key) and now - float(_last[key]) < cooldown:
		return ""
	_last[key] = now
	return pool[rng.randi() % pool.size()].format(vars)


## Problems with one speaker file (empty = valid).
static func validate(d: Dictionary, file: String = "") -> PackedStringArray:
	var errors := PackedStringArray()
	var speaker := String(d.get("speaker", ""))
	if not SPEAKERS.has(speaker):
		errors.append("%s: speaker '%s' must be one of %s" % [file, speaker, SPEAKERS])
	if speaker == "showrunner" and String(d.get("org", "")) == "":
		errors.append("%s: a showrunner file needs an org" % file)
	var barks: Variant = d.get("barks", null)
	if not (barks is Array) or (barks as Array).is_empty():
		errors.append("%s: needs a non-empty barks array" % file)
		return errors
	for bark: Variant in barks:
		if not (bark is Dictionary):
			errors.append("%s: every bark must be an object" % file)
			continue
		var event := String(bark.get("event", ""))
		if not EVENTS.has(event):
			errors.append("%s: unknown event '%s'" % [file, event])
		var lines: Variant = bark.get("lines", null)
		if not (lines is Array) or (lines as Array).is_empty():
			errors.append("%s: '%s' has no lines" % [file, event])
		else:
			for l: Variant in lines:
				if not (l is String) or String(l).strip_edges() == "":
					errors.append("%s: '%s' has an empty line" % [file, event])
		var spice := int(bark.get("spice", 0))
		if spice < 0 or spice > 2:
			errors.append("%s: '%s' spice %d is outside 0..2" % [file, event, spice])
		if float(bark.get("cooldown", 0.0)) < 0.0:
			errors.append("%s: '%s' cooldown can't be negative" % [file, event])
	return errors


## Validates every file in the folder; also checks every org has show-runner barks for "floor".
static func validate_dir(dir: String = DIR, org_ids: Array = []) -> PackedStringArray:
	var errors := PackedStringArray()
	var voiced := {}
	for file in DirAccess.get_files_at(dir):
		if not file.ends_with(".json"):
			continue
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("%s/%s" % [dir, file]))
		if not (data is Dictionary):
			errors.append("%s: not a JSON object" % file)
			continue
		errors.append_array(validate(data, file))
		if data.get("speaker", "") == "showrunner":
			voiced[StringName(String(data.get("org", "")))] = true
	for org_id: Variant in org_ids:
		if not voiced.has(StringName(str(org_id))):
			errors.append("org %s has no show-runner barks (data/barks/%s.json)" % [org_id, org_id])
	return errors
