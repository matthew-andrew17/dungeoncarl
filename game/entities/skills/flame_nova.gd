class_name FlameNova
extends Node2D
## The nova delivery (Flame Nova): a ring of fire that starts at the caster's feet and rolls out to
## its radius, Diablo 2 style. The hitbox grows with the ring front, so an enemy burns when the fire
## reaches it rather than all at once. Drawn in pixel art (PixelBrush tongues standing on a 2:1 iso
## ring, FxParticles embers and smoke thrown off the front) so it sits with the painted sprites.
## The cosmetic randomness is its own seeded RNG, never a gameplay stream.

const EXPAND_TIME := 0.38
const LINGER := 0.4
## The hitbox reaches a little past the drawn front: feet are inside the tongue line, bodies stand above it.
const REACH_PAD := 6.0

var radius: float = 60.0
var color: Color = Color(1, 0.35, 0.1)
var hitbox: Hitbox
var _faction: int = Faction.PLAYER
var _spec: DamageSpec
var _noise: float = 0.0
var _t: float = 0.0
var _rng := RandomNumberGenerator.new()
## Tongues round the ring: {angle, phase, height, width}, sorted back to front.
var _tongues: Array[Dictionary] = []
var _fire: FxParticles
var _smoke: FxParticles
var _scorched := false


func setup(p_faction: int, p_position: Vector2, p_radius: float, p_spec: DamageSpec, p_color: Color, p_noise: float = 0.0) -> FlameNova:
	_faction = p_faction
	position = p_position.round()
	radius = p_radius
	_spec = p_spec
	color = p_color
	_noise = p_noise
	return self


## How far the fire front has rolled out at time t (fast start, easing into the edge).
static func front(t: float, r: float) -> float:
	var k := clampf(t / EXPAND_TIME, 0.0, 1.0)
	return r * (1.0 - pow(1.0 - k, 2.0))


func _ready() -> void:
	z_index = 1
	_rng.seed = hash(Vector2i(global_position))
	var n := clampi(int(radius * 0.75), 24, 64)
	for i in n:
		var a := TAU * (float(i) + _rng.randf_range(-0.3, 0.3)) / float(n)
		_tongues.append({"angle": a, "phase": _rng.randf() * TAU, "height": _rng.randf_range(0.75, 1.25),
			"width": _rng.randf_range(4.0, 6.5)})
	_tongues.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return sin(float(a.angle)) < sin(float(b.angle)))
	hitbox = Hitbox.new()
	add_child(hitbox)
	hitbox.setup(_faction, REACH_PAD)
	hitbox.activate(_spec)
	if _noise > 0.0 and _spec and is_instance_valid(_spec.source) and _spec.source is PlayerCharacter:
		EventBus.noise_emitted.emit(global_position, _noise, _spec.source)
	if get_parent():
		_fire = FxParticles.make(get_parent(), true)
		_smoke = FxParticles.make(get_parent(), false, 1)
		_fire.pixel = true
		_smoke.pixel = true
		# The ignition at the caster's feet: a quick white-hot flash.
		_fire.emit(global_position, Vector2.ZERO, 0.12, 6.0, 16.0, FxParticles.FLASH, {"z": 3.0})


func _physics_process(delta: float) -> void:
	_t += delta
	var r := front(_t, radius)
	if hitbox.active:
		hitbox.set_radius(maxf(REACH_PAD, r + REACH_PAD))
		if _t >= EXPAND_TIME + 0.05:
			hitbox.deactivate()
	if _t < EXPAND_TIME and is_instance_valid(_fire):
		_throw_off(r)
	elif not _scorched:
		_scorched = true
		_scorch()
	if _t >= EXPAND_TIME + LINGER:
		queue_free()
	queue_redraw()


## Embers and smoke kicked up from the moving front.
func _throw_off(r: float) -> void:
	for i in 3:
		var out := Vector2.from_angle(_rng.randf() * TAU) * Vector2(1.0, PixelBrush.ISO)
		var at := global_position + out * r
		_fire.emit(at, out * _rng.randf_range(60.0, 140.0), _rng.randf_range(0.3, 0.55), 2.0, 1.0, FxParticles.EMBER,
			{"z": 3.0, "vz": _rng.randf_range(40.0, 110.0), "gravity": 300.0, "drag": 1.5, "shape": FxParticles.Shape.SQUARE})
	if is_instance_valid(_smoke) and _rng.randf() < 0.6:
		var out := Vector2.from_angle(_rng.randf() * TAU) * Vector2(1.0, PixelBrush.ISO)
		_smoke.emit(global_position + out * r, out * 20.0, _rng.randf_range(0.7, 1.1), 3.0, 8.0, FxParticles.SMOKE,
			{"z": 8.0, "vz": _rng.randf_range(12.0, 24.0), "gravity": -10.0, "drag": 2.0})


## Where the ring stopped, the floor is left scorched.
func _scorch() -> void:
	if get_parent() == null:
		return
	var marks := FxParticles.ground(get_parent())
	marks.pixel = true
	for i in 24:
		var out := Vector2.from_angle(TAU * float(i) / 24.0) * Vector2(1.0, PixelBrush.ISO)
		marks.emit(global_position + out * radius * 0.92, Vector2.ZERO, 2.0, radius * 0.08, radius * 0.09,
			FxParticles.SCORCH_RAMP, {"shape": FxParticles.Shape.SCORCH})


func _draw() -> void:
	var r := front(_t, radius)
	var fade := 1.0 if _t < EXPAND_TIME else clampf(1.0 - (_t - EXPAND_TIME) / LINGER, 0.0, 1.0)
	# The floor under the front glows, a faint heat wash trailing inside it.
	PixelBrush.ring(self, Vector2.ZERO, r * 0.82, Color(color, 0.25 * fade), 2)
	PixelBrush.ring(self, Vector2.ZERO, r, Color(1.0, 0.6, 0.2, 0.85 * fade), 2)
	if r < 3.0:
		return
	# Tongues stand tall while rolling and sink as the ring burns out.
	var grow := clampf(_t / 0.12, 0.0, 1.0)
	var tall := (10.0 + radius * 0.14) * grow * (0.4 + 0.6 * fade)
	for tongue in _tongues:
		var a := float(tongue.angle)
		var base := Vector2(cos(a) * r, sin(a) * r * PixelBrush.ISO)
		PixelBrush.flame(self, base, float(tongue.width), tall * float(tongue.height), float(tongue.phase) + _t * 14.0,
			fade)
