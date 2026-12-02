class_name Door
extends Node2D
## Green Room door: one per corridor mouth (one or more '+' cells). Contestants walk straight
## through (it swings open while one is near); enemies can't pass it at all. A closed door blocks
## sight both ways, so a pack sees you go in but not which door you leave by.

const OPEN_DISTANCE := 26.0
const CLOSE_DELAY := 0.35
const HEIGHT := 14.0
const COLOR_TOP := Color("4d7a5c")
const COLOR_LEFT := Color("2f5040")
const COLOR_RIGHT := Color("243e31")

var cells: Array[Vector2i] = []
var map: ArenaMap
var is_open := false
var _body: StaticBody2D
var _close_timer := 0.0
var _swing := 0.0


func setup(p_cells: Array, p_map: ArenaMap) -> Door:
	map = p_map
	var sum := Vector2.ZERO
	for c: Vector2i in p_cells:
		cells.append(c)
		sum += map.cell_to_world(c)
	position = sum / cells.size()
	name = "Door_%d_%d" % [cells[0].x, cells[0].y]
	return self


func _ready() -> void:
	add_to_group("doors")
	_body = StaticBody2D.new()
	_body.collision_layer = Layers.DOORS | Layers.SIGHT
	_body.collision_mask = 0
	var hx := ArenaTiles.TILE_SIZE.x * 0.5
	var hy := ArenaTiles.TILE_SIZE.y * 0.5
	for c in cells:
		var p := map.cell_to_world(c) - position
		var poly := CollisionPolygon2D.new()
		poly.polygon = PackedVector2Array([p + Vector2(0, -hy), p + Vector2(hx, 0), p + Vector2(0, hy), p + Vector2(-hx, 0)])
		_body.add_child(poly)
	add_child(_body)
	_apply(false)


## True if a world point is in (or right next to) the doorway.
func is_near(point: Vector2, distance: float = OPEN_DISTANCE) -> bool:
	for c in cells:
		var d := point - map.cell_to_world(c)
		if Vector2(d.x, d.y * 2.0).length() <= distance:
			return true
	return false


func _physics_process(delta: float) -> void:
	var someone_near := false
	for p in PlayerRegistry.get_alive_players():
		if is_near(p.global_position):
			someone_near = true
			break
	if someone_near:
		_close_timer = CLOSE_DELAY
		if not is_open:
			_apply(true)
	elif is_open:
		_close_timer -= delta
		if _close_timer <= 0.0:
			_apply(false)
	var goal := 1.0 if is_open else 0.0
	if _swing != goal:
		_swing = move_toward(_swing, goal, delta * 8.0)
		queue_redraw()


func _apply(open: bool) -> void:
	is_open = open
	_body.collision_layer = Layers.DOORS | (0 if open else Layers.SIGHT)
	var fog := get_tree().get_first_node_in_group("fog_of_war") as FogOfWar
	if fog:
		for c in cells:
			fog.set_cell_opaque(c, not open)
	queue_redraw()


func _draw() -> void:
	var hx := ArenaTiles.TILE_SIZE.x * 0.5
	var hy := ArenaTiles.TILE_SIZE.y * 0.5
	# Closed: a squat green "STAFF ONLY" slab per cell. Open: it sinks into the floor (a hatch-style
	# door, so it never needs a hinge direction in the iso grid), leaving a lit threshold.
	var h := HEIGHT * (1.0 - _swing)
	for c in cells:
		var p := map.cell_to_world(c) - position
		var n := p + Vector2(0, -hy * 0.7)
		var e := p + Vector2(hx * 0.7, 0)
		var s := p + Vector2(0, hy * 0.7)
		var w := p + Vector2(-hx * 0.7, 0)
		if h < 1.0:
			draw_polyline(PackedVector2Array([n, e, s, w, n]), Color(0.45, 1.0, 0.6, 0.55), 1.0)
			continue
		var up := Vector2(0, -h)
		draw_colored_polygon(PackedVector2Array([w, s, s + up, w + up]), COLOR_LEFT)
		draw_colored_polygon(PackedVector2Array([s, e, e + up, s + up]), COLOR_RIGHT)
		draw_colored_polygon(PackedVector2Array([n + up, e + up, s + up, w + up]), COLOR_TOP)
		draw_line(w + up * 0.5, s + up * 0.5, Color(0.9, 0.85, 0.3, 0.8), 1.0)
		draw_line(s + up * 0.5, e + up * 0.5, Color(0.9, 0.85, 0.3, 0.6), 1.0)
