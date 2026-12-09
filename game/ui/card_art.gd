class_name CardArt
extends RefCounted
## The little painted glyphs on the picker cards: one emblem per skill delivery and per class kit,
## drawn in code (the project draws its placeholder art; these read like 16px icons).
## Everything is a static draw call onto a Control's _draw or an Image; no scene state.

## delivery / family key -> emblem. Keys are lower-case strings of SkillDefinition.delivery,
## ItemBaseDefinition.family or ClassDefinition id.
const EMBLEMS := {
	"magic": "rune",
	"projectile": "arrow", "lob": "lob", "nova": "nova", "zone": "zone", "trap": "trap",
	"strike": "slash", "dash": "dash", "buff": "buff", "melee_combo": "fist",
	"remote_view": "eye", "remote_charge": "charge", "dodge": "boot", "summon": "summon",
	"movement": "boot", "attack": "slash",
	"staff": "staff", "sword": "sword", "blunt": "mace", "bow": "bow", "jewelry": "ring",
	"fighter": "sword", "hunter": "bow", "pyromancer": "flame", "mage": "flame",
	"bard": "note", "rogue": "dagger", "monk": "fist",
}

## Colours used by the emblems (shared so cards and icons stay consistent).
const INK := Color(0.05, 0.06, 0.1)


## Draw an emblem centred at (cx, cy) within a size-x-size box, tinted `col` with an ink outline.
static func draw(canvas: Control, key: String, cx: float, cy: float, size: float, col: Color) -> void:
	var emblem: String = EMBLEMS.get(key.to_lower(), "rune")
	var u := size / 16.0 # the emblems are drawn on a 16x16 grid
	var o := INK
	var c := col
	match emblem:
		"arrow":
			_line(canvas, cx - 6 * u, cy + 6 * u, cx + 4 * u, cy - 4 * u, c, 2 * u)
			_poly(canvas, [Vector2(cx + 7 * u, cy - 7 * u), Vector2(cx + 7 * u, cy - 1 * u), Vector2(cx + 1 * u, cy - 7 * u)], c)
			_line(canvas, cx - 7 * u, cy + 7 * u, cx - 3 * u, cy + 7 * u, c.darkened(0.3), 1.5 * u)
			_line(canvas, cx - 7 * u, cy + 3 * u, cx - 7 * u, cy + 7 * u, c.darkened(0.3), 1.5 * u)
		"lob":
			_arc(canvas, cx, cy + 4 * u, 7 * u, 7 * u, c, u)
			_rect(canvas, cx + 4 * u, cy - 6 * u, 2.5 * u, 2.5 * u, c)
		"nova":
			for a in 8:
				var ang := TAU * a / 8.0
				_line(canvas, cx + cos(ang) * 3 * u, cy + sin(ang) * 3 * u,
					cx + cos(ang) * 7 * u, cy + sin(ang) * 7 * u, c, u)
			_disc(canvas, cx, cy, 2.5 * u, c)
		"zone":
			_rect(canvas, cx - 6 * u, cy - 3 * u, 12 * u, 6 * u, c.darkened(0.5))
			_rect(canvas, cx - 5 * u, cy - 2 * u, 10 * u, 4 * u, c)
		"trap":
			_rect(canvas, cx - 5 * u, cy + 1 * u, 10 * u, 4 * u, c.darkened(0.4))
			for x in [-4.0, 0.0, 4.0]:
				_rect(canvas, cx + x * u, cy - 4 * u, 2 * u, 5 * u, c)
		"slash":
			_line(canvas, cx - 6 * u, cy + 6 * u, cx + 6 * u, cy - 6 * u, c, 2.5 * u)
			_line(canvas, cx - 3 * u, cy + 6 * u, cx + 6 * u, cy - 3 * u, c.darkened(0.35), 1.2 * u)
		"dash":
			_line(canvas, cx - 7 * u, cy, cx + 3 * u, cy, c, 2 * u)
			_poly(canvas, [Vector2(cx + 3 * u, cy - 3 * u), Vector2(cx + 7 * u, cy), Vector2(cx + 3 * u, cy + 3 * u)], c)
			_rect(canvas, cx - 7 * u, cy - 1.5 * u, 2 * u, 3 * u, c.darkened(0.4))
		"buff":
			_rect(canvas, cx - 1.5 * u, cy - 6 * u, 3 * u, 12 * u, c)
			_rect(canvas, cx - 6 * u, cy - 1.5 * u, 12 * u, 3 * u, c)
		"fist":
			_rect(canvas, cx - 4 * u, cy - 3 * u, 8 * u, 7 * u, c)
			_rect(canvas, cx - 4 * u, cy - 5 * u, 8 * u, 2 * u, c.darkened(0.25))
			_rect(canvas, cx - 6 * u, cy - 1 * u, 2 * u, 3 * u, c.darkened(0.4))
		"eye":
			_ellipse(canvas, cx, cy, 7 * u, 4 * u, c)
			_disc(canvas, cx, cy, 1.8 * u, INK)
		"charge":
			_poly(canvas, [Vector2(cx + 1 * u, cy - 7 * u), Vector2(cx - 4 * u, cy + 1 * u), Vector2(cx, cy + 1 * u),
				Vector2(cx - 1 * u, cy + 7 * u), Vector2(cx + 4 * u, cy - 1 * u), Vector2(cx, cy - 1 * u)], c)
		"boot":
			_rect(canvas, cx - 4 * u, cy - 6 * u, 4 * u, 9 * u, c)
			_rect(canvas, cx - 4 * u, cy + 3 * u, 8 * u, 3 * u, c.darkened(0.25))
		"summon":
			_disc(canvas, cx, cy - 2 * u, 3 * u, c)
			_rect(canvas, cx - 4 * u, cy + 2 * u, 8 * u, 4 * u, c.darkened(0.3))
			_rect(canvas, cx - 6 * u, cy + 6 * u, 12 * u, 1.5 * u, c.darkened(0.5))
		"staff":
			_line(canvas, cx - 4 * u, cy + 7 * u, cx + 4 * u, cy - 7 * u, c.darkened(0.3), 2 * u)
			_disc(canvas, cx + 4 * u, cy - 6 * u, 2.5 * u, c)
		"sword":
			_line(canvas, cx - 5 * u, cy + 5 * u, cx + 5 * u, cy - 5 * u, c, 2 * u)
			_line(canvas, cx - 6 * u, cy + 2 * u, cx - 2 * u, cy + 6 * u, c.darkened(0.3), 1.5 * u)
			_rect(canvas, cx - 7 * u, cy + 5 * u, 2.5 * u, 2.5 * u, c.darkened(0.45))
		"mace":
			_line(canvas, cx - 5 * u, cy + 6 * u, cx + 3 * u, cy - 4 * u, c.darkened(0.3), 2 * u)
			_disc(canvas, cx + 4 * u, cy - 5 * u, 3.5 * u, c)
			_disc(canvas, cx + 4 * u, cy - 5 * u, 1.5 * u, c.darkened(0.4))
		"bow":
			_arc(canvas, cx - 2 * u, cy, 6 * u, 7 * u, c, 1.8 * u)
			_line(canvas, cx - 2 * u, cy - 7 * u, cx - 2 * u, cy + 7 * u, c.darkened(0.4), u)
			_line(canvas, cx - 5 * u, cy, cx + 5 * u, cy, c.darkened(0.2), u)
		"ring":
			_ellipse(canvas, cx, cy, 5.5 * u, 5.5 * u, c)
			_ellipse(canvas, cx, cy, 3 * u, 3 * u, INK)
			_rect(canvas, cx - 1 * u, cy - 7 * u, 2 * u, 2.5 * u, c)
		"flame":
			_poly(canvas, [Vector2(cx, cy - 7 * u), Vector2(cx + 4 * u, cy), Vector2(cx + 2 * u, cy + 6 * u),
				Vector2(cx - 2 * u, cy + 6 * u), Vector2(cx - 4 * u, cy)], c)
			_poly(canvas, [Vector2(cx, cy - 3 * u), Vector2(cx + 2 * u, cy + 2 * u), Vector2(cx - 2 * u, cy + 2 * u)],
				c.lightened(0.4))
		"note":
			_rect(canvas, cx + 1 * u, cy - 7 * u, 1.8 * u, 10 * u, c)
			_disc(canvas, cx - 1 * u, cy + 4 * u, 2.8 * u, c)
			_poly(canvas, [Vector2(cx + 2.8 * u, cy - 7 * u), Vector2(cx + 6 * u, cy - 5 * u), Vector2(cx + 2.8 * u, cy - 3 * u)], c)
		"dagger":
			_poly(canvas, [Vector2(cx, cy - 7 * u), Vector2(cx + 2 * u, cy - 2 * u), Vector2(cx - 2 * u, cy - 2 * u)], c)
			_rect(canvas, cx - 0.9 * u, cy - 2 * u, 1.8 * u, 6 * u, c.darkened(0.25))
			_rect(canvas, cx - 3 * u, cy + 4 * u, 6 * u, 1.6 * u, c.darkened(0.4))
		"rune":
			# A diamond rune: the attribute cards.
			_poly(canvas, [Vector2(cx, cy - 7 * u), Vector2(cx + 6 * u, cy), Vector2(cx, cy + 7 * u), Vector2(cx - 6 * u, cy)], c)
			_poly(canvas, [Vector2(cx, cy - 3.5 * u), Vector2(cx + 3 * u, cy), Vector2(cx, cy + 3.5 * u), Vector2(cx - 3 * u, cy)],
				c.darkened(0.45))
		_:
			_rect(canvas, cx - 4 * u, cy - 4 * u, 8 * u, 8 * u, c)


static func _rect(canvas: Control, x: float, y: float, w: float, h: float, col: Color) -> void:
	canvas.draw_rect(Rect2(x, y, w, h), col)


static func _disc(canvas: Control, cx: float, cy: float, r: float, col: Color) -> void:
	canvas.draw_circle(Vector2(cx, cy), r, col)


static func _ellipse(canvas: Control, cx: float, cy: float, rx: float, ry: float, col: Color) -> void:
	canvas.draw_set_transform(Vector2(cx, cy), 0.0, Vector2(rx, ry))
	canvas.draw_circle(Vector2.ZERO, 1.0, col)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _line(canvas: Control, x0: float, y0: float, x1: float, y1: float, col: Color, w: float) -> void:
	canvas.draw_line(Vector2(x0, y0), Vector2(x1, y1), col, w)


static func _poly(canvas: Control, pts: Array, col: Color) -> void:
	canvas.draw_colored_polygon(PackedVector2Array(pts), col)


## A half-arc (for bows,lobs): drawn as a polyline of segments.
static func _arc(canvas: Control, cx: float, cy: float, rx: float, ry: float, col: Color, w: float) -> void:
	var pts := PackedVector2Array()
	for i in 9:
		var t := -PI / 2.0 + PI * i / 8.0
		pts.append(Vector2(cx + cos(t) * rx, cy + sin(t) * ry))
	canvas.draw_polyline(pts, col, w)