class_name Minimap
extends CanvasLayer
## Isometric minimap of explored cells (from the fog's VisionGrid), with players, enemies and the
## stairs once seen, and the safe rooms (Green Room, Guild Hall: tinted floor and a marker) once any of
## their floor has been seen. Enemies only appear once you've actually seen them: hunting ones (already seen)
## stay as red dots in the fog, idle ones only while visible. The map toggle (Tab / M by default)
## switches between the corner radar and a big centred view.
##
## Rendered as real pixel diamonds at 1/4 world scale (each cell 8x4) and drawn at half size, so
## the radar follows the party smoothly instead of jumping cell by cell. Only cells whose fog state
## changed are repainted.

const REFRESH := 0.1
const MARGIN := 4.0
## Image pixels per world pixel (cells are 32x16 in the world, 8x4 here).
const WORLD_SCALE := 0.25
## Screen (canvas) pixels per image pixel for the corner radar.
const SMALL_SCALE := 0.5
## Map pixels shown by the corner radar (on screen: RADAR_SIZE * SMALL_SCALE).
const RADAR_SIZE := Vector2(256, 128)
## Pixel rows of one 8x4 cell diamond around its centre: [row offset, first column offset, width].
const DIAMOND_ROWS := [[-2, -1, 2], [-1, -3, 6], [0, -3, 6], [1, -1, 2]]
const COLORS := {
	"floor": Color(0.42, 0.47, 0.52),
	"wall": Color(0.75, 0.62, 0.5),
	"pit": Color(0.12, 0.3, 0.2),
	"door": Color(0.35, 0.9, 0.5),
	"green_room": Color(0.3, 0.72, 0.52),
	"guild": Color(0.82, 0.55, 0.28),
}
## Safe rooms on the map: [plan room field, terrain colour key, marker colour, big-map label].
const SAFE_ROOMS := [
	["green_room", "green_room", Color(0.45, 1.0, 0.65), "GREEN ROOM"],
	["guild_room", "guild", Color(1.0, 0.68, 0.32), "GUILD HALL"],
]
const UNDRAWN := 255

var map: ArenaMap
var fog: FogOfWar
var plan: FloorPlan
var big := false
var _image: Image
var _texture: ImageTexture
var _terrain := PackedColorArray()
var _centers: Array[Vector2i] = []
## Fog state each cell was last painted with (UNDRAWN forces a repaint).
var _drawn := PackedByteArray()
var _view: Control
var _timer := 0.0
var _w := 0
var _h := 0
var _origin_px := Vector2.ZERO
var _origin_world := Vector2.ZERO
## Fixed landmarks always shown (The Lot's buildings): {"pos": world position, "color", "label"};
## labelled on the big view.
var markers: Array = []
## Safe rooms found so far: plan room index -> true (checked against the fog each refresh until seen).
var _rooms_seen := {}


func setup(p_map: ArenaMap, p_fog: FogOfWar, p_plan: FloorPlan) -> void:
	map = p_map
	fog = p_fog
	plan = p_plan


func _ready() -> void:
	layer = 9
	add_to_group("minimap")
	var lay := map.layout
	_w = (lay.width + lay.height) * 4
	_h = (lay.width + lay.height) * 2
	_image = Image.create_empty(_w, _h, false, Image.FORMAT_RGBA8)
	_texture = ImageTexture.create_from_image(_image)
	_view = Control.new()
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_view.draw.connect(_draw_view)
	add_child(_view)
	_origin_px = Vector2(_cell_center(Vector2i.ZERO))
	_origin_world = map.cell_to_world(Vector2i.ZERO)
	_precompute()
	_refresh_image()


func _unhandled_input(event: InputEvent) -> void:
	if Keybinds.matches(&"map", event):
		big = not big


func _process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = REFRESH
		_refresh_image()
		_update_rooms_seen()
	_view.queue_redraw()


## Re-reads one cell's terrain (a secret wall was smashed, a door was added).
func refresh_cell(cell: Vector2i) -> void:
	if not map.layout.in_bounds(cell):
		return
	var i := cell.y * map.layout.width + cell.x
	_terrain[i] = _terrain_color(cell)
	_drawn[i] = UNDRAWN


## Image-space centre of a cell's diamond (the corner shared by its four middle pixels).
func _cell_center(cell: Vector2i) -> Vector2i:
	return Vector2i((cell.x - cell.y + map.layout.height) * 4, (cell.x + cell.y + 1) * 2)


## Continuous image-space position of a world point.
func world_to_map(world_pos: Vector2) -> Vector2:
	return _origin_px + (world_pos - _origin_world) * WORLD_SCALE


func _refresh_image() -> void:
	var grid := fog.grid
	var all := grid.mode == VisionGrid.Mode.OFF
	var changed := false
	for i in _terrain.size():
		var c := _terrain[i]
		if c.a == 0.0:
			continue
		var state := VisionGrid.VISIBLE if all else grid.states[i]
		if _drawn[i] == state:
			continue
		_drawn[i] = state
		changed = true
		var paint := Color(0, 0, 0, 0)
		if state == VisionGrid.VISIBLE:
			paint = Color(c, 0.9)
		elif state == VisionGrid.EXPLORED:
			paint = Color(c.darkened(0.45), 0.9)
		var center := _centers[i]
		for row: Array in DIAMOND_ROWS:
			_image.fill_rect(Rect2i(center.x + int(row[1]), center.y + int(row[0]), int(row[2]), 1), paint)
	if changed:
		_texture.update(_image)


## Terrain colour and diamond position are computed once per cell.
func _precompute() -> void:
	var lay := map.layout
	_terrain.resize(lay.width * lay.height)
	_centers.resize(lay.width * lay.height)
	_drawn.resize(lay.width * lay.height)
	_drawn.fill(UNDRAWN)
	for y in lay.height:
		for x in lay.width:
			var cell := Vector2i(x, y)
			var i := y * lay.width + x
			_centers[i] = _cell_center(cell)
			_terrain[i] = _terrain_color(cell)


func _terrain_color(cell: Vector2i) -> Color:
	var lay := map.layout
	if lay.is_wall(cell):
		return COLORS.wall
	if lay.is_pit(cell):
		return COLORS.pit
	if lay.is_door(cell):
		return COLORS.door
	if lay.is_walkable(cell):
		var room := _safe_room_at(cell)
		return COLORS.floor if room.is_empty() else COLORS[room[1]]
	return Color(0, 0, 0, 0)


## The SAFE_ROOMS row whose room holds this cell, or [].
func _safe_room_at(cell: Vector2i) -> Array:
	if plan == null:
		return []
	for row: Array in SAFE_ROOMS:
		var index := int(plan.get(row[0]))
		if index >= 0 and index < plan.rooms.size() and (plan.rooms[index].rect as Rect2i).has_point(cell):
			return row
	return []


## Marks safe rooms seen once any of their floor is explored.
func _update_rooms_seen() -> void:
	if plan == null:
		return
	for row: Array in SAFE_ROOMS:
		var index := int(plan.get(row[0]))
		if index < 0 or index >= plan.rooms.size() or _rooms_seen.has(index):
			continue
		var rect: Rect2i = plan.rooms[index].rect
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				var cell := Vector2i(x, y)
				if map.layout.is_walkable(cell) and fog.grid.is_explored(cell):
					_rooms_seen[index] = true
					break
			if _rooms_seen.has(index):
				break


## A safe room's marker: a little framed badge (a cross for the Green Room, a pennant for the Guild Hall)
## over the room's centre, with its name on the big map.
func _draw_room_marker(row: Array, at: Vector2, dot: float) -> void:
	var col: Color = row[2]
	var r := dot * 1.8
	_view.draw_rect(Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), Color(0.03, 0.02, 0.06, 0.85))
	_view.draw_rect(Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), col, false, 1.0)
	var w := maxf(1.0, r * 0.35)
	if row[0] == "green_room":
		_view.draw_rect(Rect2(at - Vector2(w * 0.5, r * 0.65), Vector2(w, r * 1.3)), col)
		_view.draw_rect(Rect2(at - Vector2(r * 0.65, w * 0.5), Vector2(r * 1.3, w)), col)
	else:
		_view.draw_line(at + Vector2(-r * 0.4, r * 0.65), at + Vector2(-r * 0.4, -r * 0.65), col, maxf(1.0, w * 0.6))
		_view.draw_colored_polygon(PackedVector2Array([at + Vector2(-r * 0.4, -r * 0.65), at + Vector2(r * 0.6, -r * 0.3),
			at + Vector2(-r * 0.4, r * 0.05)]), col)
	if big:
		_view.draw_string(ThemeDB.fallback_font, at + Vector2(r + 2.0, 3.0), str(row[3]), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, col)


func _draw_view() -> void:
	var view := _view.get_viewport_rect().size
	var zoom := SMALL_SCALE
	if big:
		zoom = maxf(SMALL_SCALE, floorf(minf(view.x * 0.9 / _w, view.y * 0.8 / _h) * 4.0) / 4.0)
	# Corner view is a radar: a window of the map around the party. The big view shows everything.
	var region := Rect2(Vector2.ZERO, Vector2(_w, _h))
	if not big:
		var focus := world_to_map(_party_center())
		var size_px := Vector2(minf(RADAR_SIZE.x, _w), minf(RADAR_SIZE.y, _h))
		var pos := (focus - size_px * 0.5).clamp(Vector2.ZERO, Vector2(_w, _h) - size_px)
		region = Rect2(pos.round(), size_px)
	var size := region.size * zoom
	var origin := ((view - size) * 0.5).round() if big else view - size - Vector2(MARGIN, MARGIN)
	_view.draw_rect(Rect2(origin - Vector2(2, 2), size + Vector2(4, 4)), Color(0.03, 0.02, 0.06, 0.75 if big else 0.55))
	_view.draw_texture_rect_region(_texture, Rect2(origin, size), region)
	var screen := Rect2(origin, size)
	var to_view := func(world_pos: Vector2) -> Vector2:
		return origin + (world_to_map(world_pos) - region.position) * zoom
	var dot := 2.0 if not big else maxf(2.0, zoom * 3.0)
	if plan and fog.grid.is_explored(plan.stairs_cell):
		var s: Vector2 = to_view.call(map.cell_to_world(plan.stairs_cell))
		if screen.has_point(s):
			var blink := 0.6 + 0.4 * sin(Time.get_ticks_msec() / 150.0)
			_view.draw_circle(s, 2.0 * dot, Color(0.3, 1.0, 0.6, blink))
	if plan:
		for row: Array in SAFE_ROOMS:
			var index := int(plan.get(row[0]))
			if _rooms_seen.has(index):
				var rect: Rect2i = plan.rooms[index].rect
				var center := map.cell_to_world(rect.position).lerp(map.cell_to_world(rect.end - Vector2i.ONE), 0.5)
				var m: Vector2 = to_view.call(center)
				if screen.has_point(m):
					_draw_room_marker(row, m, dot)
	for marker: Dictionary in markers:
		var m: Vector2 = to_view.call(marker.pos)
		if not screen.has_point(m):
			continue
		var col: Color = marker.color
		var r := dot * 1.2
		_view.draw_rect(Rect2(m - Vector2(r, r) - Vector2.ONE, Vector2(r, r) * 2.0 + Vector2(2, 2)), Color(0.03, 0.02, 0.06, 0.9))
		_view.draw_rect(Rect2(m - Vector2(r, r), Vector2(r, r) * 2.0), col)
		if big:
			var font := ThemeDB.fallback_font
			var at := m + Vector2(r + 2.0, 3.0)
			_view.draw_string_outline(font, at, str(marker.label), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, 2, Color.BLACK)
			_view.draw_string(font, at, str(marker.label), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, col)
	# Hunting enemies you've already seen stay as red dots in the fog; idle ones only show while
	# visible, as small muted squares. Nothing you haven't discovered is ever shown.
	var active: Array[Vector2] = []
	for node in get_tree().get_nodes_in_group("enemies"):
		var e := node as EnemyBase
		if e == null:
			continue
		var p: Vector2 = to_view.call(e.global_position)
		if not screen.has_point(p):
			continue
		var visible_now := fog.is_world_position_visible(e.global_position)
		if e.is_hunting() and (visible_now or e.was_seen()):
			active.append(p)
		elif visible_now:
			_view.draw_rect(Rect2(p - Vector2(dot, dot) * 0.35, Vector2(dot, dot) * 0.7), Color(0.75, 0.6, 0.45, 0.8))
	for p in active:
		_view.draw_circle(p, dot + 0.5, Color(0.1, 0.0, 0.0, 0.9))
		_view.draw_circle(p, dot, Color(1.0, 0.15, 0.1))
	for p in PlayerRegistry.get_players():
		var pc := p as PlayerCharacter
		if pc:
			_view.draw_circle(to_view.call(pc.global_position), 1.2 * dot, pc.color)
	if big:
		var font := ThemeDB.fallback_font
		_view.draw_string(font, origin + Vector2(0, size.y + 12), "MAP (%s to close)" % Keybinds.short_label(&"map"),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color.WHITE)


func _party_center() -> Vector2:
	var players := PlayerRegistry.get_players()
	if players.is_empty():
		return map.cell_to_world(map.layout.spawn_cells[0])
	var sum := Vector2.ZERO
	for p in players:
		sum += p.global_position
	return sum / players.size()
