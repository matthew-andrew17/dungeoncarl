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
## Special-ammo look on top of the style: &"fire", &"glue", &"steel", &"confetti" or none.
var trail: StringName = &""
## Recent chest-height positions (local to the world) for the trail.
var _history: PackedVector2Array = PackedVector2Array()
var _age: float = 0.0
var _travelled: float = 0.0
var _hits: int = 0
var _done: bool = false
var _hitbox: Hitbox
## Fire and blast shots trail real flame and smoke (FxParticles, in the world so it stays behind).
var _flames: FxParticles
var _smoke: FxParticles
var _fx_rng := RandomNumberGenerator.new()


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
	trail = StringName(str(params.get("trail", "")))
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
	if spec and Explosion.FIERY.has(spec.damage_type) and get_parent():
		_fx_rng.seed = hash(Vector2i(global_position)) ^ int(direction.angle() * 1000.0)
		_flames = FxParticles.make(get_parent(), true)
		_flames.auto_free = false
		_smoke = FxParticles.make(get_parent(), false, 1)
		_smoke.auto_free = false
		# The shot glows: its core is drawn additively too.
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = mat


## Flame licking back off the shot, rising as it cools to smoke, and the odd ember.
func _emit_flames(delta: float) -> void:
	var back := -direction
	var size := radius * (1.25 if style == &"ball" else 0.9)
	for i in (3 if style == &"ball" else 2):
		var jitter := Vector2(_fx_rng.randf_range(-1.0, 1.0), _fx_rng.randf_range(-1.0, 1.0)) * radius * 0.4
		_flames.emit(global_position + jitter - direction * speed * delta * float(i) / 3.0,
			back * speed * _fx_rng.randf_range(0.05, 0.2) + jitter * 3.0, _fx_rng.randf_range(0.16, 0.3), size, size * 0.35,
			FxParticles.FIRE, {"z": HEIGHT, "vz": _fx_rng.randf_range(4.0, 16.0), "gravity": -50.0, "drag": 2.0})
	if _fx_rng.randf() < 0.35:
		_smoke.emit(global_position, back * 20.0, _fx_rng.randf_range(0.4, 0.7), size * 0.5, size * 1.4, FxParticles.SMOKE,
			{"z": HEIGHT + 2.0, "vz": 14.0, "gravity": -10.0, "drag": 1.5, "delay": 0.08})
	if _fx_rng.randf() < 0.3:
		_flames.emit(global_position, back * 60.0 + direction.orthogonal() * _fx_rng.randf_range(-40.0, 40.0), 0.35, 1.8, 0.8,
			FxParticles.EMBER, {"z": HEIGHT, "vz": _fx_rng.randf_range(10.0, 50.0), "gravity": 200.0, "shape": FxParticles.Shape.STREAK})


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
	if _flames:
		_emit_flames(delta)
	_age += delta
	if trail != &"" or style == &"arrow" or style == &"bolt":
		_history.append(global_position)
		if _history.size() > 7:
			_history.remove_at(0)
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
	for fx: FxParticles in [_flames, _smoke]:
		if fx and is_instance_valid(fx):
			fx.auto_free = true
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
	FastDraw.disc(self, Vector2.ZERO, 2.0, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO)
	var c := Vector2(0, -HEIGHT)
	_draw_trail(c)
	match style:
		&"arrow":
			var tail := c - direction * 10.0
			if trail == &"" and not _history.is_empty():
				# A fading streak behind the shaft so the arrow can be followed.
				var from := _history[0] - global_position + c
				draw_line(from, tail, Color(1, 1, 0.9, 0.25), 1.0)
				draw_line(from.lerp(tail, 0.5), tail, Color(1, 1, 0.9, 0.4), 1.0)
			draw_line(tail, c, Color(0.85, 0.75, 0.55), 2.0)
			draw_colored_polygon(PackedVector2Array([c + direction * 2.0, c - direction * 2.0 + direction.orthogonal() * 2.0,
				c - direction * 2.0 - direction.orthogonal() * 2.0]), Color(0.92, 0.92, 0.97))
			draw_line(tail, tail - direction * 3.0 + direction.orthogonal() * 2.0, color, 1.0)
			draw_line(tail, tail - direction * 3.0 - direction.orthogonal() * 2.0, color, 1.0)
		&"ball":
			if _flames:
				# A churning white-hot core inside an orange halo (additive: it glows).
				var flick := 1.0 + 0.12 * sin(_age * 47.0) + 0.08 * sin(_age * 71.0)
				FastDraw.disc(self, c, radius * 1.6 * flick, Color(1.0, 0.35, 0.05, 0.25))
				FastDraw.disc(self, c, radius * 1.05 * flick, Color(1.0, 0.6, 0.15, 0.6))
				FastDraw.disc(self, c + direction * 0.8, radius * 0.6, Color(1.0, 0.92, 0.6, 0.95))
				FastDraw.disc(self, c + direction * 1.2, radius * 0.3, Color(1, 1, 1))
				return
			FastDraw.disc(self, c - direction * 4.0, radius * 0.7, Color(color, 0.35))
			FastDraw.disc(self, c, radius, color)
			FastDraw.disc(self, c + Vector2(-1, -1), radius * 0.45, Color(1, 0.95, 0.7))
		_:
			if _flames:
				var flick := 1.0 + 0.15 * sin(_age * 53.0)
				FastDraw.disc(self, c, radius * 1.2 * flick, Color(1.0, 0.4, 0.08, 0.35))
				FastDraw.disc(self, c, radius * 0.7, Color(1.0, 0.8, 0.4, 0.9))
				FastDraw.disc(self, c, radius * 0.35, Color(1, 1, 0.92))
				return
			if trail == &"":
				# Sparks left behind along the bolt's path.
				var n := _history.size()
				for i in n:
					var t := float(i + 1) / float(n + 1)
					FastDraw.disc(self, _history[i] - global_position + c, radius * 0.25 + radius * 0.35 * t, Color(color, 0.15 + 0.4 * t))
			draw_line(c - direction * 7.0, c, Color(color, 0.5), radius * 0.8)
			FastDraw.disc(self, c, radius * 0.7, color)
			FastDraw.disc(self, c, radius * 0.35, Color(1, 1, 0.85))

## Special-ammo flair, drawn behind the shot: flames and embers, glue drips, a steel glint, confetti.
func _draw_trail(c: Vector2) -> void:
	if trail == &"":
		return
	var n := _history.size()
	for i in n:
		var p := _history[i] - global_position + c
		var t := float(i + 1) / float(n + 1)
		var wobble := direction.orthogonal() * sin(_age * 40.0 + i * 1.7) * 1.2
		match trail:
			&"fire":
				FastDraw.disc(self, p + wobble, 0.6 + t * 1.8, Color(1.0, 0.35 + 0.4 * t, 0.1, 0.25 + 0.5 * t))
			&"glue":
				FastDraw.disc(self, p + Vector2(0, (1.0 - t) * 3.0), 0.5 + t, Color(0.75, 0.95, 0.4, 0.2 + 0.5 * t))
			&"steel":
				if i > 0:
					draw_line(_history[i - 1] - global_position + c, p, Color(0.85, 0.9, 1.0, 0.15 + 0.5 * t), 1.0)
			&"confetti":
				var hue := fmod(float(i) * 0.17 + _age * 2.0, 1.0)
				draw_rect(Rect2(p + wobble * 2.0, Vector2(1.5, 1.5)), Color.from_hsv(hue, 0.8, 1.0, 0.4 + 0.5 * t))
	match trail:
		&"fire":
			var flicker := 1.0 + 0.3 * sin(_age * 55.0)
			FastDraw.disc(self, c, 2.6 * flicker, Color(1.0, 0.45, 0.1, 0.55))
			FastDraw.disc(self, c, 1.4 * flicker, Color(1.0, 0.9, 0.45, 0.9))
		&"glue":
			FastDraw.disc(self, c, 1.8, Color(0.75, 0.95, 0.4, 0.8))
		&"steel":
			FastDraw.disc(self, c, 1.2, Color(1, 1, 1, 0.6 + 0.4 * sin(_age * 30.0)))
