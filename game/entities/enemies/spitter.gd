class_name Spitter
extends EnemyBase
## Sewer Spitter: keeps its distance, strafes, inflates (telegraph), then lobs a glob that shows
## its landing marker for the whole flight. Forces movement and target priority.

const PREFERRED_MIN := 80.0
const PREFERRED_MAX := 140.0
const GLOB_FLIGHT := 0.75
const GLOB_RADIUS := 20.0

var _strafe_sign := 1.0
var _strafe_timer := 0.0


func _chase(delta: float) -> Vector2:
	var to_target := target.global_position - global_position
	var dist := to_target.length()
	facing = to_target.normalized()
	var has_los := map.has_line_of_sight(global_position, target.global_position, 0.0, Layers.WORLD)
	if has_los and dist <= definition.attack_range and _attack_cooldown <= 0.0:
		_set_ai(AI.TELEGRAPH)
		return Vector2.ZERO
	if not has_los or dist > PREFERRED_MAX:
		return _steer_to(target.global_position, delta)
	var speed := stats.get_value(StatBlock.MOVE_SPEED)
	if dist < PREFERRED_MIN:
		return -facing * speed
	_strafe_timer -= delta
	if _strafe_timer <= 0.0:
		var rng := Rng.stream(&"ai")
		_strafe_sign = -_strafe_sign
		_strafe_timer = rng.randf_range(1.0, 2.0)
	return facing.orthogonal() * speed * 0.6 * _strafe_sign


func _begin_attack() -> void:
	if target == null:
		return
	var glob := LobbedProjectile.new().setup(Faction.ENEMY, global_position + Vector2(0, -1), target.global_position,
		GLOB_FLIGHT, GLOB_RADIUS, _make_spec(), definition.color.lightened(0.2))
	world.add_child(glob)


func _draw() -> void:
	_draw_shadow(body_radius + 1.0)
	var inflate := telegraph_progress() * 3.0
	var body := _body_color(definition.color)
	draw_circle(Vector2(0, -6 - inflate * 0.5), 6.0 + inflate, body)
	draw_circle(Vector2(0, -4), 4.0 + inflate * 0.5, body.lightened(0.25))
	draw_circle(Vector2(facing.x * 2.5 - 1.5, -9 - inflate), 1.2, Color.YELLOW)
	draw_circle(Vector2(facing.x * 2.5 + 1.5, -9 - inflate), 1.2, Color.YELLOW)
	if ai == AI.TELEGRAPH:
		draw_arc(Vector2(0, -6 - inflate * 0.5), 8.0 + inflate, 0.0, TAU, 16, Color(1, 0.3, 0.9, 0.8), 1.0)
