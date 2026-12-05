class_name LotKiosk
extends Node2D
## A booth in The Lot (M5): a little lit sign with a glyph. A contestant next to it presses Interact
## to open its LotMenu. Y-sorted with actors; doesn't block movement.

const USE_RADIUS := 24.0

var label := ""
var glyph := "?"
var color := Color(0.5, 1.0, 0.65)
## Opens the menu for a player (set by LotHub).
var open: Callable
var _prompt: WorldPrompt
var _t := 0.0


func setup(p_position: Vector2, p_label: String, p_glyph: String, p_color: Color, p_open: Callable) -> LotKiosk:
	position = p_position
	label = p_label
	glyph = p_glyph
	color = p_color
	open = p_open
	return self


func _ready() -> void:
	add_to_group("lot_kiosks")
	_prompt = WorldPrompt.new()
	_prompt.position = Vector2(0, -32)
	add_child(_prompt)


func is_near(pc: PlayerCharacter) -> bool:
	return pc.global_position.distance_to(global_position) <= USE_RADIUS


func _physics_process(delta: float) -> void:
	_t += delta
	var near := false
	for p in PlayerRegistry.get_alive_players():
		var pc := p as PlayerCharacter
		if pc and is_near(pc):
			near = true
			if pc.input.interact_pressed and open.is_valid() and get_tree().get_first_node_in_group("modal_prompt") == null:
				open.call(pc)
	_prompt.text = "[%s] %s" % [Keybinds.short_label(&"interact"), label.to_upper()] if near else label.to_upper()
	_prompt.color = color if near else Color(color, 0.6)
	queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 11.0, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(-8, -22, 16, 22), color.darkened(0.6))
	draw_rect(Rect2(-8, -22, 16, 22), color.darkened(0.8), false, 1.0)
	var glow := 0.7 + 0.3 * sin(_t * 2.5 + position.x)
	draw_rect(Rect2(-6, -20, 12, 9), Color(color, glow))
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x
	draw_string(font, Vector2(-w * 0.5, -13), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, color.darkened(0.85))
	draw_rect(Rect2(-6, -8, 12, 2), Color("aab4bd"))
