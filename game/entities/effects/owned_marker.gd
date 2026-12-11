class_name OwnedMarker
extends Node2D
## A faint outline drawn above the fog for things the contestants placed (traps, remote charges),
## so their owner always knows where they are even out of sight. Enemies don't get one: the System
## AI tells you where your own toys are, not theirs.

const Z := 6

var radius: float = 6.0
var color: Color = Color.WHITE
var _t: float = 0.0


func setup(p_radius: float, p_color: Color) -> OwnedMarker:
	radius = p_radius
	color = p_color
	return self


func _ready() -> void:
	z_as_relative = false
	z_index = Z


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var alpha := 0.35 + 0.15 * sin(_t * 3.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.55))
	var segments := 8
	for i in segments:
		var a := TAU * i / segments + _t * 0.6
		draw_arc(Vector2.ZERO, radius, a, a + TAU / segments * 0.55, 4, Color(color, alpha), 1.0)
	draw_set_transform(Vector2.ZERO)
	FastDraw.disc(self, Vector2.ZERO, 1.0, Color(color, alpha + 0.2))
