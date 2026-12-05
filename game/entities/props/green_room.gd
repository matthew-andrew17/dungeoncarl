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
