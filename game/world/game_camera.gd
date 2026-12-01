class_name GameCamera
extends Camera2D
## Frames all alive players (N-player ready) with smoothing and screen shake.

const FOLLOW_SPEED := 8.0

var _shake_strength := 0.0
var _shake_time := 0.0
var _shake_duration := 0.0


func _init() -> void:
	# Physics interpolation requires the camera to update in the physics step.
	process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS


func _ready() -> void:
	GameFeel.shake_requested.connect(_on_shake_requested)
	make_current()


func snap_to_players() -> void:
	var t: Variant = _target()
	if t != null:
		global_position = t
		reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	var t: Variant = _target()
	if t != null:
		global_position = global_position.lerp(t, 1.0 - exp(-FOLLOW_SPEED * delta))
	if _shake_time > 0.0:
		_shake_time -= delta
		var k := clampf(_shake_time / _shake_duration, 0.0, 1.0)
		offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake_strength * k
	else:
		offset = Vector2.ZERO


func _target() -> Variant:
	var players := PlayerRegistry.get_alive_players()
	if players.is_empty():
		players = PlayerRegistry.get_players()
	if players.is_empty():
		return null
	var sum := Vector2.ZERO
	for p in players:
		sum += p.global_position
	return sum / players.size() + Vector2(0, -10)


func _on_shake_requested(strength: float, duration: float) -> void:
	if strength >= _shake_strength * (_shake_time / maxf(_shake_duration, 0.001)):
		_shake_strength = strength
		_shake_duration = duration
		_shake_time = duration
