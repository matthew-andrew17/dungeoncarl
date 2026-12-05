class_name CardPicker
extends CanvasLayer
## A row of cards to pick one from: level-up offers and the Casting Call's classes. Single player:
## the game pauses while it's open, or with `slow_time` (level-ups) runs at SLOW_TIME_SCALE so the
## fight stays visible. Co-op: the game keeps running. The picking contestant's gameplay buttons are
## always locked (PlayerInput.menu_lock).
## Keyboard: 1-4 or A/D/arrows + E/Enter/Space; mouse: click a card; gamepad: D-pad + A.
## Esc/B closes when `closable` (level-up picks stay banked).

const CARD_SIZE := Vector2(118, 132)
const GOLD := Color(1.0, 0.85, 0.3)
const SLOW_TIME_SCALE := 0.15

var player: PlayerCharacter
var title: String = ""
var subtitle: String = ""
## Card dictionaries: {title, text, color}.
var cards: Array = []
## Called with the chosen index; returns true if the pick was taken.
var on_choose: Callable
## Called after a successful pick; returns the next cards ([] closes the picker).
var next_cards: Callable
## Optional: returns the subtitle again after each pick (e.g. points left).
var subtitle_fn: Callable
var closable: bool = true
## Single player: slow the game down instead of pausing it.
var slow_time: bool = false
var _index := 0
var _paused_tree := false
var _slowed := false
var _row: HBoxContainer
var _title_label: Label
var _sub_label: Label
var _hint_label: Label
var _panels: Array[PanelContainer] = []


func setup(p_player: PlayerCharacter, p_title: String, p_subtitle: String, p_cards: Array, p_on_choose: Callable,
		p_closable: bool = true, p_next_cards: Callable = Callable()) -> CardPicker:
	player = p_player
	title = p_title
	subtitle = p_subtitle
	cards = p_cards
	on_choose = p_on_choose
	closable = p_closable
	next_cards = p_next_cards
	return self


func _ready() -> void:
	layer = 31
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("modal_prompt")
	add_to_group("card_pickers")
	if PlayerRegistry.count() <= 1:
		if slow_time:
			_slowed = true
			GameFeel.set_slow_motion(SLOW_TIME_SCALE)
		else:
			_paused_tree = true
			get_tree().paused = true
	if is_instance_valid(player) and player.input:
		player.input.menu_lock = true

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	add_child(root)
	_title_label = _label(title, 16, GOLD)
	root.add_child(_title_label)
	_sub_label = _label(subtitle, 8, Color(0.8, 0.85, 0.95))
	_sub_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub_label.custom_minimum_size = Vector2(4 * (CARD_SIZE.x + 6), 0)
	root.add_child(_sub_label)
	_sub_label.custom_minimum_size.x = maxf(_sub_label.custom_minimum_size.x, cards.size() * (CARD_SIZE.x + 6))
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 6)
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(_row)
	_hint_label = _label("", 7, Color(0.6, 0.6, 0.65))
	root.add_child(_hint_label)
	root.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	root.grow_horizontal = Control.GROW_DIRECTION_BOTH
	root.grow_vertical = Control.GROW_DIRECTION_BOTH
	_build_cards()


func _build_cards() -> void:
	for p in _panels:
		p.queue_free()
	_panels.clear()
	_index = clampi(_index, 0, maxi(0, cards.size() - 1))
	var hint := "1-%d / A-D: pick   E/Enter: choose   (pad: D-pad, A)" + ("   Esc / B: later" if closable else "")
	_hint_label.text = hint % maxi(1, cards.size())
	for i in cards.size():
		var card: Dictionary = cards[i]
		var panel := PanelContainer.new()
		panel.custom_minimum_size = CARD_SIZE
		panel.mouse_filter = Control.MOUSE_FILTER_STOP
		panel.gui_input.connect(_on_card_input.bind(i))
		panel.mouse_entered.connect(func() -> void:
			_index = i
			_refresh_highlight())
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 3)
		panel.add_child(box)
		var head := _label("%d. %s" % [i + 1, card.get("title", "?")], 9, card.get("color", Color.WHITE))
		head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		head.custom_minimum_size = Vector2(CARD_SIZE.x - 12, 0)
		box.add_child(head)
		var body := _label(str(card.get("text", "")), 7, Color(0.85, 0.85, 0.9))
		body.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.custom_minimum_size = Vector2(CARD_SIZE.x - 12, 0)
		box.add_child(body)
		_row.add_child(panel)
		_panels.append(panel)
	_refresh_highlight()


func _refresh_highlight() -> void:
	for i in _panels.size():
		var style := StyleBoxFlat.new()
		var col: Color = cards[i].get("color", Color.WHITE)
		style.bg_color = Color(0.06, 0.05, 0.1, 0.95) if i != _index else Color(0.14, 0.12, 0.2, 0.97)
		style.border_color = col if i == _index else col.darkened(0.55)
		style.set_border_width_all(2 if i == _index else 1)
		style.set_content_margin_all(6)
		_panels[i].add_theme_stylebox_override("panel", style)


func _on_card_input(event: InputEvent, index: int) -> void:
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		_choose(index)


func _accepts(event: InputEvent) -> bool:
	if not is_instance_valid(player) or player.input == null:
		return true
	match player.input.source:
		PlayerInput.Source.KEYBOARD_MOUSE:
			return event is InputEventKey or event is InputEventMouse
		PlayerInput.Source.GAMEPAD:
			return event is InputEventJoypadButton and event.device == player.input.device
		PlayerInput.Source.BOT:
			return false
	return true


func _unhandled_input(event: InputEvent) -> void:
	if not _accepts(event):
		return
	var key := event as InputEventKey
	var pad := event as InputEventJoypadButton
	var action := ""
	if key and key.pressed and not key.echo:
		match key.keycode:
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
				var i := key.keycode - KEY_1
				if i < cards.size():
					get_viewport().set_input_as_handled()
					_choose(i)
				return
			KEY_A, KEY_LEFT: action = "left"
			KEY_D, KEY_RIGHT: action = "right"
			KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: action = "choose"
			KEY_ESCAPE, KEY_L, KEY_TAB: action = "close"
	elif pad and pad.pressed:
		match pad.button_index:
			JOY_BUTTON_DPAD_LEFT: action = "left"
			JOY_BUTTON_DPAD_RIGHT: action = "right"
			JOY_BUTTON_A: action = "choose"
			JOY_BUTTON_B: action = "close"
	if action == "":
		return
	get_viewport().set_input_as_handled()
	match action:
		"left":
			_index = wrapi(_index - 1, 0, maxi(1, cards.size()))
			_refresh_highlight()
		"right":
			_index = wrapi(_index + 1, 0, maxi(1, cards.size()))
			_refresh_highlight()
		"choose":
			_choose(_index)
		"close":
			if closable:
				close()


func _choose(index: int) -> void:
	if index < 0 or index >= cards.size() or not on_choose.call(index):
		return
	cards = next_cards.call() if next_cards.is_valid() else []
	if cards.is_empty():
		close()
		return
	if subtitle_fn.is_valid():
		_sub_label.text = subtitle_fn.call()
	_build_cards()


func close() -> void:
	if _paused_tree:
		get_tree().paused = false
	PlayerInput.block_mouse_until_release()
	queue_free()


## Also runs when a floor change or quit frees the picker without close().
func _exit_tree() -> void:
	if _slowed:
		_slowed = false
		GameFeel.set_slow_motion(1.0)
	if is_instance_valid(player) and player.input:
		player.input.menu_lock = false


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", UiUtil.font_size(font_size))
	label.add_theme_color_override("font_color", color)
	return label
