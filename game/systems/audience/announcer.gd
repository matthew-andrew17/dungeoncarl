class_name Announcer
extends Node
## Snarky commentary and achievements driven purely by event-bus events.
## Lines move into data (with spice levels per org) in M4.

const STREAK_WINDOW := 1.5

const DEATH_LINES := [
	"Ratings spike! Contestant CANCELLED.",
	"And THAT is why we have a waiver.",
	"Our thoughts and prayers are sponsored by Velocorp.",
	"Somebody clip that. Legal, don't clip that.",
]
const RESPAWN_LINES := [
	"Legal insists this is a 'respawn', not a 'replacement clone'.",
	"Back from the dead! Your contract had a clause for that.",
]
const WAVE_LINES := [
	"Release the interns!",
	"Fresh talent incoming. Unpaid, of course.",
	"Our focus groups demand MORE.",
	"Budget increased. Morale did not.",
	"Final wave! Advertisers, start your engines.",
]

var _unlocked: Dictionary = {}
var _kill_times: Array[float] = []
var _time := 0.0
var _damage_taken_this_wave := false
var _gold_total := 0
var _deaths := 0


func _ready() -> void:
	EventBus.entity_died.connect(_on_entity_died)
	EventBus.player_died.connect(_on_player_died)
	EventBus.player_respawned.connect(func(_p: Node) -> void: _say(_pick(RESPAWN_LINES)))
	EventBus.damage_dealt.connect(_on_damage_dealt)
	EventBus.wave_started.connect(_on_wave_started)
	EventBus.wave_cleared.connect(_on_wave_cleared)
	EventBus.pickup_collected.connect(_on_pickup)
	EventBus.arena_cleared.connect(_on_arena_cleared)


func _process(delta: float) -> void:
	_time += delta


func _on_entity_died(entity: Node, killer: Node) -> void:
	if not (entity is EnemyBase) or not (killer is PlayerCharacter):
		return
	_unlock(&"first_blood", "First Blood", "Reward: exposure.")
	_kill_times.append(_time)
	_kill_times = _kill_times.filter(func(t: float) -> bool: return _time - t <= STREAK_WINDOW)
	if _kill_times.size() >= 3:
		_unlock(&"combo_meal", "Combo Meal", "Three kills, one breath. Management is thrilled.")


func _on_damage_dealt(target: Node, result: DamageResult, source: Node) -> void:
	if target is PlayerCharacter:
		_damage_taken_this_wave = true
	elif source is PlayerCharacter and result.is_crit and result.killed:
		_unlock(&"overkill", "Gratuitous", "Crit-killed an intern. HR has been notified.")


func _on_player_died(_player: Node) -> void:
	_deaths += 1
	_say(_pick(DEATH_LINES))
	if _deaths >= 3:
		_unlock(&"frequent_flyer", "Frequent Flyer", "Died 3 times. Viewers love a trainwreck.")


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
	_unlock(&"renewed", "Season Renewed", "You survived the pilot. The network wants twelve more episodes.")


func _unlock(id: StringName, title: String, description: String) -> void:
	if _unlocked.has(id):
		return
	_unlocked[id] = true
	EventBus.achievement_unlocked.emit(title, description)


func _say(text: String) -> void:
	EventBus.announcer_line.emit(text)


func _pick(lines: Array) -> String:
	return lines[Rng.stream(&"announcer").randi() % lines.size()]
