class_name SkillProjectile
extends Node2D
## A straight shot (bolts, arrows, fireballs). Walls stop it; it pierces `pierce` enemies; an
## exploding shot (explode_radius) bursts on the first enemy or wall instead of hitting directly,
## and can leave burning ground (zone_dps for zone_time). The origin sits at foot level so walls
## and Y-sorting work; the hitbox and sprite ride at chest height.

const HEIGHT := 7.0

var faction: int = Faction.PLAYER
var direction: Vector2 = Vector2.RIGHT
var speed: float = 300.0
var max_range: float = 200.0
var radius: float = 4.0
var pierce: int = 0
var spec: DamageSpec
var color: Color = Color.WHITE
var explode_radius: float = 0.0
var explosion_noise: float = 0.0
var zone_dps: float = 0.0
var zone_time: float = 0.0
## &"bolt", &"arrow" or &"ball" (look only).
var style: StringName = &"bolt"
var _travelled: float = 0.0
var _hits: int = 0
var _done: bool = false
var _hitbox: Hitbox


func setup(p_faction: int, p_start: Vector2, p_direction: Vector2, p_spec: DamageSpec, params: Dictionary,
		p_color: Color) -> SkillProjectile:
	faction = p_faction
	position = p_start
	direction = p_direction.normalized() if p_direction.length() > 0.01 else Vector2.RIGHT
	spec = p_spec
	color = p_color
	speed = float(params.get("speed", speed))
	max_range = float(params.get("range", max_range))
	radius = float(params.get("radius", radius))
	pierce = int(params.get("pierce", 0))
	explode_radius = float(params.get("explode_radius", 0.0))
	explosion_noise = float(params.get("explosion_noise", 0.0))
	zone_dps = float(params.get("zone_dps", 0.0))
	zone_time = float(params.get("zone_time", 0.0))
	style = &"ball" if explode_radius > 0.0 else StringName(str(params.get("style", "bolt")))
	return self


func _ready() -> void:
	_hitbox = Hitbox.new()
	_hitbox.name = "Hitbox"
	add_child(_hitbox)
	_hitbox.setup(faction, radius)
	_hitbox.position = Vector2(0, -HEIGHT)
	# The shot itself stops at walls, so the hitbox doesn't need its own cover check.
	_hitbox.occluder_mask = 0
	if explode_radius <= 0.0:
		_hitbox.hit_landed.connect(_on_hit)
		_hitbox.activate(spec)


func _physics_process(delta: float) -> void:
	if _done:
		return
	if explode_radius > 0.0 and _touching_enemy():
		_finish()
		return
	var step := direction * speed * delta
	var hit := get_world_2d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters2D.create(global_position, global_position + step, Layers.WORLD))
	if not hit.is_empty():
		global_position = (hit.position as Vector2) - direction * 2.0
		_finish()
		return
	global_position += step
	_travelled += step.length()
	if _travelled >= max_range:
		_finish()
		return
	queue_redraw()


func _touching_enemy() -> bool:
	for area in _hitbox.get_overlapping_areas():
		var hurtbox := area as Hurtbox
		if hurtbox and hurtbox.faction != faction and hurtbox.health and hurtbox.health.is_alive():
			return true
	return false


func _on_hit(_hurtbox: Hurtbox, _result: DamageResult) -> void:
	_hits += 1
	if _hits > pierce:
		_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	_hitbox.set_deferred("active", false)
	var parent := get_parent()
	if explode_radius > 0.0:
		parent.add_child(Explosion.new().setup(faction, global_position, explode_radius, spec, color, explosion_noise))
		if zone_dps > 0.0 and zone_time > 0.0:
			var burn := DamageSpec.new(zone_dps * SkillZone.DEFAULT_TICK, 0.0)
			burn.damage_type = spec.damage_type
			burn.source = spec.source
			SkillZone.ground_layer(parent).add_child(SkillZone.new().setup(faction, global_position, PackedVector2Array([Vector2.ZERO]),
				explode_radius * 0.8, zone_time, SkillZone.DEFAULT_TICK, burn, color))
	else:
		parent.add_child(Puff.new().setup(global_position + Vector2(0, -HEIGHT), color))
	queue_free()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 2.0, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO)
	var c := Vector2(0, -HEIGHT)
	match style:
		&"arrow":
			var tail := c - direction * 8.0
			draw_line(tail, c, Color(0.85, 0.75, 0.55), 1.0)
			draw_line(c, c - direction * 3.0 + direction.orthogonal() * 1.5, Color(0.9, 0.9, 0.95), 1.0)
			draw_line(c, c - direction * 3.0 - direction.orthogonal() * 1.5, Color(0.9, 0.9, 0.95), 1.0)
			draw_line(tail, tail - direction * 2.0 + direction.orthogonal() * 1.5, color, 1.0)
		&"ball":
			draw_circle(c - direction * 4.0, radius * 0.7, Color(color, 0.35))
			draw_circle(c, radius, color)
			draw_circle(c + Vector2(-1, -1), radius * 0.45, Color(1, 0.95, 0.7))
		_:
			draw_line(c - direction * 7.0, c, Color(color, 0.5), radius * 0.8)
			draw_circle(c, radius * 0.7, color)
			draw_circle(c, radius * 0.35, Color(1, 1, 0.85))
