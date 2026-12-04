class_name FogOfWar
extends Node2D
## Player fog of war: drives a VisionGrid from all players' positions and draws it as a soft overlay
## (one texel per cell, bilinear-filtered in a shader that maps world -> isometric cell space).
## Unseen cells are black, explored cells are dimmed, and enemies outside current vision are hidden.
## Dark floors (LightMap) add a second, static channel: unlit cells get a cool indigo wash that is
## clearly not the black fog (blue = dark but in view; black = out of view).
## Wall blocks are shaded with their own cell's fog value, not the cells their tall art overlaps.
##
## Admin settings: F4 cycles modes (radius -> hybrid -> line of sight -> off); PageUp/PageDown change the
## vision radius; "--fog=MODE" and "--vision=PX" set them from the command line.

const DEFAULT_VISION_RADIUS := 280.0
## Never below the longest enemy attack reach (Spitter ~140 px) so nothing hits you from the dark.
const MIN_VISION_RADIUS := 160.0
const MAX_VISION_RADIUS := 640.0
const VISION_RADIUS_STEP := 40.0
## HYBRID mode sees through walls within this fraction of the vision radius.
const NEAR_VISION_RATIO := 0.35
const UPDATE_INTERVAL := 0.1
const FADE_SPEED := 5.0
## Cell fades step (and re-upload the fog texture) at this rate rather than every frame.
const FADE_INTERVAL := 1.0 / 30.0
const ENEMY_FADE_SPEED := 8.0
const EXPLORED_ALPHA := 0.6
const UNSEEN_ALPHA := 1.0
const BOUNDS_MARGIN := 256.0
## Dark floors: a contestant's vision radius eases toward the light where they stand at this rate
## (px/s) instead of snapping each time they cross a cell (the fog edge used to jerk while walking).
const LIGHT_RADIUS_EASE := 220.0
## Wall heights are stored in the wall texture as height / WALL_HEIGHT_SCALE.
const WALL_HEIGHT_SCALE := 64.0

const SHADER_CODE := """
shader_type canvas_item;
uniform sampler2D fog_tex : filter_linear, repeat_disable;
uniform sampler2D wall_tex : filter_nearest, repeat_disable;
uniform vec2 origin;
uniform vec2 inv_col0;
uniform vec2 inv_col1;
uniform vec2 tex_size;
uniform float wall_height_scale;
uniform int max_wall_height;
uniform vec4 fog_color : source_color;
uniform vec4 dark_color : source_color;
uniform float dark_strength = 0.0;
uniform float steps = 5.0;
varying vec2 local_pos;

void vertex() {
	local_pos = VERTEX;
}

// Continuous cell coordinates: integers are cell centres, each diamond is a unit square around them.
vec2 to_cell(vec2 p) {
	vec2 d = p - origin;
	return inv_col0 * d.x + inv_col1 * d.y;
}

bool in_grid(vec2 c) {
	return c.x >= 0.0 && c.y >= 0.0 && c.x < tex_size.x && c.y < tex_size.y;
}

// 4x4 ordered (Bayer) dither threshold in world pixels, so the fog edge reads as pixel art.
float bayer4(vec2 p) {
	ivec2 i = ivec2(mod(floor(p), 4.0));
	int idx = i.x + i.y * 4;
	int m[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[idx]) + 0.5) / 16.0;
}

void fragment() {
	vec2 sample_cell = to_cell(local_pos);
	// A pixel is part of a wall block if the wall's footprint lies up to its height below it.
	// Scan from the furthest-down (frontmost) candidate so the wall drawn on top wins.
	for (int h = max_wall_height; h >= 0; h--) {
		vec2 c = to_cell(local_pos + vec2(0.0, float(h)));
		vec2 ci = floor(c + 0.5);
		if (!in_grid(ci)) {
			continue;
		}
		float wall_h = texture(wall_tex, (ci + 0.5) / tex_size).r * wall_height_scale;
		if (wall_h > 0.5 && float(h) <= wall_h + 0.5) {
			sample_cell = ci + clamp(c - ci, -0.35, 0.35);
			break;
		}
	}
	vec2 s = texture(fog_tex, (sample_cell + 0.5) / tex_size).rg;
	float dither = bayer4(local_pos);
	float a = clamp(floor(s.r * steps + dither) / steps, 0.0, 1.0) * fog_color.a;
	float d = clamp(floor(s.g * dark_strength * steps * 2.0 + dither) / (steps * 2.0), 0.0, 1.0);
	// Fog over the darkness wash.
	float out_a = a + d * (1.0 - a);
	vec3 rgb = out_a > 0.0 ? (fog_color.rgb * a + dark_color.rgb * d * (1.0 - a)) / out_a : fog_color.rgb;
	COLOR = vec4(rgb, out_a);
}
"""

var map: ArenaMap
var grid: VisionGrid
var vision_radius: float = DEFAULT_VISION_RADIUS
var _alpha := PackedFloat32Array()
var _bytes := PackedByteArray()
## Cell indices still fading toward their target alpha.
var _fading := {}
var _image: Image
var _texture: ImageTexture
var _timer := 0.0
var _dirty := true
var _fade_acc := 0.0
var _bounds := Rect2()
var _wall_image: Image
var _wall_texture: ImageTexture
## Dark floors: each contestant's current (eased) vision radius, by instance id.
var _light_radius := {}
## Hidden rooms still sealed: [{rect: Rect2i, cells: Array[Vector2i]}].
var _sealed_rooms: Array[Dictionary] = []


func build(p_map: ArenaMap, mode: VisionGrid.Mode = VisionGrid.Mode.RADIUS, radius: float = DEFAULT_VISION_RADIUS) -> void:
	map = p_map
	name = "FogOfWar"
	z_index = 5
	add_to_group("fog_of_war")
	vision_radius = clampf(radius, MIN_VISION_RADIUS, MAX_VISION_RADIUS)
	var layout := map.layout
	var centers := PackedVector2Array()
	var opaque := PackedByteArray()
	var walls := Image.create_empty(layout.width, layout.height, false, Image.FORMAT_L8)
	for y in layout.height:
		for x in layout.width:
			var cell := Vector2i(x, y)
			centers.append(map.cell_to_world(cell))
			opaque.append(1 if layout.is_wall(cell) else 0)
			var h := map.wall_height(cell)
			walls.set_pixel(x, y, Color(h / WALL_HEIGHT_SCALE, 0, 0))
	grid = VisionGrid.new(layout.width, layout.height, centers, opaque)
	grid.mode = mode
	grid.near_radius = vision_radius * NEAR_VISION_RATIO
	_alpha.resize(layout.width * layout.height)
	_alpha.fill(UNSEEN_ALPHA)

	_image = Image.create_empty(layout.width, layout.height, false, Image.FORMAT_RG8)
	_image.fill(Color(UNSEEN_ALPHA, 0.0, 0.0))
	_texture = ImageTexture.create_from_image(_image)

	var origin := map.cell_to_world(Vector2i.ZERO)
	var ax := map.cell_to_world(Vector2i(1, 0)) - origin
	var ay := map.cell_to_world(Vector2i(0, 1)) - origin
	var inv := Transform2D(ax, ay, Vector2.ZERO).affine_inverse()
	var shader := Shader.new()
	shader.code = SHADER_CODE
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("fog_tex", _texture)
	_wall_image = walls
	_wall_texture = ImageTexture.create_from_image(walls)
	mat.set_shader_parameter("wall_tex", _wall_texture)
	mat.set_shader_parameter("origin", origin)
	mat.set_shader_parameter("inv_col0", inv.x)
	mat.set_shader_parameter("inv_col1", inv.y)
	mat.set_shader_parameter("tex_size", Vector2(layout.width, layout.height))
	mat.set_shader_parameter("wall_height_scale", WALL_HEIGHT_SCALE)
	mat.set_shader_parameter("max_wall_height", ArenaTiles.WALL_HEIGHT)
	mat.set_shader_parameter("fog_color", Color(0.03, 0.02, 0.06, 1.0))
	mat.set_shader_parameter("dark_color", LightMap.DARK_COLOR)
	mat.set_shader_parameter("dark_strength", LightMap.DARK_TINT if LightMap.current else 0.0)
	material = mat

	_bounds = Rect2(origin, Vector2.ZERO)
	for corner: Vector2i in [Vector2i(layout.width - 1, 0), Vector2i(0, layout.height - 1), Vector2i(layout.width - 1, layout.height - 1)]:
		_bounds = _bounds.expand(map.cell_to_world(corner))
	_bounds = _bounds.grow(BOUNDS_MARGIN)
	_refresh_grid()
	_alpha_snap()
	queue_redraw()


func set_mode(mode: VisionGrid.Mode) -> void:
	grid.mode = mode
	_refresh_grid()


func cycle_mode() -> void:
	match grid.mode:
		VisionGrid.Mode.RADIUS:
			set_mode(VisionGrid.Mode.HYBRID)
		VisionGrid.Mode.HYBRID:
			set_mode(VisionGrid.Mode.LINE_OF_SIGHT)
		VisionGrid.Mode.LINE_OF_SIGHT:
			set_mode(VisionGrid.Mode.OFF)
		_:
			set_mode(VisionGrid.Mode.RADIUS)
	EventBus.announcer_line.emit("[admin] Fog of war: %s" % VisionGrid.Mode.keys()[grid.mode])


func set_vision_radius(radius: float) -> void:
	vision_radius = clampf(radius, MIN_VISION_RADIUS, MAX_VISION_RADIUS)
	grid.near_radius = vision_radius * NEAR_VISION_RATIO
	_refresh_grid()
	EventBus.announcer_line.emit("[admin] Vision radius: %d px" % int(vision_radius))


func is_world_position_visible(world_position: Vector2) -> bool:
	return grid.is_visible(map.world_to_cell(world_position))


## Restores the explored map from a run checkpoint.
func restore_explored(mask: PackedByteArray) -> void:
	if grid.restore_explored(mask):
		_refresh_grid()
		_alpha_snap()


## Hidden rooms stay unseen (even to peripheral and radius vision) until their cracked wall breaks.
func seal_hidden_rooms(plan: FloorPlan) -> void:
	for room: Dictionary in plan.rooms:
		if not room.get("hidden", false):
			continue
		var rect: Rect2i = room.rect
		var cells: Array[Vector2i] = []
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				var c := Vector2i(x, y)
				if not map.layout.is_secret(c):
					cells.append(c)
					grid.set_sealed(c, true)
		_sealed_rooms.append({"rect": rect, "cells": cells})
	_refresh_grid()


## A cracked wall opened: unseal the hidden room it leads into.
func unseal_near(opened: Array[Vector2i]) -> void:
	for room: Dictionary in _sealed_rooms.duplicate():
		var area := (room.rect as Rect2i).grow(3)
		if not opened.any(func(c: Vector2i) -> bool: return area.has_point(c)):
			continue
		for c: Vector2i in room.cells:
			grid.set_sealed(c, false)
		_sealed_rooms.erase(room)
	_refresh_grid()


## A door opened or closed: sight through the cell changes at once.
func set_cell_opaque(cell: Vector2i, opaque: bool) -> void:
	if grid.is_opaque(cell) == opaque:
		return
	grid.set_opaque(cell, opaque)
	_refresh_grid()


## A cracked wall was smashed: it no longer blocks sight or gets wall shading.
func clear_wall(cell: Vector2i) -> void:
	_wall_image.set_pixel(cell.x, cell.y, Color(0, 0, 0))
	_wall_texture.update(_wall_image)
	set_cell_opaque(cell, false)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_F4:
			cycle_mode()
		KEY_PAGEUP:
			set_vision_radius(vision_radius + VISION_RADIUS_STEP)
		KEY_PAGEDOWN:
			set_vision_radius(vision_radius - VISION_RADIUS_STEP)


func _process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = UPDATE_INTERVAL
		_refresh_grid()
	_fade_cells(delta)
	_fade_enemies(delta)


func _refresh_grid() -> void:
	var positions := PackedVector2Array()
	var cells: Array[Vector2i] = []
	for p in PlayerRegistry.get_players():
		var node := p as Node2D
		positions.append(node.global_position)
		cells.append(map.world_to_cell(node.global_position))
	var radii := PackedFloat32Array()
	radii.resize(positions.size())
	radii.fill(vision_radius)
	# Dark floors (LightMap): each contestant sees as far as the light where they stand allows.
	var lights := LightMap.current
	if lights:
		var players := PlayerRegistry.get_players()
		for i in positions.size():
			var target := LightMap.vision_for(lights.light_at(cells[i]), vision_radius)
			var id := (players[i] as Object).get_instance_id()
			radii[i] = move_toward(float(_light_radius.get(id, target)), target, LIGHT_RADIUS_EASE * UPDATE_INTERVAL)
			_light_radius[id] = radii[i]
	var widest := vision_radius
	# Extra eyes (Remote Viewing beacons): anything in "vision_sources" with a vision_radius.
	for node in get_tree().get_nodes_in_group("vision_sources"):
		var source := node as Node2D
		var r := float(source.get("vision_radius"))
		positions.append(source.global_position)
		cells.append(map.world_to_cell(source.global_position))
		radii.append(r)
		widest = maxf(widest, r)
	# A screen-space circle of radius r spans at most r / tile_height cells along either iso axis.
	var reach := int(ceil(widest / ArenaTiles.TILE_SIZE.y)) + 1
	if grid.update(positions, cells, vision_radius, reach, radii):
		for i in grid.last_changed:
			_fading[i] = true
		_dirty = true


func _target_alpha(i: int) -> float:
	match grid.states[i]:
		VisionGrid.VISIBLE:
			return 0.0
		VisionGrid.EXPLORED:
			return EXPLORED_ALPHA
	return UNSEEN_ALPHA


## _alpha is float32: an exact == against the float64 goal never holds for goals like 0.6, so cells
## never finished fading and the texture re-uploaded forever (worst on dark floors).
static func fade_done(stored: float, goal: float) -> bool:
	return absf(stored - goal) < 0.002


func _alpha_snap() -> void:
	for i in _alpha.size():
		_alpha[i] = _target_alpha(i)
	_fading.clear()
	_write_texture()


func _fade_cells(delta: float) -> void:
	if not _dirty:
		return
	_fade_acc += delta
	if _fade_acc < FADE_INTERVAL:
		return
	var step := FADE_SPEED * _fade_acc
	_fade_acc = 0.0
	var done: Array[int] = []
	for i: int in _fading:
		var goal := _target_alpha(i)
		_alpha[i] = move_toward(_alpha[i], goal, step)
		_bytes[i * 2] = int(_alpha[i] * 255.0)
		if fade_done(_alpha[i], goal):
			done.append(i)
	for i in done:
		_fading.erase(i)
	_upload()
	_dirty = not _fading.is_empty()


## Two bytes per cell: fog alpha, then how unlit the cell is (static; 0 on lit floors).
func _write_texture() -> void:
	if _bytes.size() != _alpha.size() * 2:
		_bytes.resize(_alpha.size() * 2)
	var lights := LightMap.current
	for i in _alpha.size():
		_bytes[i * 2] = int(_alpha[i] * 255.0)
		_bytes[i * 2 + 1] = 0 if lights == null else int((1.0 - lights.light_index(i)) * 255.0)
	_upload()


func _upload() -> void:
	_image.set_data(grid.width, grid.height, false, Image.FORMAT_RG8, _bytes)
	_texture.update(_image)


func _fade_enemies(delta: float) -> void:
	for node in get_tree().get_nodes_in_group("enemies"):
		var e := node as EnemyBase
		if e == null:
			continue
		var goal := 1.0 if is_world_position_visible(e.global_position) else 0.0
		e.fog_visibility = move_toward(e.fog_visibility, goal, ENEMY_FADE_SPEED * delta)


func _draw() -> void:
	draw_rect(_bounds, Color.WHITE)
