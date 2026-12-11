class_name ShopTerminal
extends Node2D
## The Green Room's concierge: a painted counter (PropSprite "concierge_desk") with the concierge, a
## System AI service unit (ActorSprite "concierge"), behind it, who waves when a contestant walks up.
## A contestant standing next to it presses Interact to open the shop (ShopMenu). Y-sorted with
## actors; doesn't block movement.

const USE_RADIUS := 22.0

## Opens the shop for a player (set by the run director).
var open_shop: Callable
var _prompt: WorldPrompt
var _near := false
var _t := 0.0
var _clerk: ActorSprite


func setup(p_position: Vector2) -> ShopTerminal:
	position = p_position
	return self


func _ready() -> void:
	add_to_group("shop_terminals")
	_prompt = WorldPrompt.new()
	_prompt.position = Vector2(0, -38)
	add_child(_prompt)
	_clerk = ActorSprite.create(&"concierge")
	if _clerk:
		# Behind the counter: drawn under it, a little up the screen.
		_clerk.show_behind_parent = true
		_clerk.position = Vector2(2, -5)
		_clerk.set_facing(Vector2(-0.4, 1.0))
		_clerk.play(&"idle")
		add_child(_clerk)


func _physics_process(delta: float) -> void:
	_t += delta
	_near = false
	for p in PlayerRegistry.get_alive_players():
		var pc := p as PlayerCharacter
		if pc and pc.global_position.distance_to(global_position) <= USE_RADIUS:
			_near = true
			if pc.input.interact_pressed and open_shop.is_valid() and get_tree().get_first_node_in_group("modal_prompt") == null:
				open_shop.call(pc)
	_prompt.text = "[%s] SHOP" % Keybinds.short_label(&"interact") if _near else "CONCIERGE"
	_prompt.color = Color(0.5, 1.0, 0.65) if _near else Color(0.5, 1.0, 0.65, 0.6)
	if _clerk:
		_clerk.play(&"windup" if _near else &"idle")
		_clerk.advance(delta, 0.5 if _near else 1.0)
	queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	FastDraw.disc(self, Vector2(0, 2), 14.0, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO)
	if SpriteMeta.PROPS.has(&"concierge_desk"):
		PropSprite.draw(self, &"concierge_desk", Vector2(0, 4))
		# The till's screen breathes.
		draw_rect(Rect2(-7, -11, 3, 1), Color(0.37, 0.94, 1.0, 0.35 + 0.3 * sin(_t * 3.0)))
		return
	draw_rect(Rect2(-6, -20, 12, 20), Color("3b4a5a"))
	draw_rect(Rect2(-6, -20, 12, 20), Color("1e2730"), false, 1.0)
	var glow := 0.7 + 0.3 * sin(_t * 3.0)
	draw_rect(Rect2(-4, -18, 8, 7), Color(0.35, 1.0, 0.55, glow))
	draw_rect(Rect2(-4, -8, 8, 2), Color("aab4bd"))