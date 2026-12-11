class_name SpawnPortal
extends Node2D
## Spawn telegraph: a swirling ring that "airs" an enemy when finished.

signal finished

var duration: float = 0.8
var color: Color = Color.WHITE
var _t: float = 0.0


func setup(p_position: Vector2, p_color: Color, p_duration: float) -> SpawnPortal:
	position = p_position
	color = p_color
	duration = p_duration
	return self


func _physics_process(delta: float) -> void:
	_t += delta
	if _t >= duration:
		finished.emit()
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var k := clampf(_t / duration, 0.0, 1.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	FastDraw.disc(self, Vector2.ZERO, 10.0 * k, Color(color, 0.3))
	var spin := _t * 8.0
	draw_arc(Vector2.ZERO, 10.0, spin, spin + PI * 1.2, 12, Color(color, 0.9), 2.0)
	draw_arc(Vector2.ZERO, 10.0, spin + PI, spin + PI * 2.2, 12, Color(1, 1, 1, 0.6), 1.0)
	draw_set_transform(Vector2.ZERO)
