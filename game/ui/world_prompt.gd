class_name WorldPrompt
extends Node2D
## Outlined text anchored in the world but drawn above actors, walls and fog (interaction prompts,
## labels). Hidden while its anchor is outside the players' current vision, so it never reveals
## anything through the fog.

const Z := 20

var text := ""
var color := Color.WHITE
var font_size := 7


func _ready() -> void:
	z_as_relative = false
	z_index = Z


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if text == "":
		return
	var fog := get_tree().get_first_node_in_group("fog_of_war") as FogOfWar
	if fog and not fog.is_world_position_visible(global_position):
		return
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var pos := Vector2(-width * 0.5, 0.0)
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 3, Color(0, 0, 0, color.a))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
