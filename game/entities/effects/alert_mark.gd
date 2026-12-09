class_name AlertMark
extends Node2D
## A "!" that pops above an enemy when it notices a player (perception readability).

## A little longer than EnemyBase.AMBUSH_GRACE: the mark says 'seen, but not yet fighting you'.
const LIFETIME := 0.7 + 0.2
const HEIGHT := 24.0

var _t := 0.0


func _ready() -> void:
	z_index = 3
	position = Vector2(0, -HEIGHT)


func _process(delta: float) -> void:
	_t += delta
	if _t >= LIFETIME:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var pop := minf(_t / 0.12, 1.0)
	var rise := -4.0 * minf(_t / 0.2, 1.0)
	var alpha := clampf((LIFETIME - _t) / 0.25, 0.0, 1.0)
	var col := Color(1.0, 0.85, 0.2, alpha)
	var outline := Color(0, 0, 0, alpha)
	var h := 6.0 * pop
	draw_rect(Rect2(-2, rise - h - 1, 4, h + 1), outline)
	draw_rect(Rect2(-1, rise - h, 2, h - 1), col)
	draw_rect(Rect2(-2, rise + 1, 4, 3), outline)
	draw_rect(Rect2(-1, rise + 2, 2, 1), col)
