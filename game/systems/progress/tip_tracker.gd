class_name TipTracker
extends Node
## Contestant Orientation's eyes: turns gameplay events into Orientation moments and shows each tip
## the first time its moment comes up in a career (Profile.tips_seen). Code that has a moment no bus
## event covers (the Casting Call opening, a Lot booth approached) emits EventBus.tip_moment. Added
## by main (floors, The Lot) and the title screen; TipCard draws what it picks.

## Seconds into the first floor before the "find the exit" tip.
const LATE_DELAY := 35.0
## Health share under which the potion tip shows.
const HURT_AT := 0.5
## Seconds after The Lot loads before its welcome tip.
const LOT_DELAY := 1.5

## Off for automated runs (bots, smoke tests, screenshots, scenarios) unless --tips asks for them.
static var enabled := true
## Bots count as people too (--tips with --bot: recording a demo of the tips).
static var include_bots := false
## False in automated runs: tips seen there (--tips) are kept for the session only, never in the career.
static var persist := true
static var _session_seen: Dictionary = {}


## Whether tips show at all: allowed for this session, the Options switch is on and a career is loaded.
static func active() -> bool:
	return enabled and bool(Settings.get_value("tips")) and Profile.active != null


func _ready() -> void:
	EventBus.tip_moment.connect(fire)
	EventBus.floor_started.connect(_on_floor_started)
	EventBus.enemy_seen.connect(func(_e: Node) -> void: fire("enemy_seen"))
	EventBus.enemy_alerted.connect(_on_enemy_alerted)
	EventBus.damage_dealt.connect(_on_damage_dealt)
	EventBus.player_died.connect(func(p: Node) -> void:
		if _human(p):
			fire("death"))
	EventBus.pickup_collected.connect(func(p: Node, kind: StringName, _amount: int) -> void:
		if kind == Pickup.GOLD and _human(p):
			fire("pickup_gold"))
	EventBus.item_found.connect(func(p: Node, _item: Item, result: String) -> void:
		if result != "full" and _human(p):
			fire("item"))
	EventBus.player_leveled.connect(func(p: Node, _level: int) -> void:
		if _human(p):
			fire("level_up"))
	EventBus.build_changed.connect(_check_skills)
	EventBus.green_room_entered.connect(func(p: Node) -> void:
		if _human(p):
			fire("green_room"))
	EventBus.strike_warning.connect(func(seconds: int) -> void: fire("overtime" if seconds == 0 else "strike_warning"))
	EventBus.enemy_feared.connect(func(_e: Node) -> void: fire("fear"))
	EventBus.ghoul_raised.connect(func(_g: Node, _t: StringName) -> void: fire("ghoul"))
	EventBus.secret_found.connect(func(_k: String, _p: Vector2) -> void: fire("secret"))
	EventBus.hype_tier_changed.connect(func(p: Node, tier: int) -> void:
		if not _human(p):
			return
		if tier >= 1:
			fire("hype")
		if tier >= HypeMeter.TIER_AT.size() - 1 and not (p as PlayerCharacter).finisher_locked():
			fire("finisher"))
	EventBus.loot_box_awarded.connect(func(p: Node, _t: int, _r: String) -> void:
		if _human(p):
			fire("loot_box"))
	EventBus.run_ended.connect(func(victory: bool) -> void:
		fire("season_over")
		if victory:
			fire("season_won"))
	_check_scene.call_deferred()


## The tips seen so far (the career's, or this session's in an automated run): the Rulebook lists these.
static func seen() -> Dictionary:
	if persist:
		return Profile.active.tips_seen if Profile.active else {}
	return _session_seen


## Shows every unseen tip for this moment (TipCard queues them) and remembers them in the profile.
func fire(event: String) -> void:
	if not active():
		return
	var profile := Profile.active
	var seen: Dictionary = profile.tips_seen if persist else _session_seen
	var shown := false
	for tip in Orientation.unseen_for(event, seen):
		seen[str(tip.id)] = true
		EventBus.tip_shown.emit(tip)
		shown = true
	if shown and persist:
		profile.save()


## Moments that come from the scene itself rather than an event: The Lot.
func _check_scene() -> void:
	if is_inside_tree() and get_tree().get_first_node_in_group("lot_hub") != null:
		get_tree().create_timer(LOT_DELAY, false).timeout.connect(fire.bind("lot"))


func _on_floor_started(depth: int, _biome_name: String, _seed: int) -> void:
	if depth <= 1:
		fire("first_floor")
		get_tree().create_timer(LATE_DELAY, false).timeout.connect(fire.bind("first_floor_late"))
	else:
		fire("floor_two")
	if LightMap.current != null:
		fire("dark_floor")
	if StealthRules.critics_ambushes > 0:
		fire("critics_floor")
	if get_tree().get_first_node_in_group("guild_halls") != null:
		fire("guild_floor")
	for p in PlayerRegistry.get_players():
		_check_skills(p)


func _on_enemy_alerted(enemy: Node, target: Node) -> void:
	if enemy is Boss:
		fire("boss")
	elif _human(target):
		fire("enemy_alerted")


func _on_damage_dealt(target: Node, _result: DamageResult, _source: Node) -> void:
	var pc := target as PlayerCharacter
	if pc and _human(pc) and pc.is_alive() and pc.health.current < pc.health.max_health * HURT_AT:
		fire("hurt")


## The skills tip, once a contestant has a skill on a slot.
func _check_skills(p: Node) -> void:
	var pc := p as PlayerCharacter
	if pc == null or not _human(pc):
		return
	for id: StringName in pc.build.slots:
		if id != &"":
			fire("skills")
			return


func _human(p: Node) -> bool:
	var pc := p as PlayerCharacter
	return pc != null and pc.input != null and (include_bots or pc.input.source != PlayerInput.Source.BOT)
