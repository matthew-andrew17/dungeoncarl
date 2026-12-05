extends TestCase
## M6 art slice: sprite sheets (art/make_slice.py → SpriteMeta), ActorSprite and painted tiles.

const ENEMY_ANIMS: Array[String] = ["idle", "run", "windup", "attack", "hurt", "death"]


func test_frame_at_loops_or_holds_the_last_frame() -> void:
	var looped := {"count": 4, "fps": 10, "loop": true}
	var once := {"count": 4, "fps": 10, "loop": false}
	assert_eq(ActorSprite.frame_at(looped, 0.0), 0)
	assert_eq(ActorSprite.frame_at(looped, 0.25), 2)
	assert_eq(ActorSprite.frame_at(looped, 0.45), 0, "wraps")
	assert_eq(ActorSprite.frame_at(once, 0.45), 3, "holds")
	assert_eq(ActorSprite.frame_at(once, -1.0), 0)


func test_facing_picks_view_and_mirror() -> void:
	var s := ActorSprite.create(&"contestant")
	s.set_facing(Vector2(-1, 0.2))
	assert_eq(s.view, 0)
	assert_true(s.flip_h, "left mirrors")
	s.set_facing(Vector2(0, -1))
	assert_eq(s.view, 1, "up shows the back")
	assert_true(s.flip_h, "straight up keeps the old mirror")
	s.set_facing(Vector2(1, 1))
	assert_false(s.flip_h)
	assert_true(s.hand_anchor().x > 0.0, "front hand ahead when facing right")
	s.set_facing(Vector2(-1, 1))
	assert_true(s.hand_anchor().x < 0.0, "and mirrored when facing left")
	s.free()


func test_back_view_uses_the_lower_rows() -> void:
	var s := ActorSprite.create(&"contestant")
	var info: Dictionary = s.meta.anims["death"]
	s.set_facing(Vector2(0, -1))
	s.show_progress(&"death", 1.0)
	var row := int(s.meta.view_rows) + int(info.row)
	assert_eq(s.frame, row * int(s.meta.columns) + int(info.count) - 1)
	assert_true(s.is_finished())
	s.free()


func test_sheets_fit_their_textures_and_have_hands_for_every_frame() -> void:
	assert_true(SpriteMeta.SHEETS.size() >= 2)
	for sheet: StringName in SpriteMeta.SHEETS:
		var meta: Dictionary = SpriteMeta.SHEETS[sheet]
		var tex := load(str(meta.path)) as Texture2D
		assert_true(tex != null, "%s texture" % sheet)
		assert_eq(Vector2i(tex.get_size()), SpriteMeta.FRAME * Vector2i(int(meta.columns), int(meta.rows)), "%s size" % sheet)
		assert_eq(int(meta.rows), 2 * int(meta.view_rows), "%s: front + back" % sheet)
		for anim: String in meta.anims:
			var info: Dictionary = meta.anims[anim]
			assert_true(int(info.row) < int(meta.view_rows) and int(info.count) <= int(meta.columns), "%s.%s fits" % [sheet, anim])
			for view: String in ActorSprite.VIEWS:
				assert_eq(meta.hands[view].get(anim, []).size(), int(info.count), "%s.%s %s hands" % [sheet, anim, view])


func test_enemy_sprites_exist_with_the_animations_enemies_play() -> void:
	var found := 0
	for file in DirAccess.get_files_at("res://data/enemies"):
		var def := load("res://data/enemies/" + file.trim_suffix(".remap")) as EnemyDefinition
		if def == null or def.sprite == &"":
			continue
		found += 1
		assert_true(SpriteMeta.SHEETS.has(def.sprite), "%s sheet" % def.id)
		for anim in ENEMY_ANIMS:
			assert_true(SpriteMeta.SHEETS[def.sprite].anims.has(anim), "%s: %s" % [def.id, anim])
	assert_true(found >= 1, "the Unpaid Intern has a sprite")


func test_painted_sewer_tiles_match_the_tile_shapes() -> void:
	var images := ArenaTiles.painted_images(&"sewers")
	assert_eq(images.size(), 6)
	var floor := Vector2i(ArenaTiles.TILE_SIZE)
	for id in [ArenaTiles.FLOOR_A, ArenaTiles.FLOOR_B, ArenaTiles.FLOOR_C, ArenaTiles.PIT]:
		assert_eq(images[id].get_size(), floor)
	assert_eq(images[ArenaTiles.WALL].get_size(), floor + Vector2i(0, ArenaTiles.WALL_HEIGHT))
	assert_eq(images[ArenaTiles.LOW_WALL].get_size(), floor + Vector2i(0, ArenaTiles.LOW_WALL_HEIGHT))
	assert_true(ArenaTiles.painted_images(&"").is_empty())
	var biome := load("res://data/biomes/sewers.tres") as BiomeDefinition
	var ts := ArenaTiles.create_tileset(biome)
	assert_eq(ts.get_source_count(), 6)
	var wall := ts.get_source(ArenaTiles.WALL) as TileSetAtlasSource
	assert_eq(wall.get_tile_data(Vector2i.ZERO, 0).texture_origin, Vector2i(0, ArenaTiles.WALL_HEIGHT / 2))
