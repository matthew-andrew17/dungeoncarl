class_name ShopTerminal
extends Node2D
## The Green Room's concierge kiosk. A contestant standing next to it presses Interact to open the
## shop (ShopMenu). Y-sorted with actors; doesn't block movement.

const USE_RADIUS := 22.0

## Opens the shop for a player (set by the run director).
var open_shop: Callable
var _prompt: WorldPrompt
var _near := false
var _t := 0.0


func setup(p_position: Vector2) -> ShopTerminal:
	position = p_position
	return self


func _ready() -> void:
	add_to_group("shop_terminals")
	_prompt = WorldPrompt.new()
	_prompt.position = Vector2(0, -30)
	add_child(_prompt)


func _physics_process(delta: float) -> void:
	_t += delta
	_near = false
	for p in PlayerRegistry.get_alive_players():
		var pc := p as PlayerCharacter
		if pc and pc.global_position.distance_to(global_position) <= USE_RADIUS:
			_near = true
			if pc.input.interact_pressed and open_shop.is_valid() and get_tree().get_first_node_in_group("modal_prompt") == null:
				open_shop.call(pc)
	_prompt.text = "[%s / B] SHOP" % Keybinds.short_label(&"interact") if _near else "CONCIERGE"
	_prompt.color = Color(0.5, 1.0, 0.65) if _near else Color(0.5, 1.0, 0.65, 0.6)
	queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 9.0, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(-6, -20, 12, 20), Color("3b4a5a"))
	draw_rect(Rect2(-6, -20, 12, 20), Color("1e2730"), false, 1.0)
	var glow := 0.7 + 0.3 * sin(_t * 3.0)
	draw_rect(Rect2(-4, -18, 8, 7), Color(0.35, 1.0, 0.55, glow))
	draw_string(ThemeDB.fallback_font, Vector2(-3, -12), "$", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color("10301a"))
	draw_rect(Rect2(-4, -8, 8, 2), Color("aab4bd"))
