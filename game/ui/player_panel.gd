class_name PlayerPanel
extends Control
## One player's HUD panel: HP, skill/dodge cooldowns, gold. One per player (co-op ready).

const PANEL_SIZE := Vector2(132, 34)

var player: PlayerCharacter


func _ready() -> void:
	custom_minimum_size = PANEL_SIZE
	size = PANEL_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(player):
		return
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(Vector2.ZERO, Vector2(3, size.y)), player.color)
	draw_string(font, Vector2(6, 12), "P%d" % (player.player_index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, player.color)

	var hp := player.health
	var ratio := float(hp.current) / float(hp.max_health)
	var bar := Rect2(26, 4, 100, 9)
	draw_rect(bar, Color(0.25, 0.05, 0.05))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * ratio, bar.size.y)), Color(0.85, 0.15, 0.2))
	draw_string(font, bar.position + Vector2(3, 8), "%d/%d" % [hp.current, hp.max_health], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)

	_draw_cooldown(font, Rect2(26, 16, 48, 5), "SKL", 1.0 - player.skill_cooldown / PlayerCharacter.SKILL_COOLDOWN, Color(1.0, 0.6, 0.2))
	_draw_cooldown(font, Rect2(78, 16, 48, 5), "DGE", 1.0 - player.dodge_cooldown / PlayerCharacter.DODGE_COOLDOWN, Color(0.4, 0.7, 1.0))
	draw_string(font, Vector2(26, 31), "$%d" % player.gold, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("f2c94c"))


func _draw_cooldown(_font: Font, rect: Rect2, _label: String, ready_ratio: float, color: Color) -> void:
	draw_rect(rect, Color(0.1, 0.1, 0.12))
	var r := clampf(ready_ratio, 0.0, 1.0)
	draw_rect(Rect2(rect.position, Vector2(rect.size.x * r, rect.size.y)), color if r >= 1.0 else color.darkened(0.5))
