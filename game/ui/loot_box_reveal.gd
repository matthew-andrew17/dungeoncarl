class_name LootBoxReveal
extends Control
## The loot box opening ceremony in the Green Room terminal's Loot Boxes tab: the tier's prize box
## (cardboard, gift wrap, sponsor crate, platinum chest, marquee box) shakes harder and harder with
## light leaking from the seam, squashes, then the lid flies off in a flash of the tier's colour: a beam
## of light rises out of the open box, rays turn behind it and confetti rains down while the contents
## land one line at a time. Runs while the game is paused (the shop pauses it). Fixed size, so the shop
## never resizes. A press in the first SKIP_GRACE seconds is ignored (the press that opened the box
## could land twice and skip the whole show; playtest 2026-12-07).

const SHAKE_TIME := 0.9
const BURST_TIME := 0.35
const LINE_DELAY := 0.18
const SKIP_GRACE := 0.4
## The box is drawn this much bigger than its 48 px art.
const BOX_SCALE := 1.5
## Seconds the confetti and beam keep moving after the last line lands.
const AFTERGLOW := 2.0
const CONFETTI := 28

static var _icons := {}

var tier := -1
var lines := PackedStringArray()
var notes := PackedStringArray()
var hint := ""
var _t := 0.0


func _init(p_size: Vector2) -> void:
	custom_minimum_size = p_size
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Starts the ceremony for an opened box.
func play(p_tier: int, p_lines: PackedStringArray, p_notes: PackedStringArray = PackedStringArray()) -> void:
	tier = p_tier
	lines = p_lines
	notes = p_notes
	_t = 0.0
	queue_redraw()


func show_hint(text: String) -> void:
	tier = -1
	hint = text
	queue_redraw()


## Lands every line now (impatient contestants press again).
func skip() -> void:
	if tier >= 0:
		_t = SHAKE_TIME + BURST_TIME + LINE_DELAY * (lines.size() + notes.size())
		queue_redraw()


## False for a moment after the box starts opening (see SKIP_GRACE).
func can_skip() -> bool:
	return tier >= 0 and _t >= SKIP_GRACE


## True once every line has landed.
func is_done() -> bool:
	return tier < 0 or _t >= SHAKE_TIME + BURST_TIME + LINE_DELAY * (lines.size() + notes.size())


func _process(delta: float) -> void:
	if tier >= 0 and _t < _end_time() + AFTERGLOW:
		_t += delta
		queue_redraw()


func _end_time() -> float:
	return SHAKE_TIME + BURST_TIME + LINE_DELAY * (lines.size() + notes.size())


func _box_center() -> Vector2:
	return Vector2(52, size.y * 0.62)


func _draw() -> void:
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.0, 0.0, 0.25))
	if tier < 0:
		draw_multiline_string(font, Vector2(6, 14), hint, HORIZONTAL_ALIGNMENT_LEFT, size.x - 12, 7, -1, Color(0.6, 0.65, 0.62))
		return
	var color := LootBox.color_of(tier)
	var center := _box_center()
	if _t < SHAKE_TIME:
		_draw_shake(center, color, font)
		return
	var open_t := _t - SHAKE_TIME
	var burst := clampf(open_t / BURST_TIME, 0.0, 1.0)
	_draw_rays(center, color, open_t, burst)
	_draw_beam(center, color, open_t, burst)
	_draw_box_sprite(center, 1, Vector2.ONE)
	_draw_lid(center, open_t)
	_draw_confetti(center, color, open_t)
	if burst < 1.0:
		# The flash as the lid goes.
		draw_circle(center + Vector2(0, -14), 34.0 * burst + 6.0, Color(1, 1, 1, 0.55 * (1.0 - burst)))
	draw_string(font, Vector2(104, 14), LootBox.name_of(tier).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, size.x - 110, 9, color)
	var shown := floori((_t - SHAKE_TIME - BURST_TIME) / LINE_DELAY) + 1
	var y := 28.0
	var all := Array(lines) + Array(notes)
	for i in mini(shown, all.size()):
		var is_note := i >= lines.size()
		# Each line slides in from the right as it lands.
		var age := (_t - SHAKE_TIME - BURST_TIME) - LINE_DELAY * i
		var slide := (1.0 - clampf(age / 0.12, 0.0, 1.0)) * 14.0
		draw_string(font, Vector2(108 + slide, y), ("" if is_note else "+ ") + String(all[i]), HORIZONTAL_ALIGNMENT_LEFT,
			size.x - 114, 7 if is_note else 8, Color(0.75, 0.75, 0.8) if is_note else Color.WHITE)
		y += 10.0 if not is_note else 9.0
		if y > size.y - 2.0:
			break


## Anticipation: the closed box rattles harder and harder, light leaks round the lid's seam, and it
## squashes down just before it pops.
func _draw_shake(center: Vector2, color: Color, font: Font) -> void:
	var k := _t / SHAKE_TIME
	var jitter := Vector2(sin(_t * 70.0), cos(_t * 53.0)) * (0.5 + 3.5 * k * k)
	var squash := 1.0 - 0.12 * clampf((k - 0.8) / 0.2, 0.0, 1.0)
	var at := center + jitter
	var leak := clampf((k - 0.35) / 0.65, 0.0, 1.0)
	if leak > 0.0:
		draw_circle(at + Vector2(0, -16), 18.0 + 10.0 * leak, Color(color, 0.18 * leak))
	_draw_box_sprite(at, 0, Vector2(2.0 - squash, squash))
	if leak > 0.0:
		# Thin bright lines escaping the seam under the lid.
		for i in 5:
			var a := -PI * 0.5 + (i - 2) * 0.45 + sin(_t * 9.0 + i) * 0.08
			var from := at + Vector2(0, -22 * squash) + Vector2((i - 2) * 6.0, 0)
			draw_line(from, from + Vector2.from_angle(a) * (6.0 + 12.0 * leak), Color(1.0, 0.95, 0.7, 0.7 * leak), 1.0)
	draw_string(font, Vector2(104, center.y - 4), "Opening the %s..." % LootBox.name_of(tier), HORIZONTAL_ALIGNMENT_LEFT,
		size.x - 110, 8, color)


## Light rays turning slowly behind the box, flaring out with the burst.
func _draw_rays(center: Vector2, color: Color, open_t: float, burst: float) -> void:
	var fade := 1.0 - 0.5 * clampf((open_t - 1.0) / 2.0, 0.0, 1.0)
	var reach := lerpf(20.0, 52.0, burst)
	var hub := center + Vector2(0, -18)
	for i in 12:
		var a := TAU * i / 12.0 + open_t * 0.5
		var tip := hub + Vector2.from_angle(a) * reach
		var side := Vector2.from_angle(a + PI * 0.5) * 3.5
		draw_colored_polygon(PackedVector2Array([hub, tip + side, tip - side]), Color(color, 0.22 * fade))


## A soft beam of light rising out of the open box (layered, widening upward), pulsing gently.
func _draw_beam(center: Vector2, color: Color, open_t: float, burst: float) -> void:
	var rise := clampf(open_t / 0.3, 0.0, 1.0)
	var pulse := 0.85 + 0.15 * sin(open_t * 5.0)
	var mouth := center + Vector2(0, -10)
	var height := (mouth.y - 2.0) * rise
	for layer: Array in [[16.0, 0.12], [11.0, 0.18], [6.0, 0.3]]:
		var w: float = layer[0]
		var a: float = layer[1] * pulse * (0.6 + 0.4 * burst)
		draw_colored_polygon(PackedVector2Array([mouth + Vector2(-w * 0.6, 0), mouth + Vector2(w * 0.6, 0),
			mouth + Vector2(w, -height), mouth + Vector2(-w, -height)]), Color(color.lerp(Color(1, 0.97, 0.8), 0.6), a))


## The lid, flung up and off to the right, spinning, and gone.
func _draw_lid(center: Vector2, open_t: float) -> void:
	var t := open_t / 0.9
	if t >= 1.0:
		return
	var at := center + Vector2(60.0 * t, -40.0 * t + 70.0 * t * t - 14.0)
	var tex := icon_row(tier, 2)
	var size_px := Vector2(SpriteMeta.LOOT_BOX_SIZE) * BOX_SCALE
	draw_set_transform(at, t * 4.0, Vector2.ONE)
	draw_texture_rect(tex, Rect2(-size_px * 0.5, size_px), false, Color(1, 1, 1, 1.0 - t * t))
	draw_set_transform(Vector2.ZERO)


## Confetti in the tier's colours: shot up out of the box, then fluttering down. Fixed per index, so
## the shower is the same every time (and costs nothing to keep).
func _draw_confetti(center: Vector2, color: Color, open_t: float) -> void:
	var palette: Array[Color] = [color, color.lightened(0.4), Color(1, 0.95, 0.6), Color(1, 1, 1)]
	for i in CONFETTI:
		var h := float(hash(i * 7919 + tier * 104729) % 10000) / 10000.0
		var h2 := float(hash(i * 31337 + 17) % 10000) / 10000.0
		var t := open_t - h2 * 0.15
		if t <= 0.0:
			continue
		var vx := (h - 0.5) * 140.0
		var vy := -120.0 - h2 * 80.0
		var drag := 1.0 - exp(-t * 1.6)
		var p := center + Vector2(0, -16) + Vector2(vx * drag / 1.6, vy * drag / 1.6 + 60.0 * t * t)
		p.x += sin(t * 6.0 + i) * 3.0
		if p.y > size.y + 4.0 or p.x < 0.0 or p.x > 100.0:
			continue
		var fade := clampf(1.0 - (t - 1.6) / 1.0, 0.0, 1.0)
		var flip := absf(sin(t * 9.0 + i))
		draw_rect(Rect2(p, Vector2(2.0, 2.0 * flip + 0.5)), Color(palette[i % palette.size()], fade))


func _draw_box_sprite(center: Vector2, row: int, squash: Vector2) -> void:
	var size_px := Vector2(SpriteMeta.LOOT_BOX_SIZE) * BOX_SCALE * squash
	draw_texture_rect(icon_row(tier, row), Rect2(center - Vector2(size_px.x * 0.5, size_px.y * 0.6), size_px), false)


## The painted box for a tier (art/biome_art.py loot_box): closed or open. Also the shop rows' icons.
static func icon(p_tier: int, open: bool) -> AtlasTexture:
	return icon_row(p_tier, 1 if open else 0)


## Row 0 closed, 1 open (no lid), 2 the lid alone. Cached: a texture made inside _draw and dropped
## when _draw returns is freed before the frame renders, so the box drew as a white square once the
## shop's last box row (the only other holder of the sheet) was gone (playtest 2026-12-07: the 4th box).
static func icon_row(p_tier: int, row: int) -> AtlasTexture:
	var t := clampi(p_tier, 0, SpriteMeta.LOOT_BOX_TIERS - 1)
	var key := t * 10 + row
	if _icons.has(key):
		return _icons[key]
	var tex := AtlasTexture.new()
	tex.atlas = load(SpriteMeta.LOOT_BOXES_PATH) as Texture2D
	var size := Vector2(SpriteMeta.LOOT_BOX_SIZE)
	tex.region = Rect2(Vector2(t, row) * size, size)
	_icons[key] = tex
	return tex
