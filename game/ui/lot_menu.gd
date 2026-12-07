class_name LotMenu
extends CanvasLayer
## One window for every kiosk in The Lot (M5): a title, a blurb in the speaker's voice, a header line
## (Residuals, Fame), a list of rows in a fixed scrolling box, a fixed detail box for the focused row
## and a status line. The rows come from a provider so the window rebuilds after every purchase,
## keeping focus on the same row. Pauses the game.
## Rows: {text, detail, color?, blocker? ("" = can press), action?: Callable -> String status,
## step?: Callable(dir: int) -> String status (a "< value >" row: left / right cycle it)}, or a section
## heading {header: text, color?} (not selectable).
## Mouse, keyboard (W/S, A/D, Enter, Esc) and gamepad (D-pad, A, B / START leave).

signal changed

const WIDTH := 400.0
const LIST_HEIGHT := 150.0
const DETAIL_HEIGHT := 66.0
const ROW_WIDTH := WIDTH - 12.0
const DETAIL_WIDTH := ROW_WIDTH - 12.0
const GOLD := Term.AMBER

var title := ""
var blurb := ""
var accent := Color(0.5, 1.0, 0.65)
var rows_fn: Callable
var header_fn: Callable
var _rows: VBoxContainer
var _detail: VBoxContainer
var _header: Label
var _status: Label
var _stick_held := false
## The Lot's booths spend Residuals, so every purchase saves the profile; in-run menus (Guild Hall) don't.
var saves_profile := true


func setup(p_title: String, p_blurb: String, p_accent: Color, p_rows: Callable, p_header: Callable) -> LotMenu:
	title = p_title
	blurb = p_blurb
	accent = p_accent
	rows_fn = p_rows
	header_fn = p_header
	return self


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("modal_prompt")
	add_to_group("fullscreen_menu")
	get_tree().paused = true
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.0, 0.02, 0.03, 0.82)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var panel := PanelContainer.new()
	panel.theme = Term.theme()
	panel.add_theme_stylebox_override("panel", Term.panel(8, 0.97))
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	box.custom_minimum_size.x = WIDTH
	panel.add_child(box)
	box.add_child(_label(title, 14, accent, HORIZONTAL_ALIGNMENT_CENTER))
	var said := _label(blurb, 8, Color(0.82, 0.84, 0.92))
	said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	said.custom_minimum_size = Vector2(ROW_WIDTH, 0)
	box.add_child(said)
	_header = _label("", 9, GOLD)
	_header.clip_text = true
	_header.custom_minimum_size.x = ROW_WIDTH
	box.add_child(_header)
	var list := ScrollContainer.new()
	list.custom_minimum_size = Vector2(WIDTH, LIST_HEIGHT)
	list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	list.follow_focus = true
	box.add_child(list)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 2)
	list.add_child(_rows)
	var detail_scroll := ScrollContainer.new()
	detail_scroll.custom_minimum_size = Vector2(WIDTH, DETAIL_HEIGHT)
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	box.add_child(detail_scroll)
	_detail = VBoxContainer.new()
	detail_scroll.add_child(_detail)
	_status = _label("", 8, Color(1.0, 0.75, 0.4))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(ROW_WIDTH, 22)
	_status.max_lines_visible = 2
	box.add_child(_status)
	box.add_child(_label("Click, or W/S + Enter, A/D change < >   Esc: leave   (pad: D-pad, A, B leave)", 7, Color(0.6, 0.62, 0.68),
		HORIZONTAL_ALIGNMENT_CENTER))
	panel.add_child(Term.scanlines())
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	rebuild(0)


## Rebuilds the rows and focuses row `focus_index` (clamped).
func rebuild(focus_index: int = -1) -> void:
	_header.text = str(header_fn.call()) if header_fn.is_valid() else ""
	UiUtil.clear(_rows)
	var list: Array = rows_fn.call()
	for i in list.size():
		var row: Dictionary = list[i]
		if row.has("header"):
			var heading := _label(str(row.header), 8, row.get("color", accent))
			heading.custom_minimum_size = Vector2(ROW_WIDTH, 12)
			heading.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
			_rows.add_child(heading)
			continue
		var blocker := str(row.get("blocker", ""))
		var color: Color = row.get("color", Color.WHITE)
		var b := InventoryPanel._slot_button(str(row.get("text", "")), color if blocker == "" else color.darkened(0.45),
			Vector2(ROW_WIDTH, 13))
		b.add_theme_font_size_override("font_size", Term.size(9))
		b.set_meta(&"row", row)
		var detail := str(row.get("detail", ""))
		if blocker != "" and row.has("action"):
			detail = "%s\n%s" % [detail, blocker] if detail != "" else blocker
		b.focus_entered.connect(_set_detail.bind(detail))
		b.mouse_entered.connect(_set_detail.bind(detail))
		b.pressed.connect(_press.bind(i))
		_rows.add_child(b)
	if focus_index >= 0 and _rows.get_child_count() > 0:
		var target := _button_near(clampi(focus_index, 0, _rows.get_child_count() - 1))
		if target:
			UiUtil.focus_later(target)


## The selectable row at index, or the next one after it (headings are skipped), or the last before it.
func _button_near(index: int) -> Button:
	for i in range(index, _rows.get_child_count()):
		if _rows.get_child(i) is Button:
			return _rows.get_child(i) as Button
	for i in range(index - 1, -1, -1):
		if _rows.get_child(i) is Button:
			return _rows.get_child(i) as Button
	return null


func _press(index: int) -> void:
	if index >= _rows.get_child_count() or not _rows.get_child(index) is Button:
		return
	var row: Dictionary = (_rows.get_child(index) as Button).get_meta(&"row")
	var action: Callable = row.get("action", Callable())
	if not action.is_valid():
		return
	var blocker := str(row.get("blocker", ""))
	if blocker != "":
		_status.text = blocker
		return
	var said := str(action.call())
	if not is_inside_tree():
		return
	_status.text = said
	if saves_profile and Profile.active:
		Profile.active.save()
	changed.emit()
	rebuild.call_deferred(index)


func press_row(text_prefix: String) -> bool:
	for i in _rows.get_child_count():
		var b := _rows.get_child(i) as Button
		if b and b.text.begins_with(text_prefix):
			_press(i)
			return true
	return false


func status_text() -> String:
	return _status.text


func row_texts() -> PackedStringArray:
	var out := PackedStringArray()
	for b in _rows.get_children():
		out.append(b.get("text"))
	return out


func _set_detail(text: String) -> void:
	UiUtil.clear(_detail)
	if text != "":
		_detail.add_child(InventoryPanel.detail_label(text, 7, Color(0.85, 0.85, 0.9), DETAIL_WIDTH))


## Left / right on a row with a `step` (Show, Species) cycles it. Runs in _input because the GUI's own
## focus navigation would otherwise eat ui_left / ui_right and jump to some other row.
func _input(event: InputEvent) -> void:
	var focus := get_viewport().gui_get_focus_owner()
	if focus == null or focus.get_parent() != _rows:
		return
	var dir := 0
	var key := event as InputEventKey
	var pad := event as InputEventJoypadButton
	var motion := event as InputEventJoypadMotion
	if key and key.pressed:
		dir = {KEY_A: -1, KEY_LEFT: -1, KEY_D: 1, KEY_RIGHT: 1}.get(key.keycode, 0)
	elif pad and pad.pressed:
		dir = {JOY_BUTTON_DPAD_LEFT: -1, JOY_BUTTON_DPAD_RIGHT: 1}.get(pad.button_index, 0)
	elif motion and motion.axis == JOY_AXIS_LEFT_X:
		# The list is vertical, so the stick's x axis is ours: one step per push past the threshold.
		get_viewport().set_input_as_handled()
		var held := absf(motion.axis_value) > 0.6
		if held and not _stick_held:
			dir = 1 if motion.axis_value > 0.0 else -1
		_stick_held = held
	if dir == 0:
		return
	get_viewport().set_input_as_handled()
	step_row(focus.get_index(), dir)


## Cycles row `index` by `dir` (-1 / +1) when it has a `step` callable; false otherwise.
func step_row(index: int, dir: int) -> bool:
	if index < 0 or index >= _rows.get_child_count() or not _rows.get_child(index) is Button:
		return false
	var row: Dictionary = (_rows.get_child(index) as Button).get_meta(&"row")
	var step: Callable = row.get("step", Callable())
	if not step.is_valid():
		return false
	_status.text = str(step.call(dir))
	changed.emit()
	rebuild.call_deferred(index)
	return true


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	var pad := event as InputEventJoypadButton
	var action := ""
	if key and key.pressed and not key.echo:
		match key.keycode:
			KEY_W: action = "up"
			KEY_S: action = "down"
			KEY_ESCAPE, KEY_TAB: action = "close"
	elif pad and pad.pressed:
		match pad.button_index:
			JOY_BUTTON_B, JOY_BUTTON_START: action = "close"
	if action == "":
		return
	get_viewport().set_input_as_handled()
	var focus := get_viewport().gui_get_focus_owner()
	match action:
		"up":
			if focus and focus.find_prev_valid_focus():
				focus.find_prev_valid_focus().grab_focus()
		"down":
			if focus and focus.find_next_valid_focus():
				focus.find_next_valid_focus().grab_focus()
		"close":
			close()


func close() -> void:
	PlayerInput.block_mouse_until_release()
	get_tree().paused = false
	queue_free()


func _label(text: String, font_size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = align
	label.add_theme_font_size_override("font_size", Term.size(font_size))
	label.add_theme_color_override("font_color", Term.tint(color))
	return label
