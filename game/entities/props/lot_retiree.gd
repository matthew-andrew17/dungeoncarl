class_name LotRetiree
extends Node2D
## A retired contestant standing in The Lot (M5): drawn as they finished their season (species, class
## collar and the gear they retired in, see ContestantLook.for_retiree) with their stars and a name tag.
## Walk up and they bark a line in their own voice; Interact for another. Facing drifts toward
## whoever is nearby. With wander(), they stroll about their spot while nobody is talking to them.
## Staff stand at their facility; when hired, moved or let go, walk_to sends them there round the walls.

const TALK_RADIUS := 30.0
const WALK_SPEED := 16.0
## Walking to a new post (just hired, moved or let go): brisk, round the walls.
const COMMUTE_SPEED := 42.0

var data: Dictionary = {}
var look: ContestantLook
var _sprite: ActorSprite
var _prompt: WorldPrompt
var _bark := 0
var _near := false
var _t := 0.0
var _home := Vector2.ZERO
var _wander := 0.0
var _target := Vector2.ZERO
var _wait := 0.0
var _steps := 0
var _walking := false
## The staffed facility they work at (&"" = looking for work); LotHub keeps it in step with the Profile.
var post: StringName = &""
## The spot they stroll about (read-only outside; walk_to moves it).
var home: Vector2:
	get:
		return _home
## Waypoints still to walk on the way to a new home.
var _path: PackedVector2Array = PackedVector2Array()


func setup(p_position: Vector2, p_data: Dictionary, bark_seed: int) -> LotRetiree:
	position = p_position
	data = p_data
	_bark = bark_seed
	look = ContestantLook.for_retiree(data, GameContent.item_bases())
	_home = p_position
	_target = p_position
	return self


## Strolls within radius px of where they were set up (pausing between legs).
func wander(radius: float) -> LotRetiree:
	_wander = radius
	_wait = 1.0 + float(_bark % 5) * 0.7
	return self


## Walks along path (world points, e.g. ArenaMap.find_path) to a new home, then strolls within radius.
func walk_to(path: PackedVector2Array, new_home: Vector2, radius: float) -> void:
	_path = path.duplicate()
	_path.append(new_home)
	_home = new_home
	_wander = radius
	_wait = 0.0
	_set_walking(true)


func is_commuting() -> bool:
	return not _path.is_empty()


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
	_stroll(delta)
	if _sprite:
		_sprite.advance(delta, 0.6 if _walking else 1.0)
	var name_tag := str(data.get("name", "A Retiree"))
	_prompt.text = "%s: \"%s\"" % [name_tag, MetaRules.bark(StringName(str(data.get("facility", ""))), _bark)] if _near else name_tag
	_prompt.color = Color(1.0, 0.9, 0.6) if _near else Color(1.0, 0.9, 0.6, 0.55)
	queue_redraw()


## Pick a spot near home (deterministic: hashed from the retiree and the leg), walk there, wait.
func _stroll(delta: float) -> void:
	if not _path.is_empty():
		_commute(delta)
		return
	if _wander <= 0.0:
		return
	if _near:
		_set_walking(false)
		return
	if not _walking:
		_wait -= delta
		if _wait > 0.0:
			return
		_steps += 1
		var h := absi(hash("%s:%d" % [data.get("name", ""), _steps]))
		var angle := float(h % 360) * TAU / 360.0
		var dist := _wander * (0.35 + float((h / 360) % 65) / 100.0)
		_target = _home + Vector2.from_angle(angle) * dist * Vector2(1.0, 0.5)
		_set_walking(true)
	var to := _target - position
	if to.length() <= WALK_SPEED * delta:
		position = _target
		_wait = 2.0 + float(absi(hash(_steps + _bark)) % 40) / 10.0
		_set_walking(false)
		return
	position += to.normalized() * WALK_SPEED * delta
	if _sprite:
		_sprite.set_facing(to.normalized())


func _commute(delta: float) -> void:
	_set_walking(true)
	var to := _path[0] - position
	var step := COMMUTE_SPEED * delta
	if to.length() <= step:
		position = _path[0]
		_path.remove_at(0)
		if _path.is_empty():
			_target = position
			_wait = 1.5
			_set_walking(false)
		return
	position += to.normalized() * step
	if _sprite:
		_sprite.set_facing(to.normalized())


func _set_walking(on: bool) -> void:
	if _walking == on:
		return
	_walking = on
	if _sprite:
		_sprite.play(&"run" if on else &"idle")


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
