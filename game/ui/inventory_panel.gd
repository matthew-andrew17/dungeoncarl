class_name InventoryPanel
extends VBoxContainer
## Equipment and bag for one contestant: the worn slots on the left, the bag as a 4x3 grid on the
## right, and a detail box below with the selected item's stats, what wearing it would change, and
## the actions (Wear / Take off / Sell). Used by the pause menu's Inventory page and the Green Room
## shop's Sell tab. Hover or focus previews an item; click / A selects it and moves focus to its
## actions; B (gamepad) deselects and returns to the item. Double-click wears or takes off. The
## detail text scrolls inside a fixed box, so the layout never jumps as you move between items.
## Rebuilding only redraws this panel, so the page never scrolls. Hovering or focusing a quiver button
## shows what that ammo does; clicking it loads it.

const SLOT_WIDTH := 150.0
const CELL := Vector2(62, 30)
## Bag cells beside a side detail panel (the shop's Sell tab): shorter, so the whole panel fits the
## shop body without scrolling (a scrolling body jumps as the d-pad moves focus).
const SIDE_CELL := Vector2(62, 26)
const UPGRADE_HINT := "+ = better than what you wear (by rarity and depth)"
## Item pictures in bag cells.
const ICON := 16.0
const BAG_COLUMNS := 4
const DETAIL_HEIGHT := 64.0
const ACTION_HEIGHT := 14.0
const GOLD := Term.AMBER
const DIM := Term.DIM
const GAIN := Color(0.5, 1.0, 0.55)
const LOSS := Color(1.0, 0.45, 0.4)
## Detail text: small and tightly spaced so a whole item fits the box.
const DETAIL_LINE_SPACING := 0

## Fired after anything changes (gold, gear); the owner refreshes its own labels.
signal changed
## A line for the owner's status bar ("Sold for $12...").
signal status(text: String)

var player: PlayerCharacter
## Share of an item's value paid when selling here (the Concierge pays in full; the pause menu's
## remote buyback takes a cut).
var sell_rate := 1.0
var allow_equip := true
## Above zero: the detail pane sits beside a three-column bag at this width and the panel's full
## height (the shop's Sell tab), instead of a short strip under everything.
var side_width := 0.0
var side_height := 0.0
## {"kind": "bag"/"equip", "key": bag index or slot}; empty when nothing is selected.
var _selected := {}
var _preview := {}
var _detail: VBoxContainer
var _detail_scroll: ScrollContainer
var _action_row: HBoxContainer
var _selected_button: Button
## Set by a sale: after the rebuild, focus the selected (next) item, or the first slot if the bag is empty.
var _focus_after_rebuild := false


func setup(p_player: PlayerCharacter, p_sell_rate: float = 1.0, p_allow_equip: bool = true) -> InventoryPanel:
	player = p_player
	sell_rate = p_sell_rate
	allow_equip = p_allow_equip
	return self


func _ready() -> void:
	add_theme_constant_override("separation", 4)
	rebuild()


func rebuild() -> void:
	var owner_now := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var had_focus := owner_now != null and is_ancestor_of(owner_now)
	_selected_button = null
	UiUtil.clear(self)
	if not is_instance_valid(player):
		return
	_validate_selection()
	var b := player.build
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	add_child(row)

	var gear := VBoxContainer.new()
	gear.add_theme_constant_override("separation", 1)
	gear.custom_minimum_size.x = SLOT_WIDTH
	row.add_child(gear)
	gear.add_child(_text("EQUIPPED", 9, GOLD))
	var doll := PaperDoll.new().setup(player.look(), player.weapon_look())
	gear.add_child(doll)
	for slot: StringName in Item.SLOTS:
		var item := b.equipped(slot)
		var box := _slot_button("", item.color() if item else DIM, PaperDoll.BOX)
		box.tooltip_text = "%s: %s" % [Item.SLOT_LABELS[slot], item.name if item else "empty"]
		box.add_child(_icon(item, slot, PaperDoll.BOX))
		_wire(box, {"kind": "equip", "key": slot})
		doll.add_box(slot, box)

	var bag_box := VBoxContainer.new()
	bag_box.add_theme_constant_override("separation", 1)
	row.add_child(bag_box)
	bag_box.add_child(_text("BAG  %d/%d" % [b.bag.size(), CharacterBuild.BAG_SIZE], 9, GOLD))
	var grid := GridContainer.new()
	grid.columns = _bag_columns()
	grid.add_theme_constant_override("h_separation", 3)
	grid.add_theme_constant_override("v_separation", 3)
	bag_box.add_child(grid)
	for i in CharacterBuild.BAG_SIZE:
		if i >= b.bag.size():
			var empty := _slot_button("", DIM, _cell())
			empty.disabled = true
			empty.focus_mode = Control.FOCUS_NONE
			grid.add_child(empty)
			continue
		var item: Item = b.bag[i]
		var mark := "+ " if _is_upgrade(item) else ""
		var cell := _slot_button("%s%s\n%s" % [mark, _short(item.name), Item.SLOT_LABELS[item.slot]], item.color(), _cell())
		cell.add_theme_font_size_override("font_size", Term.size(7))
		cell.alignment = HORIZONTAL_ALIGNMENT_LEFT
		for state in [&"normal", &"hover", &"pressed", &"focus", &"disabled"]:
			var style := cell.get_theme_stylebox(state) as StyleBoxFlat
			if style:
				style.content_margin_left = ICON + 4
		cell.add_child(_icon(item, item.slot, Vector2(ICON + 4, _cell().y)))
		_wire(cell, {"kind": "bag", "key": i})
		grid.add_child(cell)
	if side_width <= 0.0:
		bag_box.add_child(_text(UPGRADE_HINT, 7, DIM))
	if player.uses_ammo() or not b.ammo.is_empty():
		bag_box.add_child(_quiver())

	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.01, 0.05, 0.07, 0.95)
	style.border_color = Color(Term.CYAN, 0.3)
	style.set_border_width_all(1)
	style.set_content_margin_all(4)
	panel.add_theme_stylebox_override("panel", style)
	if side_width > 0.0:
		panel.custom_minimum_size = Vector2(side_width, side_height)
		row.add_child(panel)
	else:
		add_child(panel)
	var detail_box := VBoxContainer.new()
	detail_box.add_theme_constant_override("separation", 2)
	panel.add_child(detail_box)
	_detail_scroll = ScrollContainer.new()
	_detail_scroll.custom_minimum_size = Vector2(0, maxf(DETAIL_HEIGHT, side_height - ACTION_HEIGHT - 12.0) if side_width > 0.0 else DETAIL_HEIGHT)
	_detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_detail_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	_detail_scroll.add_to_group(UiUtil.STICK_SCROLL_GROUP)
	detail_box.add_child(_detail_scroll)
	_detail = VBoxContainer.new()
	_detail.add_theme_constant_override("separation", 1)
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_scroll.add_child(_detail)
	_action_row = HBoxContainer.new()
	_action_row.add_theme_constant_override("separation", 4)
	_action_row.custom_minimum_size = Vector2(0, ACTION_HEIGHT)
	detail_box.add_child(_action_row)
	_show_detail()
	if _focus_after_rebuild:
		_focus_after_rebuild = false
		focus_first.call_deferred()
	elif had_focus and _selected_button:
		UiUtil.focus_later(_selected_button)


## Special ammo: one button per type (plus plain arrows); the gold one is loaded.
func _quiver() -> Control:
	var b := player.build
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 2)
	row.add_theme_constant_override("v_separation", 2)
	row.custom_minimum_size.x = CELL.x * _bag_columns() + 9
	row.add_child(_text("QUIVER [%s]" % Keybinds.short_label(&"ammo"), 7, GOLD))
	var choices: Array = [[&"", "Plain", Color(0.85, 0.8, 0.7)]]
	for def: AmmoDefinition in GameContent.ammo_list():
		if b.ammo_count(def.id) > 0:
			choices.append([def.id, "%s %d" % [def.display_name.get_slice(" ", 0), b.ammo_count(def.id)], def.color])
	for c: Array in choices:
		var button := _action_button(("> " if b.ammo_selected == c[0] else "") + str(c[1]))
		button.add_theme_color_override("font_color", c[2])
		button.add_theme_font_size_override("font_size", Term.size(7))
		button.custom_minimum_size = Vector2(0, 12)
		button.clip_text = false
		button.pressed.connect(func() -> void:
			b.select_ammo(c[0])
			EventBus.build_changed.emit(player)
			rebuild())
		button.mouse_entered.connect(_show_ammo.bind(c[0]))
		button.focus_entered.connect(_show_ammo.bind(c[0]))
		button.mouse_exited.connect(_show_detail)
		button.focus_exited.connect(_show_detail)
		row.add_child(button)
	return row


## Focus for keyboard / gamepad users arriving at the panel.
func focus_first() -> void:
	var target := _selected_button
	if target == null:
		for b in find_children("*", "Button", true, false):
			if (b as Button).focus_mode != Control.FOCUS_NONE:
				target = b
				break
	if target:
		target.grab_focus()


func selected_item() -> Item:
	return _item_for(_selected)


func _item_for(sel: Dictionary) -> Item:
	if sel.is_empty() or not is_instance_valid(player):
		return null
	var b := player.build
	if sel.kind == "equip":
		return b.equipped(sel.key)
	var i := int(sel.key)
	return b.bag[i] if i >= 0 and i < b.bag.size() else null


func _validate_selection() -> void:
	if _item_for(_selected) == null:
		_selected = {}
	if _item_for(_preview) == null:
		_preview = {}


func _wire(button: Button, sel: Dictionary) -> void:
	if sel == _selected:
		_selected_button = button
	button.set_meta(&"sel", sel)
	button.pressed.connect(func() -> void:
		_selected = sel
		_preview = {}
		_show_detail()
		_focus_first_action())
	button.focus_entered.connect(func() -> void:
		_preview = sel
		_show_detail())
	button.focus_exited.connect(func() -> void:
		if _preview == sel:
			_preview = {}
			_show_detail())
	button.mouse_entered.connect(func() -> void:
		_preview = sel
		_show_detail())
	button.mouse_exited.connect(func() -> void:
		if _preview == sel:
			_preview = {}
			_show_detail())
	button.gui_input.connect(func(event: InputEvent) -> void:
		var mouse := event as InputEventMouseButton
		if mouse and mouse.double_click and mouse.button_index == MOUSE_BUTTON_LEFT:
			_selected = sel
			if sel.kind == "bag":
				_wear()
			else:
				_take_off())


## Gamepad B with an item selected: drop the selection and return focus to that item. Uses _input
## because pad / key events only reach the focused control's gui_input, they don't bubble up.
func _input(event: InputEvent) -> void:
	var pad := event as InputEventJoypadButton
	if pad == null or not pad.pressed or pad.button_index != JOY_BUTTON_B or _selected.is_empty():
		return
	var focus := get_viewport().gui_get_focus_owner()
	if not is_visible_in_tree() or focus == null or not is_ancestor_of(focus):
		return
	get_viewport().set_input_as_handled()
	var cell := _button_for(_selected)
	_selected = {}
	_show_detail()
	if cell:
		cell.grab_focus()


func _button_for(sel: Dictionary) -> Button:
	for b in find_children("*", "Button", true, false):
		if b.has_meta(&"sel") and b.get_meta(&"sel") == sel:
			return b
	return null


func _focus_first_action() -> void:
	for child in _action_row.get_children():
		var b := child as Button
		if b and not b.disabled:
			b.grab_focus()
			return


func _show_detail() -> void:
	if not is_instance_valid(_detail):
		return
	UiUtil.clear(_detail)
	UiUtil.clear(_action_row)
	_detail_scroll.scroll_vertical = 0
	var sel := _preview if not _preview.is_empty() else _selected
	var item := _item_for(sel)
	if item == null:
		_detail.add_child(_worn_list())
		_detail.add_child(_wrapped("Click or A picks an item, B lets go, double-click wears or takes off. Right stick scrolls long descriptions.", 7, DIM))
		if side_width > 0.0:
			_detail.add_child(_wrapped(UPGRADE_HINT, 7, DIM))
		return
	var b := player.build
	_detail.add_child(detail_label(item.name, 8, item.color(), _detail_width()))
	var worn := b.equipped(item.slot)
	var header := "%s %s  -  item level %d" % [item.rarity_name(), Item.SLOT_LABELS[item.slot], item.item_level]
	if sel.kind == "equip":
		header += "  -  worn"
	if item.slot == &"weapon" and b.class_def().weapon_families.has(item.family):
		header += "  -  class weapon (+10% damage)"
	_detail.add_child(detail_label(header, 6, Color(0.75, 0.75, 0.85), _detail_width()))
	_detail.add_child(detail_label(", ".join(item.describe_lines()), 7, Color.WHITE, _detail_width()))
	if item.slot == &"weapon":
		_detail.add_child(weapon_line(player, item, _detail_width()))
	_detail.add_child(detail_label(item.flavor_text(b.class_def()), 6, Color(0.75, 0.75, 0.8), _detail_width()))
	if sel.kind == "bag":
		_detail.add_child(compare_row(item, worn))
	if sel == _selected:
		_actions(sel, item, _action_row)
	else:
		_action_row.add_child(detail_label("Click / A to select for Wear, Take off or Sell.", 7, DIM, _detail_width()))


## Everything worn, slot by slot, in rarity colours (the detail box with nothing picked).
func _worn_list() -> Control:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 0)
	for slot: StringName in Item.SLOTS:
		var item := player.build.equipped(slot)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 3)
		row.custom_minimum_size.x = _detail_width() / 2.0 - 12.0
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(_text(Item.SLOT_LABELS[slot] + ":", 7, DIM))
		var name_label := _text(item.name if item else "-", 7, item.color() if item else DIM)
		name_label.clip_text = true
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.custom_minimum_size.x = 1.0
		row.add_child(name_label)
		grid.add_child(row)
	return grid


## What a quiver entry does (hover / focus): name, rounds, effect and the System AI's description.
func _show_ammo(id: StringName) -> void:
	if not is_instance_valid(_detail):
		return
	UiUtil.clear(_detail)
	UiUtil.clear(_action_row)
	_detail_scroll.scroll_vertical = 0
	var b := player.build
	var loaded := b.ammo_selected == id
	var def := GameContent.ammo_def(id)
	if def == null:
		_detail.add_child(detail_label("Plain Arrows", 8, Color(0.85, 0.8, 0.7), _detail_width()))
		_detail.add_child(detail_label("Free and endless. No effect" + ("  -  loaded" if loaded else ""), 6, Color(0.75, 0.75, 0.85), _detail_width()))
		_detail.add_child(detail_label("\"Pointy end goes toward the problem. That's the whole manual.\"\n- The System AI, Training Department",
			6, Color(0.75, 0.75, 0.8), _detail_width()))
	else:
		_detail.add_child(detail_label(def.display_name, 8, def.color, _detail_width()))
		_detail.add_child(detail_label("Special ammo  -  %d in the quiver%s" % [b.ammo_count(id), "  -  loaded" if loaded else ""],
			6, Color(0.75, 0.75, 0.85), _detail_width()))
		_detail.add_child(detail_label(def.short_effect(), 7, Color.WHITE, _detail_width()))
		_detail.add_child(detail_label(def.description, 6, Color(0.75, 0.75, 0.8), _detail_width()))
	_action_row.add_child(_text("Already loaded. Fire away." if loaded else "Click / A loads it (or %s cycles)." % Keybinds.short_label(&"ammo"), 7, DIM))


func _detail_width() -> float:
	if side_width > 0.0:
		return side_width - 16.0
	return SLOT_WIDTH + CELL.x * BAG_COLUMNS + 3


func _cell() -> Vector2:
	return SIDE_CELL if side_width > 0.0 else CELL


func _bag_columns() -> int:
	return 3 if side_width > 0.0 else BAG_COLUMNS


## A weapon's numbers in your hands: damage per hit, DPS, and the DPS change against the worn
## weapon ("YOUR HITS 9 / 9 / 14   DPS 21  (+4 vs worn)").
static func weapon_line(who: PlayerCharacter, item: Item, width: float) -> Control:
	var r := who.weapon_report(item)
	var hits := PackedStringArray()
	for h: int in r.hits:
		hits.append(str(h))
	var text := "YOUR HITS %s %s   DPS %.0f" % [" / ".join(hits), String(r.type), float(r.dps)]
	var color := Term.AMBER
	var worn := who.build.equipped(&"weapon")
	if item != worn:
		var delta := float(r.dps) - float(who.basic_attack_report().dps)
		if absf(delta) >= 0.5:
			text += "  (%+.0f vs worn)" % delta
			color = GAIN if delta > 0.0 else LOSS
	return detail_label(text, 7, color, width)


## Wrapped, tightly spaced detail text of a fixed width (also used by the shop).
static func detail_label(text: String, font_size: int, color: Color, width: float) -> Label:
	var label := _text(text, font_size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = width
	label.add_theme_constant_override("line_spacing", DETAIL_LINE_SPACING)
	return label


## "vs Hard Hat: +5 armor -2 Agility", gains green and losses red (also used by the shop).
static func compare_row(item: Item, worn: Item) -> Control:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 6)
	row.add_child(_text("vs %s:" % (worn.name if worn else "empty slot"), 6, DIM))
	var diff := item.compare_to(worn)
	if diff.is_empty():
		row.add_child(_text("no change", 6, DIM))
	for m in diff:
		row.add_child(_text(ModifierText.describe(m), 6, GAIN if m.value > 0.0 else LOSS))
	return row


func _actions(sel: Dictionary, item: Item, row: HBoxContainer) -> void:
	if sel.kind == "bag":
		if allow_equip:
			var wear := _action_button("Wear")
			wear.pressed.connect(_wear)
			row.add_child(wear)
		var sell := _action_button("Sell $%d" % sale_price(item))
		sell.pressed.connect(_sell)
		row.add_child(sell)
	elif allow_equip:
		var off := _action_button("Take off")
		off.pressed.connect(_take_off)
		row.add_child(off)
	if sell_rate < 1.0 and sel.kind == "bag":
		row.add_child(_text("Remote buyback: %d%%. The Concierge pays full price." % roundi(sell_rate * 100.0), 7, DIM))


func sale_price(item: Item) -> int:
	return maxi(1, roundi(item.sell_value() * sell_rate))


func _wear() -> void:
	if _selected.get("kind") != "bag" or not allow_equip:
		return
	var i := int(_selected.key)
	var item := _item_for(_selected)
	if item and player.build.equip_from_bag(i):
		player.refresh_build()
		_selected = {"kind": "equip", "key": item.slot}
		status.emit("Wearing %s." % item.name)
		_after_change()


func _take_off() -> void:
	if _selected.get("kind") != "equip" or not allow_equip:
		return
	var item := _item_for(_selected)
	if item == null:
		return
	if player.build.unequip(_selected.key):
		player.refresh_build()
		_selected = {"kind": "bag", "key": player.build.bag.size() - 1}
		status.emit("Took off %s." % item.name)
	else:
		status.emit("Bag full. Sell something; I take a cut.")
	_after_change()


func _sell() -> void:
	if _selected.get("kind") != "bag":
		return
	var item := _item_for(_selected)
	if item == null:
		return
	var price := sale_price(item)
	var index := int(_selected.key)
	player.build.sell_from_bag(index)
	player.gold += price
	status.emit("Sold %s for $%d. A steal. For me." % [item.name, price])
	# The next item moves into this cell: select it, so selling down the bag is A, Sell, A, Sell.
	var bag := player.build.bag
	_selected = {"kind": "bag", "key": mini(index, bag.size() - 1)} if not bag.is_empty() else {}
	_focus_after_rebuild = true
	_after_change()


func _after_change() -> void:
	_preview = {}
	# Deferred: the pressed button is being freed by the rebuild.
	rebuild.call_deferred()
	changed.emit()


func _is_upgrade(item: Item) -> bool:
	var worn := player.build.equipped(item.slot)
	return worn == null or item.score() > worn.score()


func _short(text: String) -> String:
	return text if text.length() <= 10 else text.substr(0, 9) + "."


## An item picture filling a box (inset), ignoring the mouse so the button underneath gets it.
static func _icon(item: Item, slot: StringName, box: Vector2) -> ItemIcon:
	var icon := ItemIcon.new().setup(item, slot)
	var side := minf(box.x, box.y) - 6.0
	icon.position = Vector2((box.x - side) * 0.5, (box.y - side) * 0.5)
	icon.size = Vector2(side, side)
	return icon


static func _slot_button(label: String, color: Color, min_size: Vector2) -> Button:
	var b := Button.new()
	b.text = label
	b.clip_text = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = min_size
	color = Term.tint(color)
	b.add_theme_font_size_override("font_size", Term.size(8))
	b.add_theme_color_override("font_color", color)
	b.add_theme_color_override("font_hover_color", color.lightened(0.3))
	b.add_theme_color_override("font_focus_color", color.lightened(0.3))
	b.add_theme_color_override("font_disabled_color", DIM)
	b.focus_mode = Control.FOCUS_ALL
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.02, 0.08, 0.1, 0.9)
	normal.border_color = Color(color, 0.35)
	normal.set_border_width_all(1)
	normal.set_content_margin_all(2)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(Term.CYAN, 0.12)
	var focus := hover.duplicate() as StyleBoxFlat
	focus.border_color = Term.CYAN
	var empty := normal.duplicate() as StyleBoxFlat
	empty.bg_color = Color(0.01, 0.04, 0.05, 0.8)
	empty.border_color = Color(Term.CYAN, 0.1)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", focus)
	b.add_theme_stylebox_override("focus", focus)
	b.add_theme_stylebox_override("disabled", empty)
	return b


static func _action_button(label: String) -> Button:
	var b := _slot_button(label, Color.WHITE, Vector2(60, 13))
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	return b


static func _text(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", Term.size(font_size))
	label.add_theme_color_override("font_color", Term.tint(color))
	return label


func _wrapped(text: String, font_size: int, color: Color) -> Label:
	var label := _text(text, font_size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# The detail column's width, not the bag's: in the shop's narrower Sell tab the wider hint stretched
	# the window whenever the mouse left an item for its description (playtest 2026-12-10).
	label.custom_minimum_size.x = _detail_width()
	return label
