class_name FloatingText
extends Node2D
## Rising, fading world text (level-ups, pickups, notices). Drawn above actors.

var text: String = ""
var color: Color = Color.WHITE
var font_size: int = 10
var lifetime: float = 1.0
var _t: float = 0.0


func setup(p_position: Vector2, p_text: String, p_color: Color, p_size: int = 10, p_lifetime: float = 1.0) -> FloatingText:
	position = p_position
	text = p_text
	color = p_color
	font_size = p_size
	lifetime = p_lifetime
	z_index = 7
	return self


func _process(delta: float) -> void:
	_t += delta
	position.y -= 22.0 * delta
	if _t >= lifetime:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var alpha := 1.0 - maxf(0.0, (_t - lifetime * 0.6) / (lifetime * 0.4))
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var pos := Vector2(-width * 0.5, 0)
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 3, Color(0, 0, 0, alpha))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(color, alpha))
