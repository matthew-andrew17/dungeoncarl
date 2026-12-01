class_name VisionGrid
extends RefCounted
## Pure-logic per-cell visibility with explored memory (no scene access; unit tested).
## Shared primitive for the player's fog of war now and for enemy perception and stealth later.
##
## Distances are measured between cell centres in world space (the caller supplies them), so the
## vision radius can match on-screen attack ranges regardless of the isometric projection.

enum Mode { OFF, RADIUS, LINE_OF_SIGHT }
enum { UNSEEN = 0, EXPLORED = 1, VISIBLE = 2 }

var width: int
var height: int
var mode: Mode = Mode.RADIUS
## Per-cell state: UNSEEN, EXPLORED (seen before) or VISIBLE (seen right now).
var states: PackedByteArray
var _centers: PackedVector2Array
var _opaque: PackedByteArray


## centers[y * width + x] is the world position of each cell; opaque cells block sight in LINE_OF_SIGHT mode.
func _init(p_width: int, p_height: int, centers: PackedVector2Array, opaque: PackedByteArray) -> void:
	width = p_width
	height = p_height
	_centers = centers
	_opaque = opaque
	states = PackedByteArray()
	states.resize(width * height)


func index(cell: Vector2i) -> int:
	return cell.y * width + cell.x


func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < width and cell.y < height


func state(cell: Vector2i) -> int:
	return states[index(cell)] if in_bounds(cell) else UNSEEN


func is_visible(cell: Vector2i) -> bool:
	return mode == Mode.OFF or state(cell) == VISIBLE


func is_explored(cell: Vector2i) -> bool:
	return mode == Mode.OFF or state(cell) != UNSEEN


func is_opaque(cell: Vector2i) -> bool:
	return not in_bounds(cell) or _opaque[index(cell)] != 0


## Recomputes visibility for a set of viewers. viewer_cells[i] must be the cell containing
## viewer_positions[i]. Returns true if any cell changed state.
func update(viewer_positions: PackedVector2Array, viewer_cells: Array[Vector2i], radius: float) -> bool:
	var changed := false
	var radius_sq := radius * radius
	for y in height:
		for x in width:
			var i := y * width + x
			var old := states[i]
			var now := EXPLORED if old != UNSEEN else UNSEEN
			if mode == Mode.OFF:
				now = VISIBLE
			else:
				for v in viewer_positions.size():
					if _centers[i].distance_squared_to(viewer_positions[v]) > radius_sq:
						continue
					if mode == Mode.LINE_OF_SIGHT and not has_sight(viewer_cells[v], Vector2i(x, y)):
						continue
					now = VISIBLE
					break
			if now != old:
				states[i] = now
				changed = true
	return changed


## Grid line of sight (Bresenham). Opaque cells block whatever lies behind them but are visible themselves.
func has_sight(from: Vector2i, to: Vector2i) -> bool:
	var dx := absi(to.x - from.x)
	var dy := -absi(to.y - from.y)
	var sx := 1 if from.x < to.x else -1
	var sy := 1 if from.y < to.y else -1
	var err := dx + dy
	var c := from
	while c != to:
		if c != from and is_opaque(c):
			return false
		var e2 := 2 * err
		if e2 >= dy:
			err += dy
			c.x += sx
		if e2 <= dx:
			err += dx
			c.y += sy
	return true
