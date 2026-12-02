class_name AchievementBook
extends RefCounted
## Counters plus unlocked achievement ids (pure logic; unit tested). Tiered achievements are data:
## each def is {id, counter, at, title, text} and unlocks once its counter reaches `at`.
## A run keeps one book (carried across floors); the career book lives in FieldNotes and persists.

var counters: Dictionary = {}
var unlocked: Dictionary = {}


## Adds to a counter and returns the defs (from `defs`) that this unlocked, in order.
func add(counter: StringName, amount: int, defs: Array) -> Array[Dictionary]:
	counters[counter] = count(counter) + amount
	var fresh: Array[Dictionary] = []
	for def: Dictionary in defs:
		if StringName(def.counter) == counter and count(counter) >= int(def.at) and unlock(StringName(def.id)):
			fresh.append(def)
	return fresh


func count(counter: StringName) -> int:
	return int(counters.get(counter, 0))


## Returns true if this call unlocked it (false if it already was).
func unlock(id: StringName) -> bool:
	if unlocked.has(id):
		return false
	unlocked[id] = true
	return true


func is_unlocked(id: StringName) -> bool:
	return unlocked.has(id)


func to_dict() -> Dictionary:
	var ids: Array[String] = []
	for id: StringName in unlocked:
		ids.append(String(id))
	var raw := {}
	for key: StringName in counters:
		raw[String(key)] = counters[key]
	return {"counters": raw, "unlocked": ids}


static func from_dict(data: Dictionary) -> AchievementBook:
	var book := AchievementBook.new()
	var raw_counters: Dictionary = data.get("counters", {})
	for key: Variant in raw_counters:
		book.counters[StringName(str(key))] = int(raw_counters[key])
	for id: Variant in data.get("unlocked", []):
		book.unlocked[StringName(str(id))] = true
	return book
