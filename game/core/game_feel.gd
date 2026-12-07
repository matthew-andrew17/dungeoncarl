extends Node
## Hit-stop and screen-shake requests. Visual-only; gameplay never depends on it.

signal shake_requested(strength: float, duration: float)

const HITSTOP_TIME_SCALE := 0.05

## Base time scale restored after hit-stop.
var base_time_scale := 1.0
## Extra slow motion on top of base_time_scale (level-up picker); 1.0 = off.
var slow_motion := 1.0
## Screen-shake strength (Settings > Video; 0 = off).
var shake_scale := 1.0
var hitstop_enabled := true
## Hit-stop left, in unscaled seconds of frame time (not the wall clock: with --fixed-fps a headless
## run is uncapped, and wall-clock hit-stop made bot runs differ with the machine's speed).
var _hitstop_left := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Settings.apply()


func hitstop(duration: float) -> void:
	if duration <= 0.0 or not hitstop_enabled:
		return
	Engine.time_scale = _scale() * HITSTOP_TIME_SCALE
	_hitstop_left = maxf(_hitstop_left, duration)


func shake(strength: float, duration: float = 0.15) -> void:
	strength *= shake_scale
	if strength <= 0.0:
		return
	shake_requested.emit(strength, duration)


## Slows the game to `factor` (1.0 ends it). Hit-stop stacks on top.
func set_slow_motion(factor: float) -> void:
	slow_motion = clampf(factor, 0.01, 1.0)
	if _hitstop_left <= 0.0:
		Engine.time_scale = _scale()


func reset() -> void:
	_hitstop_left = 0.0
	Engine.time_scale = _scale()


func _scale() -> float:
	return base_time_scale * slow_motion


func _process(delta: float) -> void:
	if _hitstop_left <= 0.0:
		return
	# delta is scaled by the time scale; undo it to count frame time as it passes.
	_hitstop_left -= delta / maxf(Engine.time_scale, 0.0001)
	if _hitstop_left <= 0.0:
		reset()
