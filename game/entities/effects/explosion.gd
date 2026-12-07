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


func _physics_process(delta: float) -> void:
	_t += delta
	if _t >= ACTIVE_TIME and hitbox.active:
		hitbox.deactivate()
	if _t >= LIFETIME:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var k := clampf(_t / LIFETIME, 0.0, 1.0)
	if ring_only:
		# A shockwave ring over a faint wash, so whoever set it off stays visible in the middle.
		draw_circle(Vector2.ZERO, radius * (0.6 + 0.4 * k), Color(color, 0.12 * (1.0 - k)))
		draw_arc(Vector2.ZERO, radius * (0.55 + 0.45 * k), 0.0, TAU, 40, Color(color, 0.9 * (1.0 - k)), 4.0 * (1.0 - k) + 1.0)
		draw_arc(Vector2.ZERO, radius * (0.8 + 0.2 * k), 0.0, TAU, 40, Color(1, 1, 1, 1.0 - k), 2.0)
		return
	draw_circle(Vector2.ZERO, radius * (0.6 + 0.4 * k), Color(color, 0.55 * (1.0 - k)))
	draw_arc(Vector2.ZERO, radius * (0.8 + 0.2 * k), 0.0, TAU, 28, Color(1, 1, 1, 1.0 - k), 2.0)
