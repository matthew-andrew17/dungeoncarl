class_name Grunt
extends EnemyBase
## Melee rank and file. Chases, telegraphs (red flash + ground marker), attacks, recovers. How it
## attacks is its definition's style (EnemyDefinition.MELEE_STYLES):
##  - lunge: one dash along a marked lane (Unpaid Intern).
##  - double: two shorter lunges, re-aiming between them (Shift Supervisor, Period Footman).
##  - cleave: plants its feet and sweeps a wide area in front (Method Actor, Brooding Heir).
##  - slam: a ground-pound around itself after a longer wind-up (Middle Manager).

const LUNGE_SPEED := 230.0
## Each half of a double lunge covers this share of a full lunge's time.
const DOUBLE_SHARE := 0.6
const CLEAVE_REACH := 30.0
const CLEAVE_RADIUS := 22.0
const SLAM_RADIUS := 30.0
## Slams and cleaves stand still, so they get a longer, fairer wind-up.
const PLANTED_TELEGRAPH := 1.3

var _lunge_dir := Vector2.RIGHT
## Double lunge: which half we're in (0, 1).
var _half := 0


func style() -> StringName:
	return definition.style() if definition else &"lunge"


func _chase(delta: float) -> Vector2:
	var to_target := target.global_position - global_position
	facing = to_target.normalized()
	var reach := definition.attack_range
	if style() == &"slam":
		reach = minf(reach, SLAM_RADIUS * 0.8)
	elif style() == &"cleave":
		reach = minf(reach, CLEAVE_REACH + CLEAVE_RADIUS * 0.6)
	if to_target.length() <= reach and _attack_cooldown <= 0.0 \
			and map.has_line_of_sight(global_position, target.global_position, 0.0):
		_set_ai(AI.TELEGRAPH)
		return Vector2.ZERO
	return _steer_to(target.global_position, delta)


func _telegraph_duration() -> float:
	return definition.telegraph_time * (PLANTED_TELEGRAPH if style() in [&"slam", &"cleave"] else 1.0)


func _attack_duration() -> float:
	match style():
		&"double": return definition.attack_time * DOUBLE_SHARE * 2.0
		&"slam", &"cleave": return 0.15
	return definition.attack_time


func _begin_telegraph() -> void:
	if target:
		_lunge_dir = (target.global_position - global_position).normalized()
		facing = _lunge_dir


func _begin_attack() -> void:
	_half = 0
	attack_hitbox.set_radius(9.0)
	var spec := _make_spec()
	match style():
		&"slam":
			attack_hitbox.position = Vector2(0, -3)
			attack_hitbox.set_radius(SLAM_RADIUS)
			spec.shake = 3.0
			_dust(SLAM_RADIUS)
		&"cleave":
			attack_hitbox.position = _lunge_dir * CLEAVE_REACH + Vector2(0, -5)
			attack_hitbox.set_radius(CLEAVE_RADIUS)
			spec.shake = 2.0
		_:
			attack_hitbox.position = _lunge_dir * 6.0 + Vector2(0, -5)
	attack_hitbox.activate(spec)


func _attack_update(_delta: float) -> Vector2:
	match style():
		&"slam", &"cleave":
			return Vector2.ZERO
		&"double":
			if _half == 0 and _state_time >= definition.attack_time * DOUBLE_SHARE:
				_half = 1
				if is_instance_valid(target):
					_lunge_dir = (target.global_position - global_position).normalized()
					facing = _lunge_dir
				attack_hitbox.position = _lunge_dir * 6.0 + Vector2(0, -5)
				attack_hitbox.activate(_make_spec())
	return _lunge_dir * LUNGE_SPEED


func _end_attack() -> void:
	super()
	attack_hitbox.set_radius(9.0)


func lunge_length() -> float:
	var time := definition.attack_time * (DOUBLE_SHARE if style() == &"double" else 1.0)
	return LUNGE_SPEED * time + 10.0


func danger_zone() -> Dictionary:
	match style():
		&"slam":
			return {"position": global_position, "radius": SLAM_RADIUS + 4.0}
		&"cleave":
			return {"position": global_position + _lunge_dir * CLEAVE_REACH, "radius": CLEAVE_RADIUS + 4.0}
		&"double":
			# The second half re-aims, so warn about everything within two lunges.
			return {"position": global_position + _lunge_dir * lunge_length() * 0.5, "radius": lunge_length() + 6.0}
	return {"position": global_position + _lunge_dir * lunge_length() * 0.5, "radius": lunge_length() * 0.5 + 6.0}


## A ring of dust where a slam lands (look only).
func _dust(radius: float) -> void:
	if world:
		world.add_child(FloatingText.new().setup(global_position + Vector2(0, -20), "THUD", Color(0.9, 0.8, 0.6), 7, 0.5))
	_slam_flash = 0.25
	_slam_radius = radius


var _slam_flash := 0.0
var _slam_radius := 0.0


func _physics_process(delta: float) -> void:
	super(delta)
	_slam_flash = maxf(0.0, _slam_flash - delta)


func _draw() -> void:
	if ai == AI.TELEGRAPH:
		match style():
			&"slam": _draw_ring_marker(Vector2.ZERO, SLAM_RADIUS, telegraph_progress())
			&"cleave": _draw_cleave_marker(telegraph_progress())
			&"double":
				_draw_lunge_marker(telegraph_progress())
				_draw_chevrons()
			_: _draw_lunge_marker(telegraph_progress())
	elif ai == AI.ATTACK and style() == &"cleave":
		var k := clampf(_state_time / 0.15, 0.0, 1.0)
		var base := _lunge_dir.angle()
		draw_arc(_lunge_dir * CLEAVE_REACH * 0.6, CLEAVE_RADIUS, base - 1.2 + 2.4 * k - 0.6, base - 1.2 + 2.4 * k + 0.6, 10, Color(1, 1, 1, 0.8), 2.0)
	if _slam_flash > 0.0:
		draw_arc(Vector2.ZERO, _slam_radius * (1.2 - _slam_flash), 0.0, TAU, 28, Color(0.9, 0.8, 0.6, _slam_flash * 3.0), 2.0)
	_draw_shadow(body_radius + 1.0)
	if sprite:
		return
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


func _draw_ring_marker(center: Vector2, radius: float, progress: float) -> void:
	draw_circle(center, radius, Color(1.0, 0.15, 0.1, 0.12 + 0.2 * progress))
	draw_circle(center, radius * progress, Color(1.0, 0.2, 0.1, 0.25))
	draw_arc(center, radius, 0.0, TAU, 28, Color(1.0, 0.3, 0.2, 0.9), 1.0)


## The sweep: the hit circle in front, with an arc showing the swing.
func _draw_cleave_marker(progress: float) -> void:
	var center := _lunge_dir * CLEAVE_REACH
	_draw_ring_marker(center, CLEAVE_RADIUS, progress)
	var base := _lunge_dir.angle()
	draw_arc(Vector2.ZERO, CLEAVE_REACH + CLEAVE_RADIUS * 0.5, base - 1.0, base + 1.0, 12, Color(1.0, 0.5, 0.3, 0.5 + 0.4 * progress), 1.0)


## Two arrowheads on a double lunge's lane: "it comes twice".
func _draw_chevrons() -> void:
	var side := _lunge_dir.orthogonal() * 4.0
	for i in 2:
		var tip := _lunge_dir * (lunge_length() * (0.45 + 0.4 * i))
		var back := tip - _lunge_dir * 5.0
		draw_polyline(PackedVector2Array([back + side, tip, back - side]), Color(1.0, 0.85, 0.4, 0.9), 1.0)
