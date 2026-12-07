class_name GreenRoom
extends Node2D
## The floor's safe room (GAME_DESIGN §2): union rules mean no violence. Contestants inside can't
## attack or be hurt. Its doors (Door) keep enemies out and block sight; a pack that saw you go in
## waits at the door for a while, but can't tell which door you leave by. Holds the shop terminal,
## and the first visit each floor autosaves the run. Lives on the floor-decal layer, under actors.

const TINT := Color(0.25, 0.85, 0.45, 0.13)
const EDGE := Color(0.35, 1.0, 0.55, 0.45)

var rect: Rect2i
var map: ArenaMap
var _inside := {}
## The concierge's (or coach's) cell: a rug is laid round it (RUG cells each way). (-1, -1): no rug.
var rug_center := Vector2i(-1, -1)
const RUG := 2
var _sign: WorldPrompt


func setup(p_rect: Rect2i, p_map: ArenaMap) -> GreenRoom:
	rect = p_rect
	map = p_map
	return self


func _ready() -> void:
	add_to_group("safe_zones")
	_sign = WorldPrompt.new()
	_sign.text = "GREEN ROOM - UNION RULES: NO VIOLENCE"
	_sign.color = Color(0.5, 1.0, 0.65)
	_sign.position = map.cell_to_world(rect.position) + Vector2(0, -12)
	add_child(_sign)


static func is_safe(tree: SceneTree, world_position: Vector2) -> bool:
	for node in tree.get_nodes_in_group("safe_zones"):
		if (node as GreenRoom).contains_point(world_position):
			return true
	return false


func contains_point(world_position: Vector2) -> bool:
	return rect.has_point(map.world_to_cell(world_position))


func center() -> Vector2:
	return map.cell_to_world(rect.get_center())


func _physics_process(_delta: float) -> void:
	for p in PlayerRegistry.get_alive_players():
		var inside := contains_point(p.global_position)
		if inside and not _inside.has(p):
			EventBus.green_room_entered.emit(p)
		if inside:
			_inside[p] = true
		else:
			_inside.erase(p)


func _draw() -> void:
	_draw_zone(TINT, EDGE)
	_draw_rug(Color(0.55, 0.1, 0.14, 0.85), Color(0.83, 0.66, 0.25, 0.9), false)


## Tinted floor diamonds and an outline round the room.
func _draw_zone(tint: Color, edge: Color) -> void:
	var half := Vector2(ArenaTiles.TILE_SIZE) * 0.5
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var cell := Vector2i(x, y)
			if not map.layout.is_walkable(cell):
				continue
			var c := map.cell_to_world(cell) - global_position
			var diamond := PackedVector2Array([c + Vector2(0, -half.y), c + Vector2(half.x, 0), c + Vector2(0, half.y), c + Vector2(-half.x, 0)])
			draw_colored_polygon(diamond, tint)
	var corners := PackedVector2Array([
		map.cell_to_world(rect.position) + Vector2(0, -half.y),
		map.cell_to_world(Vector2i(rect.end.x - 1, rect.position.y)) + Vector2(half.x, 0),
		map.cell_to_world(rect.end - Vector2i.ONE) + Vector2(0, half.y),
		map.cell_to_world(Vector2i(rect.position.x, rect.end.y - 1)) + Vector2(-half.x, 0),
	])
	corners.append(corners[0])
	for i in corners.size():
		corners[i] -= global_position
	draw_polyline(corners, edge, 1.0)


## A rug round rug_center: the Green Room's red carpet with a gold border, the Guild Hall's blue
## sparring mat (`mat`: white boundary and a centre circle instead).
func _draw_rug(fill: Color, trim: Color, mat: bool) -> void:
	if rug_center.x < 0:
		return
	var half := Vector2(ArenaTiles.TILE_SIZE) * 0.5
	for y in range(rug_center.y - RUG, rug_center.y + RUG + 1):
		for x in range(rug_center.x - RUG, rug_center.x + RUG + 1):
			var cell := Vector2i(x, y)
			if not map.layout.is_walkable(cell) or not rect.has_point(cell):
				continue
			var c := map.cell_to_world(cell) - global_position
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -half.y), c + Vector2(half.x, 0), c + Vector2(0, half.y),
				c + Vector2(-half.x, 0)]), fill)
	var a := map.cell_to_world(rug_center - Vector2i(RUG, RUG)) - global_position
	var b := map.cell_to_world(rug_center + Vector2i(RUG, -RUG)) - global_position
	var c2 := map.cell_to_world(rug_center + Vector2i(RUG, RUG)) - global_position
	var d := map.cell_to_world(rug_center + Vector2i(-RUG, RUG)) - global_position
	var outer := PackedVector2Array([a + Vector2(0, -half.y), b + Vector2(half.x, 0), c2 + Vector2(0, half.y), d + Vector2(-half.x, 0)])
	var mid := (outer[0] + outer[2]) * 0.5
	var inner := PackedVector2Array()
	for p in outer:
		inner.append(mid + (p - mid) * 0.86)
	outer.append(outer[0])
	inner.append(inner[0])
	draw_polyline(outer, trim, 2.0)
	draw_polyline(inner, Color(trim, trim.a * 0.6), 1.0)
	if mat:
		draw_set_transform(mid, 0.0, Vector2(1.0, 0.5))
		draw_arc(Vector2.ZERO, half.x * 1.3, 0.0, TAU, 32, trim, 1.5)
		draw_set_transform(Vector2.ZERO)
