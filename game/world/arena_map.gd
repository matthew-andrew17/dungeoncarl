class_name ArenaMap
extends Node2D
## Builds the isometric arena from an ArenaLayout: floor TileMapLayer (below everything),
## Y-sorted wall TileMapLayer (sorted with actors), collision bodies, and A* pathfinding.

const LAYOUT := [
	"########################",
	"#......................#",
	"#......................#",
	"#...OO..........OO.....#",
	"#...OO..........OO.....#",
	"#......................#",
	"#.........~~~..........#",
	"#........~~~~~.........#",
	"#........~~~~~.........#",
	"#.........~~~..........#",
	"#......................#",
	"#..###..........###....#",
	"#......................#",
	"#...........P..........#",
	"#......................#",
	"#.....O..........O.....#",
	"#......................#",
	"#...####.......####....#",
	"#......................#",
	"#..OO..............OO..#",
	"#..OO..............OO..#",
	"#......................#",
	"#......................#",
	"########################",
]

var layout: ArenaLayout
var floor_layer: TileMapLayer
var wall_layer: TileMapLayer
## Rubble and seeps at the foot of back walls (ArenaTiles.decor_source), over the floor.
var decor_layer: TileMapLayer
## Free-form walls (curves and slopes from WallOutline) instead of the cell staircase. Off: walls are
## tiles with half-block wedges on diagonal steps.
static var smooth := true
var smooth_walls: SmoothWalls
## The outline actors collide with (cracked walls count as open: they have their own collision).
var collision_outline: WallOutline
var _tileset: TileSet
var _wall_body: StaticBody2D
var _salt := 0
## The biome wants square rooms (BiomeDefinition.square_walls): every wall cell is pinned.
var _square := false


func build(y_sort_root: Node2D, rows: Array = LAYOUT, biome: BiomeDefinition = null) -> void:
	add_to_group("arena_map")
	layout = ArenaLayout.new(PackedStringArray(rows))
	var tileset := ArenaTiles.create_tileset(biome)

	floor_layer = TileMapLayer.new()
	floor_layer.name = "Floor"
	floor_layer.tile_set = tileset
	add_child(floor_layer)

	decor_layer = TileMapLayer.new()
	decor_layer.name = "WallBaseDecor"
	decor_layer.tile_set = tileset
	add_child(decor_layer)

	wall_layer = TileMapLayer.new()
	wall_layer.name = "Walls"
	wall_layer.tile_set = tileset
	wall_layer.y_sort_enabled = true
	y_sort_root.add_child(wall_layer)

	_tileset = tileset
	_square = biome != null and biome.square_walls
	_wall_body = _make_body("WallCollision", Layers.WORLD)
	var pit_body := _make_body("PitCollision", Layers.PITS)
	_salt = hash(layout.rows)

	for y in layout.height:
		for x in layout.width:
			var cell := Vector2i(x, y)
			if layout.cell_char(cell) == ArenaLayout.VOID:
				continue
			if layout.is_pit(cell):
				floor_layer.set_cell(cell, ArenaTiles.PIT, Vector2i.ZERO)
				_add_diamond(pit_body, cell)
				continue
			floor_layer.set_cell(cell, ArenaTiles.floor_source(cell), Vector2i.ZERO)
			if not layout.is_wall(cell) and not layout.door_cells.has(cell):
				var decor := ArenaTiles.decor_source(cell, _is_plain_wall, tileset)
				if decor >= 0:
					decor_layer.set_cell(cell, decor, Vector2i.ZERO)
			if layout.is_wall(cell):
				var source := wall_tile_source(cell)
				# Without free-form walls, diagonal steps stand as half blocks (art and collision).
				var wedge := -1 if smooth or layout.is_secret(cell) else ArenaTiles.wedge_kind(cell, _is_open)
				if wedge >= 0 and tileset.has_source(ArenaTiles.WEDGE + wedge):
					source = (ArenaTiles.LOW_WEDGE if layout.is_front_edge(cell) else ArenaTiles.WEDGE) + wedge
				else:
					wedge = -1
				wall_layer.set_cell(cell, source, Vector2i.ZERO)
				# Cracked walls own their collision (SecretWall) so it can go away when smashed.
				if not smooth and not layout.is_secret(cell):
					_add_diamond(_wall_body, cell, wedge)
	if smooth:
		# Free-form walls: the outline (WallOutline) decides the shape, collision and art alike.
		smooth_walls = SmoothWalls.new()
		smooth_walls.setup(self, tileset)
		y_sort_root.add_child(smooth_walls)
		smooth_walls.rebuild(_is_pinned, _salt)
		_rebuild_collision()


func cell_to_world(cell: Vector2i) -> Vector2:
	return to_global(floor_layer.map_to_local(cell))


func world_to_cell(world_position: Vector2) -> Vector2i:
	return floor_layer.local_to_map(to_local(world_position))


func spawn_position(index: int) -> Vector2:
	var offsets := [Vector2.ZERO, Vector2(16, 0), Vector2(-16, 0), Vector2(0, 12)]
	return cell_to_world(layout.spawn_cells[0]) + offsets[index % offsets.size()]


func center() -> Vector2:
	return cell_to_world(Vector2i(layout.width / 2, layout.height / 2))


## Height in pixels of the wall block drawn on a cell (0 for non-walls).
func wall_height(cell: Vector2i) -> int:
	if not layout.is_wall(cell):
		return 0
	return ArenaTiles.LOW_WALL_HEIGHT if layout.is_front_edge(cell) else ArenaTiles.WALL_HEIGHT


## How tall a wall cell's art stands (pixels above its diamond): a partition is lower than WALL_HEIGHT.
func wall_art_height(cell: Vector2i) -> int:
	if not layout.is_wall(cell):
		return 0
	var source := _tileset.get_source(wall_tile_source(cell)) as TileSetAtlasSource
	return source.texture.get_height() - ArenaTiles.TILE_SIZE.y if source else wall_height(cell)


## True if a wall block drawn in front of something Y-sorted at sort_y covers this world point.
## A wall block covers the column of pixels up to its height above its diamond footprint.
func is_point_behind_wall(world_point: Vector2, sort_y: float) -> bool:
	for h in range(ArenaTiles.WALL_HEIGHT, -1, -2):
		var cell := world_to_cell(world_point + Vector2(0, h))
		var wall_h := wall_height(cell)
		if wall_h > 0 and h <= wall_h and cell_to_world(cell).y > sort_y:
			return true
	return false


## Marks a floor cell as blocked for pathfinding (e.g. a crate stands on it) or frees it again.
func set_cell_blocked(cell: Vector2i, blocked: bool) -> void:
	if layout.in_bounds(cell) and layout.is_walkable(cell):
		layout.astar.set_point_solid(cell, blocked)


## Enemies pass through_doors = false: Green Room doors are a barrier to them, so their paths go
## around (door cells are made solid just for this query).
func find_path(from: Vector2, to: Vector2, through_doors: bool = true) -> PackedVector2Array:
	var doors := layout.door_cells if not through_doors else ([] as Array[Vector2i])
	for cell in doors:
		layout.astar.set_point_solid(cell, true)
	var points := PackedVector2Array()
	for cell in layout.find_cell_path(world_to_cell(from), world_to_cell(to)):
		points.append(cell_to_world(cell))
	for cell in doors:
		layout.astar.set_point_solid(cell, false)
	return points


## A cracked wall was smashed: it becomes floor for movement, pathfinding and drawing.
func open_cell(cell: Vector2i) -> void:
	if not layout.is_secret(cell):
		return
	layout.open_cell(cell)
	wall_layer.erase_cell(cell)
	if smooth:
		# The outline only changes within a few cells; tiles come back there and are re-cut.
		var region := Rect2i(cell - Vector2i(4, 4), Vector2i(9, 9))
		for y in range(region.position.y, region.end.y):
			for x in range(region.position.x, region.end.x):
				var c := Vector2i(x, y)
				if layout.in_bounds(c) and layout.is_wall(c) and wall_layer.get_cell_source_id(c) < 0:
					wall_layer.set_cell(c, wall_tile_source(c), Vector2i.ZERO)
		smooth_walls.rebuild(_is_pinned, _salt, region)
		_rebuild_collision()


## The wall tile a cell shows: low on the front edge, the biome's cracked wall (or cracked partition)
## for cracked walls where it has one (plain otherwise, so SecretWall's drawn cracks read), the inner
## wall for partitions (open on opposite sides, e.g. cubicles), else a worn variant.
func wall_tile_source(cell: Vector2i) -> int:
	if layout.is_front_edge(cell):
		return ArenaTiles.LOW_WALL
	if layout.is_secret(cell):
		if _tileset.has_source(ArenaTiles.CRACKED_INNER) and ArenaTiles.is_inner_wall(cell, _is_open):
			return ArenaTiles.CRACKED_INNER
		return ArenaTiles.CRACKED_WALL if _tileset.has_source(ArenaTiles.CRACKED_WALL) else ArenaTiles.WALL
	if _tileset.has_source(ArenaTiles.INNER_WALL) and ArenaTiles.is_inner_wall(cell, _is_open):
		return ArenaTiles.INNER_WALL
	return ArenaTiles.wall_source(cell, _tileset)


## Ray-based line of sight. With a radius, casts two parallel rays (a cheap "fat" ray).
func has_line_of_sight(from: Vector2, to: Vector2, radius: float = 0.0, mask: int = Layers.WORLD | Layers.PITS) -> bool:
	var space := get_world_2d().direct_space_state
	var offsets: Array[Vector2] = [Vector2.ZERO]
	if radius > 0.0:
		var side := (to - from).orthogonal().normalized() * radius
		offsets = [side, -side]
	for offset in offsets:
		var query := PhysicsRayQueryParameters2D.create(from + offset, to + offset, mask)
		if not space.intersect_ray(query).is_empty():
			return false
	return true


func random_walkable_position(rng: RandomNumberGenerator, avoid: Array[Vector2], min_distance: float) -> Vector2:
	var cells := layout.walkable_cells()
	var candidate := cell_to_world(cells[rng.randi() % cells.size()])
	for attempt in 60:
		candidate = cell_to_world(cells[rng.randi() % cells.size()])
		var ok := true
		for p in avoid:
			if candidate.distance_to(p) < min_distance:
				ok = false
				break
		if ok:
			return candidate
	return candidate


func _make_body(body_name: String, layer: int) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = body_name
	body.collision_layer = layer
	body.collision_mask = 0
	add_child(body)
	return body


## A cell's collision: the whole diamond, or just the standing half of a wedge (ArenaTiles.wedge_kind).
func _add_diamond(body: StaticBody2D, cell: Vector2i, wedge: int = -1) -> void:
	var c := floor_layer.map_to_local(cell)
	var hx := ArenaTiles.TILE_SIZE.x * 0.5
	var hy := ArenaTiles.TILE_SIZE.y * 0.5
	var poly := CollisionPolygon2D.new()
	if wedge >= 0:
		var points := ArenaTiles.wedge_polygon(wedge)
		for i in points.size():
			points[i] += c
		poly.polygon = points
	else:
		poly.polygon = PackedVector2Array([c + Vector2(0, -hy), c + Vector2(hx, 0), c + Vector2(0, hy), c + Vector2(-hx, 0)])
	body.add_child(poly)


## Free-form wall collision: chains of segments along the collision outline, in chunks so the
## broadphase stays useful. Pits keep their diamonds; cracked walls keep their own (SecretWall).
func _rebuild_collision() -> void:
	for child in _wall_body.get_children():
		_wall_body.remove_child(child)
		child.queue_free()
	var open := func(c: Vector2i) -> bool:
		return layout.cell_char(c) != ArenaLayout.VOID and (not layout.is_wall(c) or layout.is_secret(c))
	collision_outline = WallOutline.new(layout.width, layout.height, open, _is_pinned, _salt)
	const CHUNK := 32
	for loop in collision_outline.loops:
		var i := 0
		while i < loop.size():
			var segs := PackedVector2Array()
			for k in range(i, mini(i + CHUNK, loop.size())):
				segs.append(_grid_to_local(loop[k]))
				segs.append(_grid_to_local(loop[(k + 1) % loop.size()]))
			var shape := ConcavePolygonShape2D.new()
			shape.segments = segs
			var col := CollisionShape2D.new()
			col.shape = shape
			_wall_body.add_child(col)
			i += CHUNK


func _grid_to_local(g: Vector2) -> Vector2:
	var o := floor_layer.map_to_local(Vector2i.ZERO)
	return o + (floor_layer.map_to_local(Vector2i(1, 0)) - o) * g.x + (floor_layer.map_to_local(Vector2i(0, 1)) - o) * g.y


## Cells whose corners stay square: doors and cracked walls (their own shapes), partitions.
func _is_pinned(cell: Vector2i) -> bool:
	if not layout.in_bounds(cell):
		return false
	if layout.is_door(cell) or layout.is_secret(cell):
		return true
	if _square:
		return layout.is_wall(cell)
	return layout.is_wall(cell) and _tileset.has_source(ArenaTiles.INNER_WALL) and not layout.is_front_edge(cell) \
		and ArenaTiles.is_inner_wall(cell, _is_open)


## A full-height wall clutter can pile against (not a cracked wall or a front-edge low wall).
func _is_plain_wall(cell: Vector2i) -> bool:
	return layout.in_bounds(cell) and layout.is_wall(cell) and not layout.is_secret(cell) and not layout.is_front_edge(cell)


## Open ground next to a wall: in bounds and neither void nor wall.
func _is_open(cell: Vector2i) -> bool:
	return layout.in_bounds(cell) and layout.cell_char(cell) != ArenaLayout.VOID and not layout.is_wall(cell)
