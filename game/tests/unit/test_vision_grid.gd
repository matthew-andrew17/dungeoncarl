extends TestCase


## Builds a grid with unit-spaced cell centres from ASCII rows ('#' opaque).
func _make_grid(rows: Array) -> VisionGrid:
	var h := rows.size()
	var w: int = rows[0].length()
	var centers := PackedVector2Array()
	var opaque := PackedByteArray()
	for y in h:
		for x in w:
			centers.append(Vector2(x, y))
			opaque.append(1 if rows[y][x] == "#" else 0)
	return VisionGrid.new(w, h, centers, opaque)


func _see_from(grid: VisionGrid, cell: Vector2i, radius: float) -> bool:
	var cells: Array[Vector2i] = [cell]
	return grid.update(PackedVector2Array([Vector2(cell)]), cells, radius)


func test_radius_mode_reveals_within_radius_and_remembers_explored() -> void:
	var grid := _make_grid([".......", ".......", "......."])
	assert_true(_see_from(grid, Vector2i(0, 1), 1.5), "first update changes state")
	assert_true(grid.is_visible(Vector2i(1, 1)))
	assert_false(grid.is_explored(Vector2i(5, 1)))
	_see_from(grid, Vector2i(6, 1), 1.5)
	assert_false(grid.is_visible(Vector2i(1, 1)), "out of range is no longer visible")
	assert_true(grid.is_explored(Vector2i(1, 1)), "but stays explored")
	assert_true(grid.is_visible(Vector2i(5, 1)))
	assert_false(_see_from(grid, Vector2i(6, 1), 1.5), "no change when nothing moved")


func test_explored_memory_survives_a_save() -> void:
	var grid := _make_grid([".......", ".......", "......."])
	_see_from(grid, Vector2i(0, 1), 1.5)
	var mask := grid.explored_mask()
	var resumed := _make_grid([".......", ".......", "......."])
	assert_true(resumed.restore_explored(mask))
	assert_true(resumed.is_explored(Vector2i(1, 1)), "seen cells come back explored")
	assert_false(resumed.is_visible(Vector2i(1, 1)), "but not visible")
	assert_false(resumed.is_explored(Vector2i(5, 1)))
	assert_false(resumed.restore_explored(PackedByteArray([1, 1])), "a mask for another floor is ignored")


func test_radius_mode_ignores_walls() -> void:
	var grid := _make_grid(["..#.."])
	_see_from(grid, Vector2i(0, 0), 10.0)
	assert_true(grid.is_visible(Vector2i(4, 0)))


func test_line_of_sight_mode_hides_cells_behind_walls() -> void:
	var grid := _make_grid([
		".....",
		"..#..",
		".....",
	])
	grid.mode = VisionGrid.Mode.LINE_OF_SIGHT
	_see_from(grid, Vector2i(0, 1), 10.0)
	assert_true(grid.is_visible(Vector2i(2, 1)), "the wall itself is visible")
	assert_false(grid.is_visible(Vector2i(4, 1)), "cell directly behind the wall is hidden")
	assert_true(grid.is_visible(Vector2i(4, 0)), "cells around the wall stay visible")


func test_hybrid_mode_sees_behind_walls_only_up_close() -> void:
	var grid := _make_grid([
		"..........",
		"..........",
		"..#.......",
		"..........",
		"..........",
	])
	grid.mode = VisionGrid.Mode.HYBRID
	grid.near_radius = 3.5
	_see_from(grid, Vector2i(0, 2), 20.0)
	assert_true(grid.is_visible(Vector2i(3, 2)), "behind the wall but within the near radius")
	assert_false(grid.is_visible(Vector2i(9, 2)), "further behind the wall stays hidden")
	assert_true(grid.is_visible(Vector2i(5, 4)), "far cells in line of sight are visible")


func test_off_mode_sees_everything() -> void:
	var grid := _make_grid(["..#.."])
	grid.mode = VisionGrid.Mode.OFF
	assert_true(grid.is_visible(Vector2i(4, 0)))
	assert_true(grid.is_explored(Vector2i(4, 0)))


func test_bounded_scan_matches_full_scan() -> void:
	var rows := ["..........", "...#......", "......#...", "..........", "....##...."]
	var full := _make_grid(rows)
	var bounded := _make_grid(rows)
	for g: VisionGrid in [full, bounded]:
		g.mode = VisionGrid.Mode.LINE_OF_SIGHT
	var cells: Array[Vector2i] = [Vector2i(4, 2)]
	var pos := PackedVector2Array([Vector2(4, 2)])
	full.update(pos, cells, 3.0)
	bounded.update(pos, cells, 3.0, 3)
	assert_eq(bounded.states, full.states)
	cells = [Vector2i(8, 1)]
	pos = PackedVector2Array([Vector2(8, 1)])
	full.update(pos, cells, 3.0)
	bounded.update(pos, cells, 3.0, 3)
	assert_eq(bounded.states, full.states, "after moving, old cells are demoted the same way")


## A closing door (set_opaque) cuts line of sight on the next update; opening it restores it.
func test_set_opaque_toggles_sight_through_a_cell() -> void:
	var grid := _make_grid(["#######", "#.....#", "#######"])
	grid.mode = VisionGrid.Mode.LINE_OF_SIGHT
	_see_from(grid, Vector2i(1, 1), 10.0)
	assert_true(grid.is_visible(Vector2i(5, 1)), "open corridor")
	grid.set_opaque(Vector2i(3, 1), true)
	_see_from(grid, Vector2i(1, 1), 10.0)
	assert_true(grid.is_visible(Vector2i(3, 1)), "the door itself is visible")
	assert_false(grid.is_visible(Vector2i(5, 1)), "closed door blocks sight")
	grid.set_opaque(Vector2i(3, 1), false)
	_see_from(grid, Vector2i(1, 1), 10.0)
	assert_true(grid.is_visible(Vector2i(5, 1)), "opened again")


func test_sealed_cells_stay_unseen_until_unsealed() -> void:
	var grid := _make_grid(["..#.."])
	grid.mode = VisionGrid.Mode.HYBRID
	grid.near_radius = 10.0
	grid.set_sealed(Vector2i(3, 0), true)
	_see_from(grid, Vector2i(1, 0), 10.0)
	assert_false(grid.is_explored(Vector2i(3, 0)), "peripheral vision does not reveal a hidden room")
	assert_true(grid.is_visible(Vector2i(4, 0)), "unsealed cells behind it still follow the mode")
	grid.set_sealed(Vector2i(3, 0), false)
	_see_from(grid, Vector2i(1, 0), 10.0)
	assert_true(grid.is_visible(Vector2i(3, 0)), "visible once the wall is broken")