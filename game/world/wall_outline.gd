class_name WallOutline
extends RefCounted
## Free-form wall outlines from the cell grid (pure logic, unit tested).
##
## The grid stays the truth for pathfinding, fog and the minimap; this turns its staircase edges into
## the shape players see and collide with. Coordinates are grid units with cell centres on integers,
## so cell (x, y) covers [x - 0.5, x + 0.5] x [y - 0.5, y + 0.5].
##
## 1. trace: closed loops along every edge between an open cell and a closed one, open ground on the
##    right (in y-down grid space), so open regions' outer loops have positive area and pillars' loops
##    negative. Cells that only touch diagonally stay apart.
## 2. smooth: staircases (short runs that turn one way then the other) become straight lines through
##    their edge midpoints, so 1:1, 1:2, 2:1, 1:3... steps read as slopes at their own angle; every
##    remaining corner is rounded with a quadratic curve whose size varies per corner. Pinned cells
##    (doors, cracked walls, partitions) keep square corners.
## 3. check: every cell next to the outline must keep its side, with a margin, or its corners are
##    pinned and the loop is smoothed again, so walkable cell centres (and the paths between them)
##    always stay clear and walls never vanish.

## Longest run that still counts as one step of a staircase.
const RISER_MAX := 3
## Corner rounding: distance from the corner along each edge, in cells (varied per corner), and at
## most this fraction of either edge.
const ROUND_MIN := 0.4
const ROUND_MAX := 1.0
const ROUND_EDGE_SHARE := 0.45
## How far an open cell's centre must stay from the outline, and a closed cell's.
const OPEN_MARGIN := 0.15
const SOLID_MARGIN := 0.12
const MAX_PASSES := 4
## Cells per side of the blocks loops are cut into for solid_piece.
const BLOCK := 6

var width := 0
var height := 0
## Smoothed loops (grid units), open ground on the right.
var loops: Array[PackedVector2Array] = []
## Signed area of each loop: > 0 is the outline of an open region, < 0 a solid island in one.
var areas: PackedFloat32Array = PackedFloat32Array()

var _open_grid := PackedByteArray()
var _pin_grid := PackedByteArray()
## Vector2i cell -> Array of Vector2i(loop, segment) whose bounding box touches the cell.
var _buckets := {}
## Vector3i(loop, block x, block y) -> the loop's inside clipped to that block (solid_piece).
var _parts := {}


## open(cell) -> bool says what is open ground; pinned(cell) -> bool which cells keep square corners.
## salt varies the corner sizes between floors.
func _init(p_width: int, p_height: int, open: Callable, pinned: Callable = Callable(), salt: int = 0) -> void:
	width = p_width
	height = p_height
	_open_grid = _sample(width, height, open)
	_pin_grid = _sample(width, height, pinned) if pinned.is_valid() else PackedByteArray()
	for raw in _trace_grid(width, height, _open_grid):
		var loop := _smooth_checked(raw, salt)
		loops.append(loop)
		areas.append(signed_area(loop))
	_index()


## Raw loops of cell corners (Vector2i corner (i, j) is the point (i - 0.5, j - 0.5)).
static func trace(w: int, h: int, open: Callable) -> Array[PackedVector2Array]:
	return _trace_grid(w, h, _sample(w, h, open))


## A predicate over the grid as bytes, with a one-cell border of 0 all round.
static func _sample(w: int, h: int, pred: Callable) -> PackedByteArray:
	var g := PackedByteArray()
	g.resize((w + 2) * (h + 2))
	for y in h:
		for x in w:
			if bool(pred.call(Vector2i(x, y))):
				g[(y + 1) * (w + 2) + x + 1] = 1
	return g


func _is_open_cell(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < width and c.y < height and _open_grid[(c.y + 1) * (width + 2) + c.x + 1] == 1


func _is_pinned_cell(c: Vector2i) -> bool:
	return not _pin_grid.is_empty() and c.x >= 0 and c.y >= 0 and c.x < width and c.y < height \
		and _pin_grid[(c.y + 1) * (width + 2) + c.x + 1] == 1


static func _trace_grid(w: int, h: int, g: PackedByteArray) -> Array[PackedVector2Array]:
	var stride := w + 2
	var out := {}  # Vector2i corner -> Array[Vector2i] corners it leads to
	for y in h:
		for x in w:
			var i := (y + 1) * stride + x + 1
			if g[i] == 0:
				continue
			var edges: Array[Vector2i] = []
			if g[i - stride] == 0:
				edges.append_array([Vector2i(x, y), Vector2i(x + 1, y)])
			if g[i + 1] == 0:
				edges.append_array([Vector2i(x + 1, y), Vector2i(x + 1, y + 1)])
			if g[i + stride] == 0:
				edges.append_array([Vector2i(x + 1, y + 1), Vector2i(x, y + 1)])
			if g[i - 1] == 0:
				edges.append_array([Vector2i(x, y + 1), Vector2i(x, y)])
			for k in range(0, edges.size(), 2):
				if not out.has(edges[k]):
					out[edges[k]] = []
				(out[edges[k]] as Array).append(edges[k + 1])
	var result: Array[PackedVector2Array] = []
	var starts := out.keys()
	starts.sort()
	for s: Vector2i in starts:
		while not (out[s] as Array).is_empty():
			var loop := PackedVector2Array()
			var prev := s
			var cur: Vector2i = (out[s] as Array).pop_back()
			loop.append(Vector2(s))
			var guard := 0
			while cur != s and guard < 1000000:
				guard += 1
				loop.append(Vector2(cur))
				var nexts: Array = out[cur]
				var pick := 0
				if nexts.size() > 1:
					# Two ways on at a corner: turn right (around this open cell) so regions that only touch
					# diagonally stay apart.
					var d := cur - prev
					var right := Vector2i(-d.y, d.x)
					for i in nexts.size():
						if (nexts[i] as Vector2i) - cur == right:
							pick = i
				var nxt: Vector2i = nexts[pick]
				nexts.remove_at(pick)
				prev = cur
				cur = nxt
			result.append(loop)
	# Corner indices -> grid points.
	for loop in result:
		for i in loop.size():
			loop[i] -= Vector2(0.5, 0.5)
	return result


## Shoelace area; > 0 for an open region's outline.
static func signed_area(loop: PackedVector2Array) -> float:
	var a := 0.0
	for i in loop.size():
		var p := loop[i]
		var q := loop[(i + 1) % loop.size()]
		a += p.x * q.y - q.x * p.y
	return a * 0.5


## Staircases to slopes, then rounded corners. pinned_corner(point) -> bool keeps a vertex as is.
static func smooth(raw: PackedVector2Array, pinned_corner: Callable, salt: int = 0) -> PackedVector2Array:
	# Vertices at turns only.
	var v := PackedVector2Array()
	var n := raw.size()
	for i in n:
		var a := raw[(i - 1 + n) % n]
		var b := raw[i]
		var c := raw[(i + 1) % n]
		if not is_zero_approx((b - a).cross(c - b)):
			v.append(b)
	n = v.size()
	if n < 3:
		return raw
	var turn := PackedInt32Array()
	var pin := []
	for i in n:
		var a := v[(i - 1 + n) % n]
		var c := v[(i + 1) % n]
		turn.append(signi(int(signf((v[i] - a).cross(c - v[i])))))
		pin.append(bool(pinned_corner.call(v[i])))
	# A riser joins two opposite turns with a short run: one step of a staircase.
	var riser := []
	for i in n:
		var j := (i + 1) % n
		riser.append(not pin[i] and not pin[j] and turn[i] != turn[j] and v[i].distance_to(v[j]) <= RISER_MAX + 0.01)
	var pts := PackedVector2Array()
	var fixed := []
	var push := func(p: Vector2, is_fixed: bool) -> void:
		if not pts.is_empty() and pts[pts.size() - 1].distance_to(p) < 0.01:
			fixed[fixed.size() - 1] = fixed[fixed.size() - 1] or is_fixed
			return
		pts.append(p)
		fixed.append(is_fixed)
	for i in n:
		var prev := (i - 1 + n) % n
		var next := (i + 1) % n
		var dropped: bool = not pin[i] and (riser[prev] or riser[i])
		if dropped:
			if not riser[prev]:
				push.call(v[i] + (v[prev] - v[i]).normalized() * 0.5, false)
			if not riser[i]:
				push.call(v[i] + (v[next] - v[i]).normalized() * 0.5, false)
		else:
			push.call(v[i], pin[i])
		if riser[i]:
			push.call((v[i] + v[next]) * 0.5, false)
	if pts.size() > 1 and pts[0].distance_to(pts[pts.size() - 1]) < 0.01:
		fixed[0] = fixed[0] or fixed[fixed.size() - 1]
		pts.remove_at(pts.size() - 1)
		fixed.pop_back()
	# Drop points on a straight line.
	var changed := true
	while changed and pts.size() > 3:
		changed = false
		for i in range(pts.size() - 1, -1, -1):
			if fixed[i] or pts.size() <= 3:
				continue
			var a := pts[(i - 1 + pts.size()) % pts.size()]
			var c := pts[(i + 1) % pts.size()]
			if _point_segment_distance(pts[i], a, c) < 0.02:
				pts.remove_at(i)
				fixed.remove_at(i)
				changed = true
	# Round every free corner.
	var out := PackedVector2Array()
	var m := pts.size()
	for i in m:
		var p := pts[i]
		var a := pts[(i - 1 + m) % m]
		var c := pts[(i + 1) % m]
		var d_in := p - a
		var d_out := c - p
		var angle := absf(d_in.angle_to(d_out))
		if fixed[i] or angle < deg_to_rad(8.0):
			out.append(p)
			continue
		var r := _corner_size(p, salt)
		r = minf(r, minf(d_in.length(), d_out.length()) * ROUND_EDGE_SHARE)
		var p0 := p - d_in.normalized() * r
		var p2 := p + d_out.normalized() * r
		var steps := clampi(ceili(rad_to_deg(angle) / 15.0), 2, 8)
		for s in steps + 1:
			var t := float(s) / steps
			out.append(p0.lerp(p, t).lerp(p.lerp(p2, t), t))
	return out


## The open/closed side of a point by the nearest stretch of outline; cells far from any outline
## keep their grid state.
func is_open_at(p: Vector2) -> bool:
	var hit := _nearest(p)
	if hit.is_empty():
		return _is_open_cell(cell_of(p))
	return bool(hit.open)


## Distance from a point to the nearest outline (INF when none is within about a cell).
func distance_at(p: Vector2) -> float:
	var hit := _nearest(p)
	return INF if hit.is_empty() else float(hit.dist)


## Loops whose outline crosses the cell's square (indices into loops).
func loops_at(cell: Vector2i) -> PackedInt32Array:
	var out := PackedInt32Array()
	if _buckets.has(cell):
		for ls: Vector2i in _buckets[cell]:
			if not out.has(ls.x):
				out.append(ls.x)
	return out


## Cells the outline passes through (not just along their edge).
func touched_cells() -> Array:
	var out := []
	for c: Vector2i in _buckets:
		if crosses(c):
			out.append(c)
	return out


## True when the outline enters the inside of the cell's square; otherwise the cell is all one side.
func crosses(cell: Vector2i) -> bool:
	if not _buckets.has(cell):
		return false
	var lo := Vector2(cell) - Vector2(0.49, 0.49)
	var hi := Vector2(cell) + Vector2(0.49, 0.49)
	for id: Vector2i in _buckets[cell]:
		var loop := loops[id.x]
		if _segment_hits_box(loop[id.y], loop[(id.y + 1) % loop.size()], lo, hi):
			return true
	return false


## Liang-Barsky: does segment ab touch the box?
static func _segment_hits_box(a: Vector2, b: Vector2, lo: Vector2, hi: Vector2) -> bool:
	var t0 := 0.0
	var t1 := 1.0
	var d := b - a
	for axis in 2:
		var p := d[axis]
		var q0 := a[axis] - lo[axis]
		var q1 := hi[axis] - a[axis]
		if absf(p) < 1e-9:
			if q0 < 0.0 or q1 < 0.0:
				return false
			continue
		var ta := -q0 / p
		var tb := q1 / p
		if ta > tb:
			var tmp := ta
			ta = tb
			tb = tmp
		t0 = maxf(t0, ta)
		t1 = minf(t1, tb)
		if t0 > t1:
			return false
	return true


## The closed part of a cell's square (grid units), as polygons; empty when it is all open.
func solid_piece(cell: Vector2i) -> Array[PackedVector2Array]:
	var sq := square(cell)
	var solid: Array[PackedVector2Array] = []
	if not crosses(cell):
		if not is_open_at(Vector2(cell)):
			solid.append(sq)
		return solid
	var touching := loops_at(cell)
	# The state of the square without the touching loops, from the centre's state and how many of them
	# contain it (loops nest, so open and closed alternate). Loops are used as their pieces inside the
	# cell's block, so a long outline isn't clipped whole for every cell.
	var centre := Vector2(cell)
	var inside := 0
	var locals: Array = []
	for li in touching:
		var parts := _block_parts(li, cell)
		locals.append(parts)
		for part in parts:
			if Geometry2D.is_point_in_polygon(centre, part):
				inside += 1
	var base_open := is_open_at(centre) != (inside % 2 == 1)
	if not base_open:
		solid.append(sq)
	for parts: Array[PackedVector2Array] in locals:
		for part in parts:
			# Crossing a loop flips open and closed: solid = solid XOR (square ∩ loop).
			var kept: Array[PackedVector2Array] = []
			for s in solid:
				kept.append_array(drop_holes(Geometry2D.clip_polygons(s, part)))
			var added := drop_holes(Geometry2D.intersect_polygons(sq, part))
			for s in solid:
				var next: Array[PackedVector2Array] = []
				for q in added:
					next.append_array(drop_holes(Geometry2D.clip_polygons(q, s)))
				added = next
			kept.append_array(added)
			solid = kept
	return solid


## The inside of loop li within the block of cells around a cell (cached).
func _block_parts(li: int, cell: Vector2i) -> Array[PackedVector2Array]:
	var block := Vector2i(floori(float(cell.x) / BLOCK), floori(float(cell.y) / BLOCK))
	var key := Vector3i(li, block.x, block.y)
	if _parts.has(key):
		return _parts[key]
	var lo := Vector2(block * BLOCK) - Vector2(0.55, 0.55)
	var hi := lo + Vector2(BLOCK + 0.1, BLOCK + 0.1)
	var box := PackedVector2Array([lo, Vector2(hi.x, lo.y), hi, Vector2(lo.x, hi.y)])
	var parts := drop_holes(Geometry2D.intersect_polygons(loops[li], box))
	_parts[key] = parts
	return parts

## A cell's square in grid units, clockwise on screen (y-down).
static func square(cell: Vector2i) -> PackedVector2Array:
	var c := Vector2(cell)
	return PackedVector2Array([c + Vector2(-0.5, -0.5), c + Vector2(0.5, -0.5), c + Vector2(0.5, 0.5), c + Vector2(-0.5, 0.5)])


static func cell_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x + 0.5), floori(p.y + 0.5))


static func polygon_area(poly: PackedVector2Array) -> float:
	return absf(signed_area(poly))


## Smooths one loop, pinning the cells whose side the result would take over until none are left.
func _smooth_checked(raw: PackedVector2Array, salt: int) -> PackedVector2Array:
	var pins := {}
	var pinned_corner := func(p: Vector2) -> bool:
		for dy: float in [-0.5, 0.5]:
			for dx: float in [-0.5, 0.5]:
				var c := cell_of(p + Vector2(dx, dy))
				if pins.has(c) or _is_pinned_cell(c):
					return true
		return false
	var loop := raw
	for pass_i in MAX_PASSES:
		loop = smooth(raw, pinned_corner, salt)
		var bad := _violations(raw, loop)
		if bad.is_empty():
			return loop
		for c: Vector2i in bad:
			pins[c] = true
	return raw


## Cells beside the raw outline that the smoothed one moved to the wrong side (or too close).
func _violations(raw: PackedVector2Array, loop: PackedVector2Array) -> Array[Vector2i]:
	var bad: Array[Vector2i] = []
	var buckets := {}
	for i in loop.size():
		_bucket_segment(buckets, Vector2i(0, i), loop[i], loop[(i + 1) % loop.size()])
	var n := raw.size()
	for i in n:
		var a := raw[i]
		var b := raw[(i + 1) % n]
		var d := (b - a).normalized()
		var right := Vector2(-d.y, d.x)
		var mid := (a + b) * 0.5
		var open_cell := cell_of(mid + right * 0.5)
		var solid_cell := cell_of(mid - right * 0.5)
		var hit := _nearest_in(buckets, [loop], Vector2(open_cell))
		if not hit.is_empty() and (not hit.open or float(hit.dist) < OPEN_MARGIN) and not bad.has(open_cell):
			bad.append(open_cell)
		if solid_cell.x >= 0 and solid_cell.y >= 0 and solid_cell.x < width and solid_cell.y < height:
			hit = _nearest_in(buckets, [loop], Vector2(solid_cell))
			if not hit.is_empty() and (hit.open or float(hit.dist) < SOLID_MARGIN) and not bad.has(solid_cell):
				bad.append(solid_cell)
	return bad


func _index() -> void:
	_buckets.clear()
	for li in loops.size():
		var loop := loops[li]
		for i in loop.size():
			_bucket_segment(_buckets, Vector2i(li, i), loop[i], loop[(i + 1) % loop.size()])


static func _bucket_segment(buckets: Dictionary, id: Vector2i, a: Vector2, b: Vector2) -> void:
	var lo := cell_of(Vector2(minf(a.x, b.x), minf(a.y, b.y)))
	var hi := cell_of(Vector2(maxf(a.x, b.x), maxf(a.y, b.y)))
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var c := Vector2i(x, y)
			if not buckets.has(c):
				buckets[c] = []
			(buckets[c] as Array).append(id)


func _nearest(p: Vector2) -> Dictionary:
	return _nearest_in(_buckets, loops, p)


## {dist, open} for the outline segment nearest p among the 3x3 cells around it; {} if none.
static func _nearest_in(buckets: Dictionary, loop_list: Array, p: Vector2) -> Dictionary:
	var c := cell_of(p)
	var best := INF
	var best_id := Vector2i(-1, -1)
	var best_t := 0.0
	var seen := {}
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var key := c + Vector2i(dx, dy)
			if not buckets.has(key):
				continue
			for id: Vector2i in buckets[key]:
				if seen.has(id):
					continue
				seen[id] = true
				var loop: PackedVector2Array = loop_list[id.x]
				var a := loop[id.y]
				var b := loop[(id.y + 1) % loop.size()]
				var ab := b - a
				var t := 0.0 if ab.length_squared() == 0.0 else clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
				var dist := p.distance_to(a + ab * t)
				if dist < best - 1e-6:
					best = dist
					best_id = id
					best_t = t
	if best_id.x < 0:
		return {}
	var loop: PackedVector2Array = loop_list[best_id.x]
	var m := loop.size()
	var i := best_id.y
	var a := loop[i]
	var b := loop[(i + 1) % m]
	# Open ground is on the right; at a vertex, use the average of the two segments' right normals.
	var normal := _right(b - a)
	var origin := a
	if best_t <= 0.0:
		normal += _right(a - loop[(i - 1 + m) % m])
	elif best_t >= 1.0:
		normal += _right(loop[(i + 2) % m] - b)
		origin = b
	return {"dist": best, "open": (p - origin).dot(normal) > 0.0}


static func _right(d: Vector2) -> Vector2:
	var n := d.normalized()
	return Vector2(-n.y, n.x)


static func _point_segment_distance(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	if ab.length_squared() == 0.0:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)


static func _corner_size(p: Vector2, salt: int) -> float:
	var h := absi(hash(Vector3i(roundi(p.x * 4.0), roundi(p.y * 4.0), salt))) % 1000
	return lerpf(ROUND_MIN, ROUND_MAX, h / 999.0)


## Clipping can return holes (wound the other way round from the outer pieces); a cell-sized piece
## almost never has one, and drawing it filled is the lesser evil, so holes are dropped.
static func drop_holes(polys: Array[PackedVector2Array]) -> Array[PackedVector2Array]:
	if polys.size() < 2:
		return polys
	var biggest := 0
	for i in polys.size():
		if polygon_area(polys[i]) > polygon_area(polys[biggest]):
			biggest = i
	var outer := Geometry2D.is_polygon_clockwise(polys[biggest])
	var out: Array[PackedVector2Array] = []
	for p in polys:
		if Geometry2D.is_polygon_clockwise(p) == outer:
			out.append(p)
	return out
