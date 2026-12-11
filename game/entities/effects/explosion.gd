class_name Explosion
extends Node2D
## Short-lived AoE hitbox plus visual burst.

const ACTIVE_TIME := 0.1
const LIFETIME := 0.3

var radius: float = 20.0
var color: Color = Color.ORANGE
var hitbox: Hitbox
var _faction: int = Faction.ENEMY
var _spec: DamageSpec
var _t: float = 0.0
## Perception radius of the bang when a contestant set it off (0 = silent).
var _noise: float = 0.0
## Drawn as an expanding ring instead of a filled disc (finishers: big blasts centred on a contestant).
var ring_only: bool = false
## The caller draws its own flames (a sponsor finisher): no fire burst, just the heat ring.
var own_fx: bool = false
## Fire and blast damage burst into flame, smoke and sparks (FxParticles) instead of a flat disc.
const FIERY: Array[StringName] = [&"fire", &"blast"]
var fiery := false
## Drawn as isometric pixel rings (finishers: matches their PixelBrush art).
var pixel := false


## A fireball going off at `at` (world, under `parent`): a white flash, billowing flame that rises
## and darkens to smoke, sparks thrown out on arcs, and a scorch mark left on the floor. ring: the
## flame runs round the edge (finishers centred on a contestant keep the middle clear). pixel: the
## particles snap to the art-pixel grid (finishers).
static func burst(parent: Node, at: Vector2, r: float, ring: bool, seed_value: int, pixel: bool = false) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var fire := FxParticles.make(parent, true)
	var smoke := FxParticles.make(parent, false, 1)
	fire.pixel = pixel
	smoke.pixel = pixel
	var flames := clampi(int(r / 3.0), 8, 26)
	for i in flames:
		var a := rng.randf() * TAU
		var d := r * (rng.randf_range(0.75, 1.0) if ring else sqrt(rng.randf()) * 0.55)
		var out := Vector2.from_angle(a) * Vector2(1.0, 0.6)
		var pos := at + out * d
		fire.emit(pos, out * r * rng.randf_range(0.8, 2.2), rng.randf_range(0.3, 0.55), r * rng.randf_range(0.14, 0.22),
			r * rng.randf_range(0.3, 0.42), FxParticles.FIRE, {"z": rng.randf_range(2.0, 8.0), "vz": rng.randf_range(10.0, 40.0),
			"gravity": -60.0, "drag": 3.5, "delay": rng.randf() * 0.06})
		if i % 2 == 0:
			smoke.emit(pos, out * r * 0.6, rng.randf_range(0.8, 1.3), r * 0.15, r * 0.45, FxParticles.SMOKE,
				{"z": 6.0, "vz": rng.randf_range(14.0, 30.0), "gravity": -12.0, "drag": 2.0, "delay": 0.12 + rng.randf() * 0.1})
	for i in clampi(int(r / 2.5), 8, 30):
		var a := rng.randf() * TAU
		var out := Vector2.from_angle(a) * Vector2(1.0, 0.6)
		fire.emit(at + out * (r * 0.8 if ring else 2.0), out * rng.randf_range(90.0, 220.0), rng.randf_range(0.35, 0.7), 2.4, 1.0,
			FxParticles.EMBER, {"z": 4.0, "vz": rng.randf_range(40.0, 140.0), "gravity": 320.0, "drag": 1.2,
			"shape": FxParticles.Shape.STREAK})
	if not ring:
		# The core flash, gone in a blink.
		fire.emit(at, Vector2.ZERO, 0.12, r * 0.55, r * 0.95, FxParticles.FLASH, {"z": 4.0})
		var scorch := FxParticles.ground(parent)
		scorch.pixel = pixel
		scorch.emit(at, Vector2.ZERO, 2.5, r * 0.55, r * 0.6,
			FxParticles.SCORCH_RAMP, {"shape": FxParticles.Shape.SCORCH})


func setup(p_faction: int, p_position: Vector2, p_radius: float, p_spec: DamageSpec, p_color: Color, p_noise: float = 0.0) -> Explosion:
	_faction = p_faction
	position = p_position
	radius = p_radius
	_spec = p_spec
	color = p_color
	_noise = p_noise
	return self


func _ready() -> void:
	z_index = 1
	hitbox = Hitbox.new()
	add_child(hitbox)
	hitbox.setup(_faction, radius)
	hitbox.activate(_spec)
	if _noise > 0.0 and _spec and is_instance_valid(_spec.source) and _spec.source is PlayerCharacter:
		EventBus.noise_emitted.emit(global_position, _noise, _spec.source)
	if _spec and FIERY.has(_spec.damage_type) and get_parent():
		fiery = true
		if not own_fx:
			burst(get_parent(), global_position, radius, ring_only, hash(Vector2i(global_position)), pixel)


func _physics_process(delta: float) -> void:
	_t += delta
	if _t >= ACTIVE_TIME and hitbox.active:
		hitbox.deactivate()
	if _t >= LIFETIME:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var k := clampf(_t / LIFETIME, 0.0, 1.0)
	if pixel:
		# A floor shockwave in pixels: a faint iso wash, a thick coloured band and a white leading edge.
		if not ring_only and not fiery:
			PixelBrush.disc(self, Vector2.ZERO, radius * (0.6 + 0.4 * k), radius * (0.6 + 0.4 * k) * PixelBrush.ISO, Color(color, 0.35 * (1.0 - k)))
		PixelBrush.ring(self, Vector2.ZERO, radius * (0.55 + 0.45 * k), Color(color, 0.9 * (1.0 - k)), 3 if k < 0.5 else 2)
		PixelBrush.ring(self, Vector2.ZERO, radius * (0.8 + 0.2 * k), Color(1, 1, 1, 0.9 * (1.0 - k)))
		return
	if fiery:
		# The flames are particles; this is only a faint heat ring so the reach stays readable.
		FastDraw.ring(self, Vector2.ZERO, radius * (0.85 + 0.15 * k), Color(1.0, 0.7, 0.4, 0.45 * (1.0 - k)), 1.5)
		return
	if ring_only:
		# A shockwave ring over a faint wash, so whoever set it off stays visible in the middle.
		FastDraw.disc(self, Vector2.ZERO, radius * (0.6 + 0.4 * k), Color(color, 0.12 * (1.0 - k)))
		FastDraw.ring(self, Vector2.ZERO, radius * (0.55 + 0.45 * k), Color(color, 0.9 * (1.0 - k)), 4.0 * (1.0 - k) + 1.0)
		FastDraw.ring(self, Vector2.ZERO, radius * (0.8 + 0.2 * k), Color(1, 1, 1, 1.0 - k), 2.0)
		return
	FastDraw.disc(self, Vector2.ZERO, radius * (0.6 + 0.4 * k), Color(color, 0.55 * (1.0 - k)))
	FastDraw.ring(self, Vector2.ZERO, radius * (0.8 + 0.2 * k), Color(1, 1, 1, 1.0 - k), 2.0)
