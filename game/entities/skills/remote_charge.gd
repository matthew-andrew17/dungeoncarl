class_name RemoteCharge
extends Node2D
## A placed charge (Remote Charge): silent until its owner presses the skill again. The explosion is
## the only noise it ever makes. An OwnedMarker keeps it visible to its owner through the fog.

var spec: DamageSpec
var radius: float = 44.0
var noise: float = 200.0
var color: Color = Color(0.95, 0.3, 0.3)
var _t: float = 0.0


func setup(p_position: Vector2, p_radius: float, p_noise: float, p_spec: DamageSpec, p_color: Color) -> RemoteCharge:
	position = p_position
	radius = p_radius
	noise = p_noise
	spec = p_spec
	color = p_color
	return self


func _ready() -> void:
	add_to_group("remote_charges")
	add_child(OwnedMarker.new().setup(radius * 0.3, color))


func detonate() -> void:
	if is_queued_for_deletion():
		return
	get_parent().add_child(Explosion.new().setup(Faction.PLAYER, global_position, radius, spec, color, noise))
	queue_free()


func _physics_process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.55))
	FastDraw.ring(self, Vector2.ZERO, radius, Color(color, 0.18), 1.0)
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(-4, -4, 8, 5), Color(0.35, 0.3, 0.25))
	draw_rect(Rect2(-4, -4, 8, 5), Color(0.15, 0.12, 0.1), false, 1.0)
	var blink := int(_t * 3.0) % 2 == 0
	FastDraw.disc(self, Vector2(0, -5), 1.2, color if blink else color.darkened(0.6))
