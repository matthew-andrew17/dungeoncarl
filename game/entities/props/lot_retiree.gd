class_name LotRetiree
extends Node2D
## A retired contestant standing in The Lot (M5): a small figure in their species' colours with a
## name tag. Walk up and they bark a line in their own voice; Interact for another.

const TALK_RADIUS := 30.0
const BODY_COLORS := {&"human": Color("d9a066"), &"goblin": Color("7fb069"), &"hill_dwarf": Color("c0846a")}

var data: Dictionary = {}
var _prompt: WorldPrompt
var _bark := 0
var _near := false
var _t := 0.0


func setup(p_position: Vector2, p_data: Dictionary, bark_seed: int) -> LotRetiree:
	position = p_position
	data = p_data
	_bark = bark_seed
	return self


func _ready() -> void:
	add_to_group("lot_retirees")
	_prompt = WorldPrompt.new()
	_prompt.position = Vector2(0, -26)
	add_child(_prompt)


func _physics_process(delta: float) -> void:
	_t += delta
	var was_near := _near
	_near = false
	for p in PlayerRegistry.get_alive_players():
		var pc := p as PlayerCharacter
		if pc and pc.global_position.distance_to(global_position) <= TALK_RADIUS:
			_near = true
			if pc.input.interact_pressed and get_tree().get_first_node_in_group("modal_prompt") == null:
				_bark += 1
	if _near and not was_near:
		_bark += 1
	var name_tag := str(data.get("name", "A Retiree"))
	_prompt.text = "%s: \"%s\"" % [name_tag, MetaRules.bark(StringName(str(data.get("facility", ""))), _bark)] if _near else name_tag
	_prompt.color = Color(1.0, 0.9, 0.6) if _near else Color(1.0, 0.9, 0.6, 0.55)
	queue_redraw()


func _draw() -> void:
	var bob := sin(_t * 2.0 + position.x) * 0.6
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 6.0, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO)
	var skin: Color = BODY_COLORS.get(StringName(str(data.get("race", "human"))), BODY_COLORS[&"human"])
	var klass := GameContent.get_class_def(StringName(str(data.get("class", ""))))
	var outfit := klass.accent.darkened(0.2) if klass else Color("5a6b8c")
	draw_rect(Rect2(-4, -12 + bob, 8, 10), outfit)
	draw_circle(Vector2(0, -15 + bob), 3.5, skin)
	for i in int(data.get("stars", 1)):
		draw_circle(Vector2(-4 + i * 4, -21 + bob), 1.2, Color(1.0, 0.85, 0.3))
