class_name LootBoxReveal
extends Control
## The loot box opening ceremony in the Green Room terminal's Loot Boxes tab: the box shakes, the
## lid pops in a burst of the tier's colour, then the contents land one line at a time. Runs while
## the game is paused (the shop pauses it). Fixed size, so the shop never resizes.

const SHAKE_TIME := 0.8
const BURST_TIME := 0.25
const LINE_DELAY := 0.18
const BOX_SIZE := Vector2(34, 26)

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


## True once every line has landed.
func is_done() -> bool:
	return tier < 0 or _t >= SHAKE_TIME + BURST_TIME + LINE_DELAY * (lines.size() + notes.size())


func _process(delta: float) -> void:
	if tier >= 0 and not is_done():
		_t += delta
		queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.0, 0.0, 0.25))
	if tier < 0:
		draw_multiline_string(font, Vector2(6, 14), hint, HORIZONTAL_ALIGNMENT_LEFT, size.x - 12, 7, -1, Color(0.6, 0.65, 0.62))
		return
	var color := LootBox.color_of(tier)
	var center := Vector2(32, size.y * 0.5)
	if _t < SHAKE_TIME:
		var k := _t / SHAKE_TIME
		var jitter := Vector2(sin(_t * 70.0), cos(_t * 53.0)) * (1.0 + 3.0 * k)
		_draw_box(center + jitter, color, 0.0)
		draw_string(font, Vector2(64, center.y + 3), "Opening the %s..." % LootBox.name_of(tier), HORIZONTAL_ALIGNMENT_LEFT,
			size.x - 70, 8, color)
		return
	var burst := clampf((_t - SHAKE_TIME) / BURST_TIME, 0.0, 1.0)
	for i in 10:
		var dir := Vector2.RIGHT.rotated(TAU * i / 10.0 + _t * 0.6)
		draw_line(center + dir * 10.0, center + dir * lerpf(12.0, 26.0, burst), Color(color, 0.8 * (1.0 - burst * 0.6)), 1.0)
	_draw_box(center, color, burst)
	draw_string(font, Vector2(64, 12), LootBox.name_of(tier).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, size.x - 70, 9, color)
	var shown := floori((_t - SHAKE_TIME - BURST_TIME) / LINE_DELAY) + 1
	var y := 24.0
	var all := Array(lines) + Array(notes)
	for i in mini(shown, all.size()):
		var is_note := i >= lines.size()
		draw_string(font, Vector2(68, y), ("" if is_note else "+ ") + String(all[i]), HORIZONTAL_ALIGNMENT_LEFT,
			size.x - 74, 7 if is_note else 8, Color(0.75, 0.75, 0.8) if is_note else Color.WHITE)
		y += 10.0 if not is_note else 9.0
		if y > size.y - 2.0:
			break


func _draw_box(center: Vector2, color: Color, open: float) -> void:
	var body := Rect2(center - Vector2(BOX_SIZE.x * 0.5, BOX_SIZE.y * 0.3), Vector2(BOX_SIZE.x, BOX_SIZE.y * 0.7))
	draw_rect(body, color.darkened(0.35))
	draw_rect(body, color, false, 1.0)
	draw_rect(Rect2(body.position + Vector2(body.size.x * 0.5 - 2, 0), Vector2(4, body.size.y)), color.lightened(0.3))
	var lid := Rect2(Vector2(body.position.x - 2, body.position.y - 7), Vector2(body.size.x + 4, 7))
	lid.position += Vector2(open * 10.0, -open * 14.0)
	draw_set_transform(lid.get_center(), open * 0.6, Vector2.ONE)
	draw_rect(Rect2(-lid.size * 0.5, lid.size), color)
	draw_rect(Rect2(-lid.size * 0.5, lid.size), color.lightened(0.4), false, 1.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if open > 0.0:
		draw_circle(center + Vector2(0, -BOX_SIZE.y * 0.3), 5.0 * open, Color(1, 1, 1, 0.6 * open))
