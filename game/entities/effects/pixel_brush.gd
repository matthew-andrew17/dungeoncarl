class_name PixelBrush
extends RefCounted
## Pixel-art drawing for effects drawn in code (finishers): everything lands on the 1-px art grid,
## rings on the floor are 2:1 isometric ellipses like the tiles, and bodies get a dark outline, a
## shaded side and a lit highlight, so the effect reads like the painted sprites instead of vector
## lines. Static helpers that draw on any CanvasItem in its local space (keep the node's position
## on whole pixels so local and world grids line up).

const ISO := 0.5
const FLAME: Array[Color] = [Color(0.5, 0.07, 0.03), Color(0.93, 0.32, 0.07), Color(1.0, 0.68, 0.18), Color(1.0, 0.95, 0.75)]


static func dot(ci: CanvasItem, p: Vector2, c: Color, size: int = 1) -> void:
	ci.draw_rect(Rect2(p.floor(), Vector2(size, size)), c)


## A pixel line (each step one block of w x w), like a hand-placed pixel stroke.
static func line(ci: CanvasItem, a: Vector2, b: Vector2, c: Color, w: int = 1) -> void:
	var d := b - a
	var n := int(maxf(absf(d.x), absf(d.y)))
	var half := Vector2(w, w) * 0.5
	for i in n + 1:
		dot(ci, a + d * (float(i) / maxf(1.0, float(n))) - half, c, w)


## An isometric ring on the floor (rx wide, rx/2 deep), stair-stepped pixel by pixel.
static func ring(ci: CanvasItem, center: Vector2, rx: float, c: Color, w: int = 1) -> void:
	if rx < 1.0 or c.a <= 0.01:
		return
	var n := maxi(16, int(TAU * rx))
	var last := Vector2(INF, INF)
	var half := Vector2(w, w) * 0.5
	for i in n:
		var a := TAU * float(i) / float(n)
		var p := (center + Vector2(cos(a) * rx, sin(a) * rx * ISO) - half).floor()
		if p != last:
			ci.draw_rect(Rect2(p, Vector2(w, w)), c)
			last = p


## A filled ellipse built from pixel rows (ry = rx * ISO for a mark on the floor, ry = rx for a body).
static func disc(ci: CanvasItem, center: Vector2, rx: float, ry: float, c: Color) -> void:
	if rx < 0.5 or ry < 0.5 or c.a <= 0.01:
		return
	var cy := floorf(center.y)
	var rows := int(ceilf(ry))
	for y in range(-rows, rows + 1):
		var f := (float(y) + 0.5) / ry if y < 0 else (float(y) - 0.5) / ry
		var w := rx * sqrt(maxf(0.0, 1.0 - f * f))
		if w < 0.5:
			continue
		ci.draw_rect(Rect2(Vector2(floorf(center.x - w), cy + y), Vector2(maxf(1.0, roundf(w * 2.0)), 1.0)), c)


## A round body (a rock, a fireball, a puff): dark outline, shaded lower right, lit upper left.
static func blob(ci: CanvasItem, center: Vector2, r: float, base: Color, outline: bool = true) -> void:
	var p := center.floor()
	if outline:
		disc(ci, p, r + 1.0, r + 1.0, Color(base.darkened(0.65), base.a))
	disc(ci, p, r, r, Color(base.darkened(0.3), base.a))
	disc(ci, p - Vector2(r, r) * 0.18, r * 0.78, r * 0.78, base)
	if r >= 1.5:
		disc(ci, p - Vector2(r, r) * 0.38, maxf(0.6, r * 0.3), maxf(0.6, r * 0.3), Color(base.lightened(0.45), base.a))


## A flame tongue standing on base: dark red outline, orange body, yellow, a white-hot core. phase sways it.
static func flame(ci: CanvasItem, base: Vector2, w: float, h: float, phase: float, alpha: float = 1.0) -> void:
	if h < 1.0 or alpha <= 0.01:
		return
	var b := base.floor()
	for layer in FLAME.size():
		var k := 1.0 - 0.24 * layer
		var hh := h * (0.5 + 0.5 * k)
		var col := Color(FLAME[layer], FLAME[layer].a * alpha)
		var rows := int(hh)
		for y in rows:
			var f := float(y) / hh
			# Round at the bottom, tapering to a licking tip that sways more the higher it is.
			var body := sqrt(maxf(0.0, 1.0 - f)) * minf(1.0, 0.55 + f * 2.0)
			var half := w * 0.5 * k * body
			if half < 0.4:
				continue
			var sway := sin(phase + f * 3.2) * f * w * 0.35
			ci.draw_rect(Rect2(Vector2(floorf(b.x - half + sway), b.y - y - layer), Vector2(maxf(1.0, roundf(half * 2.0)), 1.0)), col)


## A fireball (dish or ember in flight): layered discs, hot core, with a flickering tail behind it.
static func fireball(ci: CanvasItem, p: Vector2, r: float, back: Vector2, phase: float) -> void:
	var dir := back.normalized() if back.length() > 0.01 else Vector2.DOWN
	for i in range(4, 0, -1):
		var q := p + dir * (r * 0.9 * i) + Vector2(sin(phase * 2.0 + i), 0.0)
		disc(ci, q.floor(), r * (1.0 - 0.18 * i), r * (1.0 - 0.18 * i), Color(FLAME[mini(3 - i + 1, 3)], 0.8 - 0.15 * i))
	disc(ci, p.floor(), r + 1.0, r + 1.0, FLAME[0])
	disc(ci, p.floor(), r, r, FLAME[1])
	disc(ci, (p - Vector2(0.5, 0.5)).floor(), r * 0.65, r * 0.65, FLAME[2])
	disc(ci, (p - Vector2(1, 1)).floor(), maxf(0.6, r * 0.3), maxf(0.6, r * 0.3), FLAME[3])


## An arrow: a dark-outlined wooden shaft, a steel head and fletching.
static func arrow(ci: CanvasItem, tip: Vector2, dir: Vector2, length: float, alpha: float = 1.0, fletch: Color = Color(0.85, 0.22, 0.2)) -> void:
	var d := dir.normalized()
	var n := Vector2(-d.y, d.x)
	var tail := tip - d * length
	line(ci, tail, tip - d * 2.0, Color(0.15, 0.08, 0.04, alpha), 2)
	line(ci, tail, tip - d * 2.0, Color(0.72, 0.53, 0.3, alpha))
	line(ci, tip - d * 3.0 + n * 1.5, tip, Color(0.2, 0.22, 0.26, alpha))
	line(ci, tip - d * 3.0 - n * 1.5, tip, Color(0.82, 0.86, 0.92, alpha))
	dot(ci, tip, Color(1, 1, 1, alpha))
	line(ci, tail + d * 3.0, tail - n * 2.0, Color(fletch, alpha))
	line(ci, tail + d * 3.0, tail + n * 2.0, Color(fletch.lightened(0.45), alpha))
	line(ci, tail + d * 1.5, tail - n * 1.5 - d, Color(fletch.darkened(0.3), alpha))


## A firework rocket climbing: a striped tube with a cone tip and a stick, sparks under it.
static func rocket(ci: CanvasItem, p: Vector2, color: Color, phase: float) -> void:
	var b := p.floor()
	ci.draw_rect(Rect2(b + Vector2(-2, -5), Vector2(4, 7)), Color(0.12, 0.05, 0.05))
	ci.draw_rect(Rect2(b + Vector2(-1, -4), Vector2(2, 5)), color)
	ci.draw_rect(Rect2(b + Vector2(-1, -2), Vector2(2, 1)), Color(1, 1, 1))
	ci.draw_rect(Rect2(b + Vector2(-1, -6), Vector2(2, 1)), color.lightened(0.4))
	dot(ci, b + Vector2(0, -7), Color(0.9, 0.9, 0.85))
	line(ci, b + Vector2(1, 2), b + Vector2(1, 9), Color(0.55, 0.38, 0.2))
	for i in 4:
		var s := b + Vector2(roundf(sin(phase * 9.0 + i * 2.1) * 2.0), 3.0 + i * 2.0)
		dot(ci, s, Color(FLAME[3 - mini(i, 3)], 1.0 - 0.2 * i))
