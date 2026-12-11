class_name VisionBeacon
extends Node2D
## Remote Viewing's floating eye: in the "vision_sources" group, so the fog of war treats it as an
## extra viewer (with its own radius) until it closes. Silent; enemies ignore it.

var vision_radius: float = 110.0
var duration: float = 8.0
var color: Color = Color(0.55, 0.85, 1.0)
var _t: float = 0.0


func setup(p_position: Vector2, p_radius: float, p_duration: float, p_color: Color) -> VisionBeacon:
	position = p_position
	vision_radius = p_radius
	duration = p_duration
	color = p_color
	return self


func _ready() -> void:
	z_index = 5
	add_to_group("vision_sources")


func time_left() -> float:
	return maxf(0.0, duration - _t)


func _physics_process(delta: float) -> void:
	_t += delta
	if _t >= duration:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var fade := clampf(time_left() / 0.6, 0.0, 1.0)
	var bob := sin(_t * 3.0) * 1.5
	var c := Vector2(0, -14 + bob)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	FastDraw.disc(self, Vector2.ZERO, 4.0, Color(0, 0, 0, 0.25 * fade))
	draw_set_transform(c, 0.0, Vector2(1.0, 0.6))
	FastDraw.disc(self, Vector2.ZERO, 6.0, Color(1, 1, 1, 0.9 * fade))
	draw_set_transform(Vector2.ZERO)
	FastDraw.disc(self, c, 2.5, Color(color, fade))
	FastDraw.disc(self, c, 1.2, Color(0, 0, 0, fade))
	var pulse := fmod(_t, 1.2) / 1.2
	FastDraw.ring(self, c, 6.0 + pulse * 8.0, Color(color, (1.0 - pulse) * 0.6 * fade), 1.0)
