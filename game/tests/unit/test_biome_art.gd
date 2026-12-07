extends TestCase
## M6 biome art after the Sewers: painted tilesets (art/biome_art.py), prop sprites, floor decoration.

const PAINTED: Array[String] = ["sewers", "cubicle_farm", "hollowmere_manor", "ossuary_set"]


func _biome(id: String) -> BiomeDefinition:
	return load("res://data/biomes/%s.tres" % id) as BiomeDefinition


func test_every_biome_has_a_full_painted_tileset() -> void:
	for id in PAINTED:
		var biome := _biome(id)
		assert_true(SpriteMeta.TILESETS.has(biome.tile_art), "%s has painted tiles" % id)
		var images := ArenaTiles.painted_images(biome.tile_art)
		assert_true(images.size() >= ArenaTiles.DECOR + 4, "%s: floors, walls, wedges and wall-base clutter" % id)
		assert_eq(images[ArenaTiles.WALL].get_size(), Vector2i(32, 16 + ArenaTiles.WALL_HEIGHT), id)
		assert_eq(images[ArenaTiles.LOW_WALL].get_size(), Vector2i(32, 16 + ArenaTiles.LOW_WALL_HEIGHT), id)
		var ts := ArenaTiles.create_tileset(biome)
		for source in images.size():
			assert_eq(ts.has_source(source), not images[source].is_empty(), "%s source %d" % [id, source])


func test_cubicle_partitions_are_a_lower_inner_wall() -> void:
	var images := ArenaTiles.painted_images(&"cubicle_farm")
	assert_true(images.size() > ArenaTiles.INNER_WALL, "the Cubicle Farm paints partitions")
	assert_true(images[ArenaTiles.INNER_WALL].get_height() < images[ArenaTiles.WALL].get_height(), "shoulder height")
	var manor := ArenaTiles.create_tileset(load("res://data/biomes/hollowmere_manor.tres") as BiomeDefinition)
	assert_false(manor.has_source(ArenaTiles.INNER_WALL), "the manor keeps one wall")


func test_new_biomes_have_their_own_cracked_walls() -> void:
	for id: String in ["cubicle_farm", "hollowmere_manor", "ossuary_set"]:
		var images := ArenaTiles.painted_images(StringName(id))
		assert_true(images.size() > ArenaTiles.CRACKED_WALL and not images[ArenaTiles.CRACKED_WALL].is_empty(), id)
		assert_eq(images[ArenaTiles.CRACKED_WALL].get_height(), images[ArenaTiles.WALL].get_height(), id)
	var cubicle := ArenaTiles.painted_images(&"cubicle_farm")
	assert_eq(cubicle[ArenaTiles.CRACKED_INNER].get_height(), cubicle[ArenaTiles.INNER_WALL].get_height(),
		"a cracked partition is partition height")
	assert_false(ArenaTiles.create_tileset(load("res://data/biomes/sewers.tres") as BiomeDefinition).has_source(ArenaTiles.CRACKED_WALL),
		"the Sewers keep the drawn cracks")


func test_loot_boxes_have_closed_open_and_lid_rows_per_tier() -> void:
	var sheet := load(SpriteMeta.LOOT_BOXES_PATH) as Texture2D
	assert_eq(SpriteMeta.LOOT_BOX_TIERS, LootBox.NAMES.size())
	assert_eq(Vector2i(sheet.get_size()), SpriteMeta.LOOT_BOX_SIZE * Vector2i(SpriteMeta.LOOT_BOX_TIERS, 3))  # closed, open body, lid


func test_inner_walls_have_floor_on_opposite_sides() -> void:
	var open := func(c: Vector2i) -> bool: return c.y == 4 or c.y == 6
	assert_true(ArenaTiles.is_inner_wall(Vector2i(3, 5), open), "a partition row between two aisles")
	var one_side := func(c: Vector2i) -> bool: return c.y == 6
	assert_false(ArenaTiles.is_inner_wall(Vector2i(3, 5), one_side), "a perimeter wall")
	# A cubicle junction: the spine runs along y = 5 and stubs go up and down from x = 3.
	var junction := func(c: Vector2i) -> bool: return c.y != 5 and c.x != 3
	assert_true(ArenaTiles.is_inner_wall(Vector2i(3, 5), junction), "where partitions meet")
	var block := func(c: Vector2i) -> bool: return c.x > 4
	assert_false(ArenaTiles.is_inner_wall(Vector2i(3, 5), block), "inside a thick wall")


func test_prop_sprites_fit_the_sheet() -> void:
	var tex := PropSprite.texture()
	assert_true(tex != null, "props sheet loads")
	for prop: StringName in SpriteMeta.PROPS:
		var rect: Rect2i = SpriteMeta.PROPS[prop].rect
		assert_true(Rect2i(Vector2i.ZERO, Vector2i(tex.get_size())).encloses(rect), "%s inside the sheet" % prop)
	for lamp: StringName in [&"candelabra", &"candles"]:
		assert_true(PropSprite.flames(lamp).size() >= 3, "%s has flames to glow" % lamp)
	assert_eq(PropSprite.flames(&"desk").size(), 0)


func test_biome_props_and_lamps_are_skinned() -> void:
	assert_eq(_biome("hollowmere_manor").lamp_style, &"candelabra")
	assert_eq(_biome("ossuary_set").lamp_style, &"candles")
	assert_eq(_biome("sewers").lamp_style, &"work_light")
	assert_eq(StringName(_biome("cubicle_farm").prop_skins.get(&"desk", &"")), &"desk")
	# A desk's monitor faces its chair: desks looking away from the camera show the case's back.
	var farm := _biome("cubicle_farm")
	assert_eq(FloorBuilder.prop_skin(farm, {"kind": &"desk", "cell": Vector2i.ZERO, "facing": Vector2i.DOWN}), &"desk")
	assert_eq(FloorBuilder.prop_skin(farm, {"kind": &"desk", "cell": Vector2i.ZERO, "facing": Vector2i.UP}), &"desk_back")
	assert_eq(FloorBuilder.prop_skin(farm, {"kind": &"desk", "cell": Vector2i.ZERO}), &"desk")
	assert_eq(FloorBuilder.prop_skin(_biome("sewers"), {"kind": &"desk", "cell": Vector2i.ZERO, "facing": Vector2i.UP}), &"", "code-drawn desks stay code-drawn")


func test_floor_decor_is_deterministic_and_on_floor() -> void:
	var expected := {"hollowmere_manor": "rug", "cubicle_farm": "arrow", "ossuary_set": "tape"}
	for id: String in expected:
		var biome := _biome(id)
		var gen := FloorGenerator.new(biome)
		var found := 0
		for s in 12:
			var plan := gen.generate(1 + s % 3, 500 + s)
			var a := FloorDecor.place(plan, biome.floor_decor)
			var b := FloorDecor.place(plan, biome.floor_decor)
			assert_eq(a, b, "%s seed %d: same seed, same decoration" % [id, s])
			for item in a:
				assert_eq(item.type, expected[id], id)
				found += 1
				match item.type:
					"rug":
						var r: Rect2i = item.rect
						for y in range(r.position.y, r.end.y):
							for x in range(r.position.x, r.end.x):
								assert_true(FloorDecor._is_floor(plan, Vector2i(x, y)), "%s rug on floor" % id)
					"arrow":
						var to: Vector2i = plan.stairs_cell - Vector2i(item.from)
						assert_true(Vector2(item.dir).dot(Vector2(to)) > 0.0, "arrows point toward the exit")
					"tape":
						assert_true(FloorDecor._is_floor(plan, item.cell), "%s tape on floor" % id)
		assert_true(found > 0, "%s: some decoration over 12 floors" % id)
	assert_eq(FloorDecor.place(FloorGenerator.new(_biome("sewers")).generate(1, 7), &""), [] as Array[Dictionary])
