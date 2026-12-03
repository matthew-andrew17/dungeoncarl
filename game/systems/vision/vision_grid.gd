class_name VisionGrid
extends RefCounted
## Pure-logic per-cell visibility with explored memory (no scene access; unit tested).
## Shared primitive for the player's fog of war now and for enemy perception and stealth later.
##
## Distances are measured between cell centres in world space (the caller supplies them), so the
## vision radius can match on-screen attack ranges regardless of the isometric projection.

## HYBRID: line of sight out to the vision radius, plus everything within near_radius regardless of
## walls (peripheral awareness, so corridors and corners feel less claustrophobic).
enum Mode { OFF, RADIUS, LINE_OF_SIGHT, HYBRID }
enum { UNSEEN = 0, EXPLORED = 1, VISIBLE = 2 }
## Shadowcasting octant transforms [xx, xy, yx, yy].
const OCTANTS := [[1, 0, 0, 1], [0, 1, 1, 0], [0, -1, 1, 0], [-1, 0, 0, 1],
	[-1, 0, 0, -1], [0, -1, -1, 0], [0, 1, -1, 0], [1, 0, 0, -1]]

var width: int
var height: int
var mode: Mode = Mode.RADIUS
## World-space radius seen through walls in HYBRID mode.
var near_radius: float = 0.0
## Per-cell state: UNSEEN, EXPLORED (seen before) or VISIBLE (seen right now).
var states: PackedByteArray
## Cell indices whose state changed in the last update (lets the fog fade only those).
var last_changed := PackedInt32Array()
var _centers: PackedVector2Array
var _opaque: PackedByteArray
## Indices that were VISIBLE after the last update (so they can be demoted cheaply).
var _visible := PackedInt32Array()
## Sealed cells (hidden rooms) are never visible, whatever the mode or radius, until unsealed.
var _sealed := PackedByteArray()
var _sealed_count := 0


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


## Doors open and close, cracked walls get smashed. Takes effect on the next update().
func set_opaque(cell: Vector2i, opaque: bool) -> void:
	if in_bounds(cell):
		_opaque[index(cell)] = 1 if opaque else 0


func set_sealed(cell: Vector2i, sealed: bool) -> void:
	if not in_bounds(cell):
		return
	if _sealed.is_empty():
		_sealed.resize(width * height)
	var i := index(cell)
	if (_sealed[i] != 0) != sealed:
		_sealed[i] = 1 if sealed else 0
		_sealed_count += 1 if sealed else -1


func is_sealed(cell: Vector2i) -> bool:
	return in_bounds(cell) and not _sealed.is_empty() and _sealed[index(cell)] != 0


## Explored memory for run saves: 1 for every cell seen at least once, else 0.
func explored_mask() -> PackedByteArray:
	var mask := PackedByteArray()
	mask.resize(states.size())
	for i in states.size():
		mask[i] = 1 if states[i] != UNSEEN else 0
	return mask


## Restores explored memory from explored_mask() (a mask of the wrong size is ignored).
func restore_explored(mask: PackedByteArray) -> bool:
	if mask.size() != states.size():
		return false
	for i in states.size():
		if mask[i] != 0 and states[i] == UNSEEN:
			states[i] = EXPLORED
	return true


## Recomputes visibility for a set of viewers. viewer_cells[i] must be the cell containing
## viewer_positions[i]. max_cells (> 0) bounds the scan to that many cells around each viewer,
## which keeps big floors cheap; 0 scans the whole grid. Returns true if any cell changed state
## (the changed indices are in last_changed). radii (optional) overrides the radius per viewer.
## Line of sight uses recursive shadowcasting: each lit cell is visited once per octant, instead of
## tracing a line to every cell. Opaque cells are visible themselves and shadow what lies behind.
func update(viewer_positions: PackedVector2Array, viewer_cells: Array[Vector2i], radius: float, max_cells: int = 0,
		radii: PackedFloat32Array = PackedFloat32Array()) -> bool:
	var now_visible := {}
	if mode == Mode.OFF:
		for i in states.size():
			now_visible[i] = true
	else:
		var reach := max_cells if max_cells > 0 else maxi(width, height)
		for v in viewer_positions.size():
			var vc := viewer_cells[v]
			var vp := viewer_positions[v]
			var r := radii[v] if v < radii.size() else radius
			var radius_sq := r * r
			if mode == Mode.LINE_OF_SIGHT or mode == Mode.HYBRID:
				if in_bounds(vc):
					now_visible[index(vc)] = true
				for oct in 8:
					_cast(now_visible, vc, vp, radius_sq, reach, 1, 1.0, 0.0, OCTANTS[oct])
				if mode == Mode.HYBRID and near_radius > 0.0:
					_scan_radius(now_visible, vc, vp, minf(near_radius, r), reach)
				continue
			_scan_radius(now_visible, vc, vp, r, reach)
	if _sealed_count > 0 and mode != Mode.OFF:
		for i: int in now_visible.keys():
			if _sealed[i] != 0:
				now_visible.erase(i)
	last_changed = PackedInt32Array()
	for i in _visible:
		if not now_visible.has(i):
			states[i] = EXPLORED
			last_changed.append(i)
	for i: int in now_visible:
		if states[i] != VISIBLE:
			states[i] = VISIBLE
			last_changed.append(i)
	_visible = PackedInt32Array(now_visible.keys())
	return not last_changed.is_empty()


func _scan_radius(out: Dictionary, vc: Vector2i, vp: Vector2, r: float, reach: int) -> void:
	var r_sq := r * r
	for y in range(maxi(0, vc.y - reach), mini(height - 1, vc.y + reach) + 1):
		for x in range(maxi(0, vc.x - reach), mini(width - 1, vc.x + reach) + 1):
			var i := y * width + x
			if _centers[i].distance_squared_to(vp) <= r_sq:
				out[i] = true


## One octant of recursive shadowcasting. Slopes run from start (1.0) down to end (0.0);
## o = [xx, xy, yx, yy] maps octant-local (dx, dy) to grid offsets.
func _cast(out: Dictionary, vc: Vector2i, vp: Vector2, radius_sq: float, reach: int, row: int,
		start: float, end: float, o: Array) -> void:
	if start < end:
		return
	var next_start := start
	for i in range(row, reach + 1):
		var blocked := false
		var dy := -i
		for dx in range(-i, 1):
			var l_slope := (dx - 0.5) / (dy + 0.5)
			var r_slope := (dx + 0.5) / (dy - 0.5)
			if start < r_slope:
				continue
			if end > l_slope:
				break
			var cell := Vector2i(vc.x + dx * o[0] + dy * o[1], vc.y + dx * o[2] + dy * o[3])
			var opaque := is_opaque(cell)
			if in_bounds(cell):
				var idx := index(cell)
				if _centers[idx].distance_squared_to(vp) <= radius_sq:
					out[idx] = true
			if blocked:
				if opaque:
					next_start = r_slope
				else:
					blocked = false
					start = next_start
			elif opaque and i < reach:
				blocked = true
				_cast(out, vc, vp, radius_sq, reach, i + 1, start, l_slope, o)
				next_start = r_slope
		if blocked:
			break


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
