class_name ShopMenu
extends CanvasLayer
## Green Room shop: a modal list of ShopCatalog items for one contestant. Pauses the game (co-op
## shopping without a pause comes with M7). Keyboard: W/S or arrows to pick, E/Enter/Space to buy,
## Esc/Tab to leave. Gamepad: D-pad, A buys, B leaves.

const WIDTH := 330.0
const GREETINGS := [
	"Welcome to the Green Room. Buy something or leave; loitering is billed by the minute.",
	"Concierge online. Prices are final. So, statistically, are you.",
	"Ah, a customer. My condolences on your finances.",
]

## Returns "" on success or the reason a purchase failed (set by the run director).
var buy: Callable
## Price for an item at the current depth (set by the run director).
var price_of: Callable
var player: PlayerCharacter
var _index := 0
var _rows: Array[Label] = []
var _detail: Label
var _status: Label
var _gold: Label


func setup(p_player: PlayerCharacter, p_buy: Callable, p_price_of: Callable) -> ShopMenu:
	player = p_player
	buy = p_buy
	price_of = p_price_of
	return self


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("modal_prompt")
	get_tree().paused = true
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.08, 0.05, 0.93)
	style.border_color = Color(0.4, 1.0, 0.6)
	style.set_border_width_all(1)
	style.set_content_margin_all(8)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	panel.add_child(box)
	box.add_child(_label("GREEN ROOM CONCIERGE", 14, Color(0.5, 1.0, 0.65), HORIZONTAL_ALIGNMENT_CENTER))
	box.add_child(_wrapped(GREETINGS[Rng.stream(&"announcer").randi() % GREETINGS.size()], 8, Color(0.8, 0.9, 0.85)))
	_gold = _label("", 9, Color("f2c94c"))
	box.add_child(_gold)
	for item in ShopCatalog.ITEMS:
		var row := _label("", 9, Color.WHITE)
		box.add_child(row)
		_rows.append(row)
	_detail = _wrapped("", 8, Color(0.85, 0.85, 0.9))
	_detail.custom_minimum_size.y = 24
	box.add_child(_detail)
	_status = _wrapped("", 8, Color(1.0, 0.75, 0.4))
	box.add_child(_status)
	box.add_child(_label("W/S: pick   E/Enter: buy   Esc: leave   (pad: D-pad, A, B)", 7, Color(0.6, 0.65, 0.6), HORIZONTAL_ALIGNMENT_CENTER))
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_refresh()


func _refresh() -> void:
	if not is_instance_valid(player):
		return
	_gold.text = "Your gold: $%d   Potions: %d/%d   Mana: %d/%d   Bailouts: %d" % [player.gold, player.potions,
		int(ShopCatalog.find("potion").max), player.mana_potions, int(ShopCatalog.find("mana_potion").max),
		maxi(0, player.bailouts)]
	for i in _rows.size():
		var item: Dictionary = ShopCatalog.ITEMS[i]
		var price: int = price_of.call(item, player)
		var selected := i == _index
		_rows[i].text = "%s %s  -  $%d" % [">" if selected else " ", item.name, price]
		var affordable := player.gold >= price
		_rows[i].add_theme_color_override("font_color", (Color(1.0, 0.95, 0.6) if affordable else Color(0.9, 0.5, 0.45)) if selected
			else (Color.WHITE if affordable else Color(0.55, 0.5, 0.5)))
	_detail.text = String(ShopCatalog.ITEMS[_index].text)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	var pad := event as InputEventJoypadButton
	var action := ""
	if key and key.pressed and not key.echo:
		match key.keycode:
			KEY_W, KEY_UP: action = "up"
			KEY_S, KEY_DOWN: action = "down"
			KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: action = "buy"
			KEY_ESCAPE, KEY_TAB: action = "close"
	elif pad and pad.pressed:
		match pad.button_index:
			JOY_BUTTON_DPAD_UP: action = "up"
			JOY_BUTTON_DPAD_DOWN: action = "down"
			JOY_BUTTON_A: action = "buy"
			JOY_BUTTON_B, JOY_BUTTON_START: action = "close"
	if action == "":
		return
	get_viewport().set_input_as_handled()
	match action:
		"up":
			_index = wrapi(_index - 1, 0, _rows.size())
		"down":
			_index = wrapi(_index + 1, 0, _rows.size())
		"buy":
			var item: Dictionary = ShopCatalog.ITEMS[_index]
			var error: String = buy.call(player, String(item.id))
			_status.text = error if error != "" else "Purchased: %s. No refunds." % item.name
		"close":
			close()
			return
	_refresh()


func close() -> void:
	get_tree().paused = false
	queue_free()


func _label(text: String, font_size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = align
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _wrapped(text: String, font_size: int, color: Color) -> Label:
	var label := _label(text, font_size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(WIDTH, 0)
	return label
