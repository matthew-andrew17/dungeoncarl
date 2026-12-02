class_name Announcer
extends Node
## The System AI's voice: the dungeon's administrator. It populates the world, names things, writes
## achievements, item text and announcements. It is sarcastic, insulting and bureaucratic, and its
## job is running the game. It may mention the show (viewers, ratings) to make a point, but it
## doesn't care about it. Show-runner commentary (hype, ratings, sponsors) will be a separate
## component (GAME_DESIGN §6 "Voices"). Driven purely by event-bus events; lines move into data in M4.

const STREAK_WINDOW := 1.5

const DEATH_LINES := [
	"Contestant deceased. Respawn granted, against my better judgement.",
	"Cause of death: you. Filed under 'predictable'.",
	"Your vital signs have been reclassified as optional.",
	"The viewers enjoyed that. I have no opinion. I have paperwork.",
]
const RESPAWN_LINES := [
	"Respawn processed. Your dignity was not recovered.",
	"Restored from backup. The backup was also disappointing.",
]
const WAVE_LINES := [
	"Trial wave commencing. Please be less embarrassing than your file suggests.",
	"Additional hostiles provisioned. You're welcome.",
	"Hostile density increased per regulation 4.7(b). Complaints will be ignored.",
	"Wave four. Statistically, this is where contestants cry.",
	"Final wave. I've pre-filled your death certificate to save time.",
]
## Placeholders: {biome}, {depth}.
const FLOOR_LINES := [
	"Floor {depth}: {biome}. Hazards are clearly marked. You will ignore them.",
	"Welcome to {biome}, floor {depth}. The smell is intentional.",
	"{biome}, floor {depth}. Stairs exist. Finding them is your problem.",
]
const ALERT_LINES := [
	"Hostiles have noticed you. Hard not to.",
	"You have been detected. Stealth was never in your file.",
	"Local fauna engaged. Try hitting them with the chair. Harder.",
]
const TRAP_LINES := [
	"Liability Waiver Plate triggered. By stepping on it you consented. I checked.",
	"Trap activated. It was labelled. Technically.",
	"Someone read the fine print with their feet.",
]
const LINE_COOLDOWN := 8.0

var _unlocked: Dictionary = {}
var _kill_times: Array[float] = []
var _time := 0.0
var _damage_taken_this_wave := false
var _gold_total := 0
var _deaths := 0
var _crates := 0
var _last_alert_line := -100.0
var _last_trap_line := -100.0


func _ready() -> void:
	EventBus.entity_died.connect(_on_entity_died)
	EventBus.player_died.connect(_on_player_died)
	EventBus.player_respawned.connect(func(_p: Node) -> void: _say(_pick(RESPAWN_LINES)))
	EventBus.damage_dealt.connect(_on_damage_dealt)
	EventBus.wave_started.connect(_on_wave_started)
	EventBus.wave_cleared.connect(_on_wave_cleared)
	EventBus.pickup_collected.connect(_on_pickup)
	EventBus.arena_cleared.connect(_on_arena_cleared)
	EventBus.floor_started.connect(_on_floor_started)
	EventBus.stairs_used.connect(func(_d: int) -> void:
		_unlock(&"stairs_found", "Downwardly Mobile", "Located a staircase and went down it. Most contestants manage this."))
	EventBus.prop_broken.connect(_on_prop_broken)
	EventBus.enemy_alerted.connect(func(_e: Node, _t: Node) -> void:
		if _time - _last_alert_line >= LINE_COOLDOWN * 2.0:
			_last_alert_line = _time
			_say(_pick(ALERT_LINES)))
	EventBus.trap_triggered.connect(func(_t: Node) -> void:
		if _time - _last_trap_line >= LINE_COOLDOWN:
			_last_trap_line = _time
			_say(_pick(TRAP_LINES)))


func _on_floor_started(depth: int, biome_name: String, _seed: int) -> void:
	_say(String(_pick(FLOOR_LINES)).format({"biome": biome_name, "depth": depth}))


func _on_prop_broken(kind: StringName, _position: Vector2) -> void:
	if kind == Breakable.CHEST:
		_unlock(&"finders_keepers", "Finders Keepers", "Looted a vault cache. Ownership disputes will be settled posthumously.")
		return
	_crates += 1
	if _crates >= 10:
		_unlock(&"property_damage", "Property Damage", "Smashed 10 crates. The insurance adjuster is weeping.")


func _process(delta: float) -> void:
	_time += delta


func _on_entity_died(entity: Node, killer: Node) -> void:
	if not (entity is EnemyBase) or not (killer is PlayerCharacter):
		return
	_unlock(&"first_blood", "First Blood", "Reward: exposure.")
	_kill_times.append(_time)
	_kill_times = _kill_times.filter(func(t: float) -> bool: return _time - t <= STREAK_WINDOW)
	if _kill_times.size() >= 3:
		_unlock(&"combo_meal", "Combo Meal", "Three kills, one breath. Noted. Not praised. Noted.")


func _on_damage_dealt(target: Node, result: DamageResult, source: Node) -> void:
	if target is PlayerCharacter:
		_damage_taken_this_wave = true
	elif source is PlayerCharacter and result.is_crit and result.killed:
		_unlock(&"overkill", "Gratuitous", "Crit-killed an intern. Their pay remains unchanged at zero.")


func _on_player_died(_player: Node) -> void:
	_deaths += 1
	_say(_pick(DEATH_LINES))
	if _deaths >= 3:
		_unlock(&"frequent_flyer", "Frequent Flyer", "Died 3 times. I'm told the viewers love a trainwreck. I'm told a lot of things.")


func _on_wave_started(index: int, _total: int) -> void:
	_damage_taken_this_wave = false
	_say(WAVE_LINES[mini(index - 1, WAVE_LINES.size() - 1)])


func _on_wave_cleared(index: int, _total: int) -> void:
	if not _damage_taken_this_wave and index > 1:
		_unlock(&"untouchable", "Untouchable", "Cleared a wave without a scratch. Boring. Do it again.")


func _on_pickup(_player: Node, kind: StringName, amount: int) -> void:
	if kind == Pickup.GOLD:
		_gold_total += amount
		if _gold_total >= 50:
			_unlock(&"capitalist", "Late-Stage Capitalist", "Hoarded 50 gold. Taxes will be deducted posthumously.")


func _on_arena_cleared() -> void:
	_unlock(&"trial_complete", "Trial Complete", "Survived the trial arena. The show calls it a pilot. I call it the bare minimum.")


func _unlock(id: StringName, title: String, description: String) -> void:
	if _unlocked.has(id):
		return
	_unlocked[id] = true
	EventBus.achievement_unlocked.emit(title, description)


func _say(text: String) -> void:
	EventBus.announcer_line.emit(text)


func _pick(lines: Array) -> String:
	return lines[Rng.stream(&"announcer").randi() % lines.size()]
