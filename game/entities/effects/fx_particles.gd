class_name FxParticles
extends Node2D
## Light-weight visual particles drawn in code (fire, smoke, sparks, debris, confetti), for the
## effects that should move like real stuff: fireballs, explosions and finishers. Each particle has a
## ground position and a height (z) above it, so debris arcs up and lands with a shadow in the
## isometric view, flames rise (negative gravity) and smoke drifts. Purely cosmetic: no hitboxes, and
## the randomness is the caller's own (seeded) RNG, never a gameplay stream. Frees itself once empty
## when `auto_free` is set (after the emitter that owns it has stopped).
##
## An additive layer (additive = true) makes fire and sparks glow where they overlap; smoke and
## debris use a normal layer. Ground marks (scorch) go on the floor-decal layer via ground().

enum Shape { PUFF, SQUARE, STREAK, FLAKE, RING, SCORCH }

## Colour ramps (start .. end of a particle's life).
const FIRE: Array[Color] = [Color(1.0, 1.0, 0.92, 1.0), Color(1.0, 0.86, 0.35, 1.0), Color(1.0, 0.5, 0.12, 0.9),
	Color(0.85, 0.18, 0.06, 0.55), Color(0.3, 0.05, 0.02, 0.0)]
const EMBER: Array[Color] = [Color(1.0, 0.95, 0.7, 1.0), Color(1.0, 0.6, 0.15, 1.0), Color(0.9, 0.25, 0.05, 0.0)]
const SMOKE: Array[Color] = [Color(0.25, 0.22, 0.2, 0.0), Color(0.22, 0.2, 0.19, 0.55), Color(0.35, 0.33, 0.32, 0.35),
	Color(0.45, 0.44, 0.44, 0.0)]
const FLASH: Array[Color] = [Color(1, 1, 1, 0.95), Color(1.0, 0.9, 0.6, 0.0)]
const SCORCH_RAMP: Array[Color] = [Color(0.08, 0.05, 0.04, 0.55), Color(0.08, 0.05, 0.04, 0.45), Color(0.08, 0.05, 0.04, 0.0)]
const DUST: Array[Color] = [Color(0.62, 0.55, 0.45, 0.0), Color(0.6, 0.53, 0.44, 0.6), Color(0.55, 0.5, 0.44, 0.0)]

var additive := false
var auto_free := false
## Pixel mode (finishers): every particle is snapped to the art grid and drawn as pixel blocks and
## isometric pixel rings, so it sits with the painted sprites.
var pixel := false
## Particles: {pos, vel, z, vz, gravity, drag, life, age, delay, s0, s1, ramp, shape, spin, angle, shadow}
var _parts: Array[Dictionary] = []


## A particle layer added to parent at its origin (z_index above actors for fire, as asked).
static func make(parent: Node, p_additive: bool, p_z: int = 2) -> FxParticles:
	var fx := FxParticles.new()
	fx.additive = p_additive
	fx.z_index = p_z
	fx.auto_free = true
	if p_additive:
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		fx.material = mat
	parent.add_child(fx)
	return fx


## A layer on the floor (scorch marks), under actors: SkillZone's ground layer.
static func ground(world: Node) -> FxParticles:
	var fx := FxParticles.new()
	fx.auto_free = true
	SkillZone.ground_layer(world).add_child(fx)
	return fx


## Adds one particle. pos is the ground point (in this node's parent space, i.e. world), z its
## height above it. opts: z, vz, gravity (on z, px/s^2; negative rises), drag (per second), delay,
## shape, spin, shadow (bool).
func emit(pos: Vector2, vel: Vector2, life: float, s0: float, s1: float, ramp: Array[Color], opts: Dictionary = {}) -> void:
	_parts.append({"pos": pos - position, "vel": vel, "z": float(opts.get("z", 0.0)), "vz": float(opts.get("vz", 0.0)),
		"gravity": float(opts.get("gravity", 0.0)), "drag": float(opts.get("drag", 0.0)), "life": maxf(0.01, life),
		"age": 0.0, "delay": float(opts.get("delay", 0.0)), "s0": s0, "s1": s1, "ramp": ramp,
		"shape": int(opts.get("shape", Shape.PUFF)), "spin": float(opts.get("spin", 0.0)),
		"angle": float(opts.get("angle", 0.0)), "shadow": bool(opts.get("shadow", false))})
	set_process(true)


func count() -> int:
	return _parts.size()


func _process(delta: float) -> void:
	var i := 0
	while i < _parts.size():
		var p := _parts[i]
		if float(p.delay) > 0.0:
			p.delay = float(p.delay) - delta
			i += 1
			continue
		p.age = float(p.age) + delta
		if float(p.age) >= float(p.life):
			_parts.remove_at(i)
			continue
		var drag := clampf(1.0 - float(p.drag) * delta, 0.0, 1.0)
		p.vel = (p.vel as Vector2) * drag
		p.pos = (p.pos as Vector2) + (p.vel as Vector2) * delta
		if float(p.gravity) != 0.0 or float(p.vz) != 0.0:
			p.vz = (float(p.vz) - float(p.gravity) * delta) * drag
			p.z = float(p.z) + float(p.vz) * delta
			if float(p.z) < 0.0 and float(p.gravity) > 0.0:
				# Lands: a dull bounce, skidding to a stop.
				p.z = 0.0
				p.vz = -float(p.vz) * 0.3
				p.vel = (p.vel as Vector2) * 0.5
		p.angle = float(p.angle) + float(p.spin) * delta
		i += 1
	if _parts.is_empty() and auto_free:
		queue_free()
		return
	queue_redraw()


static func sample(ramp: Array[Color], t: float) -> Color:
	if ramp.is_empty():
		return Color.WHITE
	var x := clampf(t, 0.0, 1.0) * float(ramp.size() - 1)
	var i := mini(int(x), ramp.size() - 2) if ramp.size() > 1 else 0
	return ramp[i] if ramp.size() == 1 else ramp[i].lerp(ramp[i + 1], x - float(i))


func _draw() -> void:
	for p: Dictionary in _parts:
		if float(p.delay) > 0.0:
			continue
		var t := float(p.age) / float(p.life)
		var c := sample(p.ramp, t)
		var s := lerpf(float(p.s0), float(p.s1), t)
		var at: Vector2 = (p.pos as Vector2) - Vector2(0, float(p.z))
		if pixel:
			_draw_pixel(p, at, c, s)
			continue
		if bool(p.shadow) and float(p.z) > 0.5:
			draw_set_transform(p.pos, 0.0, Vector2(1.0, 0.5))
			FastDraw.disc(self, Vector2.ZERO, maxf(1.0, s * 0.7), Color(0, 0, 0, 0.25 * c.a))
			draw_set_transform(Vector2.ZERO)
		match int(p.shape):
			Shape.SQUARE:
				draw_set_transform(at, float(p.angle))
				draw_rect(Rect2(-Vector2(s, s) * 0.5, Vector2(s, s)), c)
				draw_set_transform(Vector2.ZERO)
			Shape.STREAK:
				var v: Vector2 = (p.vel as Vector2) - Vector2(0, float(p.vz))
				var tail := v.normalized() * maxf(s, v.length() * 0.03)
				draw_line(at - tail, at, c, maxf(1.0, s * 0.35))
			Shape.FLAKE:
				# Confetti: a rectangle turning over (its width breathes with the spin).
				var w := absf(cos(float(p.angle))) * s + 0.6
				draw_set_transform(at, float(p.angle) * 0.3)
				draw_rect(Rect2(Vector2(-w * 0.5, -s * 0.25), Vector2(w, s * 0.5)), c)
				draw_set_transform(Vector2.ZERO)
			Shape.RING:
				draw_set_transform(at, 0.0, Vector2(1.0, 0.5))
				FastDraw.ring(self, Vector2.ZERO, s, c, maxf(1.0, float(p.spin)))
				draw_set_transform(Vector2.ZERO)
			Shape.SCORCH:
				draw_set_transform(at, 0.0, Vector2(1.0, 0.5))
				FastDraw.disc(self, Vector2.ZERO, s, Color(c, c.a * 0.5))
				FastDraw.disc(self, Vector2.ZERO, s * 0.65, c)
				draw_set_transform(Vector2.ZERO)
			_:
				# A soft puff: a dim rim and a brighter, smaller core.
				FastDraw.disc(self, at, s, Color(c, c.a * 0.45))
				FastDraw.disc(self, at, s * 0.66, c)


## One particle in pixel mode: snapped blocks, a pixel shadow on the floor, iso pixel rings.
func _draw_pixel(p: Dictionary, at: Vector2, c: Color, s: float) -> void:
	if bool(p.shadow) and float(p.z) > 0.5:
		PixelBrush.disc(self, p.pos, maxf(1.0, s * 0.7), maxf(0.5, s * 0.35), Color(0, 0, 0, 0.3 * c.a))
	match int(p.shape):
		Shape.SQUARE:
			# Debris: a chunk with a dark underside, tumbling between two footprints.
			var n := maxf(1.0, roundf(s))
			var wide := n + (1.0 if int(float(p.angle) * 2.0) % 2 == 0 else 0.0)
			draw_rect(Rect2(at.floor() - Vector2(wide, n) * 0.5, Vector2(wide, n)), c)
			if n >= 2.0:
				draw_rect(Rect2(at.floor() + Vector2(-wide * 0.5, n * 0.5 - 1.0), Vector2(wide, 1.0)), Color(c.darkened(0.45), c.a))
		Shape.STREAK:
			var v: Vector2 = (p.vel as Vector2) - Vector2(0, float(p.vz))
			var tail := v.normalized() * maxf(s, v.length() * 0.03)
			PixelBrush.line(self, at - tail, at, Color(c, c.a * 0.55))
			PixelBrush.dot(self, at, c, 2 if s >= 2.0 else 1)
		Shape.FLAKE:
			# Confetti: a 2-3 px slip flipping between its face and its edge.
			var face := absf(cos(float(p.angle))) > 0.4
			var w := maxf(1.0, roundf(s if face else 1.0))
			draw_rect(Rect2(at.floor(), Vector2(w, maxf(1.0, roundf(s * 0.5)))), c if face else c.darkened(0.3))
		Shape.RING:
			PixelBrush.ring(self, at, s, c, maxi(1, int(float(p.spin) * 0.5)))
		Shape.SCORCH:
			PixelBrush.disc(self, at, s, s * 0.5, Color(c, c.a * 0.5))
			PixelBrush.disc(self, at, s * 0.65, s * 0.33, c)
		_:
			# A puff: a pixel disc with a brighter core, slightly squashed like smoke on the floor.
			PixelBrush.disc(self, at, s, s * 0.85, Color(c, c.a * 0.5))
			PixelBrush.disc(self, at - Vector2(s, s) * 0.15, s * 0.62, s * 0.55, c)
