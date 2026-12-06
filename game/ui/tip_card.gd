class_name TipCard
extends CanvasLayer
## Draws Contestant Orientation tips (EventBus.tip_shown): one card at a time on the right edge,
## above menus, so a tip about the level-up picker or the Casting Call is readable while it's open.
## A System AI rule is a RULES UPDATE; the show-runner's is a PRODUCTION NOTE in the show's colour.
## Controls are named live from the bindings and refresh when the Prompts setting (or the last device
## used, on Auto) changes. The card waits, hidden, while the pause menu is up.

const WIDTH := 196.0
const TOP := PlayerPanel.PANEL_SIZE.y + 10.0
const MARGIN := 6.0
## Seconds on screen: a base plus reading time, clamped.
const MIN_TIME := 7.0
const MAX_TIME := 15.0
const CHARS_PER_SECOND := 20.0
const KEY_COLOR := Color(1.0, 0.85, 0.3)
const SYSTEM_COLOR := Color(0.55, 0.85, 1.0)
const BODY_COLOR := Color(0.9, 0.9, 0.95)

var _queue: Array[Dictionary] = []
var _tip: Dictionary = {}
var _left := 0.0
var _pad := false
var _panel: PanelContainer
var _tag: Label
var _title: Label
var _body: RichTextLabel
var _footer: Label
var _style: StyleBoxFlat


func _ready() -> void:
	layer = 45
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("tip_cards")
	_build()
	EventBus.tip_shown.connect(show_tip)


## The words for a {token}: a key or button in brackets, or the stick / mouse for {move} and {aim}.
static func control_label(token: String, pad: bool) -> String:
	match token:
		"move":
			if pad:
				return "Left stick"
			var keys := PackedStringArray()
			for action: StringName in [&"move_up", &"move_left", &"move_down", &"move_right"]:
				keys.append(Keybinds.prompt_label(action, false))
			return "[%s]" % "".join(keys) if keys.size() == 4 and "".join(keys).length() <= 8 else "[%s]" % "/".join(keys)
		"aim":
			return "Right stick" if pad else "The mouse"
	return "[%s]" % Keybinds.prompt_label(StringName(token), pad)


## A tip's text with its controls filled in (plain, for the Rulebook).
static func plain_text(text: String, pad: bool = Keybinds.pad_prompts()) -> String:
	return Orientation.format(text, func(token: String) -> String: return control_label(token, pad))


## Queues a tip (the tracker already decided it's new).
func show_tip(tip: Dictionary) -> void:
	for queued in _queue:
		if queued.get("id") == tip.get("id"):
			return
	if _tip.get("id", "") == tip.get("id", "-"):
		return
	_queue.append(tip)
	if _tip.is_empty():
		_next()


func showing() -> Dictionary:
	return _tip


func queued() -> int:
	return _queue.size()


func _next() -> void:
	_tip = _queue.pop_front() if not _queue.is_empty() else {}
	if _tip.is_empty():
		_panel.visible = false
		return
	_pad = Keybinds.pad_prompts()
	_fill()
	_left = clampf(MIN_TIME * 0.6 + str(_tip.get("text", "")).length() / CHARS_PER_SECOND, MIN_TIME, MAX_TIME)
	_panel.visible = true
	_panel.modulate.a = 0.0
	_panel.position.x = _home_x() + 24.0
	var tween := _panel.create_tween().set_parallel()
	tween.tween_property(_panel, "modulate:a", 1.0, 0.2)
	tween.tween_property(_panel, "position:x", _home_x(), 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	if _tip.is_empty():
		return
	var waiting := _pause_menu_open()
	_panel.visible = not waiting
	if waiting:
		return
	if Keybinds.pad_prompts() != _pad:
		_pad = not _pad
		_fill()
	_left -= delta
	if _left <= 0.0 and _panel.modulate.a >= 1.0:
		var tween := _panel.create_tween()
		tween.tween_property(_panel, "modulate:a", 0.0, 0.4)
		tween.tween_callback(_next)
		_left = 999.0


## The pause menu is the one paused screen that isn't a modal (shop, picker, Lot booth, summary).
func _pause_menu_open() -> bool:
	var tree := get_tree()
	return tree.paused and tree.get_first_node_in_group("modal_prompt") == null


func _home_x() -> float:
	return get_viewport().get_visible_rect().size.x - WIDTH - MARGIN


func _fill() -> void:
	var showrunner := str(_tip.get("voice", "system")) == "showrunner"
	var org := GameContent.org(RunState.current.org_id if RunState.current else RunState.chosen_org)
	var accent := org.accent if showrunner and org else SYSTEM_COLOR
	_style.border_color = accent
	_tag.text = ("PRODUCTION NOTE  -  %s" % org.showrunner_name.to_upper()) if showrunner and org else "RULES UPDATE  -  THE SYSTEM AI"
	_tag.add_theme_color_override("font_color", accent)
	_title.text = Orientation.format(str(_tip.get("title", "")), func(t: String) -> String: return control_label(t, _pad))
	var body := str(_tip.get("text", "")).replace("[", "[lb]")
	var key_hex := KEY_COLOR.to_html(false)
	_body.text = Orientation.format(body, func(t: String) -> String:
		return "[color=#%s]%s[/color]" % [key_hex, control_label(t, _pad).replace("[", "[lb]")])
	_footer.text = "Filed in your Notebook > Rulebook."


func _build() -> void:
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.custom_minimum_size = Vector2(WIDTH, 0)
	_style = StyleBoxFlat.new()
	_style.bg_color = Color(0.04, 0.035, 0.07, 0.9)
	_style.border_color = SYSTEM_COLOR
	_style.border_width_left = 3
	_style.border_width_top = 1
	_style.shadow_color = Color(0, 0, 0, 0.4)
	_style.shadow_size = 3
	_style.set_corner_radius_all(2)
	_style.content_margin_left = 7
	_style.content_margin_right = 6
	_style.content_margin_top = 4
	_style.content_margin_bottom = 4
	_panel.add_theme_stylebox_override("panel", _style)
	_panel.position = Vector2(640 - WIDTH - MARGIN, TOP)
	_panel.visible = false
	add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(box)
	_tag = _label(5, SYSTEM_COLOR)
	box.add_child(_tag)
	_title = _label(9, Color.WHITE)
	box.add_child(_title)
	_body = RichTextLabel.new()
	_body.bbcode_enabled = true
	_body.fit_content = true
	_body.scroll_active = false
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size = Vector2(WIDTH - 13, 0)
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_theme_font_size_override("normal_font_size", UiUtil.font_size(7))
	_body.add_theme_color_override("default_color", BODY_COLOR)
	_body.add_theme_constant_override("line_separation", -2)
	_body.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_body.add_theme_constant_override("outline_size", 2)
	box.add_child(_body)
	_footer = _label(5, Color(0.55, 0.55, 0.62))
	box.add_child(_footer)


func _label(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", UiUtil.font_size(font_size))
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("outline_size", 2)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(WIDTH - 13, 0)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
