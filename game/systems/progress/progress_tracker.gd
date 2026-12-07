class_name ProgressTracker
extends Node
## Turns gameplay events into progress: run achievements (one book per run, carried across floors),
## career achievements, bestiary and notebook entries (FieldNotes, persisted). The System AI awards
## everything; Announcer only does barks.

const STREAK_WINDOW := 1.5

## Survives floor reloads; main calls start_run() when a new run begins.
static var run_book := AchievementBook.new()
## The set the last floor was on (survives floor reloads, so moving to a new set is noticed).
static var _last_biome := ""

var notes: FieldNotes
var _kill_times: Array[float] = []
var _time := 0.0
var _damage_taken_this_wave := false
var _story_book: StoryBook


static func start_run() -> void:
	run_book = AchievementBook.new()
	_last_biome = ""


func _ready() -> void:
	notes = FieldNotes.active
	if notes == null:
		notes = FieldNotes.new()
		notes.persist = false
	EventBus.entity_died.connect(_on_entity_died)
	EventBus.damage_dealt.connect(_on_damage_dealt)
	EventBus.player_died.connect(func(_p: Node) -> void: _count(&"deaths"))
	EventBus.player_dodged.connect(func(_p: Node) -> void: _count(&"dodges"))
	EventBus.pickup_collected.connect(func(_p: Node, kind: StringName, amount: int) -> void:
		if kind == Pickup.GOLD:
			_count(&"gold", amount))
	EventBus.prop_broken.connect(_on_prop_broken)
	EventBus.trap_triggered.connect(func(_t: Node) -> void:
		_count(&"traps")
		_discover("liability_plate"))
	EventBus.stairs_used.connect(func(_d: int) -> void:
		_count(&"floors")
		_discover("stairwell"))
	EventBus.enemy_seen.connect(_on_enemy_seen)
	EventBus.item_found.connect(func(_p: Node, item: Item, _r: String) -> void: notes.record_item(item.base))
	EventBus.wave_started.connect(func(_i: int, _t: int) -> void: _damage_taken_this_wave = false)
	EventBus.wave_cleared.connect(func(i: int, _t: int) -> void:
		if not _damage_taken_this_wave and i > 1:
			_one_off("untouchable"))
	EventBus.arena_cleared.connect(func() -> void: _one_off("trial_complete"))
	EventBus.level_up_requested.connect(func(_p: Node) -> void: _discover("skill_tree"))
	EventBus.green_room_entered.connect(func(_p: Node) -> void: _discover("green_room"))
	EventBus.floor_started.connect(_on_floor_started)
	EventBus.secret_found.connect(func(_k: String, _p: Vector2) -> void:
		_count(&"secrets")
		_discover("cracked_wall"))
	EventBus.strike_warning.connect(func(seconds: int) -> void:
		if seconds == 0:
			_discover("overtime"))
	EventBus.run_ended.connect(func(victory: bool) -> void:
		if victory:
			_one_off("renewed")
			if RunState.current and RunState.current.org_id == &"gravemark":
				_one_off("no_lights_no_problem"))
	EventBus.stairs_used.connect(func(_d: int) -> void:
		if LightMap.current != null:
			_discover("darkness")
			_count(&"dark_floors"))
	EventBus.story_found.connect(_on_story_found)
	EventBus.enemy_feared.connect(func(_e: Node) -> void: _count(&"panics"))
	EventBus.finisher_used.connect(func(_p: Node, kills: int) -> void:
		_count(&"finishers")
		if kills >= 5:
			_one_off("ratings_bonanza"))
	EventBus.hype_tier_changed.connect(func(_p: Node, tier: int) -> void:
		if tier >= 1:
			_discover("hype")
		if tier >= HypeMeter.TIER_AT.size() - 1:
			_one_off("viral"))
	EventBus.loot_box_opened.connect(func(_p: Node, tier: int, _c: Dictionary) -> void:
		_count(&"boxes")
		_discover("loot_boxes")
		if tier == LootBox.Tier.LEGENDARY:
			_one_off("legendary_unboxing"))
	EventBus.patron_signed.connect(func(_p: Node, _id: StringName) -> void: _one_off("brand_deal"))
	EventBus.patron_favour_changed.connect(func(_p: Node, _id: StringName, _d: int, tier: int) -> void:
		if tier >= 3:
			_one_off("brand_ambassador"))


func _exit_tree() -> void:
	notes.save()


func _process(delta: float) -> void:
	_time += delta


func _on_entity_died(entity: Node, killer: Node) -> void:
	var enemy := entity as EnemyBase
	if enemy == null or not (killer is PlayerCharacter):
		return
	notes.record_kill(enemy.definition.id, enemy.definition.display_name)
	_count(&"kills")
	if enemy.is_leader:
		_count(&"leader_kills")
	if enemy.is_ghoul:
		_count(&"ghoul_kills")
		_discover("ghouls")
	if enemy is Boss:
		_one_off("let_go")
		var story := _story()
		if story.finale != "":
			notes.record_discovery(story.finale_id())
	_kill_times.append(_time)
	_kill_times = _kill_times.filter(func(t: float) -> bool: return _time - t <= STREAK_WINDOW)
	if _kill_times.size() >= 3:
		_one_off("combo_meal")


func _on_damage_dealt(target: Node, result: DamageResult, source: Node) -> void:
	if target is PlayerCharacter:
		_damage_taken_this_wave = true
		return
	if not (source is PlayerCharacter) or not (target is EnemyBase):
		return
	if result.is_ambush:
		_count(&"ambushes")
		_discover("ambush")
	if result.effectiveness != 1.0:
		_discover("creature_types")
	if result.killed and result.is_crit:
		_one_off("overkill")
	if result.killed and result.damage_type == &"blast":
		_count(&"grenade_kills")


func _on_prop_broken(kind: StringName, _position: Vector2) -> void:
	if kind == Breakable.CHEST:
		_count(&"chests")
		_discover("lockbox")
	elif kind == Breakable.CRATE:
		_count(&"crates")
		_discover("crate")
	else:
		_discover("office_furniture")


func _on_enemy_seen(node: Node) -> void:
	var enemy := node as EnemyBase
	if enemy == null:
		return
	if notes.record_seen(enemy.definition.id, enemy.definition.display_name):
		EventBus.announcer_aside.emit("New bestiary entry: %s. It's in your Field Guide (%s), assuming you read." % [enemy.definition.display_name, Keybinds.short_label(&"guide")])
		_count(&"species")


func _count(counter: StringName, amount: int = 1) -> void:
	for def in run_book.add(counter, amount, Achievements.RUN):
		EventBus.achievement_unlocked.emit(String(def.title), String(def.text))
	for def in notes.career.add(counter, amount, Achievements.CAREER):
		EventBus.achievement_unlocked.emit("%s (career)" % def.title, String(def.text))


func _one_off(id: String) -> void:
	if run_book.unlock(StringName(id)):
		var entry: Array = Achievements.ONE_OFFS[id]
		EventBus.achievement_unlocked.emit(String(entry[0]), String(entry[1]))


## Show quests are noted when a season that runs them starts a floor; sets once a season moves to a new one.
func _on_floor_started(_depth: int, biome_name: String, _seed: int) -> void:
	if StealthRules.critics_ambushes > 0:
		_discover("critics_choice")
	if ShowObjectives.express_fraction > 0.0:
		_discover("express_delivery")
	if LightMap.current != null:
		_discover("darkness")
	if _last_biome != "" and biome_name != _last_biome:
		_discover("sets")
	_last_biome = biome_name


## The season's storyline (StoryBook), loaded on first use.
func _story() -> StoryBook:
	if _story_book == null:
		_story_book = StoryBook.load_for(RunState.current.org_id if RunState.current else &"")
	return _story_book


## A story prop: its chapter goes in the Notebook's Storylines tab (FieldNotes discoveries, "story_<org>_<n>").
func _on_story_found(_p: Node, _org: StringName, depth: int) -> void:
	var story := _story()
	_discover("story_props")
	if story.has_chapter(depth) and notes.record_discovery(story.entry_id(depth)):
		EventBus.announcer_aside.emit("Filed under Storylines: %s. I read it. It's beneath both of us." % str(story.chapter(depth).prop.title))


func _discover(id: String) -> void:
	if notes.record_discovery(id) and FieldNotes.NOTEBOOK.has(id):
		EventBus.announcer_aside.emit("Notebook updated: %s." % FieldNotes.NOTEBOOK[id][0])
