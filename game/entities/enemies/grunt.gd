class_name Grunt
extends EnemyBase
## Melee rank and file. Chases, telegraphs (red flash + ground marker), attacks, recovers. How it
## attacks is its definition's style (EnemyDefinition.MELEE_STYLES):
##  - lunge: one dash along a marked lane (Unpaid Intern).
##  - double: two shorter lunges, re-aiming between them (Shift Supervisor, Period Footman).
##  - cleave: plants its feet and sweeps a wide area in front (Method Actor, Brooding Heir).
##  - slam: a ground-pound around itself after a longer wind-up (Middle Manager).
##  - pounce: marks a landing circle where you stand, then leaps onto it (Pipe Rat).
##  - spin: winds up, then whirls after you for a second, hitting all around (Drain Unblocker).
##  - flurry: three short, light jabs, re-aiming before each (Seasonal Temp).
## A buried grunt (definition.buried) lies in the floor as a mound until it notices someone.

const LUNGE_SPEED := 230.0
## Each half of a double lunge covers this share of a full lunge's time.
const DOUBLE_SHARE := 0.6
const CLEAVE_REACH := 30.0
const CLEAVE_RADIUS := 22.0
const SLAM_RADIUS := 30.0
## Slams and cleaves stand still, so they get a longer, fairer wind-up.
const PLANTED_TELEGRAPH := 1.3
const POUNCE_RANGE := 120.0
const POUNCE_RADIUS := 18.0
const POUNCE_HEIGHT := 16.0
## Time spent on the ground after landing (the hit window).
const POUNCE_LAND := 0.14
const SPIN_RADIUS := 18.0
const SPIN_TIME := 1.1
## The whirl re-arms its hitbox this often, for this share of a hit each time.
const SPIN_TICK := 0.35
const SPIN_DAMAGE := 0.5
const SPIN_SPEED := 0.55
## Each flurry jab: this share of attack_time, of a hit's damage, and of a lunge's speed.
const FLURRY_SHARE := 0.55
const FLURRY_DAMAGE := 0.6
const FLURRY_SPEED := 0.6
const RISE_TIME := 0.3

var _lunge_dir := Vector2.RIGHT
## Double lunge: which half we're in (0, 1).
var _half := 0
var _landing := Vector2.ZERO
var _jump_from := Vector2.ZERO
var _landed := false
var _spin_tick := 0.0
var _risen := false
var _rise := 0.0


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
	elif style() == &"spin":
		reach = minf(reach, SPIN_RADIUS + 14.0)
	if to_target.length() <= reach and _attack_cooldown <= 0.0 \
			and map.has_line_of_sight(global_position, target.global_position, 0.0):
		_set_ai(AI.TELEGRAPH)
		return Vector2.ZERO
	return _steer_to(target.global_position, delta)


func _telegraph_duration() -> float:
	return definition.telegraph_time * (PLANTED_TELEGRAPH if style() in [&"slam", &"cleave", &"spin"] else 1.0)


## Lunges per attack (double, flurry) and the time each one takes.
func _hits() -> int:
	match style():
		&"double": return 2
		&"flurry": return 3
	return 1


func _segment() -> float:
	match style():
		&"double": return definition.attack_time * DOUBLE_SHARE
		&"flurry": return definition.attack_time * FLURRY_SHARE
	return definition.attack_time


func _lunge_speed() -> float:
	return LUNGE_SPEED * (FLURRY_SPEED if style() == &"flurry" else 1.0)


func _attack_duration() -> float:
	match style():
		&"double", &"flurry": return _segment() * _hits()
		&"slam", &"cleave": return 0.15
		&"pounce": return definition.attack_time + POUNCE_LAND
		&"spin": return SPIN_TIME
	return definition.attack_time


func _begin_telegraph() -> void:
	if target:
		_lunge_dir = (target.global_position - global_position).normalized()
		facing = _lunge_dir
		if style() == &"pounce":
			_landing = global_position + (target.global_position - global_position).limit_length(POUNCE_RANGE)
			if not map.layout.is_walkable(map.world_to_cell(_landing)):
				_landing = target.global_position


func _begin_attack() -> void:
	_half = 0
	_landed = false
	_spin_tick = 0.0
	_jump_from = global_position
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
		&"pounce":
			return
		&"spin":
			attack_hitbox.position = Vector2(0, -3)
			attack_hitbox.set_radius(SPIN_RADIUS)
			spec.amount *= SPIN_DAMAGE
		_:
			attack_hitbox.position = _lunge_dir * 6.0 + Vector2(0, -5)
			if style() == &"flurry":
				spec.amount *= FLURRY_DAMAGE
	attack_hitbox.activate(spec)


func _attack_update(_delta: float) -> Vector2:
	match style():
		&"slam", &"cleave":
			return Vector2.ZERO
		&"pounce":
			return _pounce_update()
		&"spin":
			return _spin_update()
		&"double", &"flurry":
			var segment := mini(int(_state_time / _segment()), _hits() - 1)
			if segment > _half:
				_half = segment
				if is_instance_valid(target):
					_lunge_dir = (target.global_position - global_position).normalized()
					facing = _lunge_dir
				attack_hitbox.position = _lunge_dir * 6.0 + Vector2(0, -5)
				var spec := _make_spec()
				if style() == &"flurry":
					spec.amount *= FLURRY_DAMAGE
				attack_hitbox.activate(spec)
	return _lunge_dir * _lunge_speed()


func _end_attack() -> void:
	super()
	attack_hitbox.set_radius(9.0)
	if sprite:
		sprite.position.y = 0.0


## In the air until attack_time, then a landing hit around the marked spot.
func _pounce_update() -> Vector2:
	var air := definition.attack_time
	if _state_time < air:
		var k := _state_time / air
		if sprite:
			sprite.position.y = -sin(k * PI) * POUNCE_HEIGHT
		var v := (_landing - _jump_from) / air
		return Vector2(v.x, v.y / Tuning.vertical_speed_factor)
	if not _landed:
		_landed = true
		if sprite:
			sprite.position.y = 0.0
		var spec := _make_spec()
		spec.shake = 3.0
		attack_hitbox.position = Vector2(0, -3)
		attack_hitbox.set_radius(POUNCE_RADIUS)
		attack_hitbox.activate(spec)
		_dust(POUNCE_RADIUS)
	return Vector2.ZERO


## A slow, travelling whirl that re-arms its hitbox every SPIN_TICK.
func _spin_update() -> Vector2:
	_spin_tick += get_physics_process_delta_time()
	if _spin_tick >= SPIN_TICK:
		_spin_tick -= SPIN_TICK
		var spec := _make_spec()
		spec.amount *= SPIN_DAMAGE
		attack_hitbox.activate(spec)
	facing = Vector2.from_angle(_state_time * 18.0)
	if not is_instance_valid(target):
		return Vector2.ZERO
	var to_target := target.global_position - global_position
	return to_target.normalized() * stats.get_value(StatBlock.MOVE_SPEED) * SPIN_SPEED


func lunge_length() -> float:
	return _lunge_speed() * _segment() + 10.0


func danger_zone() -> Dictionary:
	match style():
		&"slam":
			return {"position": global_position, "radius": SLAM_RADIUS + 4.0}
		&"pounce":
			return {"position": _landing, "radius": POUNCE_RADIUS + 4.0}
		&"spin":
			return {"position": global_position, "radius": SPIN_RADIUS + 12.0}
		&"cleave":
			return {"position": global_position + _lunge_dir * CLEAVE_REACH, "radius": CLEAVE_RADIUS + 4.0}
		&"double", &"flurry":
			# Later jabs re-aim, so warn about everything within two lunges.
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
	if definition and definition.buried:
		_update_burial(delta)


func _wants_redraw() -> bool:
	return super() or _slam_flash > 0.0 or is_buried() or _rise > 0.0


func is_buried() -> bool:
	return definition != null and definition.buried and not _risen


## Climbs out of the floor the moment it notices someone (or gets hit), and stays up.
func _update_burial(delta: float) -> void:
	if not _risen and (target != null or ever_alerted):
		_risen = true
		_rise = RISE_TIME
		_dust(body_radius + 6.0)
	_rise = maxf(0.0, _rise - delta)
	if sprite:
		sprite.visible = _risen
		sprite.position.y = 10.0 * _rise / RISE_TIME


func _wander(delta: float) -> Vector2:
	return Vector2.ZERO if is_buried() else super(delta)


func _draw() -> void:
	if ai == AI.TELEGRAPH:
		match style():
			&"slam": _draw_ring_marker(Vector2.ZERO, SLAM_RADIUS, telegraph_progress())
			&"cleave": _draw_cleave_marker(telegraph_progress())
			&"pounce": _draw_pounce_marker(_landing - global_position, telegraph_progress())
			&"spin": _draw_spin_marker(telegraph_progress())
			&"double", &"flurry":
				_draw_lunge_marker(telegraph_progress())
				_draw_chevrons()
			_: _draw_lunge_marker(telegraph_progress())
	elif ai == AI.ATTACK and style() == &"cleave":
		var k := clampf(_state_time / 0.15, 0.0, 1.0)
		var base := _lunge_dir.angle()
		draw_arc(_lunge_dir * CLEAVE_REACH * 0.6, CLEAVE_RADIUS, base - 1.2 + 2.4 * k - 0.6, base - 1.2 + 2.4 * k + 0.6, 10, Color(1, 1, 1, 0.8), 2.0)
	elif ai == AI.ATTACK and style() == &"pounce" and not _landed:
		_draw_ring_marker(_landing - global_position, POUNCE_RADIUS, 1.0)
	elif ai == AI.ATTACK and style() == &"spin":
		var a := _state_time * 18.0
		for i in 3:
			var start := a + TAU * i / 3.0
			draw_arc(Vector2(0, -4), SPIN_RADIUS, start, start + 1.3, 10, Color(1, 1, 1, 0.75), 2.0)
		FastDraw.ring(self, Vector2(0, -4), SPIN_RADIUS, Color(1.0, 0.3, 0.2, 0.35), 1.0)
	if _slam_flash > 0.0:
		FastDraw.ring(self, Vector2.ZERO, _slam_radius * (1.2 - _slam_flash), Color(0.9, 0.8, 0.6, _slam_flash * 3.0), 2.0)
	if is_buried():
		_draw_mound()
		return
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
	FastDraw.disc(self, Vector2(0, -6 + hunch * 0.5), 6.0, body)
	FastDraw.disc(self, Vector2(facing.x * 2.0, -12 + hunch), 4.0, body.lightened(0.1))
	FastDraw.disc(self, Vector2(facing.x * 3.5, -12.5 + hunch + facing.y), 1.0, Color.BLACK)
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
	FastDraw.disc(self, center, radius, Color(1.0, 0.15, 0.1, 0.12 + 0.2 * progress))
	FastDraw.disc(self, center, radius * progress, Color(1.0, 0.2, 0.1, 0.25))
	FastDraw.ring(self, center, radius, Color(1.0, 0.3, 0.2, 0.9), 1.0)


## The sweep: the hit circle in front, with an arc showing the swing.
func _draw_cleave_marker(progress: float) -> void:
	var center := _lunge_dir * CLEAVE_REACH
	_draw_ring_marker(center, CLEAVE_RADIUS, progress)
	var base := _lunge_dir.angle()
	draw_arc(Vector2.ZERO, CLEAVE_REACH + CLEAVE_RADIUS * 0.5, base - 1.0, base + 1.0, 12, Color(1.0, 0.5, 0.3, 0.5 + 0.4 * progress), 1.0)


## The landing circle, with a dashed arc from here to there showing the leap.
func _draw_pounce_marker(at: Vector2, progress: float) -> void:
	_draw_ring_marker(at, POUNCE_RADIUS, progress)
	var steps := 8
	for i in steps:
		if i % 2 == 1:
			continue
		var k0 := float(i) / steps
		var k1 := float(i + 1) / steps
		var p0 := at * k0 + Vector2(0, -sin(k0 * PI) * POUNCE_HEIGHT)
		var p1 := at * k1 + Vector2(0, -sin(k1 * PI) * POUNCE_HEIGHT)
		draw_line(p0, p1, Color(1.0, 0.85, 0.4, 0.5 + 0.4 * progress), 1.0)


## The whirl's ring, with arcs that speed up as it winds up.
func _draw_spin_marker(progress: float) -> void:
	_draw_ring_marker(Vector2.ZERO, SPIN_RADIUS, progress)
	var a := _state_time * (4.0 + 14.0 * progress)
	for i in 2:
		draw_arc(Vector2(0, -4), SPIN_RADIUS + 3.0, a + PI * i, a + PI * i + 0.9, 8, Color(1.0, 0.85, 0.4, 0.4 + 0.5 * progress), 1.0)


## A disturbed patch of floor with a hand sticking out: something is down there.
func _draw_mound() -> void:
	var dirt := _body_color(Color(0.32, 0.26, 0.2))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	FastDraw.disc(self, Vector2.ZERO, body_radius + 4.0, dirt)
	FastDraw.disc(self, Vector2(-2, -2), body_radius, dirt.lightened(0.12))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var hand := _body_color(definition.color.lightened(0.2))
	var twitch := sin(_state_time * 3.0) * 0.6
	draw_line(Vector2(2, -1), Vector2(3 + twitch, -6), hand, 2.0)
	for i in 3:
		draw_line(Vector2(3 + twitch, -6), Vector2(2 + i + twitch * 1.5, -8.5), hand, 1.0)


## Arrowheads on a double lunge's or flurry's lane: one per hit.
func _draw_chevrons() -> void:
	var side := _lunge_dir.orthogonal() * 4.0
	var count := _hits()
	for i in count:
		var tip := _lunge_dir * (lunge_length() * (0.45 + 0.8 * i / float(count)))
		var back := tip - _lunge_dir * 5.0
		draw_polyline(PackedVector2Array([back + side, tip, back - side]), Color(1.0, 0.85, 0.4, 0.9), 1.0)
