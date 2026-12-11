class_name Spitter
extends EnemyBase
## Ranged rank and file: keeps its distance, strafes, inflates (telegraph), then shoots. How is its
## definition's style (EnemyDefinition.RANGED_STYLES):
##  - lob: a glob that shows its landing marker for the whole flight (HR Rep, Script Doctor).
##  - fan: three straight shots in a spread (Reply-All Slinger).
##  - bolt: one fast straight shot down a lane marked during the wind-up (Grieving Governess).
##  - puddle: a lob that leaves a lingering pool (Sewer Spitter, Candle Acolyte).
##  - burst: a ring of slow shots in every direction, one aimed at you (Fatberg).

const PREFERRED_MIN := 80.0
const PREFERRED_MAX := 140.0
const GLOB_FLIGHT := 0.75
const GLOB_RADIUS := 20.0
## Cover-aware repositioning: candidate firing spots on rings around the target.
const FIRING_RINGS: Array[float] = [100.0, 130.0, 75.0]
const FIRING_SAMPLES := 12
const FIRING_RETHINK := 0.6

var _strafe_sign := 1.0
var _strafe_timer := 0.0
var _firing_spot := Vector2.INF
var _firing_timer := 0.0
## Fan and bolt aim when the wind-up starts (so the marked lane is honest).
var _shot_dir := Vector2.RIGHT

const FAN_SPREAD := 0.32
const FAN_DAMAGE := 0.6
const SHOT_SPEED := {&"fan": 170.0, &"bolt": 260.0, &"burst": 105.0}
const BURST_SHOTS := 8
const BURST_DAMAGE := 0.5
const PUDDLE_TIME := 2.5
const PUDDLE_TICK := 0.6
const PUDDLE_DAMAGE := 0.25


func style() -> StringName:
	return definition.style() if definition else &"lob"


func _begin_telegraph() -> void:
	if target:
		_shot_dir = (target.global_position - global_position).normalized()


func _chase(delta: float) -> Vector2:
	var to_target := target.global_position - global_position
	var dist := to_target.length()
	facing = to_target.normalized()
	var has_los := map.has_line_of_sight(global_position, target.global_position, 0.0, Layers.WORLD)
	if has_los and dist <= definition.attack_range and _attack_cooldown <= 0.0:
		_set_ai(AI.TELEGRAPH)
		return Vector2.ZERO
	if not has_los:
		_firing_timer -= delta
		if _firing_timer <= 0.0:
			_firing_timer = FIRING_RETHINK
			_firing_spot = _find_firing_spot()
		var goal := _firing_spot if _firing_spot != Vector2.INF else target.global_position
		return _steer_to(goal, delta)
	_firing_timer = 0.0
	if dist > PREFERRED_MAX:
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


## Nearest walkable spot (to us) with a clear shot at the target, or INF if none was found.
func _find_firing_spot() -> Vector2:
	var best := Vector2.INF
	var best_d := INF
	var base_angle := (global_position - target.global_position).angle()
	for ring in FIRING_RINGS:
		for i in FIRING_SAMPLES:
			var angle := base_angle + TAU * float(i) / FIRING_SAMPLES
			var spot: Vector2 = target.global_position + Vector2.from_angle(angle) * ring
			var d := global_position.distance_squared_to(spot)
			if d >= best_d or not map.layout.is_walkable(map.world_to_cell(spot)):
				continue
			if map.has_line_of_sight(spot, target.global_position, 0.0, Layers.WORLD):
				best = spot
				best_d = d
		if best != Vector2.INF:
			return best
	return best


func _begin_attack() -> void:
	if target == null:
		return
	match style():
		&"fan":
			for i in 3:
				var spec := _make_spec()
				spec.amount *= FAN_DAMAGE
				_shoot(_shot_dir.rotated(FAN_SPREAD * (i - 1)), spec, SHOT_SPEED[&"fan"])
		&"bolt":
			_shoot(_shot_dir, _make_spec(), SHOT_SPEED[&"bolt"])
		&"burst":
			for i in BURST_SHOTS:
				var spec := _make_spec()
				spec.amount *= BURST_DAMAGE
				_shoot(_shot_dir.rotated(TAU * i / BURST_SHOTS), spec, SHOT_SPEED[&"burst"])
		_:
			var glob := LobbedProjectile.new().setup(Faction.ENEMY, global_position + Vector2(0, -1), target.global_position,
				GLOB_FLIGHT, GLOB_RADIUS, _make_spec(), definition.color.lightened(0.2))
			if style() == &"puddle":
				var pool := _make_spec()
				pool.amount *= PUDDLE_DAMAGE
				glob.puddle_time = PUDDLE_TIME
				glob.puddle_tick = PUDDLE_TICK
				glob.puddle_spec = pool
			world.add_child(glob)


func _shoot(dir: Vector2, spec: DamageSpec, speed: float) -> void:
	var shot := SkillProjectile.new().setup(Faction.ENEMY, global_position, dir, spec,
		{"speed": speed, "range": definition.attack_range + 40.0, "radius": 4.0, "style": "bolt"}, definition.color.lightened(0.3))
	world.add_child(shot)


func shot_range() -> float:
	return definition.attack_range + 40.0


## Straight shots mark their lane during the wind-up (a lane carries a direction: dodge sideways).
func danger_zone() -> Dictionary:
	match style():
		&"fan", &"bolt", &"burst":
			var half := shot_range() * 0.5
			return {"position": global_position + _shot_dir * half, "radius": half, "dir": _shot_dir}
	return {}


func _draw() -> void:
	_draw_shadow(body_radius + 1.0)
	var inflate := telegraph_progress() * 3.0
	if sprite == null:
		var body := _body_color(definition.color)
		FastDraw.disc(self, Vector2(0, -6 - inflate * 0.5), 6.0 + inflate, body)
		FastDraw.disc(self, Vector2(0, -4), 4.0 + inflate * 0.5, body.lightened(0.25))
		FastDraw.disc(self, Vector2(facing.x * 2.5 - 1.5, -9 - inflate), 1.2, Color.YELLOW)
		FastDraw.disc(self, Vector2(facing.x * 2.5 + 1.5, -9 - inflate), 1.2, Color.YELLOW)
	if ai == AI.TELEGRAPH:
		if sprite == null:
			FastDraw.ring(self, Vector2(0, -6 - inflate * 0.5), 8.0 + inflate, Color(1, 0.3, 0.9, 0.8), 1.0)
		match style():
			&"fan":
				for i in 3:
					var d := _shot_dir.rotated(FAN_SPREAD * (i - 1))
					draw_line(d * 10.0, d * shot_range() * 0.6, Color(1.0, 0.3, 0.2, 0.25 + 0.4 * telegraph_progress()), 1.0)
			&"burst":
				var k := telegraph_progress()
				for i in BURST_SHOTS:
					var d := _shot_dir.rotated(TAU * i / BURST_SHOTS)
					draw_line(d * 8.0, d * (8.0 + 30.0 * k), Color(1.0, 0.3, 0.2, 0.3 + 0.5 * k), 1.0)
			&"bolt":
				var k := telegraph_progress()
				var side := _shot_dir.orthogonal() * 3.0
				var tip := _shot_dir * shot_range()
				draw_colored_polygon(PackedVector2Array([side, tip + side, tip - side, -side]), Color(1.0, 0.2, 0.15, 0.1 + 0.2 * k))
				draw_line(Vector2.ZERO, _shot_dir * shot_range() * k, Color(1.0, 0.4, 0.3, 0.8), 1.0)

