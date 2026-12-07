class_name TipCard
extends CanvasLayer
## Draws Contestant Orientation tips (EventBus.tip_shown): one card at a time on the right edge,
## above menus, so a tip about the level-up picker or the Casting Call is readable while it's open.
## A System AI rule is a RULES UPDATE; the show-runner's is a PRODUCTION NOTE in the show's colour.
## Controls are named live from the bindings and refresh when the Prompts setting (or the last device
## used, on Auto) changes. The card waits, hidden, while the pause menu or a story item's document is up.

const WIDTH := 196.0
## Over a menu (picker, shop, Lot booth, summary) the card docks as a wide strip at the top centre,
## clear of the menu body.
const WIDE := 420.0
## Over the run summary: bottom left, narrower, clear of its chyron, hints and ticker.
const SUMMARY_WIDTH := 320.0
const SUMMARY_BOTTOM := 26.0
## Moments about the menu that just opened: their tip goes first, ahead of (and pausing) the rest.
const URGENT := ["casting_call", "season_over", "season_won"]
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
var _tag_style: StyleBoxFlat
var _title: Label
var _body: RichTextLabel
var _footer: Label
var _style: StyleBoxFlat
var _docked := false
var _slide: Tween
## A fixed spot (position and width) instead of the right edge (the title screen); zero = none.
var spot := Rect2()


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
	if not _urgent(tip):
		_queue.append(tip)
		if _tip.is_empty():
			_next()
		return
	# A tip about the menu on screen now goes first; whatever was showing comes back after it.
	var at := 0
	while at < _queue.size() and _urgent(_queue[at]):
		at += 1
	_queue.insert(at, tip)
	if not _tip.is_empty() and not _urgent(_tip):
		_queue.insert(at + 1, _tip)
		_tip = {}
	if _tip.is_empty():
		_next()


static func _urgent(tip: Dictionary) -> bool:
	var event := str(tip.get("event", ""))
	return URGENT.has(event) or event.begins_with("booth_")


func showing() -> Dictionary:
	return _tip


## The card is drawn right now (not waiting under a menu or a story document).
func on_screen() -> bool:
	return _panel.visible and not _tip.is_empty()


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
	_layout(_wants_dock())
	_panel.modulate.a = 0.0
	var home := _panel.position
	_panel.position += Vector2(0, -16) if _docked else Vector2(24, 0)
	_slide = _panel.create_tween().set_parallel()
	_slide.tween_property(_panel, "modulate:a", 1.0, 0.2)
	_slide.tween_property(_panel, "position", home, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	if _tip.is_empty():
		return
	# Wait, hidden, under the pause menu; over another menu only that menu's own tip shows.
	var waiting := _pause_menu_open() or (_modal_open() and not _urgent(_tip)) or _story_document_open()
	_panel.visible = not waiting
	if waiting:
		return
	if Keybinds.pad_prompts() != _pad:
		_pad = not _pad
		_fill()
		_shrink.call_deferred()
	if _wants_dock() != _docked:
		_layout(not _docked)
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


## A story item's document is up (StoryDocument): the card waits, hidden, until it fades, so the
## document can be read (playtest 2026-12-07: rules updates covered it).
func _story_document_open() -> bool:
	return get_tree().get_first_node_in_group("story_documents") != null


func _wants_dock() -> bool:
	return _modal_open()


func _modal_open() -> bool:
	return get_tree().get_first_node_in_group("modal_prompt") != null


## Right edge under the player panel in play; a wide strip at the top centre over a menu.
func _layout(docked: bool) -> void:
	_docked = docked
	# A menu opening mid slide-in (the run summary right after its tip): the slide would drag the
	# panel back to its old spot, so it stops and the card is fully shown where it now belongs.
	if _slide != null and _slide.is_valid():
		_slide.kill()
		_panel.modulate.a = 1.0
	var view := get_viewport().get_visible_rect().size
	var width := WIDE if docked else (spot.size.x if spot.size.x > 0.0 else WIDTH)
	if docked and _summary_open():
		width = SUMMARY_WIDTH
	_panel.custom_minimum_size.x = width
	for c: Control in [_title, _body, _footer]:
		c.custom_minimum_size.x = width - 13
	_footer.visible = not docked
	# Over a menu the text behind must not show through.
	_style.bg_color.a = 0.97 if docked else 0.9
	_panel.position = Vector2((view.x - width) * 0.5, 2.0) if docked else (spot.position if spot.size.x > 0.0 else Vector2(view.x - width - MARGIN, TOP))
	_shrink()
	_shrink.call_deferred()


## Fits the panel to its text (wrapped text only knows its height once laid out at the new width).
func _shrink() -> void:
	_panel.size = Vector2(_panel.custom_minimum_size.x, 0)
	# Over the run summary the top belongs to its chyron: the card sits bottom left, above the ticker.
	if _docked and _summary_open():
		var view := get_viewport().get_visible_rect().size
		_panel.position = Vector2(MARGIN + 8, view.y - SUMMARY_BOTTOM - _panel.get_combined_minimum_size().y)


func _summary_open() -> bool:
	return get_tree().get_first_node_in_group("run_summary") != null


func _fill() -> void:
	var showrunner := str(_tip.get("voice", "system")) == "showrunner"
	var org := GameContent.org(RunState.current.org_id if RunState.current else RunState.chosen_org)
	var accent := org.accent if showrunner and org else SYSTEM_COLOR
	_style.border_color = accent
	_tag_style.bg_color = accent
	_tag.text = ("PRODUCTION NOTE  -  %s" % org.showrunner_name.to_upper()) if showrunner and org else "RULES UPDATE  -  THE SYSTEM AI"
	_tag.add_theme_color_override("font_color", Broadcast.INK)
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
	# Broadcast Moments: a navy lower-third with a coloured label bar (RULES UPDATE / PRODUCTION NOTE).
	_style = Broadcast.box(Color(0.03, 0.05, 0.12, 0.92), Vector4(6, 0, 6, 4))
	_style.border_color = SYSTEM_COLOR
	_style.border_width_top = 2
	_style.shadow_color = Color(0, 0, 0, 0.45)
	_style.shadow_size = 3
	_panel.add_theme_stylebox_override("panel", _style)
	_panel.position = Vector2(640 - WIDTH - MARGIN, TOP)
	_panel.visible = false
	add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(box)
	var tag_box := PanelContainer.new()
	_tag_style = Broadcast.box(SYSTEM_COLOR, Vector4(4, 1, 4, 0))
	tag_box.add_theme_stylebox_override("panel", _tag_style)
	tag_box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tag_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tag = _label(9, Broadcast.INK, &"head")
	_tag.autowrap_mode = TextServer.AUTOWRAP_OFF
	_tag.custom_minimum_size = Vector2.ZERO
	tag_box.add_child(_tag)
	box.add_child(tag_box)
	_title = _label(13, Color.WHITE, &"head")
	box.add_child(_title)
	_body = RichTextLabel.new()
	_body.bbcode_enabled = true
	_body.fit_content = true
	_body.scroll_active = false
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size = Vector2(WIDTH - 13, 0)
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_theme_font_override("normal_font", Broadcast.font())
	_body.add_theme_font_size_override("normal_font_size", UiUtil.font_size(8))
	_body.add_theme_color_override("default_color", BODY_COLOR)
	_body.add_theme_constant_override("line_separation", -3)
	box.add_child(_body)
	_footer = _label(5, Broadcast.PALE)
	box.add_child(_footer)


func _label(font_size: int, color: Color, kind: StringName = &"body") -> Label:
	var label := Broadcast.label("", font_size, color, kind)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(WIDTH - 13, 0)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
