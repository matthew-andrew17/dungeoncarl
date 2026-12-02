class_name ArenaLayout
extends RefCounted
## Pure-logic grid layout parsed from ASCII rows (unit tested; no scene access).
## Legend: '#' wall, 'O' pillar, '~' pit, '.' floor, 'P' player spawn, ' ' void,
## '+' door (walkable for players, opaque while closed, a barrier to enemies),
## '%' cracked wall (a wall until smashed; hides a secret room).

const WALL := "#"
const PILLAR := "O"
const PIT := "~"
const FLOOR := "."
const SPAWN := "P"
const VOID := " "
const DOOR := "+"
const SECRET := "%"

var rows: PackedStringArray
var width: int = 0
var height: int = 0
var spawn_cells: Array[Vector2i] = []
var door_cells: Array[Vector2i] = []
var astar := AStarGrid2D.new()
var _walkable: Array[Vector2i] = []


func _init(p_rows: PackedStringArray) -> void:
	rows = p_rows
	height = rows.size()
	for row in rows:
		width = maxi(width, row.length())
	astar.region = Rect2i(0, 0, width, height)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	for y in height:
		for x in width:
			var cell := Vector2i(x, y)
			var ch := cell_char(cell)
			if ch == SPAWN:
				spawn_cells.append(cell)
			elif ch == DOOR:
				door_cells.append(cell)
			if is_walkable(cell):
				_walkable.append(cell)
			else:
				astar.set_point_solid(cell, true)


func cell_char(cell: Vector2i) -> String:
	if cell.y < 0 or cell.y >= height or cell.x < 0 or cell.x >= rows[cell.y].length():
		return VOID
	return rows[cell.y][cell.x]


func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < width and cell.y < height


func is_walkable(cell: Vector2i) -> bool:
	var ch := cell_char(cell)
	return ch == FLOOR or ch == SPAWN or ch == DOOR


func is_wall(cell: Vector2i) -> bool:
	var ch := cell_char(cell)
	return ch == WALL or ch == PILLAR or ch == SECRET


func is_door(cell: Vector2i) -> bool:
	return cell_char(cell) == DOOR


func is_secret(cell: Vector2i) -> bool:
	return cell_char(cell) == SECRET


## Walkable now, or once a cracked wall is smashed (used for reachability checks).
func is_passable(cell: Vector2i) -> bool:
	return is_walkable(cell) or is_secret(cell)


## Turns a cracked wall into floor (it was smashed).
func open_cell(cell: Vector2i) -> void:
	if not is_secret(cell):
		return
	var row := rows[cell.y]
	rows[cell.y] = row.substr(0, cell.x) + FLOOR + row.substr(cell.x + 1)
	astar.set_point_solid(cell, false)
	_walkable.append(cell)


func is_pit(cell: Vector2i) -> bool:
	return cell_char(cell) == PIT


## Camera-facing walls are drawn low so they don't hide the action: a '#' with open floor behind it
## (towards the top of the screen) and none in front of it. Pillars and free-standing walls stay tall.
func is_front_edge(cell: Vector2i) -> bool:
	if cell_char(cell) != WALL and cell_char(cell) != SECRET:
		return false
	var behind := _is_open(cell + Vector2i(-1, 0)) or _is_open(cell + Vector2i(0, -1)) or _is_open(cell + Vector2i(-1, -1))
	var ahead := _is_open(cell + Vector2i(1, 0)) or _is_open(cell + Vector2i(0, 1)) or _is_open(cell + Vector2i(1, 1))
	return behind and not ahead


func _is_open(cell: Vector2i) -> bool:
	return is_walkable(cell) or is_pit(cell)


func walkable_cells() -> Array[Vector2i]:
	return _walkable


func nearest_walkable(cell: Vector2i, max_radius: int = 4) -> Vector2i:
	if is_walkable(cell):
		return cell
	for r in range(1, max_radius + 1):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var c := cell + Vector2i(dx, dy)
				if is_walkable(c):
					return c
	return cell


func find_cell_path(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var start := nearest_walkable(from)
	var goal := nearest_walkable(to)
	if not is_walkable(start) or not is_walkable(goal):
		return []
	return astar.get_id_path(start, goal, true)


## Cells reachable from a start cell using edge-adjacent steps (flood fill).
func reachable_from(start: Vector2i) -> Dictionary:
	var seen := {start: true}
	var frontier: Array[Vector2i] = [start]
	while not frontier.is_empty():
		var c: Vector2i = frontier.pop_back()
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := c + d
			if is_passable(n) and not seen.has(n):
				seen[n] = true
				frontier.append(n)
	return seen


## Returns a list of problems; empty means the layout is valid.
func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	for i in rows.size():
		if rows[i].length() != width:
			errors.append("Row %d has length %d, expected %d" % [i, rows[i].length(), width])
	if spawn_cells.is_empty():
		errors.append("No player spawn ('P')")
		return errors
	var reachable := reachable_from(spawn_cells[0])
	for cell in _walkable:
		if not reachable.has(cell):
			errors.append("Cell %s is unreachable from spawn" % cell)
	return errors
