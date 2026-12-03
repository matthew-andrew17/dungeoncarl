class_name Boss
extends EnemyBase
## The Regional Manager, the Sewers' floor boss (guards the stairs on the season's final floor).
## Phase 1: desk slam (a ring around it) and deadline charge (a long lane).
## Phase 2 (half health): faster, calls all-hands meetings (summons interns) and follows every slam
## with a ring of memos (lobbed globs). Every attack is telegraphed, like layoffs.

enum Move { SLAM, CHARGE }

const SLAM_RADIUS := 52.0
const SLAM_TELEGRAPH := 0.85
const SLAM_ACTIVE := 0.15
const CHARGE_TELEGRAPH := 0.75
const CHARGE_SPEED := 300.0
const CHARGE_TIME := 0.5
const CHARGE_MIN := 70.0
const CHARGE_MAX := 230.0
const VOLLEY_COUNT := 6
const VOLLEY_RING := 72.0
const VOLLEY_FLIGHT := 0.9
const VOLLEY_RADIUS := 18.0
const VOLLEY_DAMAGE := 0.6
const SUMMON_INTERVAL := 13.0
const SUMMON_COUNT := 3
const MAX_MINIONS := 5
const PHASE_TWO_AT := 0.5
const PHASE_TWO_SPEED := 0.25
const PHASE_TWO_TELEGRAPH := 0.85
const KNOCKBACK_TAKEN := 0.15

var phase: int = 1
## Summoned in phase 2 (set by FloorBuilder), with the floor's depth scaling (x health, y damage).
var minion_def: EnemyDefinition
var minion_scale := Vector2.ONE
var _move: Move = Move.SLAM
var _charge_dir := Vector2.RIGHT
## How far this charge can go before a wall (measured when the charge is telegraphed).
var _charge_reach := CHARGE_SPEED * CHARGE_TIME
var _summon_timer := 0.0
var _minions: Array[EnemyBase] = []


func _ready() -> void:
	super()
	add_to_group("bosses")


func apply_knockback(impulse: Vector2) -> void:
	super(impulse * KNOCKBACK_TAKEN)


func _physics_process(delta: float) -> void:
	super(delta)
	if ai == AI.DEAD or target == null:
		return
	if phase == 1 and health.current <= health.max_health * PHASE_TWO_AT:
		_enter_phase_two()
	if phase == 2 and minion_def:
		_summon_timer -= delta
		if _summon_timer <= 0.0:
			_summon_timer = SUMMON_INTERVAL
			_summon()


## The Regional Manager doesn't wander; it waits in its office.
func _wander(_delta: float) -> Vector2:
	return Vector2.ZERO


func _enter_phase_two() -> void:
	phase = 2
	_summon_timer = 1.0
	stats.add_modifier(Modifier.new(StatBlock.MOVE_SPEED, Modifier.Kind.MORE, PHASE_TWO_SPEED, &"phase"))
	if world:
		world.add_child(FloatingText.new().setup(global_position + Vector2(0, -40), "ALL-HANDS MEETING!", Color(1.0, 0.4, 0.3), 12, 1.6))
	EventBus.boss_phase_changed.emit(self, phase)


func _chase(delta: float) -> Vector2:
	var to_target := target.global_position - global_position
	var dist := to_target.length()
	facing = to_target.normalized()
	if _attack_cooldown <= 0.0:
		if dist <= SLAM_RADIUS * 0.9:
			_move = Move.SLAM
			_set_ai(AI.TELEGRAPH)
			return Vector2.ZERO
		if dist >= CHARGE_MIN and dist <= CHARGE_MAX and map.has_line_of_sight(global_position, target.global_position, body_radius):
			_move = Move.CHARGE
			_charge_dir = facing
			_set_ai(AI.TELEGRAPH)
			return Vector2.ZERO
	return _steer_to(target.global_position, delta)


func _telegraph_duration() -> float:
	var base := SLAM_TELEGRAPH if _move == Move.SLAM else CHARGE_TELEGRAPH
	return base * (PHASE_TWO_TELEGRAPH if phase == 2 else 1.0)


func _begin_telegraph() -> void:
	if _move != Move.CHARGE:
		return
	_charge_reach = CHARGE_SPEED * CHARGE_TIME
	var step := 8.0
	var d := step
	while d <= CHARGE_SPEED * CHARGE_TIME:
		if not map.has_line_of_sight(global_position, global_position + _charge_dir * d, body_radius):
			_charge_reach = maxf(0.0, d - step)
			break
		d += step


func _attack_duration() -> float:
	return SLAM_ACTIVE if _move == Move.SLAM else CHARGE_TIME


func _begin_attack() -> void:
	var spec := _make_spec()
	if _move == Move.SLAM:
		spec.shake = 4.0
		attack_hitbox.position = Vector2(0, -4)
		attack_hitbox.set_radius(SLAM_RADIUS)
	else:
		attack_hitbox.position = Vector2(0, -8)
		attack_hitbox.set_radius(body_radius + 4.0)
	attack_hitbox.activate(spec)


func _attack_update(_delta: float) -> Vector2:
	return _charge_dir * CHARGE_SPEED if _move == Move.CHARGE else Vector2.ZERO


func _end_attack() -> void:
	super()
	if _move == Move.SLAM and phase == 2:
		_volley()


## A ring of memos lobbed around the desk; each shows its landing marker for the whole flight.
func _volley() -> void:
	var offset := Rng.stream(&"ai").randf() * TAU
	for i in VOLLEY_COUNT:
		var spot := global_position + Vector2.from_angle(offset + TAU * i / VOLLEY_COUNT) * VOLLEY_RING
		var spec := _make_spec()
		spec.amount *= VOLLEY_DAMAGE
		world.add_child(LobbedProjectile.new().setup(Faction.ENEMY, global_position + Vector2(0, -20), spot,
			VOLLEY_FLIGHT, VOLLEY_RADIUS, spec, Color(0.95, 0.95, 0.85)))


func _summon() -> void:
	var alive: Array[EnemyBase] = []
	for m: Variant in _minions:
		if is_instance_valid(m) and (m as EnemyBase).is_alive():
			alive.append(m)
	_minions = alive
	var rng := Rng.stream(&"ai")
	for i in mini(SUMMON_COUNT, MAX_MINIONS - _minions.size()):
		var spot := global_position + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(30.0, 50.0)
		if not map.layout.is_walkable(map.world_to_cell(spot)):
			continue
		var portal := SpawnPortal.new().setup(spot, minion_def.color, 0.8)
		portal.finished.connect(_spawn_minion.bind(spot))
		world.add_child(portal)


func _spawn_minion(spot: Vector2) -> void:
	if not is_alive():
		return
	var minion := EnemyFactory.create(minion_def, world, map, spot)
	minion.always_aggro = true
	minion.set_level(level, level_gap)
	world.add_child(minion)
	minion.scale_for_depth(minion_scale.x, minion_scale.y)
	_minions.append(minion)


func charge_length() -> float:
	return _charge_reach + body_radius


## Pending attack area for bots and UI. The charge is a lane, so it carries a direction (dodge sideways).
func danger_zone() -> Dictionary:
	if _move == Move.SLAM:
		return {"position": global_position, "radius": SLAM_RADIUS}
	return {"position": global_position + _charge_dir * charge_length() * 0.5, "radius": charge_length() * 0.5 + body_radius,
		"dir": _charge_dir}


func _draw() -> void:
	if ai == AI.TELEGRAPH:
		var k := telegraph_progress()
		if _move == Move.SLAM:
			draw_circle(Vector2.ZERO, SLAM_RADIUS, Color(1.0, 0.15, 0.1, 0.12 + 0.2 * k))
			draw_circle(Vector2.ZERO, SLAM_RADIUS * k, Color(1.0, 0.2, 0.1, 0.25))
			draw_arc(Vector2.ZERO, SLAM_RADIUS, 0.0, TAU, 40, Color(1.0, 0.3, 0.2, 0.9), 1.5)
		else:
			var side := _charge_dir.orthogonal() * (body_radius + 2.0)
			var tip := _charge_dir * charge_length()
			draw_colored_polygon(PackedVector2Array([side, tip + side, tip - side, -side]), Color(1.0, 0.15, 0.1, 0.15 + 0.25 * k))
			var fill := _charge_dir * charge_length() * k
			draw_colored_polygon(PackedVector2Array([side, fill + side, fill - side, -side]), Color(1.0, 0.2, 0.1, 0.3))
			draw_polyline(PackedVector2Array([side, tip + side, tip - side, -side, side]), Color(1.0, 0.3, 0.2, 0.9), 1.0)
	_draw_shadow(body_radius + 2.0)
	var suit := definition.color
	if ai == AI.TELEGRAPH and int(_state_time * 16.0) % 2 == 0:
		suit = Color(1.0, 0.3, 0.25)
	suit = _body_color(suit)
	var skin := _body_color(Color("e0b08a") if phase == 1 else Color("e8806a"))
	var crouch := 3.0 if ai == AI.TELEGRAPH and _move == Move.SLAM else 0.0
	draw_rect(Rect2(-9, -8, 7, 8), suit.darkened(0.4))
	draw_rect(Rect2(2, -8, 7, 8), suit.darkened(0.4))
	draw_rect(Rect2(-13, -30 + crouch, 26, 23), suit)
	draw_colored_polygon(PackedVector2Array([Vector2(-5, -30 + crouch), Vector2(5, -30 + crouch), Vector2(0, -20 + crouch)]), _body_color(Color.WHITE))
	draw_colored_polygon(PackedVector2Array([Vector2(-1.5, -28 + crouch), Vector2(1.5, -28 + crouch), Vector2(2, -16 + crouch), Vector2(0, -13 + crouch), Vector2(-2, -16 + crouch)]), _body_color(Color(0.8, 0.1, 0.15)))
	draw_circle(Vector2(0, -36 + crouch), 7.0, skin)
	draw_rect(Rect2(-6, -43 + crouch, 12, 3), _body_color(Color("3a2a1e")))
	draw_circle(Vector2(facing.x * 3.0 - 2.5, -37 + crouch + facing.y), 1.2, Color.BLACK)
	draw_circle(Vector2(facing.x * 3.0 + 2.5, -37 + crouch + facing.y), 1.2, Color.BLACK)
	if phase == 2:
		for i in 3:
			var x := -6.0 + i * 6.0
			var y := -48.0 - fmod(_state_time * 14.0 + i * 5.0, 10.0)
			draw_line(Vector2(x, y), Vector2(x + 1.5, y - 3.0), Color(1, 1, 1, 0.6), 1.0)
