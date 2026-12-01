class_name Pickup
extends Node2D
## Gold coin or health orb. Pops out, magnetizes toward the nearest player, collected on contact.
## (Co-op: loot becomes per-player instanced in M7; gold stays shared.)

const GOLD := &"gold"
const HEALTH := &"health"
const MAGNET_RADIUS := 40.0
const COLLECT_RADIUS := 8.0
const PICKUP_DELAY := 0.35
const LIFETIME := 30.0
const GRAVITY := 300.0

var kind: StringName = GOLD
var amount: int = 1
var _velocity := Vector2.ZERO
var _age := 0.0
var _z := 0.0
var _vz := 0.0


func setup(p_kind: StringName, p_amount: int, p_position: Vector2, rng: RandomNumberGenerator) -> Pickup:
	kind = p_kind
	amount = p_amount
	position = p_position
	_velocity = Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(25.0, 50.0)
	_vz = rng.randf_range(60.0, 90.0)
	return self


func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= LIFETIME:
		queue_free()
		return
	_vz -= GRAVITY * delta
	_z += _vz * delta
	if _z <= 0.0:
		_z = 0.0
		_vz = -_vz * 0.35 if absf(_vz) > 25.0 else 0.0
	_velocity = _velocity.move_toward(Vector2.ZERO, 120.0 * delta)

	if _age >= PICKUP_DELAY:
		var player := PlayerRegistry.get_nearest(global_position) as PlayerCharacter
		if player:
			var to_player := player.global_position - global_position
			var dist := to_player.length()
			if dist <= COLLECT_RADIUS:
				player.collect_pickup(kind, amount)
				queue_free()
				return
			if dist <= MAGNET_RADIUS:
				_velocity = to_player.normalized() * lerpf(200.0, 90.0, dist / MAGNET_RADIUS)
	position += _velocity * delta
	queue_redraw()


func _draw() -> void:
	if _age > LIFETIME - 5.0 and int(_age * 8.0) % 2 == 0:
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 3.0, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO)
	var center := Vector2(0, -3.0 - _z)
	if kind == GOLD:
		draw_circle(center, 2.5, Color("f2c94c"))
		draw_circle(center + Vector2(-0.8, -0.8), 0.8, Color("fff3b0"))
	else:
		draw_circle(center, 3.5, Color(0.9, 0.15, 0.2))
		draw_rect(Rect2(center + Vector2(-0.5, -2.0), Vector2(1, 4)), Color.WHITE)
		draw_rect(Rect2(center + Vector2(-2.0, -0.5), Vector2(4, 1)), Color.WHITE)
