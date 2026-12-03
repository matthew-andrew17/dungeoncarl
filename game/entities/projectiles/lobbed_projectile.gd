class_name LobbedProjectile
extends Node2D
## Arcing projectile (grenades, globs). Walls and pillars are cover: if one is in the way, the
## projectile is cut short and bursts against it. The landing marker always shows the real impact
## point, so the attack stays readable. Pits don't block.

const WALL_STANDOFF := 4.0

var faction: int = Faction.ENEMY
## True when the flight was cut short by cover.
var blocked: bool = false
var start: Vector2
var target: Vector2
var flight_time: float = 0.6
var arc_height: float = 28.0
var radius: float = 20.0
var spec: DamageSpec
var color: Color = Color.GREEN
## Noise of the landing explosion (contestant throws only; 0 = silent).
var noise: float = 0.0
## Extra bomblets scattered around the landing point (Sponsored Grenade rank 3): each one hops out of
## the first blast on its own short arc and goes off a beat later, staggered, so the follow-up reads.
var cluster: int = 0
## True for one of those bomblets (drawn smaller, with a blinking fuse).
var bomblet: bool = false
const BOMBLET_FLIGHT := 0.4
const BOMBLET_STAGGER := 0.1
const BOMBLET_SPREAD := 1.4
var _t: float = 0.0


func setup(p_faction: int, p_start: Vector2, p_target: Vector2, p_flight: float, p_radius: float,
		p_spec: DamageSpec, p_color: Color) -> LobbedProjectile:
	faction = p_faction
	start = p_start
	target = p_target
	flight_time = p_flight
	radius = p_radius
	spec = p_spec
	color = p_color
	position = p_start
	return self


func _ready() -> void:
	add_to_group("lobbed_projectiles")
	_clip_to_cover()


func _clip_to_cover() -> void:
	var full := target - start
	if full.length() < 0.01:
		return
	var impact := LobbedProjectile.impact_point(get_world_2d().direct_space_state, start, target)
	if impact == target:
		return
	# Keep the same travel speed and arc shape for the shortened flight.
	var fraction := clampf((impact - start).length() / full.length(), 0.15, 1.0)
	flight_time *= fraction
	arc_height *= fraction
	target = impact
	blocked = true


## Where a lob from start toward target really lands: short of the first wall in the way.
## Shared with the grenade aim preview so the preview never promises more than the throw delivers.
static func impact_point(space: PhysicsDirectSpaceState2D, from: Vector2, to: Vector2) -> Vector2:
	var full := to - from
	if full.length() < 0.01:
		return to
	var hit := space.intersect_ray(PhysicsRayQueryParameters2D.create(from, to, Layers.WORLD))
	if hit.is_empty():
		return to
	var dir := full.normalized()
	var impact: Vector2 = hit.position - dir * WALL_STANDOFF
	return from if (impact - from).dot(dir) < 0.0 else impact


func progress() -> float:
	return _t


func _physics_process(delta: float) -> void:
	_t += delta / flight_time
	if _t >= 1.0:
		_explode()
		return
	position = start.lerp(target, _t)
	queue_redraw()


func _explode() -> void:
	var parent := get_parent()
	parent.add_child(Explosion.new().setup(faction, target, radius, spec, color, noise))
	if cluster > 0 and spec:
		var small := DamageSpec.new(spec.amount * 0.5, spec.knockback * 0.5)
		small.damage_type = spec.damage_type
		small.crit_chance = spec.crit_chance
		small.crit_multiplier = spec.crit_multiplier
		small.source = spec.source
		for i in cluster:
			var offset := Vector2.from_angle(TAU * i / cluster + 0.4) * radius * BOMBLET_SPREAD
			var hop := LobbedProjectile.new().setup(faction, target, target + offset,
				BOMBLET_FLIGHT + BOMBLET_STAGGER * i, radius * 0.55, small, color.lightened(0.2))
			hop.arc_height = 18.0
			hop.noise = noise * 0.5
			hop.bomblet = true
			parent.add_child(hop)
	queue_free()


func _draw() -> void:
	var marker := target - position
	draw_circle(marker, radius, Color(color, 0.1 + 0.2 * _t))
	draw_circle(marker, radius * _t, Color(color, 0.25))
	draw_arc(marker, radius, 0.0, TAU, 28, Color(color, 0.9), 1.0)
	var height := 4.0 * arc_height * _t * (1.0 - _t)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 2.0 if bomblet else 3.0, Color(0, 0, 0, 0.35))
	draw_set_transform(Vector2.ZERO)
	if bomblet:
		var body := Vector2(0, -height - 3.0)
		draw_circle(body, 2.0, color.darkened(0.3))
		var blink := int(_t * 10.0) % 2 == 0
		draw_circle(body + Vector2(1, -2), 1.0, Color(1, 0.95, 0.5) if blink else Color(1, 0.4, 0.2))
		return
	draw_circle(Vector2(0, -height - 4.0), 3.0, color)
	draw_circle(Vector2(-1, -height - 5.0), 1.0, Color(1, 1, 1, 0.8))
