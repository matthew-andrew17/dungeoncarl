extends TestCase
## The Lot's deck plan (LotLayout): a valid, reachable deck, every building on the floor with a free
## front step, lanes and furniture that don't trip over each other, and four signposted districts.


func _layout() -> ArenaLayout:
	return ArenaLayout.new(PackedStringArray(LotLayout.ROWS))


func test_deck_is_valid_and_bigger_than_the_old_one() -> void:
	var layout := _layout()
	assert_eq(layout.validate(), PackedStringArray(), "deck layout problems")
	assert_eq(layout.spawn_cells.size(), 1, "one arrival point")
	var floor_cells := 0
	for y in layout.height:
		for x in layout.width:
			if layout.is_walkable(Vector2i(x, y)):
				floor_cells += 1
	# The old single-room deck had about 410 floor cells; the redesign nearly doubles it.
	assert_true(floor_cells > 700, "the deck is bigger (%d floor cells)" % floor_cells)


func test_spawn_is_on_the_plaza() -> void:
	assert_true(LotLayout.PLAZA.has_point(_layout().spawn_cells[0]), "you arrive on the Plaza")


func test_buildings_stand_on_floor_with_a_reachable_front_step() -> void:
	var layout := _layout()
	var reachable := layout.reachable_from(layout.spawn_cells[0])
	var buildings := LotLayout.buildings()
	for id: StringName in buildings:
		var cell: Vector2i = buildings[id]
		assert_true(layout.is_walkable(cell), "%s stands on the floor" % id)
		var step := cell + Vector2i(1, 1)
		assert_true(reachable.has(step), "%s's front step is reachable from the Plaza" % id)


func test_lanes_run_over_open_floor() -> void:
	var layout := _layout()
	var blocked := {}
	for cell: Vector2i in LotLayout.buildings().values():
		blocked[cell] = true
	for d: Array in LotLayout.DECOR:
		blocked[d[1]] = true
	for cell in LotLayout.lane_cells():
		assert_true(layout.is_walkable(cell), "lane cell %s is floor" % cell)
		assert_false(blocked.has(cell), "nothing stands on lane cell %s" % cell)


func test_furniture_stays_out_of_the_way() -> void:
	var layout := _layout()
	var taken := {}
	for cell: Vector2i in LotLayout.buildings().values():
		taken[cell] = "building"
		taken[cell + Vector2i(1, 1)] = "front step"
	for cell in LotLayout.LOUNGE:
		taken[cell] = "lounge"
	for n in 9:
		taken[LotLayout.overflow_cell(n)] = "overflow"
	for d: Array in LotLayout.DECOR:
		var cell: Vector2i = d[1]
		assert_true(layout.is_walkable(cell), "%s at %s is on the floor" % [d[0], cell])
		assert_false(taken.has(cell), "%s at %s clashes with a %s" % [d[0], cell, taken.get(cell, "")])
		taken[cell] = String(d[0])
	for cell in LotLayout.LOUNGE:
		assert_true(layout.is_walkable(cell), "lounge spot %s is floor" % cell)
	for n in 9:
		assert_true(layout.is_walkable(LotLayout.overflow_cell(n)), "overflow spot %d is floor" % n)
		assert_false(LotLayout.lane_cells().has(LotLayout.overflow_cell(n)), "overflow spot %d is off the lanes" % n)


func test_four_signposted_districts() -> void:
	var layout := _layout()
	assert_eq(LotLayout.DISTRICTS.size(), 4)
	for district: Dictionary in LotLayout.DISTRICTS:
		assert_true(str(district.name) != "" and str(district.booths) != "", "district has a name and a directory line")
		assert_true(layout.is_walkable(district.sign), "%s's signpost stands on the floor" % district.name)
		assert_false(LotLayout.PLAZA.has_point(district.sign), "%s's signpost stands in its corridor" % district.name)
		assert_true(LotLayout.PLAZA.has_point((district.lanes[0] as Array)[0]), "%s's lane starts on the Plaza" % district.name)


func test_staff_posts_stand_clear_by_their_facility() -> void:
	var layout := _layout()
	var reachable := layout.reachable_from(layout.spawn_cells[0])
	var taken := {}
	for cell: Vector2i in LotLayout.buildings().values():
		taken[cell] = "a building"
		taken[cell + Vector2i(1, 1)] = "a front step"
	for d: Array in LotLayout.DECOR:
		taken[d[1]] = String(d[0])
	for facility in MetaRules.STAFFED:
		var feet := LotLayout.facility_cell(facility)
		assert_true(LotLayout.buildings().values().has(feet), "%s has a building" % facility)
		for k in MetaRules.MAX_STAFF:
			var cell := LotLayout.staff_cell(facility, k)
			assert_true(reachable.has(cell), "%s staff post %d is reachable floor" % [facility, k])
			assert_false(taken.has(cell), "%s staff post %d clashes with %s" % [facility, k, taken.get(cell, "")])
			assert_true(absi(cell.x - feet.x) + absi(cell.y - feet.y) <= 4, "%s staff post %d is by the counter" % [facility, k])
			taken[cell] = "another staff post"


func test_idle_retirees_sit_in_the_tavern_and_stroll_to_the_plaza() -> void:
	var layout := _layout()
	var reachable := layout.reachable_from(layout.spawn_cells[0])
	var lanes := LotLayout.lane_cells()
	assert_true(LotLayout.TAVERN_ROOM.has_point(LotLayout.TAVERN), "the bar stands in the Tavern")
	for cell in LotLayout.LOUNGE:
		assert_true(LotLayout.TAVERN_ROOM.has_point(cell), "lounge spot %s is in the Tavern" % cell)
		assert_true(reachable.has(cell), "lounge spot %s is reachable" % cell)
		assert_false(lanes.has(cell), "lounge spot %s is off the lanes" % cell)
	for cell in LotLayout.OUTINGS:
		assert_true(LotLayout.PLAZA.has_point(cell) and reachable.has(cell), "outing spot %s is on the Plaza" % cell)
		assert_false(lanes.has(cell), "outing spot %s is off the lanes" % cell)
