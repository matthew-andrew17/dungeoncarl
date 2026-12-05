class_name ArenaTiles
## Builds the isometric TileSet: from the biome's painted sheet (BiomeDefinition.tile_art, M6 art)
## or, until a biome has one, procedurally from its placeholder colours.
## 32×16 diamond tiles; walls are 24 px tall blocks, front-edge walls are low (6 px).

const TILE_SIZE := Vector2i(32, 16)
const FLOOR_A := 0
const FLOOR_B := 1
const FLOOR_C := 2
const PIT := 3
const WALL := 4
const LOW_WALL := 5
## Worn variants of the full wall (painted tilesets only): slime drips, an outflow pipe, cracks.
const WALL_B := 6
const WALL_C := 7
const WALL_D := 8
const WALL_HEIGHT := 24
const LOW_WALL_HEIGHT := 6


## Colours come from the biome palette (null: the Sewers defaults, e.g. the arena).
static func create_tileset(biome: BiomeDefinition = null) -> TileSet:
	var pal := biome if biome else BiomeDefinition.new()
	var fc := pal.floor_colors
	var wc := pal.wall_colors
	var ts := TileSet.new()
	ts.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC
	ts.tile_layout = TileSet.TILE_LAYOUT_DIAMOND_DOWN
	ts.tile_size = TILE_SIZE
	var images := painted_images(pal.tile_art)
	if not images.is_empty():
		for id in images.size():
			_add(ts, id, images[id], _origin(id))
		return ts
	_add(ts, FLOOR_A, _floor_image(fc[0], 1), Vector2i.ZERO)
	_add(ts, FLOOR_B, _floor_image(fc[1], 2), Vector2i.ZERO)
	_add(ts, FLOOR_C, _floor_image(fc[2], 3), Vector2i.ZERO)
	_add(ts, PIT, _pit_image(pal.pit_colors[0], pal.pit_colors[1]), Vector2i.ZERO)
	_add(ts, WALL, _block_image(WALL_HEIGHT, wc[0], wc[1], wc[2]), Vector2i(0, WALL_HEIGHT / 2))
	_add(ts, LOW_WALL, _block_image(LOW_WALL_HEIGHT, wc[0], wc[1], wc[2]), Vector2i(0, LOW_WALL_HEIGHT / 2))
	return ts


## The painted tiles of a sheet, one image per source id (FLOOR_A..LOW_WALL); empty when there is none.
static func painted_images(art: StringName) -> Array[Image]:
	var images: Array[Image] = []
	if art == &"" or not SpriteMeta.TILESETS.has(art):
		return images
	var info: Dictionary = SpriteMeta.TILESETS[art]
	var sheet := (load(str(info.path)) as Texture2D).get_image()
	for rect: Rect2i in info.regions:
		images.append(sheet.get_region(rect))
	return images


static func _origin(id: int) -> Vector2i:
	match id:
		WALL, WALL_B, WALL_C, WALL_D: return Vector2i(0, WALL_HEIGHT / 2)
		LOW_WALL: return Vector2i(0, LOW_WALL_HEIGHT / 2)
	return Vector2i.ZERO


## Deterministic floor variation: mostly A, some B, a little accent C.
static func floor_source(cell: Vector2i) -> int:
	var h := absi(cell.x * 73856093 ^ cell.y * 19349663) % 100
	if h < 8:
		return FLOOR_C
	if h < 30:
		return FLOOR_B
	return FLOOR_A


## Deterministic wall variation: mostly the plain wall, some worn ones where the tileset has them.
## Cracked (secret) walls stay plain so their own cracks read.
static func wall_source(cell: Vector2i, ts: TileSet) -> int:
	var h := absi(cell.x * 83492791 ^ cell.y * 19349663) % 100
	var pick := WALL
	if h < 12:
		pick = WALL_B
	elif h < 22:
		pick = WALL_C
	elif h < 34:
		pick = WALL_D
	return pick if ts.has_source(pick) else WALL


static func _add(ts: TileSet, id: int, image: Image, origin: Vector2i) -> void:
	var source := TileSetAtlasSource.new()
	source.texture = ImageTexture.create_from_image(image)
	source.texture_region_size = image.get_size()
	source.create_tile(Vector2i.ZERO)
	source.get_tile_data(Vector2i.ZERO, 0).texture_origin = origin
	ts.add_source(source, id)


static func _diamond_distance(px: int, py: int, center: Vector2) -> float:
	var p := Vector2(px + 0.5, py + 0.5)
	return absf(p.x - center.x) / (TILE_SIZE.x * 0.5) + absf(p.y - center.y) / (TILE_SIZE.y * 0.5)


static func _floor_image(base: Color, salt: int) -> Image:
	var img := Image.create_empty(TILE_SIZE.x, TILE_SIZE.y, false, Image.FORMAT_RGBA8)
	var center := Vector2(TILE_SIZE) * 0.5
	for y in TILE_SIZE.y:
		for x in TILE_SIZE.x:
			var d := _diamond_distance(x, y, center)
			if d > 1.0:
				continue
			var c := base
			if d > 0.88:
				c = base.darkened(0.35)
			elif (x * 7 + y * 13 + salt * 5) % 23 == 0:
				c = base.lightened(0.12)
			img.set_pixel(x, y, c)
	return img


static func _pit_image(deep: Color, edge: Color) -> Image:
	var img := Image.create_empty(TILE_SIZE.x, TILE_SIZE.y, false, Image.FORMAT_RGBA8)
	var center := Vector2(TILE_SIZE) * 0.5
	for y in TILE_SIZE.y:
		for x in TILE_SIZE.x:
			var d := _diamond_distance(x, y, center)
			if d > 1.0:
				continue
			img.set_pixel(x, y, deep.lerp(edge, d * d))
	return img


static func _block_image(block_height: int, top: Color, left: Color, right: Color) -> Image:
	var w := TILE_SIZE.x
	var half_h := TILE_SIZE.y / 2
	var h := TILE_SIZE.y + block_height
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var top_center := Vector2(w * 0.5, half_h)
	var left_face := PackedVector2Array([Vector2(0, half_h), Vector2(w / 2, TILE_SIZE.y),
		Vector2(w / 2, TILE_SIZE.y + block_height), Vector2(0, half_h + block_height)])
	var right_face := PackedVector2Array([Vector2(w / 2, TILE_SIZE.y), Vector2(w, half_h),
		Vector2(w, half_h + block_height), Vector2(w / 2, TILE_SIZE.y + block_height)])
	for y in h:
		for x in w:
			var p := Vector2(x + 0.5, y + 0.5)
			var d := _diamond_distance(x, y, top_center)
			if d <= 1.0:
				img.set_pixel(x, y, top.darkened(0.2) if d > 0.85 else top)
			elif Geometry2D.is_point_in_polygon(p, left_face):
				img.set_pixel(x, y, left.darkened(0.25) if (y + x / 2) % 6 == 0 else left)
			elif Geometry2D.is_point_in_polygon(p, right_face):
				img.set_pixel(x, y, right.darkened(0.25) if (y - x / 2 + 32) % 6 == 0 else right)
	return img
