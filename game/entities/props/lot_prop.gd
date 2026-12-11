class_name LotProp
extends Node2D
## A painted piece of The Lot (M5): a building or a bit of deck furniture from the lot_art sheet
## (LotArtMeta, made by art/lot_art.py), standing on its feet at the node's origin, with its lights
## pulsing. Buildings block movement with a small footprint; furniture blocks only if it is big.
## Y-sorted with actors.

## Footprint half-size per sprite (an iso diamond whose bottom tip is the feet); missing = walk-through.
const FOOTPRINTS := {
	&"stage_door": Vector2(24, 12), &"accounts_payable": Vector2(22, 11), &"wall_of_fame": Vector2(18, 5),
	&"studio_tour": Vector2(9, 5), &"merch_store": Vector2(24, 12), &"craft_services": Vector2(24, 12),
	&"prop_master": Vector2(24, 12), &"network_door": Vector2(20, 10), &"construction": Vector2(24, 12),
	&"crate": Vector2(12, 6), &"bench": Vector2(12, 6), &"planter": Vector2(12, 6),
	&"tavern": Vector2(26, 13), &"bar_table": Vector2(10, 5), &"keg": Vector2(8, 4), &"jukebox": Vector2(8, 4),
	&"booth": Vector2(12, 6), &"barrels": Vector2(10, 5),
}

static var _texture: Texture2D

var art: StringName = &""
## Lights off and the paint dimmed: a facility nobody staffs yet.
var dark := false
var _lights: Array = []
var _sprite: Sprite2D
var _glow: Node2D
var _t := 0.0


func setup(p_position: Vector2, p_art: StringName, p_dark: bool = false) -> LotProp:
	position = p_position
	art = p_art
	dark = p_dark
	_t = p_position.x * 0.03
	return self


## Lights on or off (a facility that just got staff lights up).
func set_dark(on: bool) -> void:
	dark = on
	if _sprite:
		_sprite.modulate = Color(0.55, 0.58, 0.68) if dark else Color.WHITE
	if _glow:
		_glow.queue_redraw()


## Wood panels and the hearth stand on a wall line (their feet are on the wall, not a cell): no shadow.
static func wall_mounted(p_art: StringName) -> bool:
	return String(p_art).begins_with("panel_") or p_art == &"fireplace" or p_art == &"door_frame"


## The sprite's height above its feet (where a sign or prompt goes), in pixels.
static func top_of(p_art: StringName) -> float:
	match p_art:
		&"crate", &"bench", &"planter", &"bar_table", &"keg", &"booth": return 14.0
		&"barrels": return 22.0
		&"jukebox": return 22.0
		&"help_wanted", &"camera", &"lamp_pylon", &"fireplace", &"tavern_sign": return 36.0
		&"construction": return 46.0
	return 62.0


func _ready() -> void:
	add_to_group("lot_props")
	var info: Dictionary = LotArtMeta.SPRITES.get(art, {})
	if info.is_empty():
		push_warning("LotProp: unknown art '%s'" % art)
		return
	if _texture == null:
		_texture = load(LotArtMeta.PATH) as Texture2D
	_sprite = Sprite2D.new()
	_sprite.texture = _texture
	_sprite.centered = false
	_sprite.region_enabled = true
	_sprite.region_rect = Rect2(info.rect)
	_sprite.offset = -Vector2(LotArtMeta.ANCHOR)
	if dark:
		_sprite.modulate = Color(0.55, 0.58, 0.68)
	add_child(_sprite)
	_lights = info.lights
	_glow = Node2D.new()
	_glow.draw.connect(_draw_glow)
	add_child(_glow)
	if FOOTPRINTS.has(art):
		var half: Vector2 = FOOTPRINTS[art]
		var body := StaticBody2D.new()
		body.collision_layer = Layers.WORLD
		body.collision_mask = 0
		var shape := CollisionPolygon2D.new()
		var c := Vector2(0, -half.y)
		shape.polygon = PackedVector2Array([c + Vector2(0, -half.y), c + Vector2(half.x, 0), c + Vector2(0, half.y), c + Vector2(-half.x, 0)])
		body.add_child(shape)
		add_child(body)


func _process(delta: float) -> void:
	if _glow and not _lights.is_empty() and not dark:
		_t += delta
		_glow.queue_redraw()


func _draw() -> void:
	if wall_mounted(art):
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	var r := 24.0 if FOOTPRINTS.has(art) and FOOTPRINTS[art].x >= 18.0 else 9.0
	FastDraw.disc(self, Vector2(0, -2), r, Color(0, 0, 0, 0.25))
	draw_set_transform(Vector2.ZERO)


func _draw_glow() -> void:
	if dark:
		return
	var i := 0
	for light: Array in _lights:
		var color: Color = LotArtMeta.LIGHT_COLORS.get(light[1], Color.WHITE)
		var pulse := 0.55 + 0.45 * sin(_t * 2.2 + i * 1.7)
		var at := Vector2(light[0])
		FastDraw.disc(_glow, at, 7.0, Color(color, 0.10 * pulse))
		FastDraw.disc(_glow, at, 4.0, Color(color, 0.18 * pulse))
		i += 1
