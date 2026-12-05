class_name TargetFrame
extends Control
## Top-centre panel for the focused enemy: the one under the mouse, else the one a player hit last.
## Shows name, health and whether it has noticed anyone (unaware = ambush bonus). Also tells
## EnemyStatus which enemy should show its floating name.

const SIZE := Vector2(200, 24)
const LAST_HIT_MEMORY := 5.0
const HOVER_RADIUS := 14.0

var _last_hit: EnemyBase = null
var _last_hit_time := -100.0
var _time := 0.0
var _focus: EnemyBase = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = SIZE
	size = SIZE
	EventBus.damage_dealt.connect(func(target: Node, _r: DamageResult, source: Node) -> void:
		if target is EnemyBase and source is PlayerCharacter:
			_last_hit = target
			_last_hit_time = _time)


func _process(delta: float) -> void:
	_time += delta
	_focus = _pick_focus()
	EnemyStatus.focused_id = _focus.get_instance_id() if _focus else 0
	queue_redraw()


func _pick_focus() -> EnemyBase:
	var mouse := get_viewport().get_canvas_transform().affine_inverse() * get_viewport().get_mouse_position()
	var best: EnemyBase = null
	var best_d := HOVER_RADIUS
	for node in get_tree().get_nodes_in_group("enemies"):
		var e := node as EnemyBase
		if e == null or e.fog_visibility < 0.5:
			continue
		var d := mouse.distance_to(e.global_position + Vector2(0, -e.body_radius))
		if d < best_d:
			best_d = d
			best = e
	if best:
		return best
	if is_instance_valid(_last_hit) and _last_hit.is_alive() and _last_hit.fog_visibility >= 0.5 \
			and _time - _last_hit_time <= LAST_HIT_MEMORY:
		return _last_hit
	return null


func _draw() -> void:
	if _focus == null or not is_instance_valid(_focus):
		return
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.05, 0.04, 0.08, 0.8))
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.95, 0.3, 0.25, 0.8), false, 1.0)
	var def := _focus.definition
	var name_x := 5.0
	if _focus.level > 0:
		var lv := "LV %d" % _focus.level
		draw_string(font, Vector2(name_x, 10), lv, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, EnemyLevel.tag_color(_focus.level_gap))
		name_x += font.get_string_size(lv + "  ", HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	var tag := "HUNTING" if _focus.is_aware() else "UNAWARE - AMBUSH x%.1f" % StealthRules.ambush(PlayerCharacter.AMBUSH_MULTIPLIER, true)
	var tag_color := Color(1.0, 0.4, 0.35) if _focus.is_aware() else Color(1.0, 0.85, 0.3)
	var tag_w := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x
	draw_string(font, Vector2(SIZE.x - tag_w - 5, 10), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, tag_color)
	# Long names shrink, then get cut short, so they never run into the status tag.
	var fit := UiUtil.fit_text(font, def.display_name.to_upper(), SIZE.x - tag_w - 12.0 - name_x, 8, 6)
	draw_string(font, Vector2(name_x, 10), fit.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fit.size, Color(1.0, 0.85, 0.75))
	var hp := _focus.health
	var bar := Rect2(5, 14, SIZE.x - 10, 6)
	draw_rect(bar, Color(0.25, 0.06, 0.06))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * float(hp.current) / hp.max_health, bar.size.y)), Color(0.9, 0.22, 0.18))
	draw_string(font, bar.position + Vector2(2, 6), "%d/%d" % [hp.current, hp.max_health], HORIZONTAL_ALIGNMENT_LEFT, -1, 6, Color.WHITE)
