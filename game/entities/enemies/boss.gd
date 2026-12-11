class_name Boss
extends EnemyBase
## Season-finale bosses (the Regional Manager, the VP of Synergy, Lady Hollowmere, the Ossuary
## Curator). Each picks from its definition's boss_moves:
##  - slam: a ring around it.        - cleave: a wide circle in front of it.
##  - charge: a long lane.           - barrage: lobs scattered around the target.
##  - line: a thin marked lane, then a fast piercing shot down it.
## Phase 2 (half health): faster, summons minions and follows every slam with a ring of lobs.
## The big moves are telegraphed, like layoffs, and each boss shouts them in its show's voice.
## Every boss also has a quick, light, unannounced swipe for anyone hugging it (not in boss_moves).

enum Move { SLAM, CHARGE, CLEAVE, BARRAGE, LINE, SWIPE }
const MOVE_IDS := {Move.SLAM: &"slam", Move.CHARGE: &"charge", Move.CLEAVE: &"cleave", Move.BARRAGE: &"barrage", Move.LINE: &"line",
	Move.SWIPE: &"swipe"}
## Per-boss shout per move (show voice). Bosses without an entry stay quiet.
const SHOUTS := {
	&"regional_manager": {&"slam": "PERFORMANCE REVIEW!", &"charge": "DEADLINE!", &"line": "CC: EVERYONE!"},
	&"vp_of_synergy": {&"slam": "RESTRUCTURE!", &"charge": "PIVOT!", &"cleave": "RIGHT-SIZING!", &"barrage": "ACTION ITEMS!"},
	&"lady_hollowmere": {&"slam": "FOR YOUR CONSIDERATION!", &"charge": "MY CLOSE-UP!", &"cleave": "A SWOON!", &"barrage": "BOUQUETS, PLEASE!"},
	&"ossuary_curator": {&"slam": "DO NOT TOUCH THE EXHIBITS!", &"charge": "CLOSING TIME!", &"line": "FLASH PHOTOGRAPHY!"},
}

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
const CLEAVE_REACH := 34.0
const CLEAVE_RADIUS := 34.0
const CLEAVE_TELEGRAPH := 0.75
const BARRAGE_TELEGRAPH := 0.8
const BARRAGE_COUNT := 5
const BARRAGE_COUNT_TWO := 8
const BARRAGE_SPREAD := 56.0
const BARRAGE_MAX := 200.0
const LINE_TELEGRAPH := 0.95
const LINE_MAX := 230.0
const LINE_SPEED := 420.0
const LINE_WIDTH := 5.0
const LINE_DAMAGE := 0.8
## The swipe: reach past the body, wind-up, share of a hit, how often, and its short recovery.
const SWIPE_REACH := 14.0
const SWIPE_RADIUS := 16.0
const SWIPE_TELEGRAPH := 0.12
const SWIPE_DAMAGE := 0.4
const SWIPE_COOLDOWN := 2.5
const SWIPE_RECOVER := 0.35

var phase: int = 1
## Summoned in phase 2 (set by FloorBuilder), with the floor's depth scaling (x health, y damage).
var minion_def: EnemyDefinition
var minion_scale := Vector2.ONE
var _move: Move = Move.SLAM
var _charge_dir := Vector2.RIGHT
## How far this charge can go before a wall (measured when the charge is telegraphed).
var _charge_reach := CHARGE_SPEED * CHARGE_TIME
## Barrage: where the lobs will land (picked at the wind-up so the markers are honest).
var _barrage_spots: PackedVector2Array = []
var _summon_timer := 0.0
var _swipe_timer := 0.0
var _minions: Array[EnemyBase] = []


func _ready() -> void:
	super()
	add_to_group("bosses")


func apply_knockback(impulse: Vector2) -> void:
	super(impulse * KNOCKBACK_TAKEN)


func _physics_process(delta: float) -> void:
	super(delta)
	if ai == AI.DEAD or target == null or is_stunned():
		return
	_swipe_timer -= delta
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
	if _swipe_timer <= 0.0 and dist <= body_radius + SWIPE_REACH:
		_swipe_timer = SWIPE_COOLDOWN
		_move = Move.SWIPE
		_charge_dir = facing
		_set_ai(AI.TELEGRAPH)
		return Vector2.ZERO
	if _attack_cooldown <= 0.0:
		var picks := move_candidates(dist, map.has_line_of_sight(global_position, target.global_position, body_radius))
		if not picks.is_empty():
			_move = picks[Rng.stream(&"ai").randi() % picks.size()]
			_charge_dir = facing
			_set_ai(AI.TELEGRAPH)
			return Vector2.ZERO
	return _steer_to(target.global_position, delta)


func knows(move: Move) -> bool:
	if definition == null or definition.boss_moves.is_empty():
		return move == Move.SLAM or move == Move.CHARGE
	return definition.boss_moves.has(MOVE_IDS[move])


## The moves this boss could start at this distance (close: slam/cleave; ranged needs line of sight).
func move_candidates(dist: float, sight: bool) -> Array[Move]:
	var picks: Array[Move] = []
	if dist <= SLAM_RADIUS * 0.9:
		for m: Move in [Move.SLAM, Move.CLEAVE]:
			if knows(m):
				picks.append(m)
		return picks
	if not sight:
		return picks
	if knows(Move.CHARGE) and dist >= CHARGE_MIN and dist <= CHARGE_MAX:
		picks.append(Move.CHARGE)
	if knows(Move.BARRAGE) and dist <= BARRAGE_MAX:
		picks.append(Move.BARRAGE)
	if knows(Move.LINE) and dist >= CHARGE_MIN and dist <= LINE_MAX:
		picks.append(Move.LINE)
	return picks


func _telegraph_duration() -> float:
	if _move == Move.SWIPE:
		return SWIPE_TELEGRAPH
	var base: float = {Move.SLAM: SLAM_TELEGRAPH, Move.CHARGE: CHARGE_TELEGRAPH, Move.CLEAVE: CLEAVE_TELEGRAPH,
		Move.BARRAGE: BARRAGE_TELEGRAPH, Move.LINE: LINE_TELEGRAPH}[_move]
	return base * (PHASE_TWO_TELEGRAPH if phase == 2 else 1.0)


func _begin_telegraph() -> void:
	if _move != Move.SWIPE:
		_shout()
	match _move:
		Move.CHARGE:
			_charge_reach = _reach(CHARGE_SPEED * CHARGE_TIME)
		Move.LINE:
			_charge_reach = _reach(LINE_MAX)
		Move.BARRAGE:
			_barrage_spots = PackedVector2Array([target.global_position])
			var rng := Rng.stream(&"ai")
			for i in (BARRAGE_COUNT_TWO if phase == 2 else BARRAGE_COUNT) - 1:
				var spot := target.global_position + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(18.0, BARRAGE_SPREAD)
				if map.layout.is_walkable(map.world_to_cell(spot)):
					_barrage_spots.append(spot)


## How far along _charge_dir we can go (up to max_dist) before a wall.
func _reach(max_dist: float) -> float:
	var step := 8.0
	var d := step
	while d <= max_dist:
		if not map.has_line_of_sight(global_position, global_position + _charge_dir * d, body_radius):
			return maxf(0.0, d - step)
		d += step
	return max_dist


func _shout() -> void:
	if world == null or definition == null:
		return
	var line: String = SHOUTS.get(definition.id, {}).get(MOVE_IDS[_move], "")
	if line != "":
		world.add_child(FloatingText.new().setup(global_position + Vector2(0, -52), line, definition.color.lightened(0.5), 8, 1.0))


func _attack_duration() -> float:
	match _move:
		Move.CHARGE: return CHARGE_TIME
		Move.BARRAGE: return 0.3
		Move.LINE: return 0.12
	return SLAM_ACTIVE


func _begin_attack() -> void:
	var spec := _make_spec()
	match _move:
		Move.SLAM:
			spec.shake = 4.0
			attack_hitbox.position = Vector2(0, -4)
			attack_hitbox.set_radius(SLAM_RADIUS)
		Move.CLEAVE:
			spec.shake = 3.0
			attack_hitbox.position = _charge_dir * CLEAVE_REACH + Vector2(0, -6)
			attack_hitbox.set_radius(CLEAVE_RADIUS)
		Move.SWIPE:
			spec.amount *= SWIPE_DAMAGE
			attack_hitbox.position = _charge_dir * (body_radius + SWIPE_REACH * 0.5) + Vector2(0, -6)
			attack_hitbox.set_radius(SWIPE_RADIUS)
		Move.CHARGE:
			attack_hitbox.position = Vector2(0, -8)
			attack_hitbox.set_radius(body_radius + 4.0)
		Move.BARRAGE:
			_barrage(spec)
			return
		Move.LINE:
			spec.amount *= LINE_DAMAGE
			world.add_child(SkillProjectile.new().setup(Faction.ENEMY, global_position + _charge_dir * body_radius, _charge_dir, spec,
				{"speed": LINE_SPEED, "range": maxf(_charge_reach, 20.0), "radius": LINE_WIDTH, "pierce": 99, "style": "bolt"},
				definition.color.lightened(0.4)))
			return
	attack_hitbox.activate(spec)


func _barrage(spec: DamageSpec) -> void:
	spec.amount *= VOLLEY_DAMAGE
	for spot in _barrage_spots:
		world.add_child(LobbedProjectile.new().setup(Faction.ENEMY, global_position + Vector2(0, -24), spot,
			VOLLEY_FLIGHT, VOLLEY_RADIUS, spec, definition.color.lightened(0.3)))


func _attack_update(_delta: float) -> Vector2:
	return _charge_dir * CHARGE_SPEED if _move == Move.CHARGE else Vector2.ZERO


func _recover_duration() -> float:
	return SWIPE_RECOVER if _move == Move.SWIPE else super()


## A swipe doesn't hold back the big moves.
func _cooldown_after_attack() -> float:
	return _attack_cooldown if _move == Move.SWIPE else super()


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
	match _move:
		Move.SLAM:
			return {"position": global_position, "radius": SLAM_RADIUS}
		Move.CLEAVE:
			return {"position": global_position + _charge_dir * CLEAVE_REACH, "radius": CLEAVE_RADIUS}
		Move.SWIPE:
			return {"position": global_position + _charge_dir * (body_radius + SWIPE_REACH * 0.5), "radius": SWIPE_RADIUS}
		Move.BARRAGE:
			# The lobs show their own markers once thrown; until then, warn around the target spot.
			var center: Vector2 = _barrage_spots[0] if not _barrage_spots.is_empty() else global_position
			return {"position": center, "radius": BARRAGE_SPREAD + VOLLEY_RADIUS}
		Move.LINE:
			return {"position": global_position + _charge_dir * _charge_reach * 0.5, "radius": _charge_reach * 0.5 + LINE_WIDTH,
				"dir": _charge_dir}
	return {"position": global_position + _charge_dir * charge_length() * 0.5, "radius": charge_length() * 0.5 + body_radius,
		"dir": _charge_dir}


func _wants_redraw() -> bool:
	return true


func _draw() -> void:
	if ai == AI.TELEGRAPH:
		var k := telegraph_progress()
		if _move == Move.SLAM or _move == Move.CLEAVE:
			var c := Vector2.ZERO if _move == Move.SLAM else _charge_dir * CLEAVE_REACH
			var r := SLAM_RADIUS if _move == Move.SLAM else CLEAVE_RADIUS
			FastDraw.disc(self, c, r, Color(1.0, 0.15, 0.1, 0.12 + 0.2 * k))
			FastDraw.disc(self, c, r * k, Color(1.0, 0.2, 0.1, 0.25))
			FastDraw.ring(self, c, r, Color(1.0, 0.3, 0.2, 0.9), 1.5)
		elif _move == Move.SWIPE:
			var a := _charge_dir.angle()
			draw_arc(_charge_dir * body_radius * 0.5, body_radius + SWIPE_REACH, a - 0.9, a + 0.9, 10, Color(1.0, 0.85, 0.7, 0.4 + 0.5 * k), 2.0)
		elif _move == Move.BARRAGE:
			for spot in _barrage_spots:
				var local := spot - global_position
				FastDraw.disc(self, local, VOLLEY_RADIUS * (0.4 + 0.6 * k), Color(1.0, 0.2, 0.1, 0.18))
				FastDraw.ring(self, local, VOLLEY_RADIUS, Color(1.0, 0.35, 0.25, 0.7), 1.0)
		elif _move == Move.LINE:
			var side := _charge_dir.orthogonal() * LINE_WIDTH
			var tip := _charge_dir * _charge_reach
			draw_colored_polygon(PackedVector2Array([side, tip + side, tip - side, -side]), Color(1.0, 0.15, 0.1, 0.12 + 0.25 * k))
			draw_line(Vector2.ZERO, tip * k, Color(1.0, 0.5, 0.4, 0.9), 1.0)
		else:
			var side := _charge_dir.orthogonal() * (body_radius + 2.0)
			var tip := _charge_dir * charge_length()
			draw_colored_polygon(PackedVector2Array([side, tip + side, tip - side, -side]), Color(1.0, 0.15, 0.1, 0.15 + 0.25 * k))
			var fill := _charge_dir * charge_length() * k
			draw_colored_polygon(PackedVector2Array([side, fill + side, fill - side, -side]), Color(1.0, 0.2, 0.1, 0.3))
			draw_polyline(PackedVector2Array([side, tip + side, tip - side, -side, side]), Color(1.0, 0.3, 0.2, 0.9), 1.0)
	_draw_shadow(body_radius + 2.0)
	if sprite:
		if phase == 2:
			_draw_steam(-body_radius * 4.6)
		return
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
	FastDraw.disc(self, Vector2(0, -36 + crouch), 7.0, skin)
	draw_rect(Rect2(-6, -43 + crouch, 12, 3), _body_color(Color("3a2a1e")))
	FastDraw.disc(self, Vector2(facing.x * 3.0 - 2.5, -37 + crouch + facing.y), 1.2, Color.BLACK)
	FastDraw.disc(self, Vector2(facing.x * 3.0 + 2.5, -37 + crouch + facing.y), 1.2, Color.BLACK)
	if phase == 2:
		_draw_steam(-48.0)


## Phase two: steam off the top of the head.
func _draw_steam(top: float) -> void:
	for i in 3:
		var x := -6.0 + i * 6.0
		var y := top - fmod(_state_time * 14.0 + i * 5.0, 10.0)
		draw_line(Vector2(x, y), Vector2(x + 1.5, y - 3.0), Color(1, 1, 1, 0.6), 1.0)
