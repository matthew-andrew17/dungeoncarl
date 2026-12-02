class_name PlayerPanel
extends Control
## One player's HUD panel: HP, level + XP, skill/dodge cooldowns, gold, potions, Sponsor Bailouts.
## One per player (co-op ready).

const PANEL_SIZE := Vector2(132, 44)
const LEVEL_FLASH := 1.2

var player: PlayerCharacter
var _flash := 0.0


func _ready() -> void:
	custom_minimum_size = PANEL_SIZE
	size = PANEL_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	EventBus.player_leveled.connect(func(p: Node, _level: int) -> void:
		if p == player:
			_flash = LEVEL_FLASH)


func _process(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta)
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(player):
		return
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.5))
	if _flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.4, 1.0, 0.7, 0.35 * _flash / LEVEL_FLASH))
	draw_rect(Rect2(Vector2.ZERO, Vector2(3, size.y)), player.color)
	draw_string(font, Vector2(6, 12), "P%d" % (player.player_index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, player.color)
	draw_string(font, Vector2(6, 23), "L%d" % player.experience.level, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.55, 1.0, 0.75))

	var hp := player.health
	var ratio := float(hp.current) / float(hp.max_health)
	var bar := Rect2(26, 4, 100, 9)
	draw_rect(bar, Color(0.25, 0.05, 0.05))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * ratio, bar.size.y)), Color(0.85, 0.15, 0.2))
	var hp_text := "%d/%d" % [hp.current, hp.max_health] if player.is_alive() else ("DOWN" if player.can_respawn() else "OUT")
	draw_string(font, bar.position + Vector2(3, 8), hp_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)

	var xp_bar := Rect2(26, 15, 100, 3)
	draw_rect(xp_bar, Color(0.05, 0.15, 0.1))
	draw_rect(Rect2(xp_bar.position, Vector2(xp_bar.size.x * player.experience.progress(), xp_bar.size.y)), Color(0.35, 0.95, 0.65))

	_draw_cooldown(Rect2(26, 21, 48, 5), 1.0 - player.skill_cooldown / PlayerCharacter.SKILL_COOLDOWN, Color(1.0, 0.6, 0.2))
	_draw_cooldown(Rect2(78, 21, 48, 5), 1.0 - player.dodge_cooldown / PlayerCharacter.DODGE_COOLDOWN, Color(0.4, 0.7, 1.0))
	draw_string(font, Vector2(26, 38), "$%d" % player.gold, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("f2c94c"))
	draw_string(font, Vector2(62, 38), "POT %d" % player.potions, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1.0, 0.5, 0.55))
	if player.bailouts >= 0:
		draw_string(font, Vector2(96, 38), "BAIL %d" % player.bailouts, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.75, 0.85, 1.0))
	if player.safe:
		draw_string(font, Vector2(6, 38), "SAFE", HORIZONTAL_ALIGNMENT_LEFT, -1, 6, Color(0.5, 1.0, 0.65))


func _draw_cooldown(rect: Rect2, ready_ratio: float, color: Color) -> void:
	draw_rect(rect, Color(0.1, 0.1, 0.12))
	var r := clampf(ready_ratio, 0.0, 1.0)
	draw_rect(Rect2(rect.position, Vector2(rect.size.x * r, rect.size.y)), color if r >= 1.0 else color.darkened(0.5))
