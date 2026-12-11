class_name Actor
extends CharacterBody2D
## Shared base for players and enemies: stats, health, hurtbox, knockback, hit flash.
## Origin is at the actor's feet so Y-sorting works in the isometric view.

const KNOCKBACK_FRICTION := 900.0
const FLASH_TIME := 0.1

var stats: StatBlock
var health: HealthComponent
var hurtbox: Hurtbox
var faction: int = Faction.ENEMY
var facing: Vector2 = Vector2.RIGHT
var body_radius: float = 6.0
var _knockback: Vector2 = Vector2.ZERO
var _flash: float = 0.0


func _setup_actor(base_stats: Dictionary, p_faction: int, hurt_radius: float, hurt_offset: Vector2) -> void:
	faction = p_faction
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	stats = StatBlock.new(base_stats)

	health = HealthComponent.new()
	health.name = "Health"
	add_child(health)
	health.set_max(int(stats.get_value(StatBlock.MAX_HEALTH)), true)
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = body_radius
	shape.shape = circle
	add_child(shape)

	hurtbox = Hurtbox.new()
	hurtbox.name = "Hurtbox"
	add_child(hurtbox)
	hurtbox.setup(faction, health, stats, hurt_radius, hurt_offset)


func is_alive() -> bool:
	return health != null and health.is_alive()


func apply_knockback(impulse: Vector2) -> void:
	_knockback += impulse


func _tick_knockback(delta: float) -> Vector2:
	var current := _knockback
	_knockback = _knockback.move_toward(Vector2.ZERO, KNOCKBACK_FRICTION * delta)
	return current


func _tick_flash(delta: float) -> void:
	if _flash > 0.0:
		_flash -= delta
	_tick_status(delta)


# --- Status effects (burn, slow, root, stun) -----------------------------------------------------------

const BURN_TICK := 0.5
const STATUS_SOURCE := &"status"

var _burn_dps: float = 0.0
var _burn_time: float = 0.0
var _burn_tick: float = 0.0
var _burn_source: Node = null
## Bleeding: a physical damage-over-time (Cleave), ticking like burn.
var _bleed_dps: float = 0.0
var _bleed_time: float = 0.0
var _bleed_tick: float = 0.0
var _bleed_source: Node = null
var _slow: float = 0.0
var _slow_time: float = 0.0
var _root_time: float = 0.0
## Stunned: can't move or act (enemies drop a wind-up or swing in progress; EnemyBase._on_stunned).
var _stun_time: float = 0.0


## Applies on-hit statuses; stronger or longer effects win, nothing stacks.
func apply_status(status: Dictionary, source: Node = null) -> void:
	if not is_alive():
		return
	if status.has("burn_dps") and float(status.get("burn_time", 0.0)) > 0.0:
		_burn_dps = maxf(_burn_dps if _burn_time > 0.0 else 0.0, float(status.burn_dps))
		_burn_time = maxf(_burn_time, float(status.burn_time))
		_burn_source = source
	if status.has("bleed_dps") and float(status.get("bleed_time", 0.0)) > 0.0:
		_bleed_dps = maxf(_bleed_dps if _bleed_time > 0.0 else 0.0, float(status.bleed_dps))
		_bleed_time = maxf(_bleed_time, float(status.bleed_time))
		_bleed_source = source
	if status.has("slow") and float(status.get("slow_time", 0.0)) > 0.0:
		_slow = maxf(_slow if _slow_time > 0.0 else 0.0, clampf(float(status.slow), 0.0, 0.9))
		_slow_time = maxf(_slow_time, float(status.slow_time))
	if float(status.get("root_time", 0.0)) > 0.0:
		_root_time = maxf(_root_time, float(status.root_time))
	if float(status.get("stun_time", 0.0)) > 0.0:
		var fresh := _stun_time <= 0.0
		_stun_time = maxf(_stun_time, float(status.stun_time))
		if fresh:
			_on_stunned()
	_refresh_status_modifiers()


func is_burning() -> bool:
	return _burn_time > 0.0


func is_bleeding() -> bool:
	return _bleed_time > 0.0


func is_rooted() -> bool:
	return _root_time > 0.0


func is_slowed() -> bool:
	return _slow_time > 0.0


func is_stunned() -> bool:
	return _stun_time > 0.0


## Called when a stun starts (not when one is topped up).
func _on_stunned() -> void:
	pass


## Seconds left on a status (&"burn", &"slow" or &"root"); 0 when it isn't active.
func status_time(status: StringName) -> float:
	match status:
		&"burn":
			return maxf(0.0, _burn_time)
		&"bleed":
			return maxf(0.0, _bleed_time)
		&"slow":
			return _slow_time
		&"root":
			return _root_time
		&"stun":
			return _stun_time
	return 0.0


func _tick_status(delta: float) -> void:
	if _burn_time <= 0.0 and _bleed_time <= 0.0 and _slow_time <= 0.0 and _root_time <= 0.0 and _stun_time <= 0.0:
		return
	var slowed := _slow_time > 0.0
	var rooted := _root_time > 0.0 or _stun_time > 0.0
	if _burn_time > 0.0:
		_burn_time -= delta
		_burn_tick += delta
		if _burn_tick >= BURN_TICK:
			_burn_tick -= BURN_TICK
			Combat.apply_dot(self, _burn_dps * BURN_TICK, &"fire", _burn_source)
		if _burn_time <= 0.0:
			_burn_tick = 0.0
	if _bleed_time > 0.0:
		_bleed_time -= delta
		_bleed_tick += delta
		if _bleed_tick >= BURN_TICK:
			_bleed_tick -= BURN_TICK
			Combat.apply_dot(self, _bleed_dps * BURN_TICK, &"physical", _bleed_source)
		if _bleed_time <= 0.0:
			_bleed_tick = 0.0
	_slow_time = maxf(0.0, _slow_time - delta)
	_root_time = maxf(0.0, _root_time - delta)
	_stun_time = maxf(0.0, _stun_time - delta)
	if (slowed and _slow_time <= 0.0) or (rooted and _root_time <= 0.0 and _stun_time <= 0.0):
		_refresh_status_modifiers()


func _refresh_status_modifiers() -> void:
	var mods: Array[Modifier] = []
	if _root_time > 0.0 or _stun_time > 0.0:
		mods.append(Modifier.new(StatBlock.MOVE_SPEED, Modifier.Kind.MORE, -1.0))
	elif _slow_time > 0.0:
		mods.append(Modifier.new(StatBlock.MOVE_SPEED, Modifier.Kind.MORE, -_slow))
	stats.replace_source(STATUS_SOURCE, mods)


func _on_damaged(_result: DamageResult) -> void:
	_flash = FLASH_TIME


func _on_died() -> void:
	pass


func _draw_shadow(radius: float, alpha: float = 0.35) -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	FastDraw.disc(self, Vector2.ZERO, radius, Color(0, 0, 0, alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _body_color(base: Color) -> Color:
	if _flash > 0.0:
		return Color.WHITE
	if _burn_time > 0.0:
		return base.lerp(Color(1.0, 0.45, 0.1), 0.35 + 0.15 * sin(Time.get_ticks_msec() / 60.0))
	if _root_time > 0.0:
		return base.lerp(Color(0.6, 0.6, 0.65), 0.45)
	if _slow_time > 0.0:
		return base.lerp(Color(0.5, 0.7, 1.0), 0.35)
	return base
