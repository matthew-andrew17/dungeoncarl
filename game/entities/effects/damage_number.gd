class_name DamageNumber
extends Node2D
## Floating damage number. Crits are bigger and yellow; damage to players is red. Super effective hits
## (Damage.TYPE_CHART) carry an orange "SUPER EFFECTIVE" tag; resisted ones a grey "resisted".

const LIFETIME := 0.7

var text: String = ""
var color: Color = Color.WHITE
var font_size: int = 10
var tag: String = ""
var tag_color: Color = Color.WHITE
var _t: float = 0.0
var _drift: float = 0.0


func setup(p_position: Vector2, amount: int, is_crit: bool, hurts_player: bool, effectiveness: float = 1.0) -> DamageNumber:
	position = p_position
	text = str(amount) + ("!" if is_crit else "")
	if hurts_player:
		color = Color(1.0, 0.3, 0.3)
	elif is_crit:
		color = Color(1.0, 0.9, 0.2)
	font_size = 14 if is_crit else 10
	if effectiveness > 1.0:
		tag = "SUPER EFFECTIVE"
		tag_color = Color(1.0, 0.55, 0.15)
		color = color.lerp(tag_color, 0.5) if not is_crit else color
		font_size += 2
	elif effectiveness < 1.0:
		tag = "resisted"
		tag_color = Color(0.62, 0.66, 0.72)
		color = color.lerp(tag_color, 0.6)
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
	if tag != "":
		var tag_size := 7
		var tw := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, tag_size).x
		var tp := Vector2(-tw * 0.5, -font_size + 1)
		draw_string_outline(font, tp, tag, HORIZONTAL_ALIGNMENT_LEFT, -1, tag_size, 3, Color(0, 0, 0, alpha))
		draw_string(font, tp, tag, HORIZONTAL_ALIGNMENT_LEFT, -1, tag_size, Color(tag_color, alpha))
