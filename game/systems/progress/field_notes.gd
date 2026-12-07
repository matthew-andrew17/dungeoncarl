class_name FieldNotes
extends RefCounted
## The contestant's persistent notes across runs: the bestiary (species seen and killed), the
## notebook (hazards and props discovered), the armory (item bases and ammo found), skills seen
## (the Skill Tree names a skill once you've held it or been offered it) and career
## achievements. Saved as JSON under user://.
## Pure apart from file IO, so it is unit tested with a temporary path.

const DEFAULT_PATH := "user://field_notes.json"
const VERSION := 1
## Notebook entries, unlocked by discovering the thing. System AI voice.
const NOTEBOOK := {
	"crate": ["Supply Crate", "Breakable. Mostly air, occasionally gold. Placed by me, to watch you hit boxes."],
	"office_furniture": ["Office Furniture", "Desks, ficus, water coolers, the copier. Breakable, block movement, contain nothing. Like the people who sat at them."],
	"lockbox": ["Unattended Lockbox", "Found in vaults. Always loot. Never ask who it belonged to; they're busy being dead."],
	"liability_plate": ["Liability Waiver Plate", "Spike trap. Telegraphs, then stabs anyone on it, including the locals. Step off it. That's the whole puzzle."],
	"stairwell": ["Stairwell Hatch", "Leads down. Everyone alive must be present and someone must press the button. Teamwork. Ugh."],
	"ambush": ["Field Note: Ambushes", "Sneak (Ctrl / C / LT) to halve your footprint. Enemies that haven't noticed anyone take 2.5x melee damage. Some show-runners (Gravemark) pay extra for it: bigger ambushes for every attack, bonus XP and gold for unseen kills, and a box for a quiet floor."],
	"creature_types": ["Field Note: Creature Types", "Everything here is Flesh, Undead, Construct or Ooze (the Bestiary says which). Fire cooks Undead and Ooze but bounces off Constructs. Blunt weapons (hammers, chairs, fists, rocks) crack Constructs and Undead but splash through Ooze. Arcane shorts out Constructs; the Undead shrug it off. Right tool: 1.5x. Wrong tool: half. The audience notices."],
	"green_room": ["Green Room", "Union-mandated safe room: no violence, a concierge who resents you, and a save point. The strike timer does not care that you're on break."],
	"overtime": ["Overtime", "When the strike timer hits zero the crew strikes the set around you. Lighting rigs fall where you stand. Keep moving, or buy a Contractual Extension."],
	"skill_tree": ["The Skill Org Chart", "Every class, every skill and what each one takes to unlock, now in your Field Guide. Skills you haven't been offered stay redacted. Ambition is a privilege."],
	"critics_choice": ["Critics' Choice", "Gravemark's floor quest: land a handful of ambush hits on one floor (strike something that hasn't noticed anyone, by sneaking up or shooting first) and every contestant gets a Silver box at the stairs. Its sister, Clean Exit, pays XP for every resident you leave none the wiser when you take the stairs. Progress is on your HUD (AMBUSH) and the pause menu's Show page. Murder patiently, or not at all; the critics love both."],
	"express_delivery": ["Express Delivery", "Velocorp's floor quest: reach the stairs with half the strike timer still on the clock and every contestant gets a Bronze box. Chad calls it 'pacing'. The pause menu's Show page keeps score."],
	"story_props": ["Story Props", "Every show leaves one piece of its plot lying around each floor: a memo, a script page, a letter, under a little spotlight because subtlety is expensive. Walk over it. The finder gets some hype, I file the page under The Show > Quests (and every season's pages under Storylines here), and the show-runner pretends it was an accident. Win a season and the next run is the next season: same show, new plot, meaner locals."],
	"sets": ["Sets", "Each show films its season on several sets, in order. New set, new locals, new floor plans, same you. The pause menu's Show page lists them."],
	"cracked_wall": ["Cracked Walls", "Some walls have hairline cracks. Hit them enough and they stop being walls. Behind them: rooms I hid, loot I resent giving you, and no guards, because the guards couldn't find them either."],
	"hype": ["Hype", "The audience meter under your health. Kills, streaks, ambushes, crits and near misses fill it; standing around drains it. Each tier pays more gold and XP, and a full meter arms a Finisher, from the second floor of a season on (pilots don't get one; a full meter waits). The plain one is confetti; your class's signature finisher comes with a sponsor contract (sign at the Concierge, reach their contract tier). Viewers are fickle; so am I."],
	"loot_boxes": ["Loot Boxes", "Sponsored containers, Bronze to Legendary, handed out for quests, bosses and other displays of compliance. Open them in the Green Room or wherever you like. The odds are disclosed nowhere."],
	"ghouls": ["The Rehired", "Corpse-raisers (HR, script doctors) beam the dead back onto the payroll. Burnt or blasted bodies come back crispy and fast. Kill the raiser first, or leave nothing to raise."],
	"darkness": ["Available Light", "Some sets are shot dark. You see what your torch, braziers and candles light; the locals see the same. Shadows are cover. Light is a spotlight. Choose."],
}
## The notebook's chapters, in reading order. Every NOTEBOOK id appears in exactly one.
const CHAPTERS := [
	["The Set", ["crate", "office_furniture", "lockbox", "liability_plate", "cracked_wall", "stairwell", "green_room", "darkness"]],
	["Show Business", ["sets", "story_props", "overtime", "critics_choice", "express_delivery", "loot_boxes"]],
	["Technique", ["ambush", "creature_types", "hype", "ghouls", "skill_tree"]],
]

## The notes for this session (main sets it up; null when nothing is tracking).
static var active: FieldNotes = null

var path := DEFAULT_PATH
## False for bots and smoke tests: track in memory but never write the file.
var persist := true
## species id -> {"name", "seen", "kills"}
var bestiary: Dictionary = {}
## notebook id -> times discovered
var discoveries: Dictionary = {}
## item base or ammo id -> times found (the Field Guide's Armory page)
var armory: Dictionary = {}
## skill id -> times seen (held, offered on a card or the Casting Call, or licensable)
var skills: Dictionary = {}
var career := AchievementBook.new()
## Set when the notes live inside a Profile (M5): save() saves the whole profile instead.
var owner_save: Callable = Callable()


## Returns true the first time this species is ever seen.
func record_seen(id: StringName, display_name: String) -> bool:
	var key := String(id)
	var first := not bestiary.has(key)
	var entry: Dictionary = bestiary.get(key, {"name": display_name, "seen": 0, "kills": 0})
	entry.seen = int(entry.seen) + 1
	entry.name = display_name
	bestiary[key] = entry
	return first


func record_kill(id: StringName, display_name: String) -> void:
	var key := String(id)
	if not bestiary.has(key):
		record_seen(id, display_name)
	bestiary[key].kills = int(bestiary[key].kills) + 1


func has_seen(id: StringName) -> bool:
	return bestiary.has(String(id))


func kills_of(id: StringName) -> int:
	return int(bestiary.get(String(id), {}).get("kills", 0))


func species_count() -> int:
	return bestiary.size()


## Returns true the first time this notebook entry is discovered.
func record_discovery(id: String) -> bool:
	var first := not discoveries.has(id)
	discoveries[id] = int(discoveries.get(id, 0)) + 1
	return first


## Returns true the first time this item base (or ammo type) is found.
func record_item(id: StringName) -> bool:
	var key := String(id)
	var first := not armory.has(key)
	armory[key] = int(armory.get(key, 0)) + 1
	return first


func has_found(id: StringName) -> bool:
	return armory.has(String(id))


## Returns true the first time this skill is seen.
func record_skill(id: StringName) -> bool:
	if id == &"":
		return false
	var key := String(id)
	var first := not skills.has(key)
	skills[key] = int(skills.get(key, 0)) + 1
	return first


func has_skill(id: StringName) -> bool:
	return skills.has(String(id))


func to_dict() -> Dictionary:
	return {"version": VERSION, "bestiary": bestiary, "discoveries": discoveries, "armory": armory, "skills": skills,
		"career": career.to_dict()}


static func from_dict(data: Dictionary) -> FieldNotes:
	var notes := FieldNotes.new()
	var raw_bestiary: Dictionary = data.get("bestiary", {})
	for key: Variant in raw_bestiary:
		var e: Dictionary = raw_bestiary[key]
		notes.bestiary[str(key)] = {"name": str(e.get("name", key)), "seen": int(e.get("seen", 0)), "kills": int(e.get("kills", 0))}
	var raw_disc: Dictionary = data.get("discoveries", {})
	for key: Variant in raw_disc:
		notes.discoveries[str(key)] = int(raw_disc[key])
	var raw_armory: Dictionary = data.get("armory", {})
	for key: Variant in raw_armory:
		notes.armory[str(key)] = int(raw_armory[key])
	var raw_skills: Dictionary = data.get("skills", {})
	for key: Variant in raw_skills:
		notes.skills[str(key)] = int(raw_skills[key])
	notes.career = AchievementBook.from_dict(data.get("career", {}))
	return notes


## Loads notes from p_path, or returns fresh notes if the file is missing or unreadable.
static func load_from(p_path: String = DEFAULT_PATH) -> FieldNotes:
	var notes := FieldNotes.new()
	if FileAccess.file_exists(p_path):
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(p_path)) == OK and json.data is Dictionary:
			notes = from_dict(json.data)
		else:
			push_warning("FieldNotes: %s is unreadable; starting fresh" % p_path)
	notes.path = p_path
	return notes


func save() -> bool:
	if owner_save.is_valid():
		return owner_save.call()
	if not persist:
		return false
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_warning("FieldNotes: can't write %s" % path)
		return false
	file.store_string(JSON.stringify(to_dict(), "\t"))
	return true
