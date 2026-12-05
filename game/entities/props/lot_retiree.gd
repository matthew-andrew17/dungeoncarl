class_name LotRetiree
extends Node2D
## A retired contestant standing in The Lot (M5): drawn as they finished their season (species, class
## collar and the gear they retired in, see ContestantLook.for_retiree) with their stars and a name tag.
## Walk up and they bark a line in their own voice; Interact for another. Facing drifts toward
## whoever is nearby.

const TALK_RADIUS := 30.0

var data: Dictionary = {}
var look: ContestantLook
var _sprite: ActorSprite
var _prompt: WorldPrompt
var _bark := 0
var _near := false
var _t := 0.0


func setup(p_position: Vector2, p_data: Dictionary, bark_seed: int) -> LotRetiree:
	position = p_position
	data = p_data
	_bark = bark_seed
	look = ContestantLook.for_retiree(data, GameContent.item_bases())
	return self


func _ready() -> void:
	add_to_group("lot_retirees")
	_sprite = ActorSprite.create(&"contestant")
	if _sprite:
		_sprite.set_look(look)
		_sprite.scale = Vector2(look.width, look.height)
		_sprite.set_facing(Vector2(-1 if _bark % 2 == 0 else 1, 0.6))
		_sprite.play(&"idle")
		# Retirees idle out of step with each other.
		_sprite.advance(float(_bark % 7) * 0.13)
		add_child(_sprite)
	_prompt = WorldPrompt.new()
	_prompt.position = Vector2(0, -34 * look.height)
	add_child(_prompt)


func _physics_process(delta: float) -> void:
	_t += delta
	var was_near := _near
	_near = false
	for p in PlayerRegistry.get_alive_players():
		var pc := p as PlayerCharacter
		if pc and pc.global_position.distance_to(global_position) <= TALK_RADIUS:
			_near = true
			if _sprite:
				_sprite.set_facing((pc.global_position - global_position).normalized() + Vector2(0, 0.3))
			if pc.input.interact_pressed and get_tree().get_first_node_in_group("modal_prompt") == null:
				_bark += 1
	if _near and not was_near:
		_bark += 1
	if _sprite:
		_sprite.advance(delta)
	var name_tag := str(data.get("name", "A Retiree"))
	_prompt.text = "%s: \"%s\"" % [name_tag, MetaRules.bark(StringName(str(data.get("facility", ""))), _bark)] if _near else name_tag
	_prompt.color = Color(1.0, 0.9, 0.6) if _near else Color(1.0, 0.9, 0.6, 0.55)
	queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 7.0, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO)
	# Stars over the head: how well the season went.
	var stars := int(data.get("stars", 1))
	var top := -30.0 * look.height
	for i in stars:
		_star(Vector2((i - (stars - 1) * 0.5) * 5.0, top), Color(1.0, 0.85, 0.3))


func _star(c: Vector2, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 10:
		var r := 2.2 if i % 2 == 0 else 0.9
		points.append(c + Vector2.from_angle(-PI / 2.0 + TAU * float(i) / 10.0) * r)
	draw_colored_polygon(points, color)
