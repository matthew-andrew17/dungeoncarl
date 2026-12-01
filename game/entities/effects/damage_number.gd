class_name DamageNumber
extends Node2D
## Floating damage number. Crits are bigger and yellow; damage to players is red.

const LIFETIME := 0.7

var text: String = ""
var color: Color = Color.WHITE
var font_size: int = 10
var _t: float = 0.0
var _drift: float = 0.0


func setup(p_position: Vector2, amount: int, is_crit: bool, hurts_player: bool) -> DamageNumber:
	position = p_position
	text = str(amount) + ("!" if is_crit else "")
	if hurts_player:
		color = Color(1.0, 0.3, 0.3)
	elif is_crit:
		color = Color(1.0, 0.9, 0.2)
	font_size = 14 if is_crit else 10
	_drift = randf_range(-8.0, 8.0)
	return self


func _process(delta: float) -> void:
	_t += delta
	position += Vector2(_drift, -30.0) * delta
	if _t >= LIFETIME:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var alpha := 1.0 - maxf(0.0, (_t - LIFETIME * 0.5) / (LIFETIME * 0.5))
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var pos := Vector2(-width * 0.5, 0)
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 3, Color(0, 0, 0, alpha))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(color, alpha))
