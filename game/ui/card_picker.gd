class_name CardPicker
extends CanvasLayer
## A row of cards to pick one from: level-up offers and the Casting Call's classes. Single player:
## the game pauses while it's open, or with `slow_time` (level-ups) runs at SLOW_TIME_SCALE so the
## fight stays visible. Co-op: the game keeps running. The picking contestant's gameplay buttons are
## always locked (PlayerInput.menu_lock).
## Keyboard: 1-4 or A/D/arrows + E/Enter/Space; mouse: click a card; gamepad: D-pad + A.
## Esc/B closes when `closable` (level-up picks stay banked).
## Optional extras (level-ups): reroll the hand (R, pad Y) and banish the highlighted card (X, pad X),
## also as buttons under the cards, while `extras_fn` returns their labels.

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
## Optional: reroll the whole hand / banish card i; each returns true if it happened, then the cards
## are re-read from next_cards.
var on_reroll: Callable
var on_banish: Callable
## Optional: {"reroll": label or "", "banish": label or ""}; an empty label hides that action.
var extras_fn: Callable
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
var _extras: HBoxContainer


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

	var shade := ColorRect.new()
	shade.color = Color(0.0, 0.01, 0.05, 0.55)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	add_child(root)
	# Broadcast Moments: a chyron over a row of sponsor cards.
	var head := Broadcast.chyron(title.to_upper(), "PICK ONE", Broadcast.ORANGE, 22)
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	_title_label = (head.get_child(0) as PanelContainer).get_child(0) as Label
	root.add_child(head)
	_sub_label = Broadcast.label(subtitle, 8, Color(0.86, 0.9, 1.0), &"body", HORIZONTAL_ALIGNMENT_CENTER)
	_sub_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub_label.custom_minimum_size = Vector2(4 * (CARD_SIZE.x + 6), 0)
	root.add_child(_sub_label)
	_sub_label.custom_minimum_size.x = maxf(_sub_label.custom_minimum_size.x, cards.size() * (CARD_SIZE.x + 6))
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 6)
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(_row)
	_extras = HBoxContainer.new()
	_extras.alignment = BoxContainer.ALIGNMENT_CENTER
	_extras.add_theme_constant_override("separation", 8)
	root.add_child(_extras)
	_hint_label = Broadcast.label("", 7, Broadcast.PALE, &"body", HORIZONTAL_ALIGNMENT_CENTER)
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
		box.add_theme_constant_override("separation", 0)
		panel.add_child(box)
		var color: Color = card.get("color", Color.WHITE)
		var banner := PanelContainer.new()
		var bs := Broadcast.box(color.darkened(0.35), Vector4(6, 0, 6, 0))
		bs.bg_color = Color(color.darkened(0.3), 0.9)
		bs.corner_radius_top_left = 3
		bs.corner_radius_top_right = 3
		banner.add_theme_stylebox_override("panel", bs)
		banner.custom_minimum_size.y = 34
		banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		banner.add_child(Broadcast.label(str(i + 1), 30, Color.WHITE, &"head", HORIZONTAL_ALIGNMENT_CENTER))
		box.add_child(banner)
		var tag := Broadcast.slab(str(card.get("title", "?")).to_upper(), 11, Color.WHITE, Broadcast.INK, -0.15, Vector4(6, 2, 10, 0))
		tag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var tag_label := tag.get_child(0) as Label
		tag_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tag_label.custom_minimum_size.x = CARD_SIZE.x - 30
		tag_label.add_theme_constant_override("line_spacing", -4)
		box.add_child(tag)
		var body := Broadcast.wrapped(str(card.get("text", "")), 7, Color(0.86, 0.9, 1.0), CARD_SIZE.x - 12)
		var pad := MarginContainer.new()
		for side: String in ["left", "right", "top"]:
			pad.add_theme_constant_override("margin_" + side, 6 if side != "top" else 4)
		pad.add_child(body)
		box.add_child(pad)
		_row.add_child(panel)
		_panels.append(panel)
	_build_extras()
	_refresh_highlight()


func _extra_labels() -> Dictionary:
	return extras_fn.call() if extras_fn.is_valid() else {}


## The reroll / banish buttons (mouse) under the cards; keys and pad buttons do the same.
func _build_extras() -> void:
	UiUtil.clear(_extras)
	var labels := _extra_labels()
	for action: String in ["reroll", "banish"]:
		var text := str(labels.get(action, ""))
		if text == "":
			continue
		var b := Button.new()
		b.text = text
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", UiUtil.font_size(7))
		b.pressed.connect(_extra.bind(action))
		_extras.add_child(b)


func _extra(action: String) -> void:
	var labels := _extra_labels()
	if str(labels.get(action, "")) == "":
		return
	var done: bool = on_reroll.call() if action == "reroll" else on_banish.call(_index)
	if not done:
		return
	cards = next_cards.call() if next_cards.is_valid() else cards
	if subtitle_fn.is_valid():
		_sub_label.text = subtitle_fn.call()
	_build_cards()


func _refresh_highlight() -> void:
	for i in _panels.size():
		var col: Color = cards[i].get("color", Color.WHITE)
		_panels[i].add_theme_stylebox_override("panel", Broadcast.card_style(col, i == _index))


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
			KEY_R: action = "reroll"
			KEY_X: action = "banish"
	elif pad and pad.pressed:
		match pad.button_index:
			JOY_BUTTON_DPAD_LEFT: action = "left"
			JOY_BUTTON_DPAD_RIGHT: action = "right"
			JOY_BUTTON_A: action = "choose"
			JOY_BUTTON_B: action = "close"
			JOY_BUTTON_Y: action = "reroll"
			JOY_BUTTON_X: action = "banish"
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
		"reroll", "banish":
			_extra(action)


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
