class_name Hurtbox
extends Area2D
## The vulnerable area of an actor. Detected by opposing Hitboxes.

var faction: int = Faction.ENEMY
var health: HealthComponent
var stats: StatBlock
var radius: float = 8.0


func setup(p_faction: int, p_health: HealthComponent, p_stats: StatBlock, p_radius: float, offset: Vector2) -> void:
	faction = p_faction
	health = p_health
	stats = p_stats
	radius = p_radius
	position = offset
	collision_layer = Faction.hurtbox_layer(faction)
	collision_mask = 0
	monitoring = false
	monitorable = true
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius
	shape.shape = circle
	add_child(shape)


func _process(_delta: float) -> void:
	if DebugFlags.show_hitboxes or _debug_drawn:
		queue_redraw()


var _debug_drawn := false


func _draw() -> void:
	_debug_drawn = DebugFlags.show_hitboxes
	if _debug_drawn:
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 20, Color(0.2, 1.0, 0.3, 0.9), 1.0)
