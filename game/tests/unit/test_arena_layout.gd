extends TestCase


func test_test_arena_layout_is_valid() -> void:
	var layout := ArenaLayout.new(PackedStringArray(ArenaMap.LAYOUT))
	assert_eq(layout.validate(), PackedStringArray(), "arena layout problems")
	assert_eq(layout.spawn_cells.size(), 1)


func test_validate_reports_ragged_rows_and_unreachable_cells() -> void:
	var layout := ArenaLayout.new(PackedStringArray([
		"#####",
		"#P#.#",
		"####",
	]))
	var errors := layout.validate()
	assert_eq(errors.size(), 2, str(errors))


func test_path_avoids_walls_and_pits() -> void:
	var layout := ArenaLayout.new(PackedStringArray([
		"#######",
		"#P.~..#",
		"#.###.#",
		"#.....#",
		"#######",
	]))
	var path := layout.find_cell_path(Vector2i(1, 1), Vector2i(5, 1))
	assert_true(path.size() > 0, "path exists")
	assert_eq(path[0], Vector2i(1, 1))
	assert_eq(path[path.size() - 1], Vector2i(5, 1))
	for cell in path:
		assert_true(layout.is_walkable(cell), "path cell %s must be walkable" % cell)


func test_path_from_inside_wall_snaps_to_nearest_floor() -> void:
	var layout := ArenaLayout.new(PackedStringArray([
		"#####",
		"#P..#",
		"#####",
	]))
	var path := layout.find_cell_path(Vector2i(0, 1), Vector2i(3, 1))
	assert_true(path.size() > 0)
	assert_true(layout.is_walkable(path[0]))


func test_front_edges_are_walls_with_floor_behind_and_none_in_front() -> void:
	var layout := ArenaLayout.new(PackedStringArray([
		"######",
		"#P...#",
		"#.##.#",
		"#....#",
		"######",
	]))
	assert_true(layout.is_front_edge(Vector2i(5, 2)), "right border wall")
	assert_true(layout.is_front_edge(Vector2i(2, 4)), "bottom border wall")
	assert_true(layout.is_front_edge(Vector2i(5, 4)), "front corner")
	assert_false(layout.is_front_edge(Vector2i(2, 0)), "back wall stays tall")
	assert_false(layout.is_front_edge(Vector2i(0, 2)), "left wall stays tall")
	assert_false(layout.is_front_edge(Vector2i(2, 2)), "free-standing wall stays tall")
