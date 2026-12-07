class_name SkillZone
extends Node2D
## Lingering damage on the ground (Fire Wall, burning ground): one hitbox made of one or more circles
## that bites everything inside every `tick` seconds until `duration` runs out.
##
## Fire and blast zones (Explosion.FIERY: burning ground, Fire Wall) burn like the fireball that made
## them: a charred patch with a glowing ember bed on the floor, and real flame tongues, embers and
## smoke (FxParticles, the fireball's own colour ramps) that flare up, lick upwards and die down as it
## runs out. Other zones (acid, sludge: puddle spitters) are a pool of liquid: it splats out from the impact
## with a ragged, slowly wobbling edge and stray droplets, glints, bubbles that swell and pop, and shrinks
## back to a damp stain as it dries.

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
## Liquid pools: per offset, the ragged outline's radius factors (POOL_POINTS of them) and their wobble
## phases; stray droplets [offset index, position, size]; live bubbles [offset index, position, age, life, size].
var _shape: Array = []
var _drops: Array = []
var _bubbles: Array = []
var _bubble_debt := 0.0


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
	else:
		_start_pool()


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
	else:
		_process_pool(delta)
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
	_draw_pool()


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


# --- Liquid pools -----------------------------------------------------------------------------------

const POOL_POINTS := 28
const POOL_HALF := 14
## Seconds the splat takes to spread to full size, and the share of the duration spent drying up.
const POOL_SPREAD := 0.22
const POOL_DRY := 0.35


## The pool's fixed shape: a ragged outline (a few overlaid waves, so no two splats match) and the
## droplets thrown clear of it. Cosmetic RNG seeded from the position, never a gameplay stream.
func _start_pool() -> void:
	_fx_rng.seed = hash(Vector2i(global_position)) ^ int(duration * 1000.0)
	for i in offsets.size():
		var radii := PackedFloat32Array()
		var phases := PackedFloat32Array()
		var waves: Array[Vector2] = []
		for w in 3:
			waves.append(Vector2(float(2 + w * 2 + _fx_rng.randi() % 2), _fx_rng.randf() * TAU))
		for k in POOL_POINTS:
			var a := TAU * float(k) / POOL_POINTS
			var f := 1.0
			for w in waves.size():
				f += (0.09 / (1.0 + w * 0.6)) * sin(a * waves[w].x + waves[w].y)
			radii.append(f)
			phases.append(_fx_rng.randf() * TAU)
		_shape.append([radii, phases])
		for k in _fx_rng.randi_range(4, 7):
			var a := _fx_rng.randf() * TAU
			var d := radius * _fx_rng.randf_range(1.05, 1.4)
			_drops.append([i, Vector2.from_angle(a) * d, radius * _fx_rng.randf_range(0.06, 0.14)])


## Bubbles rise in the wet part of the pool, fewer as it dries.
func _process_pool(delta: float) -> void:
	var wet := 1.0 - _dryness()
	_bubble_debt += delta * clampf(radius * 0.25, 2.0, 7.0) * offsets.size() * wet
	while _bubble_debt >= 1.0:
		_bubble_debt -= 1.0
		var a := _fx_rng.randf() * TAU
		var d := sqrt(_fx_rng.randf()) * radius * 0.7 * _spread()
		_bubbles.append([_fx_rng.randi() % offsets.size(), Vector2.from_angle(a) * d, 0.0,
			_fx_rng.randf_range(0.45, 0.9), radius * _fx_rng.randf_range(0.07, 0.13)])
	var keep: Array = []
	for b: Array in _bubbles:
		b[2] = float(b[2]) + delta
		if float(b[2]) < float(b[3]) + 0.15:
			keep.append(b)
	_bubbles = keep


## 0..1: how far the splat has spread (fast, easing out, with a slight overshoot that settles).
func _spread() -> float:
	var t := clampf(_t / POOL_SPREAD, 0.0, 1.0)
	var ease_out := 1.0 - pow(1.0 - t, 3.0)
	return ease_out + 0.06 * sin(t * PI)


## 0..1: how dried up it is (0 until the last POOL_DRY of its time).
func _dryness() -> float:
	var dry_time := maxf(0.3, duration * POOL_DRY)
	return clampf(1.0 - (duration - _t) / dry_time, 0.0, 1.0)


func _pool_outline(i: int, scale: float, wobble: float) -> PackedVector2Array:
	var radii: PackedFloat32Array = _shape[i][0]
	var phases: PackedFloat32Array = _shape[i][1]
	var out := PackedVector2Array()
	for k in POOL_POINTS:
		var a := TAU * float(k) / POOL_POINTS
		var r := radius * scale * (radii[k] + wobble * sin(_t * 2.2 + phases[k]))
		out.append(Vector2(cos(a) * r, sin(a) * r * SQUASH))
	return out


## Layers, bottom up: a dark wet stain, the liquid body, a lighter surface, glints that drift with the
## wobble, then bubbles (a swelling dome with a highlight, popping into a ring and a few specks).
func _draw_pool() -> void:
	if _shape.is_empty():
		return
	var spread := _spread()
	var dry := _dryness()
	var shrink := spread * (1.0 - 0.35 * dry)
	var deep := color.darkened(0.55)
	var body := color.darkened(0.15)
	var surface := color.lightened(0.15)
	var alive := 1.0 - dry
	for i in offsets.size():
		var o := offsets[i]
		draw_set_transform(o)
		# The damp stain where it has already soaked in (stays a touch larger as the pool shrinks).
		draw_colored_polygon(_pool_outline(i, spread * 1.04, 0.0), Color(deep, 0.32 * (1.0 - 0.6 * dry)))
		if shrink > 0.05 and alive > 0.0:
			var edge := _pool_outline(i, shrink, 0.025)
			draw_colored_polygon(edge, Color(body, 0.55 * alive + 0.1))
			draw_colored_polygon(_pool_outline(i, shrink * 0.72, 0.035), Color(surface, 0.35 * alive))
			# Meniscus: a thin bright rim on the near (lower) edge, a dark one on the far edge.
			var rim := edge.duplicate()
			rim.append(edge[0])
			draw_polyline(rim.slice(0, POOL_HALF + 1), Color(surface.lightened(0.3), 0.5 * alive), 1.0)
			draw_polyline(rim.slice(POOL_HALF, POOL_POINTS + 1), Color(deep, 0.6 * alive), 1.0)
			# Glints: two small sheens that slide a little as the surface moves.
			for g in 2:
				var at := Vector2(-0.3 + 0.18 * g, -0.25 + 0.3 * g) * radius * shrink
				at += Vector2(sin(_t * 1.3 + g * 2.0), cos(_t * 1.1 + g) * SQUASH) * radius * 0.06
				var gw := radius * (0.22 - 0.08 * g) * shrink
				draw_set_transform(o + at, -0.25, Vector2(1.0, 0.35))
				draw_circle(Vector2.ZERO, gw, Color(1, 1, 1, (0.22 - 0.07 * g) * alive))
				draw_set_transform(o)
		draw_set_transform(Vector2.ZERO)
	# Stray droplets thrown clear of the splat; they soak in first.
	for d: Array in _drops:
		var at: Vector2 = offsets[int(d[0])] + (d[1] as Vector2) * Vector2(1.0, SQUASH) * spread
		var r: float = float(d[2]) * clampf(1.0 - dry * 1.6, 0.0, 1.0)
		if r <= 0.3:
			continue
		draw_set_transform(at, 0.0, Vector2(1.0, SQUASH))
		draw_circle(Vector2.ZERO, r, Color(body, 0.7))
		draw_circle(Vector2(-r * 0.3, -r * 0.3), r * 0.4, Color(surface.lightened(0.3), 0.5))
		draw_set_transform(Vector2.ZERO)
	for b: Array in _bubbles:
		var at: Vector2 = offsets[int(b[0])] + (b[1] as Vector2) * Vector2(1.0, SQUASH)
		var age: float = b[2]
		var life: float = b[3]
		var size: float = b[4]
		if age < life:
			# Swelling dome: lit from the top left, a dark lip where it meets the pool.
			var r := size * sqrt(age / life)
			draw_circle(at + Vector2(0, -r * 0.4), r, Color(body.lightened(0.1), 0.85))
			draw_arc(at + Vector2(0, -r * 0.4), r, 0.2, PI - 0.2, 8, Color(deep, 0.7), 1.0)
			draw_circle(at + Vector2(-r * 0.35, -r * 0.8), maxf(0.5, r * 0.3), Color(1, 1, 1, 0.6))
		else:
			# Pop: a ring that spreads and fades, and a few specks flicked up.
			var p := (age - life) / 0.15
			draw_set_transform(at, 0.0, Vector2(1.0, SQUASH))
			draw_arc(Vector2.ZERO, size * (1.0 + 1.2 * p), 0.0, TAU, 12, Color(surface.lightened(0.25), 0.6 * (1.0 - p)), 1.0)
			draw_set_transform(Vector2.ZERO)
			for k in 3:
				var dir := Vector2.from_angle(-PI * 0.5 + (k - 1) * 0.9)
				draw_rect(Rect2(at + dir * size * (1.0 + 2.5 * p) + Vector2(0, -2.0 * p), Vector2.ONE), Color(surface.lightened(0.3), 1.0 - p))
