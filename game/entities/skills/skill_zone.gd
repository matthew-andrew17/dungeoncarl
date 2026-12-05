class_name SkillZone
extends Node2D
## Lingering damage on the ground (Fire Wall, burning ground): one hitbox made of one or more circles
## that bites everything inside every `tick` seconds until `duration` runs out.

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


func _physics_process(delta: float) -> void:
	_t += delta
	_tick_t += delta
	if _t >= duration:
		queue_free()
		return
	if _tick_t >= tick:
		_tick_t -= tick
		_hitbox.activate(spec)
	queue_redraw()


func is_telegraphing() -> bool:
	return faction == Faction.ENEMY


func telegraph_progress() -> float:
	return 1.0


func danger_zone() -> Dictionary:
	# Lingering: already active, so step out of it (a roll would be wasted on it).
	return {"position": global_position + offsets[0], "radius": radius, "lingering": true}


func _draw() -> void:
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
