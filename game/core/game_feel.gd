extends Node
## Hit-stop and screen-shake requests. Visual-only; gameplay never depends on it.

signal shake_requested(strength: float, duration: float)

const HITSTOP_TIME_SCALE := 0.05

## Base time scale restored after hit-stop.
var base_time_scale := 1.0
var reduce_shake := false
var hitstop_enabled := true
var _hitstop_until_msec := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func hitstop(duration: float) -> void:
	if duration <= 0.0 or not hitstop_enabled:
		return
	Engine.time_scale = base_time_scale * HITSTOP_TIME_SCALE
	_hitstop_until_msec = maxi(_hitstop_until_msec, Time.get_ticks_msec() + int(duration * 1000.0))


func shake(strength: float, duration: float = 0.15) -> void:
	if strength <= 0.0:
		return
	if reduce_shake:
		strength *= 0.3
	shake_requested.emit(strength, duration)


func reset() -> void:
	_hitstop_until_msec = 0
	Engine.time_scale = base_time_scale


func _process(_delta: float) -> void:
	if _hitstop_until_msec > 0 and Time.get_ticks_msec() >= _hitstop_until_msec:
		reset()
