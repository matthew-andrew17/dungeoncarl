class_name Grunt
extends EnemyBase
## Unpaid Intern: chases, telegraphs (red flash + ground marker), lunges, then recovers.
## Teaches dodge timing; comes in groups.

const LUNGE_SPEED := 230.0

var _lunge_dir := Vector2.RIGHT


func _chase(delta: float) -> Vector2:
	var to_target := target.global_position - global_position
	facing = to_target.normalized()
	if to_target.length() <= definition.attack_range and _attack_cooldown <= 0.0 \
			and map.has_line_of_sight(global_position, target.global_position, 0.0):
		_set_ai(AI.TELEGRAPH)
		return Vector2.ZERO
	return _steer_to(target.global_position, delta)


func _begin_telegraph() -> void:
	if target:
		_lunge_dir = (target.global_position - global_position).normalized()
		facing = _lunge_dir


func _begin_attack() -> void:
	attack_hitbox.position = _lunge_dir * 6.0 + Vector2(0, -5)
	attack_hitbox.activate(_make_spec())


func _attack_update(_delta: float) -> Vector2:
	return _lunge_dir * LUNGE_SPEED


func lunge_length() -> float:
	return LUNGE_SPEED * definition.attack_time + 10.0


func danger_zone() -> Dictionary:
	return {"position": global_position + _lunge_dir * lunge_length() * 0.5, "radius": lunge_length() * 0.5 + 6.0}


func _draw() -> void:
	if ai == AI.TELEGRAPH:
		_draw_lunge_marker(telegraph_progress())
	_draw_shadow(body_radius + 1.0)
	# Bigger grunt-types (Shift Supervisor) draw scaled up.
	var s := body_radius / 6.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(s, s))
	var base := definition.color
	if ai == AI.TELEGRAPH and int(_state_time * 20.0) % 2 == 0:
		base = Color(1.0, 0.25, 0.2)
	var body := _body_color(base)
	var hunch := 2.0 if ai == AI.TELEGRAPH else 0.0
	draw_circle(Vector2(0, -6 + hunch * 0.5), 6.0, body)
	draw_circle(Vector2(facing.x * 2.0, -12 + hunch), 4.0, body.lightened(0.1))
	draw_circle(Vector2(facing.x * 3.5, -12.5 + hunch + facing.y), 1.0, Color.BLACK)
	# Lanyard badge: "INTERN" (unpaid, obviously).
	draw_line(Vector2(-2, -10), Vector2(0, -6), Color(0.2, 0.3, 0.9), 1.0)
	draw_line(Vector2(2, -10), Vector2(0, -6), Color(0.2, 0.3, 0.9), 1.0)
	draw_rect(Rect2(-2, -6, 4, 3), Color.WHITE)


func _draw_lunge_marker(progress: float) -> void:
	var length := lunge_length()
	var half_width := 7.0
	var side := _lunge_dir.orthogonal() * half_width
	var tip := _lunge_dir * length
	var points := PackedVector2Array([side, tip + side, tip - side, -side])
	draw_colored_polygon(points, Color(1.0, 0.15, 0.1, 0.15 + 0.3 * progress))
	var fill_tip := _lunge_dir * length * progress
	draw_colored_polygon(PackedVector2Array([side, fill_tip + side, fill_tip - side, -side]), Color(1.0, 0.2, 0.1, 0.35))
	draw_polyline(PackedVector2Array([side, tip + side, tip - side, -side, side]), Color(1.0, 0.3, 0.2, 0.9), 1.0)
