class_name PropSprite
extends RefCounted
## Draws a prop from the painted prop sheet (SpriteMeta.PROPS, from art/biome_art.py) with its feet
## at a point: biome skins for breakables and the candle lamp stands.

static var _texture: Texture2D = null


static func texture() -> Texture2D:
	if _texture == null:
		_texture = load(SpriteMeta.PROPS_PATH) as Texture2D
	return _texture


static func draw(canvas: CanvasItem, prop: StringName, at: Vector2, modulate: Color = Color.WHITE) -> void:
	var info: Dictionary = SpriteMeta.PROPS[prop]
	var rect: Rect2i = info.rect
	var anchor: Vector2i = info.anchor
	canvas.draw_texture_rect_region(texture(), Rect2(at - Vector2(anchor), rect.size), rect, modulate)


## Flame tips relative to the feet (for glow and flicker), empty for props without flames.
static func flames(prop: StringName) -> Array:
	return SpriteMeta.PROPS.get(prop, {}).get("flames", [])
