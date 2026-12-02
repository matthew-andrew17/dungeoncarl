class_name EnemyStatus
extends Node2D
## Floating health bar over an enemy once it's hurt, plus its name while it's the focused target
## (hovered with the mouse or last hit; chosen by the HUD's TargetFrame). Fades with the enemy in fog.

const BAR_SIZE := Vector2(16, 2)

## Instance id of the enemy the HUD target frame is showing (0 = none).
static var focused_id: int = 0

var _enemy: EnemyBase


func _ready() -> void:
	_enemy = get_parent() as EnemyBase
	z_index = 3


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if _enemy == null or not _enemy.is_alive():
		return
	if _enemy.is_searching():
		# Lost you at a Green Room door: a bobbing "?" while it waits for you to come out.
		var font_q := ThemeDB.fallback_font
		var qpos := Vector2(-2, -(_enemy.body_radius * 2.0 + 14.0) + sin(Time.get_ticks_msec() / 200.0))
		draw_string_outline(font_q, qpos, "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 3, Color.BLACK)
		draw_string(font_q, qpos, "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.8, 0.3))
	var focused := _enemy.get_instance_id() == focused_id
	var hp := _enemy.health
	if hp.current >= hp.max_health and not focused:
		return
	var top := -(_enemy.body_radius * 2.0 + 10.0)
	var origin := Vector2(-BAR_SIZE.x * 0.5, top)
	draw_rect(Rect2(origin - Vector2.ONE, BAR_SIZE + Vector2(2, 2)), Color(0, 0, 0, 0.8))
	draw_rect(Rect2(origin, BAR_SIZE), Color(0.3, 0.08, 0.08))
	var k := float(hp.current) / float(hp.max_health)
	draw_rect(Rect2(origin, Vector2(BAR_SIZE.x * k, BAR_SIZE.y)), Color(0.95, 0.25, 0.2))
	if focused:
		var font := ThemeDB.fallback_font
		var text := _enemy.definition.display_name
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x
		var pos := Vector2(-width * 0.5, top - 3.0)
		draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, 2, Color.BLACK)
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color(1.0, 0.85, 0.75))
