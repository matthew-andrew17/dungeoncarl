class_name BossGate
extends Node2D
## A portcullis in one corridor mouth of the boss arena (FloorPlan.boss_gates). Raised, it's just a
## frame; BossArena drops it when the fight starts (solid for everyone, projectiles too) and lifts it
## when the boss falls. It never blocks sight: the bars are there to be seen through.

const HEIGHT := 22.0
const BAR_STEP := 4.0
const DROP_SPEED := 7.0
const LIFT_SPEED := 2.0
const COLOR_BAR := Color("6b6f78")
const COLOR_BAR_DARK := Color("3a3d44")
const COLOR_FRAME := Color("2b2d33")
const COLOR_SEALED := Color(1.0, 0.35, 0.25, 0.85)

var cells: Array[Vector2i] = []
var map: ArenaMap
var closed := false
var _drop := 0.0
var _body: StaticBody2D
var _a := Vector2.ZERO
var _b := Vector2.ZERO


func setup(p_cells: Array, p_map: ArenaMap) -> BossGate:
	map = p_map
	var sum := Vector2.ZERO
	for c: Vector2i in p_cells:
		cells.append(c)
		sum += map.cell_to_world(c)
	position = sum / cells.size()
	name = "BossGate_%d_%d" % [cells[0].x, cells[0].y]
	# The gate spans the run of cells: half a cell past each end, along the run's grid axis.
	var axis := Vector2i(1, 0) if cells.size() < 2 or cells[0].y == cells[1].y else Vector2i(0, 1)
	var first := cells[0]
	var last := cells[0]
	for c in cells:
		if c.x + c.y < first.x + first.y:
			first = c
		if c.x + c.y > last.x + last.y:
			last = c
	var step := map.cell_to_world(axis) - map.cell_to_world(Vector2i.ZERO)
	_a = map.cell_to_world(first) - step * 0.5 - position
	_b = map.cell_to_world(last) + step * 0.5 - position
	return self


func _ready() -> void:
	add_to_group("boss_gates")
	_body = StaticBody2D.new()
	_body.collision_layer = 0
	_body.collision_mask = 0
	var hx := ArenaTiles.TILE_SIZE.x * 0.5
	var hy := ArenaTiles.TILE_SIZE.y * 0.5
	for c in cells:
		var p := map.cell_to_world(c) - position
		var poly := CollisionPolygon2D.new()
		poly.polygon = PackedVector2Array([p + Vector2(0, -hy), p + Vector2(hx, 0), p + Vector2(0, hy), p + Vector2(-hx, 0)])
		_body.add_child(poly)
	add_child(_body)
	set_physics_process(false)


## Drops (true) or lifts (false) the portcullis; solid at once, the bars catch up on screen.
func set_closed(value: bool) -> void:
	if closed == value:
		return
	closed = value
	_body.collision_layer = (Layers.WORLD | Layers.DOORS) if closed else 0
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	var goal := 1.0 if closed else 0.0
	_drop = move_toward(_drop, goal, delta * (DROP_SPEED if closed else LIFT_SPEED))
	queue_redraw()
	if _drop == goal:
		set_physics_process(false)


func _draw() -> void:
	var up := Vector2(0, -HEIGHT)
	# The frame: two posts and a lintel, always standing.
	draw_line(_a, _a + up, COLOR_FRAME, 3.0)
	draw_line(_b, _b + up, COLOR_FRAME, 3.0)
	draw_line(_a + up, _b + up, COLOR_FRAME, 3.0)
	if _drop <= 0.0:
		return
	var bottom := up * (1.0 - _drop)
	var length := _a.distance_to(_b)
	var count := maxi(2, int(length / BAR_STEP))
	for i in range(1, count):
		var p := _a.lerp(_b, float(i) / count)
		draw_line(p + up, p + bottom, COLOR_BAR if i % 2 == 0 else COLOR_BAR_DARK, 1.0)
	draw_line(_a + bottom, _b + bottom, COLOR_BAR, 2.0)
	draw_line(_a + up * 0.5 + bottom * 0.5, _b + up * 0.5 + bottom * 0.5, COLOR_BAR_DARK, 1.0)
	if closed:
		draw_line(_a + bottom, _b + bottom, COLOR_SEALED, 1.0)
