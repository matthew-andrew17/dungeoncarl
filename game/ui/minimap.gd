class_name Minimap
extends CanvasLayer
## Isometric minimap of explored cells (from the fog's VisionGrid), with players, active enemies as red
## dots (even in fog), idle enemies while visible,
## and the stairs once seen. Tab toggles between the corner view and a big centred view.

const REFRESH := 0.2
const MARGIN := 4.0
const SMALL_SCALE := 1.0
## Map pixels shown by the corner radar.
const RADAR_SIZE := Vector2(128, 64)
## Each cell is a 4x1 pixel run: exactly 1/8 of the 32x16 world tiles, so rows tile without gaps.
const CELL_PIXELS := 4
const COLORS := {
	"floor": Color(0.42, 0.47, 0.52),
	"wall": Color(0.75, 0.62, 0.5),
	"pit": Color(0.12, 0.3, 0.2),
}

var map: ArenaMap
var fog: FogOfWar
var plan: FloorPlan
var big := false
var _image: Image
var _texture: ImageTexture
var _bytes := PackedByteArray()
var _terrain := PackedColorArray()
var _pixels: Array[Vector2i] = []
var _view: Control
var _timer := 0.0
var _w := 0
var _h := 0


func setup(p_map: ArenaMap, p_fog: FogOfWar, p_plan: FloorPlan) -> void:
	map = p_map
	fog = p_fog
	plan = p_plan


func _ready() -> void:
	layer = 9
	var lay := map.layout
	_w = (lay.width + lay.height) * CELL_PIXELS / 2
	_h = lay.width + lay.height
	_bytes.resize(_w * _h * 4)
	_image = Image.create_empty(_w, _h, false, Image.FORMAT_RGBA8)
	_texture = ImageTexture.create_from_image(_image)
	_view = Control.new()
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.draw.connect(_draw_view)
	add_child(_view)
	_precompute()
	_refresh_image()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.keycode == KEY_TAB:
		big = not big


func _process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = REFRESH
		_refresh_image()
	_view.queue_redraw()


## Map-space pixel where a cell's 4x1 run starts (isometric projection at 1/8 world scale).
func _cell_pixel(cell: Vector2i) -> Vector2i:
	return Vector2i((cell.x - cell.y + map.layout.height - 1) * CELL_PIXELS / 2, cell.x + cell.y)


func _refresh_image() -> void:
	_bytes.fill(0)
	var grid := fog.grid
	var all := grid.mode == VisionGrid.Mode.OFF
	for i in _terrain.size():
		var c := _terrain[i]
		if c.a == 0.0:
			continue
		var state := grid.states[i]
		if state == VisionGrid.UNSEEN and not all:
			continue
		if state != VisionGrid.VISIBLE and not all:
			c = c.darkened(0.45)
		var p := _pixels[i]
		for dx in CELL_PIXELS:
			var b := (p.y * _w + p.x + dx) * 4
			_bytes[b] = c.r8
			_bytes[b + 1] = c.g8
			_bytes[b + 2] = c.b8
			_bytes[b + 3] = 230
	_image.set_data(_w, _h, false, Image.FORMAT_RGBA8, _bytes)
	_texture.update(_image)


## Terrain never changes, so its colour and minimap pixel are computed once per cell.
func _precompute() -> void:
	var lay := map.layout
	_terrain.resize(lay.width * lay.height)
	_pixels.resize(lay.width * lay.height)
	for y in lay.height:
		for x in lay.width:
			var cell := Vector2i(x, y)
			var i := y * lay.width + x
			_pixels[i] = _cell_pixel(cell)
			if lay.is_wall(cell):
				_terrain[i] = COLORS.wall
			elif lay.is_pit(cell):
				_terrain[i] = COLORS.pit
			elif lay.is_walkable(cell):
				_terrain[i] = COLORS.floor
			else:
				_terrain[i] = Color(0, 0, 0, 0)


func _draw_view() -> void:
	var view := _view.get_viewport_rect().size
	var zoom := SMALL_SCALE
	if big:
		zoom = maxf(1.0, floorf(minf(view.x * 0.9 / _w, view.y * 0.8 / _h)))
	# Corner view is a radar: a window of the map around the party. The big view shows everything.
	var region := Rect2(Vector2.ZERO, Vector2(_w, _h))
	if not big:
		var focus := Vector2(_cell_pixel(map.world_to_cell(_party_center())))
		var size_px := Vector2(minf(RADAR_SIZE.x, _w), minf(RADAR_SIZE.y, _h))
		var pos := (focus - size_px * 0.5).clamp(Vector2.ZERO, Vector2(_w, _h) - size_px)
		region = Rect2(pos.floor(), size_px)
	var size := region.size * zoom
	var origin := (view - size) * 0.5 if big else view - size - Vector2(MARGIN, MARGIN)
	_view.draw_rect(Rect2(origin - Vector2(2, 2), size + Vector2(4, 4)), Color(0.03, 0.02, 0.06, 0.75 if big else 0.55))
	_view.draw_texture_rect_region(_texture, Rect2(origin, size), region)
	var screen := Rect2(origin, size)
	var to_view := func(world_pos: Vector2) -> Vector2:
		var p := _cell_pixel(map.world_to_cell(world_pos))
		return origin + (Vector2(p) - region.position + Vector2(CELL_PIXELS * 0.5, 0.5)) * zoom
	var dot := 2.0 * zoom
	if plan and fog.grid.is_explored(plan.stairs_cell):
		var s: Vector2 = to_view.call(map.cell_to_world(plan.stairs_cell))
		if screen.has_point(s):
			var blink := 0.6 + 0.4 * sin(Time.get_ticks_msec() / 150.0)
			_view.draw_circle(s, 2.0 * dot, Color(0.3, 1.0, 0.6, blink))
	# Active (aware) enemies are red dots, shown even in fog since they're already hunting you.
	# Idle enemies only appear while visible, as small muted squares.
	var active: Array[Vector2] = []
	for node in get_tree().get_nodes_in_group("enemies"):
		var e := node as EnemyBase
		if e == null:
			continue
		var p: Vector2 = to_view.call(e.global_position)
		if not screen.has_point(p):
			continue
		if e.is_aware():
			active.append(p)
		elif fog.is_world_position_visible(e.global_position):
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
		_view.draw_string(font, origin + Vector2(0, -6), "MAP (Tab to close)", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color.WHITE)


func _party_center() -> Vector2:
	var players := PlayerRegistry.get_players()
	if players.is_empty():
		return map.cell_to_world(map.layout.spawn_cells[0])
	var sum := Vector2.ZERO
	for p in players:
		sum += p.global_position
	return sum / players.size()
