class_name EnemyStatus
extends Node2D
## Floating health bar over an enemy once it's hurt, plus its name while it's the focused target
## (hovered with the mouse or last hit; chosen by the HUD's TargetFrame). Fades with the enemy in fog.
## Statuses show on the body (stars circling the head when stunned, shackles at the feet when rooted, frost chevrons when slowed, flecks of
## flame when burning) and as pips over the bar whose fill drains with the time left.

const BAR_SIZE := Vector2(16, 2)
const STATUS_LOOKS := {
	&"root": Color(0.75, 0.75, 0.8),
	&"slow": Color(0.45, 0.7, 1.0),
	&"burn": Color(1.0, 0.5, 0.15),
	&"bleed": Color(0.85, 0.08, 0.12),
	&"stun": Color(1.0, 0.9, 0.35),
}
## Full-size reference for the pip drain (longer statuses just start full).
const PIP_FULL_TIME := 3.0

## Instance id of the enemy the HUD target frame is showing (0 = none).
static var focused_id: int = 0

var _enemy: EnemyBase
## What the last redraw showed (health, focused, level gap); see _process.
var _drawn := Vector3i(-2, 0, 0)
var _was_animating := false


func _ready() -> void:
	_enemy = get_parent() as EnemyBase
	z_index = 3


func _process(_delta: float) -> void:
	# Most enemies show nothing or a still bar: redraw only while something animates or changes.
	if _enemy == null:
		return
	var key := Vector3i(_enemy.health.current if _enemy.is_alive() else -1, 1 if _enemy.get_instance_id() == focused_id else 0,
		_enemy.level_gap)
	var animating := _animating()
	if key != _drawn or animating or _was_animating:
		_drawn = key
		queue_redraw()
	_was_animating = animating


func _animating() -> bool:
	if not _enemy.is_alive():
		return false
	if _enemy.is_searching():
		return true
	for id: StringName in STATUS_LOOKS:
		if _enemy.status_time(id) > 0.0:
			return true
	return false


func _draw() -> void:
	if _enemy == null or not _enemy.is_alive():
		return
	var active := _draw_statuses()
	if _enemy.is_searching():
		# Lost you at a Green Room door: a bobbing "?" while it waits for you to come out.
		var font_q := ThemeDB.fallback_font
		var qpos := Vector2(-2, -(_enemy.body_radius * 2.0 + 14.0) + sin(Time.get_ticks_msec() / 200.0))
		draw_string_outline(font_q, qpos, "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 3, Color.BLACK)
		draw_string(font_q, qpos, "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.8, 0.3))
	var focused := _enemy.get_instance_id() == focused_id
	var hp := _enemy.health
	var top := -(_enemy.body_radius * 2.0 + 10.0)
	_draw_pips(active, top - (10.0 if focused else 4.0))
	if hp.current >= hp.max_health and not focused:
		return
	var origin := Vector2(-BAR_SIZE.x * 0.5, top)
	draw_rect(Rect2(origin - Vector2.ONE, BAR_SIZE + Vector2(2, 2)), Color(0, 0, 0, 0.8))
	draw_rect(Rect2(origin, BAR_SIZE), Color(0.3, 0.08, 0.08))
	var k := float(hp.current) / float(hp.max_health)
	draw_rect(Rect2(origin, Vector2(BAR_SIZE.x * k, BAR_SIZE.y)), Color(0.95, 0.25, 0.2))
	if focused:
		var font := ThemeDB.fallback_font
		var text := _enemy.title()
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x
		var pos := Vector2(-width * 0.5, top - 3.0)
		draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, 2, Color.BLACK)
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, EnemyLevel.tag_color(_enemy.level_gap))


## Body effects for each active status; returns the active ids for the pips.
func _draw_statuses() -> Array[StringName]:
	var active: Array[StringName] = []
	var t := Time.get_ticks_msec() / 1000.0
	var r := _enemy.body_radius
	if _enemy.status_time(&"stun") > 0.0:
		active.append(&"stun")
		var col: Color = STATUS_LOOKS[&"stun"]
		var head := Vector2(0, -r * 2.0 - 4.0)
		for k in 3:
			var a := t * 6.0 + k * TAU / 3.0
			var p := head + Vector2(cos(a) * (r + 1.0), sin(a) * 2.5)
			draw_line(p - Vector2(1.5, 0), p + Vector2(1.5, 0), col, 1.0)
			draw_line(p - Vector2(0, 1.5), p + Vector2(0, 1.5), col, 1.0)
	if _enemy.status_time(&"root") > 0.0 and _enemy.status_time(&"stun") <= 0.0:
		active.append(&"root")
		var col: Color = STATUS_LOOKS[&"root"]
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
		FastDraw.ring(self, Vector2.ZERO, r + 2.0, Color(0.1, 0.1, 0.12, 0.8), 2.5)
		FastDraw.ring(self, Vector2.ZERO, r + 2.0, col, 1.0)
		draw_set_transform(Vector2.ZERO)
		for side: float in [-1.0, 1.0]:
			var p := Vector2(side * (r + 2.0), 0.0)
			draw_rect(Rect2(p - Vector2(1.5, 2.0), Vector2(3, 3)), col, false, 1.0)
	if _enemy.status_time(&"slow") > 0.0:
		active.append(&"slow")
		var col: Color = STATUS_LOOKS[&"slow"]
		for k in 2:
			var y := -r * 2.0 + fposmod(t * 8.0 + k * 6.0, 12.0)
			var x := (k * 2 - 1) * (r + 1.0)
			draw_line(Vector2(x - 2, y - 1.5), Vector2(x, y), Color(col, 0.85), 1.0)
			draw_line(Vector2(x, y), Vector2(x + 2, y - 1.5), Color(col, 0.85), 1.0)
	if _enemy.status_time(&"burn") > 0.0:
		active.append(&"burn")
		var col: Color = STATUS_LOOKS[&"burn"]
		for k in 3:
			var phase := fposmod(t * 1.6 + k * 0.33, 1.0)
			var p := Vector2(sin(k * 2.4 + t * 3.0) * r * 0.8, -r * 0.6 - phase * r * 2.0)
			FastDraw.disc(self, p, 1.2 * (1.0 - phase) + 0.3, Color(col.lerp(Color(1, 0.9, 0.4), phase), 1.0 - phase))
	if _enemy.status_time(&"bleed") > 0.0:
		active.append(&"bleed")
		var col: Color = STATUS_LOOKS[&"bleed"]
		for k in 2:
			var phase := fposmod(t * 1.3 + k * 0.5, 1.0)
			var p := Vector2((k * 2 - 1) * r * 0.5, -r * 1.2 + phase * r * 1.4)
			draw_rect(Rect2(p, Vector2(1, 2)), Color(col, 1.0 - phase * 0.7))
	return active


## One small icon per status above the bar; its fill drains with the time left.
func _draw_pips(active: Array[StringName], y: float) -> void:
	if active.is_empty():
		return
	const SIZE := 4.0
	var x := -(active.size() * (SIZE + 1.0) - 1.0) * 0.5
	for id in active:
		var col: Color = STATUS_LOOKS[id]
		var k := clampf(_enemy.status_time(id) / PIP_FULL_TIME, 0.0, 1.0)
		var rect := Rect2(Vector2(x, y - SIZE), Vector2(SIZE, SIZE))
		draw_rect(rect.grow(1.0), Color(0, 0, 0, 0.8))
		draw_rect(rect, col.darkened(0.6))
		draw_rect(Rect2(rect.position + Vector2(0, SIZE * (1.0 - k)), Vector2(SIZE, SIZE * k)), col)
		x += SIZE + 1.0