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
		var frame: Vector2i = meta.get("frame", SpriteMeta.FRAME)
		assert_eq(Vector2i(tex.get_size()), frame * Vector2i(int(meta.columns), int(meta.rows)), "%s size" % sheet)
		var origin: Vector2i = meta.get("origin", SpriteMeta.ORIGIN)
		assert_true(Rect2i(Vector2i.ZERO, frame).has_point(origin), "%s: feet inside the frame" % sheet)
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


func test_later_biome_enemies_are_painted_at_their_own_size() -> void:
	for id: String in ["cubicle_farm", "hollowmere_manor", "ossuary_set"]:
		var biome := load("res://data/biomes/%s.tres" % id) as BiomeDefinition
		var defs: Array = biome.enemies.values()
		defs.append(biome.boss)
		for def: EnemyDefinition in defs:
			assert_true(SpriteMeta.SHEETS.has(def.sprite), "%s: %s has a sprite" % [id, def.id])
			if SpriteMeta.SHEETS.has(def.sprite):
				var radius := float(SpriteMeta.SHEETS[def.sprite].get("radius", 6.0))
				assert_true(absf(radius - def.body_radius) < 0.01, "%s painted for radius %.1f" % [def.id, def.body_radius])


func test_painted_sewer_tiles_match_the_tile_shapes() -> void:
	var images := ArenaTiles.painted_images(&"sewers")
	assert_eq(images.size(), 21)
	var floor := Vector2i(ArenaTiles.TILE_SIZE)
	for k in 4:
		assert_eq(images[ArenaTiles.WEDGE + k].get_size(), floor + Vector2i(0, ArenaTiles.WALL_HEIGHT))
		assert_eq(images[ArenaTiles.LOW_WEDGE + k].get_size(), floor + Vector2i(0, ArenaTiles.LOW_WALL_HEIGHT))
	for id in [ArenaTiles.FLOOR_A, ArenaTiles.FLOOR_B, ArenaTiles.FLOOR_C, ArenaTiles.PIT]:
		assert_eq(images[id].get_size(), floor)
	for id in [ArenaTiles.WALL, ArenaTiles.WALL_B, ArenaTiles.WALL_C, ArenaTiles.WALL_D]:
		assert_eq(images[id].get_size(), floor + Vector2i(0, ArenaTiles.WALL_HEIGHT))
	assert_eq(images[ArenaTiles.LOW_WALL].get_size(), floor + Vector2i(0, ArenaTiles.LOW_WALL_HEIGHT))
	assert_true(ArenaTiles.painted_images(&"").is_empty())
	var biome := load("res://data/biomes/sewers.tres") as BiomeDefinition
	var ts := ArenaTiles.create_tileset(biome)
	assert_eq(ts.get_source_count(), 21)
	for id in [ArenaTiles.WALL, ArenaTiles.WALL_D]:
		var wall := ts.get_source(id) as TileSetAtlasSource
		assert_eq(wall.get_tile_data(Vector2i.ZERO, 0).texture_origin, Vector2i(0, ArenaTiles.WALL_HEIGHT / 2))
	# Variants show up, mostly plain; a tileset without them (placeholder colours) only uses WALL.
	var counts := {}
	for y in 40:
		for x in 40:
			var id := ArenaTiles.wall_source(Vector2i(x, y), ts)
			counts[id] = int(counts.get(id, 0)) + 1
	assert_eq(counts.size(), 4)
	assert_true(int(counts[ArenaTiles.WALL]) > 800, "mostly plain walls")
	assert_eq(ArenaTiles.wall_source(Vector2i(3, 5), ArenaTiles.create_tileset(null)), ArenaTiles.WALL)


func test_contestant_gear_anchors_cover_both_hands_and_each_foot() -> void:
	var meta: Dictionary = SpriteMeta.SHEETS[&"contestant"]
	for view: String in ActorSprite.VIEWS:
		for anim: String in meta.anims:
			var count := int(meta.anims[anim].count)
			assert_eq(meta.back_hands[view][anim].size(), count, "%s %s back hands" % [anim, view])
			assert_eq(meta.feet[view][anim].size(), count, "%s %s feet" % [anim, view])
		# Gloves go on both hands: the back hand is somewhere else while standing.
		assert_true(meta.back_hands[view].idle[0] != meta.hands[view].idle[0], "%s: two hands" % view)
		# A boot per foot, each covering its own shoe (two rows) and some shin, in every run frame.
		for feet: Array in meta.feet[view].run:
			assert_eq(feet.size(), 2, "%s: two feet while running" % view)
			for r: Rect2i in feet:
				assert_true(r.size.y >= 3 and r.size.x == 4, "%s: boot area %s" % [view, r])
				assert_true(r.end.y <= 0, "%s: the sole is never below the origin" % view)
	var s := ActorSprite.create(&"contestant")
	s.play(&"run")
	assert_eq(s.gear_feet().size(), 2)
	assert_true(s.back_hand_anchor() != Vector2i(-1000, -1000))
	s.free()


## Playtest 3: a female body on the same rig, so every hand, boot and weapon anchor (and so every
## piece of gear) fits both.
func test_body_types_share_the_contestant_rig() -> void:
	var male: Dictionary = SpriteMeta.SHEETS[&"contestant"]
	for body: StringName in ContestantLook.BODY_TYPES:
		var sheet: StringName = ContestantLook.BODY_SHEETS[body]
		assert_true(SpriteMeta.SHEETS.has(sheet), "a sheet for %s" % body)
		var meta: Dictionary = SpriteMeta.SHEETS[sheet]
		for key: String in ["anims", "hands", "back_hands", "feet"]:
			assert_eq(meta[key], male[key], "%s: same %s as the male rig" % [body, key])
		_check_landmarks(sheet)
		_check_swap_colours(sheet)


func test_contestant_frames_locate_head_and_torso_for_gear() -> void:
	_check_landmarks(&"contestant")
	assert_true(ActorSprite.rig_landmarks(&"no_such_sheet").is_empty())


func _check_landmarks(sheet: StringName) -> void:
	var marks: Array = ActorSprite.rig_landmarks(sheet)
	var meta: Dictionary = SpriteMeta.SHEETS[sheet]
	assert_eq(marks.size(), int(meta.columns) * int(meta.rows))
	var columns := int(meta.columns)
	for anim: String in meta.anims:
		var info: Dictionary = meta.anims[anim]
		for view in 2:
			for i in int(info.count):
				var n := (view * int(meta.view_rows) + int(info.row)) * columns + i
				var label := "%s %s %s frame %d" % [sheet, anim, ActorSprite.VIEWS[view], i]
				assert_true(marks[n].hair.size.x >= 5, "hair found (hats sit on it): " + label)
				if anim != "death":
					assert_true(marks[n].torso.size.x >= 6, "torso found (vests sit on it): " + label)


func test_contestant_sheet_still_has_the_gear_colours_the_shader_swaps() -> void:
	_check_swap_colours(&"contestant")


func _check_swap_colours(sheet: StringName) -> void:
	# actor_sprite.gdshader recolours these authored PLAYER_PAL colours (hair, tee, sneakers).
	var img := (load(str(SpriteMeta.SHEETS[sheet].path)) as Texture2D).get_image()
	var wanted := {"7a4a2a": false, "4e2e1a": false, "d9d4c7": false, "aaa496": false, "d23a3a": false, "8e2228": false}
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.5:
				var hex := c.to_html(false)
				if wanted.has(hex):
					wanted[hex] = true
	for hex: String in wanted:
		assert_true(wanted[hex], "%s still uses #%s" % [sheet, hex])


## Playtest: square rooms. Diagonal steps in a wall stand as half blocks facing the open side.
func test_wedges_fill_diagonal_steps() -> void:
	var open := {}
	for c: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
		open[c] = true
	var is_open := func(c: Vector2i) -> bool: return open.has(c)
	assert_eq(ArenaTiles.wedge_kind(Vector2i.ZERO, is_open), 0, "open below: the back half stands")
	open.clear()
	open[Vector2i(-1, 0)] = true
	open[Vector2i(0, -1)] = true
	assert_eq(ArenaTiles.wedge_kind(Vector2i.ZERO, is_open), 1)
	open.clear()
	open[Vector2i(1, 0)] = true
	open[Vector2i(0, -1)] = true
	assert_eq(ArenaTiles.wedge_kind(Vector2i.ZERO, is_open), 2, "open to the right: the left half stands")
	open.clear()
	open[Vector2i(-1, 0)] = true
	open[Vector2i(0, 1)] = true
	assert_eq(ArenaTiles.wedge_kind(Vector2i.ZERO, is_open), 3)
	open.clear()
	open[Vector2i(1, 0)] = true
	assert_eq(ArenaTiles.wedge_kind(Vector2i.ZERO, is_open), -1, "a straight wall stays a block")
	open.clear()
	open[Vector2i(1, 0)] = true
	open[Vector2i(-1, 0)] = true
	assert_eq(ArenaTiles.wedge_kind(Vector2i.ZERO, is_open), -1, "a thin wall stays a block")
	for k in 4:
		assert_eq(ArenaTiles.wedge_polygon(k).size(), 3)


## Rubble and seeps pile against some back walls, never in open floor.
func test_wall_base_decor_hugs_back_walls() -> void:
	var ts := ArenaTiles.create_tileset(load("res://data/biomes/sewers.tres") as BiomeDefinition)
	var walls := {}
	var is_wall := func(c: Vector2i) -> bool: return walls.has(c)
	var placed := 0
	for x in 60:
		assert_eq(ArenaTiles.decor_source(Vector2i(x, 5), is_wall, ts), -1, "open floor stays clear")
	for x in 60:
		walls[Vector2i(x, 4)] = true
	for x in 60:
		var id := ArenaTiles.decor_source(Vector2i(x, 5), is_wall, ts)
		if id >= 0:
			placed += 1
			assert_true(id >= ArenaTiles.DECOR + 2 and id < ArenaTiles.DECOR + 4, "a wall up-right gets ne clutter")
	assert_true(placed > 5 and placed < 40, "some of the wall, not all (%d of 60)" % placed)
	assert_eq(ArenaTiles.decor_source(Vector2i(3, 5), is_wall, ArenaTiles.create_tileset(null)), -1)


func test_title_key_art_fits_the_screen_and_its_interns_have_sheets() -> void:
	var backdrop := load(TitleArtMeta.BACKDROP) as Texture2D
	assert_true(backdrop != null, "the title backdrop exists")
	if backdrop:
		assert_eq(Vector2i(backdrop.get_size()), Vector2i(640, 360), "the backdrop is the native screen size")
	var hero := load(TitleArtMeta.HERO) as Texture2D
	assert_true(hero != null and Vector2i(hero.get_size()) == TitleArtMeta.HERO_SIZE, "the hero still matches its meta")
	var logo := load(TitleArtMeta.LOGO) as Texture2D
	assert_true(logo != null and Vector2i(logo.get_size()) == TitleArtMeta.LOGO_SIZE, "the logo matches its meta")
	var screen := Rect2(0, 0, 640, 360)
	assert_true(screen.has_point(TitleArtMeta.HERO_FEET), "the hero stands on screen")
	assert_true(TitleArtMeta.INTERNS.size() >= 3, "a crowd of interns")
	for row: Dictionary in TitleArtMeta.INTERNS:
		var sheet: StringName = row["sheet"]
		assert_true(SpriteMeta.SHEETS.has(sheet), "%s has a sheet" % sheet)
		if SpriteMeta.SHEETS.has(sheet):
			assert_true(SpriteMeta.SHEETS[sheet].anims.has(row["anim"]), "%s plays %s" % [sheet, row["anim"]])
		assert_true(screen.has_point(row["feet"]), "%s stands on screen" % sheet)
		# clear of the info panel along the bottom right
		assert_true(row["feet"].y <= TitleArtMeta.PANEL_TOP, "%s stands above the info panel" % sheet)
