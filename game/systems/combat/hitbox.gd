class_name Hitbox
extends Area2D
## Deals a DamageSpec to opposing Hurtboxes while active. Each target is hit once per activation.

signal hit_landed(hurtbox: Hurtbox, result: DamageResult)

var faction: int = Faction.PLAYER
var spec: DamageSpec
var active: bool = false
## Knockback pushes away from this node (e.g. the attacker); defaults to the hitbox center.
var origin_node: Node2D = null
var _circle: CircleShape2D
var _already_hit: Dictionary = {}
var _debug_drawn := false


func setup(p_faction: int, radius: float) -> void:
	faction = p_faction
	collision_layer = Faction.hitbox_layer(faction)
	collision_mask = Faction.target_mask(faction)
	monitoring = true
	monitorable = false
	var shape := CollisionShape2D.new()
	_circle = CircleShape2D.new()
	_circle.radius = radius
	shape.shape = _circle
	add_child(shape)


func set_radius(radius: float) -> void:
	_circle.radius = radius


func activate(p_spec: DamageSpec) -> void:
	spec = p_spec
	_already_hit.clear()
	active = true


func deactivate() -> void:
	active = false


func knockback_origin() -> Vector2:
	if is_instance_valid(origin_node):
		return origin_node.global_position
	return global_position


func _physics_process(_delta: float) -> void:
	if DebugFlags.show_hitboxes or _debug_drawn:
		queue_redraw()
	if not active or spec == null:
		return
	# Polling overlaps (instead of area_entered) also catches targets already inside on activation.
	for area in get_overlapping_areas():
		var hurtbox := area as Hurtbox
		if hurtbox == null or hurtbox.faction == faction:
			continue
		var id := hurtbox.get_instance_id()
		if _already_hit.has(id):
			continue
		_already_hit[id] = true
		var result := Combat.apply_hit(self, hurtbox)
		if result != null:
			hit_landed.emit(hurtbox, result)


func _draw() -> void:
	_debug_drawn = DebugFlags.show_hitboxes
	if _debug_drawn and _circle:
		var color := Color(1.0, 0.2, 0.2, 0.9) if active else Color(0.6, 0.6, 0.6, 0.4)
		draw_arc(Vector2.ZERO, _circle.radius, 0.0, TAU, 20, color, 1.0)
