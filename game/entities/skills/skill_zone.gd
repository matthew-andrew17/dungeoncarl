class_name SkillZone
extends Node2D
## Lingering damage on the ground (Fire Wall, burning ground): one hitbox made of one or more circles
## that bites everything inside every `tick` seconds until `duration` runs out.
##
## Fire and blast zones (Explosion.FIERY: burning ground, Fire Wall) burn like the fireball that made
## them: a charred patch with a glowing ember bed on the floor, and real flame tongues, embers and
## smoke (FxParticles, the fireball's own colour ramps) that flare up, lick upwards and die down as it
## runs out. Other zones (acid, sludge) keep the flat tinted pool.

const DEFAULT_TICK := 0.5

var faction: int = Faction.PLAYER
var offsets: PackedVector2Array = PackedVector2Array([Vector2.ZERO])
var radius: float = 16.0
var duration: float = 3.0
var tick: float = DEFAULT_TICK
var spec: DamageSpec
var color: Color = Color(1, 0.4, 0.05)
var _t: float = 0.0
var _tick_t: float = 0.0
var _hitbox: Hitbox
## Fiery zones only: flames (additive, over actors), smoke, the glowing ember bed (an additive child on
## the floor layer) and a cosmetic RNG (seeded from the position, never a gameplay stream).
var fiery := false
var _flames: FxParticles
var _smoke: FxParticles
var _glow: Node2D
var _fx_rng := RandomNumberGenerator.new()
var _emit_debt := 0.0
## Ember specks in the bed: [offset index, position, phase, size], fixed when the zone starts.
var _specks: Array = []


## Ground effects live on the FloorDecals layer (above the floor, under bodies) when there is one.
static func ground_layer(world: Node) -> Node:
	var decals := world.get_parent().get_node_or_null("FloorDecals") if world and world.get_parent() else null
	return decals if decals else world


func setup(p_faction: int, p_center: Vector2, p_offsets: PackedVector2Array, p_radius: float, p_duration: float,
		p_tick: float, p_spec: DamageSpec, p_color: Color) -> SkillZone:
	faction = p_faction
	position = p_center
	offsets = p_offsets if not p_offsets.is_empty() else PackedVector2Array([Vector2.ZERO])
	radius = p_radius
	duration = p_duration
	tick = maxf(0.1, p_tick)
	spec = p_spec
	color = p_color
	return self


func _ready() -> void:
	# Enemy pools are hazards: bots step out of them like any other telegraphed threat.
	if faction == Faction.ENEMY:
		add_to_group("hazards")
	_hitbox = Hitbox.new()
	_hitbox.name = "Hitbox"
	add_child(_hitbox)
	_hitbox.setup(faction, radius)
	_hitbox.position = Vector2(0, -4)
	# One Area2D with a circle per offset: a target inside two circles is still bitten once per tick.
	(_hitbox.get_child(0) as CollisionShape2D).position = offsets[0]
	for i in range(1, offsets.size()):
		var shape := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = radius
		shape.shape = circle
		shape.position = offsets[i]
		_hitbox.add_child(shape)
	# Enemy pools give a beat to step out before the first bite (it lands on top of an impact).
	if faction != Faction.ENEMY:
		_hitbox.activate(spec)
	fiery = spec != null and Explosion.FIERY.has(spec.damage_type)
	if fiery:
		_start_fire()


## The fire layers: flames and smoke go in the y-sorted World (above bodies, like the fireball's own
## trail); the ember bed glows additively on the floor just above the charred patch.
func _start_fire() -> void:
	_fx_rng.seed = hash(Vector2i(global_position)) ^ int(duration * 1000.0)
	var layer: Node = get_parent()
	if layer and layer.name == &"FloorDecals" and layer.get_parent():
		layer = layer.get_parent().get_node_or_null("World")
	if layer == null:
		layer = get_parent()
	_flames = FxParticles.make(layer, true)
	_flames.auto_free = false
	_smoke = FxParticles.make(layer, false, 1)
	_smoke.auto_free = false
	_glow = Node2D.new()
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = mat
	_glow.draw.connect(_draw_glow)
	add_child(_glow)
	for i in offsets.size():
		for k in clampi(int(radius * 0.9), 6, 30):
			var a := _fx_rng.randf() * TAU
			var d := sqrt(_fx_rng.randf()) * radius * 0.85
			_specks.append([i, Vector2.from_angle(a) * d * Vector2(1.0, SQUASH), _fx_rng.randf() * TAU, _fx_rng.randf_range(0.6, 1.6)])
	# The flare-up as it catches.
	for o in offsets:
		for k in clampi(int(radius * 0.6), 4, 14):
			_emit_flame(o, 1.6)


func _exit_tree() -> void:
	for fx: FxParticles in [_flames, _smoke]:
		if fx and is_instance_valid(fx):
			fx.auto_free = true
			fx.set_process(true)


## How strongly it burns now: a quick flare at the start, steady, then dying down over the last second.
func _heat() -> float:
	var flare := 1.0 + 0.6 * clampf(1.0 - _t / 0.3, 0.0, 1.0)
	return flare * clampf((duration - _t) / 1.0, 0.0, 1.0)


## One tongue of flame somewhere in the patch at offset `o`: it rises, shrinks and cools to smoke red.
func _emit_flame(o: Vector2, boost: float = 1.0) -> void:
	var a := _fx_rng.randf() * TAU
	var d := sqrt(_fx_rng.randf()) * radius * 0.88
	var at := global_position + o + Vector2.from_angle(a) * d * Vector2(1.0, SQUASH)
	var size := clampf(radius * 0.17, 2.5, 4.5) * _fx_rng.randf_range(0.7, 1.25) * boost
	_flames.emit(at, Vector2(_fx_rng.randf_range(-6.0, 6.0), _fx_rng.randf_range(-3.0, 3.0)), _fx_rng.randf_range(0.3, 0.55),
		size, size * 0.2, FxParticles.FIRE, {"z": _fx_rng.randf_range(0.0, 2.0), "vz": _fx_rng.randf_range(18.0, 36.0) * boost,
		"gravity": -40.0, "drag": 1.5})


func _process_fire(delta: float) -> void:
	var heat := _heat()
	if heat <= 0.0:
		return
	# Flames per second for each circle, by its area; embers and smoke now and then.
	_emit_debt += delta * clampf(radius * 2.4, 16.0, 60.0) * heat * offsets.size()
	while _emit_debt >= 1.0:
		_emit_debt -= 1.0
		var o := offsets[_fx_rng.randi() % offsets.size()]
		_emit_flame(o)
		if _fx_rng.randf() < 0.12:
			var at := global_position + o + Vector2(_fx_rng.randf_range(-1.0, 1.0), _fx_rng.randf_range(-1.0, 1.0) * SQUASH) * radius * 0.6
			_flames.emit(at, Vector2(_fx_rng.randf_range(-30.0, 30.0), _fx_rng.randf_range(-15.0, 15.0)), _fx_rng.randf_range(0.4, 0.8),
				1.8, 0.8, FxParticles.EMBER, {"z": 2.0, "vz": _fx_rng.randf_range(40.0, 90.0), "gravity": 140.0,
				"shape": FxParticles.Shape.STREAK})
		if _fx_rng.randf() < 0.1:
			var at := global_position + o + Vector2(_fx_rng.randf_range(-1.0, 1.0), _fx_rng.randf_range(-1.0, 1.0) * SQUASH) * radius * 0.5
			var s := clampf(radius * 0.3, 3.0, 7.0)
			_smoke.emit(at, Vector2(_fx_rng.randf_range(-5.0, 5.0), 0.0), _fx_rng.randf_range(0.8, 1.3), s * 0.6, s * 1.6,
				FxParticles.SMOKE, {"z": 8.0, "vz": _fx_rng.randf_range(10.0, 18.0), "gravity": -6.0, "drag": 1.0})


func _physics_process(delta: float) -> void:
	_t += delta
	_tick_t += delta
	if _t >= duration:
		queue_free()
		return
	if _tick_t >= tick:
		_tick_t -= tick
		_hitbox.activate(spec)
	if fiery:
		_process_fire(delta)
		_glow.queue_redraw()
	queue_redraw()


func is_telegraphing() -> bool:
	return faction == Faction.ENEMY


func telegraph_progress() -> float:
	return 1.0


func danger_zone() -> Dictionary:
	# Lingering: already active, so step out of it (a roll would be wasted on it).
	return {"position": global_position + offsets[0], "radius": radius, "lingering": true}


## Ground ellipses are squashed to the isometric floor.
const SQUASH := 0.6


func _draw() -> void:
	if fiery:
		_draw_scorch()
		return
	var fade := clampf((duration - _t) / 0.5, 0.0, 1.0)
	var flicker := 0.8 + 0.2 * sin(_t * 18.0)
	for o in offsets:
		draw_set_transform(o, 0.0, Vector2(1.0, 0.6))
		draw_circle(Vector2.ZERO, radius, Color(color, 0.22 * fade))
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 20, Color(color, 0.6 * fade), 1.0)
		draw_set_transform(Vector2.ZERO)
		for k in 3:
			var x := o.x + (k - 1) * radius * 0.45
			var h := (4.0 + 3.0 * sin(_t * 12.0 + k * 2.1 + o.x)) * flicker
			draw_line(Vector2(x, o.y), Vector2(x, o.y - h), Color(color.lightened(0.3), 0.8 * fade), 2.0)


## The charred patch under the fire: a ragged dark ellipse that stays a moment after the flames.
func _draw_scorch() -> void:
	var fade := clampf((duration - _t) / 0.6, 0.0, 1.0)
	for o in offsets:
		draw_set_transform(o, 0.0, Vector2(1.0, SQUASH))
		var ragged := PackedVector2Array()
		for k in 18:
			var a := TAU * float(k) / 18.0
			ragged.append(Vector2.from_angle(a) * radius * (0.92 + 0.1 * sin(a * 5.0 + o.x)))
		draw_colored_polygon(ragged, Color(0.07, 0.04, 0.03, 0.45 * fade))
		draw_circle(Vector2.ZERO, radius * 0.7, Color(0.05, 0.03, 0.02, 0.35 * fade))
		draw_set_transform(Vector2.ZERO)


## The ember bed (additive): a soft orange heat glow that breathes, and specks of coal flickering
## white-hot to deep red.
func _draw_glow() -> void:
	var heat := minf(1.0, _heat())
	var fade := clampf((duration - _t) / 0.6, 0.0, 1.0)
	var breathe := 0.85 + 0.15 * sin(_t * 9.0) + 0.06 * sin(_t * 23.0)
	for o in offsets:
		_glow.draw_set_transform(o, 0.0, Vector2(1.0, SQUASH))
		_glow.draw_circle(Vector2.ZERO, radius * 1.05, Color(0.55, 0.14, 0.02, 0.22 * fade * breathe))
		_glow.draw_circle(Vector2.ZERO, radius * 0.75, Color(0.9, 0.32, 0.05, 0.22 * fade * breathe))
		_glow.draw_circle(Vector2.ZERO, radius * 0.4, Color(1.0, 0.6, 0.2, 0.2 * heat * breathe))
		# A faint hot rim, so the edge of what burns stays readable.
		_glow.draw_arc(Vector2.ZERO, radius * 0.97, 0.0, TAU, 32, Color(1.0, 0.42, 0.1, 0.3 * fade * breathe), 1.0)
		_glow.draw_set_transform(Vector2.ZERO)
	for sp: Array in _specks:
		var o: Vector2 = offsets[int(sp[0])]
		var flick := 0.5 + 0.5 * sin(_t * 7.0 + float(sp[2]))
		var c := FxParticles.sample(FxParticles.EMBER, 1.0 - flick * heat)
		_glow.draw_rect(Rect2(o + (sp[1] as Vector2) - Vector2.ONE * 0.5 * float(sp[3]), Vector2.ONE * float(sp[3])),
			Color(c, c.a * fade))
