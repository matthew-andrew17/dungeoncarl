class_name SmoothWalls
extends Node2D
## Draws the walls along WallOutline's free-form outline: curves and slopes at any angle instead of
## the cell staircase. Cells the outline doesn't cross keep their wall tile; each cell it does cross
## gets a Piece that extrudes the closed part of its square (a cap on top, faces wherever ground in
## front is lower), y-sorted with actors like a tile. Faces and caps sample the cell's own wall tile
## (assets/shaders/smooth_wall.gdshader), so every biome's painted walls keep their look.

const SHADER := preload("res://assets/shaders/smooth_wall.gdshader")

var map: ArenaMap
var tileset: TileSet
var outline: WallOutline
## The edge of the floor against the void (open = not void).
var silhouette: WallOutline
## Cell -> Piece.
var _pieces := {}
## Cell -> [source id, height] for cells with a piece.
var _looks := {}
## Source id -> Vector2(left face, right face) mean brightness.
var _tones := {}
var _material: ShaderMaterial
var _origin := Vector2.ZERO
var _ex := Vector2.ZERO
var _ey := Vector2.ZERO
var _void_mask: VoidMask


## Paints the void's colour over floor cut off by the smoothed silhouette (above the floor and its
## decor, below everything standing).
class VoidMask:
	extends Node2D
	var polys: Array[PackedVector2Array] = []

	func _draw() -> void:
		var col: Color = ProjectSettings.get_setting("rendering/environment/defaults/default_clear_color", Color.BLACK)
		for p in polys:
			draw_colored_polygon(p, col)


class Piece:
	extends Node2D
	var texture: Texture2D
	var polys: Array[PackedVector2Array] = []
	var uvs: Array[PackedVector2Array] = []
	var colors: Array[PackedColorArray] = []

	func _draw() -> void:
		for i in polys.size():
			draw_polygon(polys[i], colors[i], uvs[i], texture)


func setup(p_map: ArenaMap, p_tileset: TileSet) -> void:
	map = p_map
	tileset = p_tileset
	name = "SmoothWalls"
	y_sort_enabled = true
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_origin = map.floor_layer.map_to_local(Vector2i.ZERO)
	_ex = map.floor_layer.map_to_local(Vector2i(1, 0)) - _origin
	_ey = map.floor_layer.map_to_local(Vector2i(0, 1)) - _origin
	_void_mask = VoidMask.new()
	_void_mask.name = "VoidMask"
	map.add_child(_void_mask)
	map.move_child(_void_mask, map.decor_layer.get_index() + 1)


## The outline as players see it: cracked walls count as walls.
static func visual_outline(layout: ArenaLayout, pinned: Callable, salt: int) -> WallOutline:
	var open := func(c: Vector2i) -> bool:
		return layout.cell_char(c) != ArenaLayout.VOID and not layout.is_wall(c)
	return WallOutline.new(layout.width, layout.height, open, pinned, salt)


## Grid point -> local position (same space as the wall TileMapLayer).
func to_local_point(g: Vector2) -> Vector2:
	return _origin + _ex * g.x + _ey * g.y


func to_grid_point(local: Vector2) -> Vector2:
	var v := local - _origin
	var det := _ex.x * _ey.y - _ex.y * _ey.x
	return Vector2((v.x * _ey.y - v.y * _ey.x) / det, (_ex.x * v.y - _ex.y * v.x) / det)


## Recomputes the outline and the pieces (all of them, or only those in region: after a cracked wall
## is smashed, nothing further away changes); wall tiles on crossed cells are taken away.
func rebuild(pinned: Callable, salt: int, region := Rect2i()) -> void:
	var layout := map.layout
	var local := region.has_area()
	for cell: Vector2i in _pieces.keys():
		if not local or region.has_point(cell):
			(_pieces[cell] as Node).queue_free()
			_pieces.erase(cell)
			_looks.erase(cell)
	outline = visual_outline(layout, pinned, salt)
	if not local:
		# The floor's edge against the void is smoothed too: walls stop at it and the floor beyond is masked.
		# Single void cells walled in on all four sides are filled, not left as holes in the wall tops.
		var solid_ground := func(c: Vector2i) -> bool:
			if layout.cell_char(c) != ArenaLayout.VOID:
				return true
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if layout.cell_char(c + d) == ArenaLayout.VOID:
					return false
			return true
		silhouette = WallOutline.new(layout.width, layout.height, solid_ground, Callable(), salt + 1)
	var cells := {}
	for c: Vector2i in outline.touched_cells():
		cells[c] = true
	for c: Vector2i in silhouette.touched_cells():
		cells[c] = true
	var shapes := {}
	var mask: Array[PackedVector2Array] = []
	for cell: Vector2i in cells:
		if local and not region.has_point(cell):
			continue
		var beyond := silhouette.solid_piece(cell)
		if layout.cell_char(cell) != ArenaLayout.VOID:
			mask.append_array(beyond)
		var whole: Array[PackedVector2Array] = [WallOutline.square(cell)]
		var pieces := _intersect(outline.solid_piece(cell), _subtract(whole, beyond))
		var area := 0.0
		for p in pieces:
			area += WallOutline.polygon_area(p)
		var wall := layout.is_wall(cell)
		if wall and area > 0.999:
			continue
		if wall:
			map.wall_layer.erase_cell(cell)
		if area < 0.002:
			continue
		var look := _look_for(cell)
		if look.is_empty():
			continue
		_looks[cell] = look
		shapes[cell] = pieces
	for cell: Vector2i in shapes:
		_add_piece(cell, shapes[cell])
	if local:
		return
	_void_mask.polys.clear()
	for poly in mask:
		var pts := PackedVector2Array()
		for g in poly:
			pts.append(to_local_point(g))
		# Grown a hair so no sliver of the floor tile's edge shows round it.
		for grown in Geometry2D.offset_polygon(pts, 0.75, Geometry2D.JOIN_MITER):
			if Geometry2D.is_polygon_clockwise(grown) == Geometry2D.is_polygon_clockwise(pts) \
					and WallOutline.polygon_area(grown) > 0.25 and not Geometry2D.triangulate_polygon(grown).is_empty():
				_void_mask.polys.append(grown)
	_void_mask.queue_redraw()

static func _intersect(a: Array[PackedVector2Array], b: Array[PackedVector2Array]) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for p in a:
		for q in b:
			out.append_array(WallOutline.drop_holes(Geometry2D.intersect_polygons(p, q)))
	return out


static func _subtract(a: Array[PackedVector2Array], b: Array[PackedVector2Array]) -> Array[PackedVector2Array]:
	var out := a
	for q in b:
		var next: Array[PackedVector2Array] = []
		for p in out:
			next.append_array(WallOutline.drop_holes(Geometry2D.clip_polygons(p, q)))
		out = next
	return out


## [source id, height] of the wall a cell's piece belongs to: its own, or a neighbouring wall's.
func _look_for(cell: Vector2i) -> Array:
	var layout := map.layout
	if layout.is_wall(cell):
		return [map.wall_tile_source(cell), map.wall_height(cell)]
	var best: Vector2i = Vector2i(-1, -1)
	for d: Vector2i in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1),
			Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
		var n := cell + d
		if layout.in_bounds(n) and layout.is_wall(n):
			if best.x < 0 or map.wall_height(n) > map.wall_height(best):
				best = n
	if best.x < 0:
		return []
	return [map.wall_tile_source(best), map.wall_height(best)]


## Height of the wall standing at a grid point (0 on open ground and in the void).
func _height_at(g: Vector2) -> int:
	if outline.is_open_at(g) or not silhouette.is_open_at(g):
		return 0
	var cell := WallOutline.cell_of(g)
	if _looks.has(cell):
		return int(_looks[cell][1])
	return map.wall_height(cell)


func _add_piece(cell: Vector2i, pieces: Array[PackedVector2Array]) -> void:
	var look: Array = _looks[cell]
	var source: int = look[0]
	var h: float = look[1]
	var tone := _tone(source)
	var piece := Piece.new()
	piece.texture = (tileset.get_source(source) as TileSetAtlasSource).texture
	piece.material = _material
	# Sorted like a tile, by the middle of what stands on the cell.
	var centre := Vector2.ZERO
	var weight := 0.0
	for poly in pieces:
		var a := WallOutline.polygon_area(poly)
		var mid := Vector2.ZERO
		for g in poly:
			mid += g
		centre += mid / poly.size() * a
		weight += a
	piece.position = to_local_point(centre / weight).round()
	var faces: Array = []
	for poly in pieces:
		for i in poly.size():
			var a := poly[i]
			var b := poly[(i + 1) % poly.size()]
			var d := b - a
			if d.length() < 0.001:
				continue
			var mid := (a + b) * 0.5
			var n := Vector2(-d.y, d.x).normalized()
			if Geometry2D.is_point_in_polygon(mid + n * 0.01, poly):
				n = -n
			# Only faces turned towards the camera (down the screen: +x and +y on the grid) show.
			if n.x + n.y <= 0.02:
				continue
			var below := float(_height_at(mid + n * 0.03))
			if below >= h:
				continue
			faces.append([a, b, n, below])
	faces.sort_custom(func(f1: Array, f2: Array) -> bool:
		return (to_local_point(f1[0]) + to_local_point(f1[1])).y < (to_local_point(f2[0]) + to_local_point(f2[1])).y)
	for f: Array in faces:
		var a: Vector2 = f[0]
		var b: Vector2 = f[1]
		var n: Vector2 = f[2]
		var below: float = f[3]
		var pa := to_local_point(a) - piece.position
		var pb := to_local_point(b) - piece.position
		var w := clampf(n.y / (n.x + n.y), 0.0, 1.0)
		var left := w >= 0.5
		var target := lerpf(tone.y, tone.x, w)
		var mult := target / maxf(tone.x if left else tone.y, 0.01)
		var col := Color(mult * 0.5, 1.0 if left else 0.0, 0.0, 1.0)
		var ua := pa.x + piece.position.x - _origin.x
		var ub := pb.x + piece.position.x - _origin.x
		_push(piece, PackedVector2Array([pa - Vector2(0, below), pb - Vector2(0, below), pb - Vector2(0, h), pa - Vector2(0, h)]),
			PackedVector2Array([Vector2(ua, below), Vector2(ub, below), Vector2(ub, h), Vector2(ua, h)]),
			PackedColorArray([col, col, col, col]))
	for poly in pieces:
		var ground := PackedVector2Array()
		for g in poly:
			ground.append(to_local_point(g))
		# A hair larger than the footprint, so no pixel gap opens against a neighbouring tile's cap.
		for grown in Geometry2D.offset_polygon(ground, 0.75, Geometry2D.JOIN_MITER):
			if Geometry2D.is_polygon_clockwise(grown) != Geometry2D.is_polygon_clockwise(ground):
				continue
			var pts := PackedVector2Array()
			var uv := PackedVector2Array()
			var cols := PackedColorArray()
			for q in grown:
				pts.append(q - piece.position - Vector2(0, h))
				var r := to_grid_point(q) - Vector2(cell)
				uv.append(Vector2(16.0 + (r.x - r.y) * 16.0, 8.0 + (r.x + r.y) * 8.0))
				cols.append(Color(0.5, 1.0, 1.0, 1.0))
			_push(piece, pts, uv, cols)
	add_child(piece)
	_pieces[cell] = piece


## Adds a polygon unless it is degenerate (repeated points or no area would fail to triangulate).
static func _push(piece: Piece, pts: PackedVector2Array, uv: PackedVector2Array, cols: PackedColorArray) -> void:
	var p := PackedVector2Array()
	var u := PackedVector2Array()
	var c := PackedColorArray()
	for i in pts.size():
		if not p.is_empty() and p[p.size() - 1].distance_to(pts[i]) < 0.05:
			continue
		p.append(pts[i])
		u.append(uv[i])
		c.append(cols[i])
	if p.size() > 3 and p[0].distance_to(p[p.size() - 1]) < 0.05:
		p.remove_at(p.size() - 1)
		u.remove_at(u.size() - 1)
		c.remove_at(c.size() - 1)
	if p.size() < 3 or WallOutline.polygon_area(p) < 0.25 or Geometry2D.triangulate_polygon(p).is_empty():
		return
	piece.polys.append(p)
	piece.uvs.append(u)
	piece.colors.append(c)


## Mean brightness of a wall tile's left and right faces, so a curved face can shade smoothly from
## one to the other.
func _tone(source: int) -> Vector2:
	if _tones.has(source):
		return _tones[source]
	var img := (tileset.get_source(source) as TileSetAtlasSource).texture.get_image()
	var block := img.get_height() - 16
	var sums := [0.0, 0.0]
	var counts := [0, 0]
	for side in 2:
		for x in 16:
			for v in block:
				var tx := x if side == 0 else 16 + x
				var ty := int(8 + block + x * 0.5 - v - 0.001) if side == 0 else int(16 + block - x * 0.5 - v - 0.001)
				if ty < 0 or ty >= img.get_height():
					continue
				var c := img.get_pixel(tx, ty)
				if c.a > 0.5:
					sums[side] += c.get_luminance()
					counts[side] += 1
	var tone := Vector2(sums[0] / maxi(counts[0], 1), sums[1] / maxi(counts[1], 1))
	_tones[source] = tone
	return tone
