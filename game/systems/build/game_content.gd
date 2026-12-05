class_name GameContent
extends RefCounted
## Loads the build data (races, classes, skills, item bases, affixes, ammo) from their folders once and
## hands out lookups. Pure (no autoloads), so tests and validators use it too. Adding a .tres to a
## folder is all it takes to add content.

const RACE_DIR := "res://data/races"
const CLASS_DIR := "res://data/classes"
const SKILL_DIR := "res://data/skills"
const ITEM_DIR := "res://data/items/bases"
const AFFIX_DIR := "res://data/items/affixes"
const AMMO_DIR := "res://data/ammo"
const ORG_DIR := "res://data/orgs"
const PATRON_DIR := "res://data/patrons"
const UNLOCK_DIR := "res://data/unlocks"
const DEFAULT_ORG := &"velocorp"
const UNCLASSED := &"contestant"
const DEFAULT_RACE := &"human"
## Basic attack with no weapon equipped.
const UNARMED := &"fists"
const DEFAULT_DODGE := &"dodge_roll"

static var _cache := {}


static func races() -> Dictionary:
	return _load(RACE_DIR)


static func classes() -> Dictionary:
	return _load(CLASS_DIR)


static func skills() -> Dictionary:
	return _load(SKILL_DIR)


static func item_bases() -> Dictionary:
	return _load(ITEM_DIR)


static func affixes() -> Dictionary:
	return _load(AFFIX_DIR)


static func ammo() -> Dictionary:
	return _load(AMMO_DIR)


static func orgs() -> Dictionary:
	return _load(ORG_DIR)


## The show-runner by id (unknown ids fall back to Velocorp, so old saves keep working).
static func org(id: StringName) -> OrgDefinition:
	return orgs().get(id, orgs().get(DEFAULT_ORG)) as OrgDefinition


## Show-runners in picker order (Velocorp first, then by id).
static func org_list() -> Array:
	var list: Array = orgs().values()
	list.sort_custom(func(a: OrgDefinition, b: OrgDefinition) -> bool:
		return (a.id != DEFAULT_ORG and b.id != DEFAULT_ORG and String(a.id) < String(b.id)) or b.id != DEFAULT_ORG and a.id == DEFAULT_ORG)
	return list


static func patrons() -> Dictionary:
	return _load(PATRON_DIR)


static func patron(id: StringName) -> PatronDefinition:
	return patrons().get(id) as PatronDefinition


static func patron_list() -> Array:
	var list: Array = patrons().values()
	list.sort_custom(func(a: PatronDefinition, b: PatronDefinition) -> bool: return String(a.id) < String(b.id))
	return list


static func unlocks() -> Dictionary:
	return _load(UNLOCK_DIR)


## The unlock pool in Accounts Payable order.
static func unlock_list() -> Array:
	var list: Array = unlocks().values()
	list.sort_custom(func(a: UnlockDefinition, b: UnlockDefinition) -> bool: return a.order < b.order)
	return list


static func ammo_def(id: StringName) -> AmmoDefinition:
	return ammo().get(id) as AmmoDefinition


## Ammo types in id order.
static func ammo_list() -> Array:
	var list: Array = ammo().values()
	list.sort_custom(func(a: AmmoDefinition, b: AmmoDefinition) -> bool: return String(a.id) < String(b.id))
	return list


static func race(id: StringName) -> RaceDefinition:
	return races().get(id, races().get(DEFAULT_RACE)) as RaceDefinition


static func get_class_def(id: StringName) -> ClassDefinition:
	return classes().get(id if id != &"" else UNCLASSED, classes().get(UNCLASSED)) as ClassDefinition


static func skill(id: StringName) -> SkillDefinition:
	return skills().get(id) as SkillDefinition


## Races in picker order.
static func race_list() -> Array:
	var list: Array = races().values()
	list.sort_custom(func(a: RaceDefinition, b: RaceDefinition) -> bool: return a.order < b.order)
	return list


## Classes on offer at the Casting Call, in order.
static func selectable_classes() -> Array:
	var list: Array = classes().values().filter(func(c: ClassDefinition) -> bool: return c.selectable)
	list.sort_custom(func(a: ClassDefinition, b: ClassDefinition) -> bool: return a.order < b.order)
	return list


static func generic_skills() -> Array[StringName]:
	var out: Array[StringName] = []
	for s: SkillDefinition in skills().values():
		if s.generic and not s.basic and not s.is_movement():
			out.append(s.id)
	out.sort()
	return out


static func _load(dir: String) -> Dictionary:
	if _cache.has(dir):
		return _cache[dir]
	var out := {}
	var files := DirAccess.get_files_at(dir)
	files.sort()
	for file in files:
		# Exported builds list "x.tres.remap"; load() resolves the original name.
		var file_name := file.trim_suffix(".remap")
		if not file_name.ends_with(".tres"):
			continue
		var res: Resource = load("%s/%s" % [dir, file_name])
		var id: Variant = res.get("id") if res else null
		if id == null or StringName(id) == &"":
			push_warning("GameContent: %s/%s has no id" % [dir, file_name])
			continue
		out[StringName(id)] = res
	_cache[dir] = out
	return out
