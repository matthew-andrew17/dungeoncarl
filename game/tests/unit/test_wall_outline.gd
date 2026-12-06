extends TestCase
## WallOutline: free-form wall shapes from the cell grid.


## A grid from ASCII rows: '.' open, '#' closed, 'D' open but pinned (a door).
func _grid(rows: Array) -> Dictionary:
	var open := {}
	var pinned := {}
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			if row[x] != "#":
				open[Vector2i(x, y)] = true
			if row[x] == "D":
				pinned[Vector2i(x, y)] = true
	return {"w": (rows[0] as String).length(), "h": rows.size(), "open": open, "pinned": pinned}


func _outline(rows: Array, salt: int = 0) -> WallOutline:
	var g := _grid(rows)
	var open: Dictionary = g.open
	var pinned: Dictionary = g.pinned
	return WallOutline.new(g.w, g.h, func(c: Vector2i) -> bool: return open.has(c),
		func(c: Vector2i) -> bool: return pinned.has(c), salt)


## Every open cell's centre stays open and clear of the outline; every closed one stays closed.
func _assert_cells_keep_their_side(rows: Array, outline: WallOutline, label: String) -> void:
	var g := _grid(rows)
	var open: Dictionary = g.open
	for y in int(g.h):
		for x in int(g.w):
			var c := Vector2i(x, y)
			var p := Vector2(c)
			if open.has(c):
				assert_true(outline.is_open_at(p), "%s: %s stays open" % [label, c])
				assert_true(outline.distance_at(p) >= WallOutline.OPEN_MARGIN - 0.001, "%s: %s keeps its margin" % [label, c])
			else:
				assert_false(outline.is_open_at(p), "%s: %s stays a wall" % [label, c])


func test_a_room_is_one_rounded_loop() -> void:
	var rows := ["##########", "#........#", "#........#", "#........#", "#........#", "##########"]
	var o := _outline(rows)
	assert_eq(o.loops.size(), 1)
	assert_true(o.areas[0] > 0.0, "an open region's loop has positive area")
	# 8 x 4 = 32 cells, less a little at each rounded corner.
	assert_true(o.areas[0] < 32.0 and o.areas[0] > 30.5, "corners are rounded off: area %f" % o.areas[0])
	assert_true(o.loops[0].size() > 12, "rounding adds points")
	_assert_cells_keep_their_side(rows, o, "room")


func test_a_pillar_is_a_hole() -> void:
	var rows := ["########", "#......#", "#......#", "#..##..#", "#..##..#", "#......#", "#......#", "########"]
	var o := _outline(rows)
	assert_eq(o.loops.size(), 2)
	var holes := 0
	for a in o.areas:
		if a < 0.0:
			holes += 1
	assert_eq(holes, 1, "the pillar's loop winds the other way")
	_assert_cells_keep_their_side(rows, o, "pillar")


## The loop has a straight stretch at least min_length long with the given slope (dy / dx).
func _assert_slope(o: WallOutline, slope: float, min_length: float, label: String) -> void:
	var want := Vector2(1.0, slope).normalized()
	var best := 0.0
	var loop := o.loops[0]
	for i in loop.size():
		var d := loop[(i + 1) % loop.size()] - loop[i]
		if absf(absf(d.normalized().dot(want)) - 1.0) < 0.0005:
			best = maxf(best, d.length())
	assert_true(best >= min_length, "%s: a straight %s slope %.2f long (want %.2f)" % [label, slope, best, min_length])

func test_staircases_become_slopes_at_their_own_angle() -> void:
	# 1:1 (45 degrees).
	var rows := ["##############", "#.....########", "#......#######", "#.......######", "#........#####",
		"#.........####", "#..........###", "#...........##", "##############"]
	_assert_slope(_outline(rows), 1.0, 5.0, "1:1")
	_assert_cells_keep_their_side(rows, _outline(rows), "1:1")
	# 2:1, two cells across for each one down.
	rows = ["################", "#....###########", "#......#########", "#........#######", "#..........#####",
		"#............###", "#..............#", "################"]
	_assert_slope(_outline(rows), 0.5, 6.0, "2:1")
	_assert_cells_keep_their_side(rows, _outline(rows), "2:1")
	# 1:3, one across for every three down.
	rows = ["#########", "#..######", "#..######", "#..######", "#...#####", "#...#####", "#...#####",
		"#....####", "#....####", "#....####", "#########"]
	_assert_slope(_outline(rows), 3.0, 2.0, "1:3")
	_assert_cells_keep_their_side(rows, _outline(rows), "1:3")


func test_pinned_cells_keep_square_corners() -> void:
	var rows := ["#########", "#.......#", "#.......#", "####D####", "#.......#", "#.......#", "#########"]
	var o := _outline(rows)
	assert_eq(o.loops.size(), 1, "the door joins the two rooms")
	for corner: Vector2 in [Vector2(3.5, 2.5), Vector2(4.5, 2.5), Vector2(3.5, 3.5), Vector2(4.5, 3.5)]:
		assert_true(o.loops[0].has(corner), "door corner %s stays put" % corner)
	_assert_cells_keep_their_side(rows, o, "door")


func test_cells_keep_their_side_on_rough_grids() -> void:
	var rng := RandomNumberGenerator.new()
	for s in 12:
		rng.seed = s
		var rows := []
		for y in 18:
			var row := ""
			for x in 18:
				var edge := x == 0 or y == 0 or x == 17 or y == 17
				row += "#" if edge or rng.randf() < 0.3 else "."
			rows.append(row)
		_assert_cells_keep_their_side(rows, _outline(rows, s), "seed %d" % s)


func test_solid_pieces_cover_the_closed_side() -> void:
	var rows := ["##########", "#.....####", "#......###", "#.......##", "#........#", "##########"]
	var o := _outline(rows)
	assert_almost(_area(o.solid_piece(Vector2i(0, 3))), 1.0, 0.001, "a plain wall is whole")
	assert_almost(_area(o.solid_piece(Vector2i(3, 3))), 0.0, 0.001, "open floor has none")
	var step := _area(o.solid_piece(Vector2i(6, 1)))
	assert_true(step > 0.2 and step < 0.9, "a wall on the slope is cut: %f" % step)
	# Pieces of one cell and its open neighbour on the slope add up to whole cells' worth of wall.
	var total := 0.0
	for y in 6:
		for x in 10:
			total += _area(o.solid_piece(Vector2i(x, y)))
	assert_almost(total, 60.0 - o.areas[0], 0.01, "pieces tile the closed area")


func _area(pieces: Array[PackedVector2Array]) -> float:
	var a := 0.0
	for p in pieces:
		a += WallOutline.polygon_area(p)
	return a
