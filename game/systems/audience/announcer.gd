class_name Announcer
extends Node
## The System AI's voice: the dungeon's administrator. It populates the world, names things, writes
## achievements, item text and announcements. It is sarcastic, insulting and bureaucratic, and its
## job is running the game. It may mention the show (viewers, ratings) to make a point, but it
## doesn't care about it. Show-runner commentary (hype, ratings, sponsors) will be a separate
## component (GAME_DESIGN §6 "Voices"). Driven purely by event-bus events; lines move into data in M4.
## Achievements, bestiary and notebook are awarded by ProgressTracker.

const DEATH_LINES := [
	"Contestant deceased. Filing the paperwork, again.",
	"Cause of death: you. Filed under 'predictable'.",
	"Your vital signs have been reclassified as optional.",
	"The viewers enjoyed that. I have no opinion. I have paperwork.",
]
const RESPAWN_LINES := [
	"Respawn processed. Your dignity was not recovered.",
	"Restored from backup. The backup was also disappointing.",
]
const BAILOUT_LINES := [
	"Sponsor Bailout applied. Your sponsor would like you to know they are disappointed.",
	"Bailout processed. The fine print says the next one costs extra. There is no next one.",
]
const LEVEL_LINES := [
	"Level up. The bar was on the floor and you stepped over it.",
	"Level gained. Your stats are now marginally less embarrassing.",
	"Promotion approved. No raise. There is never a raise.",
]
const BOSS_PHASE_LINES := [
	"Management has called an all-hands meeting. Attendance is mandatory. So is dying.",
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
const AMBUSH_LINES := [
	"Ambush registered. Honour was not.",
	"Struck from the shadows. The victim's complaint has been shredded.",
	"Sneak attack confirmed. Bonus damage applied, dignity deducted.",
]
const LINE_COOLDOWN := 8.0
const SECRET_LINES := [
	"Hidden room located. It was hidden for a reason. The reason was 'to see if you'd bother'.",
	"Secret area found. The architect is furious. The architect is me.",
	"You hit a wall until it gave up. Inspiring. Truly. Put that on your resume.",
]

var _time := 0.0
var _last_alert_line := -100.0
var _last_trap_line := -100.0
var _last_ambush_line := -100.0
var _last_level_line := -100.0


func _ready() -> void:
	EventBus.player_died.connect(func(_p: Node) -> void: _say(_pick(DEATH_LINES)))
	EventBus.player_respawned.connect(func(p: Node) -> void:
		if (p as PlayerCharacter) and (p as PlayerCharacter).bailouts < 0:
			_say(_pick(RESPAWN_LINES)))
	EventBus.bailout_used.connect(func(_p: Node) -> void: _say(_pick(BAILOUT_LINES)))
	EventBus.player_leveled.connect(func(_p: Node, _level: int) -> void:
		if _time - _last_level_line >= LINE_COOLDOWN * 0.5:
			_last_level_line = _time
			_say(_pick(LEVEL_LINES)))
	EventBus.boss_phase_changed.connect(func(_b: Node, phase: int) -> void:
		if phase == 2:
			_say(_pick(BOSS_PHASE_LINES)))
	EventBus.wave_started.connect(func(index: int, _total: int) -> void:
		_say(WAVE_LINES[mini(index - 1, WAVE_LINES.size() - 1)]))
	EventBus.floor_started.connect(func(depth: int, biome_name: String, _seed: int) -> void:
		_say(String(_pick(FLOOR_LINES)).format({"biome": biome_name, "depth": depth})))
	EventBus.damage_dealt.connect(func(_t: Node, result: DamageResult, source: Node) -> void:
		if result.is_ambush and source is PlayerCharacter and _time - _last_ambush_line >= LINE_COOLDOWN:
			_last_ambush_line = _time
			_say(_pick(AMBUSH_LINES)))
	EventBus.enemy_alerted.connect(func(_e: Node, _t: Node) -> void:
		if _time - _last_alert_line >= LINE_COOLDOWN * 2.0:
			_last_alert_line = _time
			_say(_pick(ALERT_LINES)))
	EventBus.trap_triggered.connect(func(_t: Node) -> void:
		if _time - _last_trap_line >= LINE_COOLDOWN:
			_last_trap_line = _time
			_say(_pick(TRAP_LINES)))
	EventBus.secret_found.connect(func(_k: String, _p: Vector2) -> void: _say(_pick(SECRET_LINES)))


func _process(delta: float) -> void:
	_time += delta


func _say(text: String) -> void:
	EventBus.announcer_line.emit(text)


func _pick(lines: Array) -> String:
	return lines[Rng.stream(&"announcer").randi() % lines.size()]
