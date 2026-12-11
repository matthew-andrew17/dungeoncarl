class_name FastDraw
extends RefCounted
## Cheap stand-ins for CanvasItem drawing primitives that are slow in GDScript-heavy redraws.
##
## draw_circle builds and submits a fresh polygon every call: about 15 us each, against about 0.5 us
## for a textured quad (measured, Godot 4.7, 2026-12-10). Effects that redraw every frame (pools,
## globs, explosions, particles, status pips) drew hundreds of circles a frame in a crowd and that,
## not the enemies, was most of the frame. Every polygon-type command (arcs, polylines, even a raw
## triangle array) costs about the same, while rects, lines and textured quads are cheap. disc() and
## ring() draw pre-rendered white shapes, scaled and tinted; they respect draw_set_transform like any
## draw call, so squashed ellipses still work.

## Discs are cut from the smallest sheet that still has enough texels for the radius (in canvas
## pixels before any transform): crisp edges at small sizes, no blocky edge on big ones.
const SIZES := [16, 64, 256]

## Rings are baked lazily per (radius, width) rounded to RING_STEP and cached (a few dozen in a fight).
const RING_STEP := 0.5
## Supersampling for baked discs and rings (the window is up to 4x the 640x360 art), capped by RING_MAX_SIDE.
const RING_SCALE := 4.0
const RING_MAX_SIDE := 256
## A negative width (draw_arc's hairline) is drawn this many canvas pixels wide.
const HAIRLINE := 0.5

static var _discs: Array[Texture2D] = []
static var _rings := {}


static func disc(ci: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	if radius <= 0.0:
		return
	ci.draw_texture_rect(disc_texture(radius), Rect2(center - Vector2(radius, radius), Vector2(radius, radius) * 2.0),
		false, color)


static func disc_texture(radius: float) -> Texture2D:
	if _discs.is_empty():
		for s: int in SIZES:
			_discs.append(_make_disc(s))
	var want := radius * 2.0 * RING_SCALE
	for i in SIZES.size():
		if want <= float(SIZES[i]):
			return _discs[i]
	return _discs[SIZES.size() - 1]


static func _make_disc(size: int) -> Texture2D:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := float(size) * 0.5
	for y in size:
		for x in size:
			if Vector2(x + 0.5 - c, y + 0.5 - c).length_squared() <= c * c:
				img.set_pixel(x, y, Color.WHITE)
	return ImageTexture.create_from_image(img)


## A full-circle outline: draw_arc(center, radius, 0, TAU, n, color, width), or
## draw_circle(center, radius, color, false, width).
static func ring(ci: CanvasItem, center: Vector2, radius: float, color: Color, width: float = -1.0) -> void:
	var w := HAIRLINE if width <= 0.0 else width
	if radius <= 0.0:
		return
	var key := Vector2i(roundi(radius / RING_STEP), maxi(1, roundi(w / RING_STEP)))
	var tex: Texture2D = _rings.get(key)
	if tex == null:
		tex = _make_ring(key.x * RING_STEP, key.y * RING_STEP)
		_rings[key] = tex
	var outer := radius + w * 0.5
	ci.draw_texture_rect(tex, Rect2(center - Vector2(outer, outer), Vector2(outer, outer) * 2.0), false, color)


static func _make_ring(radius: float, width: float) -> Texture2D:
	var outer := radius + width * 0.5
	var k := minf(RING_SCALE, float(RING_MAX_SIDE) / (outer * 2.0))
	var size := maxi(2, ceili(outer * 2.0 * k))
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := float(size) * 0.5
	# At least one texel thick, so thin rings on big radii don't break up.
	var half := maxf(width * 0.5 * k, 0.75)
	var mid := radius * k
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5 - c, y + 0.5 - c).length()
			if absf(d - mid) <= half:
				img.set_pixel(x, y, Color.WHITE)
	return ImageTexture.create_from_image(img)
