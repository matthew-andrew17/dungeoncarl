class_name Puff
extends Node2D
## Dust puff (dodge, spawns). Visual only.

const LIFETIME := 0.35

var color: Color = Color.WHITE
var _t: float = 0.0


func setup(p_position: Vector2, p_color: Color) -> Puff:
	position = p_position
	color = p_color
	return self


func _process(delta: float) -> void:
	_t += delta
	if _t >= LIFETIME:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var k := clampf(_t / LIFETIME, 0.0, 1.0)
	for i in 4:
		var offset := Vector2.from_angle(i * TAU / 4.0 + 0.4) * (3.0 + 8.0 * k)
		offset.y *= 0.5
		FastDraw.disc(self, offset, 3.0 * (1.0 - k) + 1.0, Color(color, 0.6 * (1.0 - k)))
