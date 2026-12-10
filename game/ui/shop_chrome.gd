class_name ShopChrome
extends RefCounted
## The shared chrome for the shop windows (the Green Room Concierge and The Lot's booths): a title
## band with the booth's accent, a segmented tab bar, a wallet strip of tiles, a fixed-height list,
## a detail box and a status line. Both windows build their rows the same way, so the whole shop
## estate reads as one system: same frame, same row shape, same wallet tiles.

const ACCENT := Color(0.5, 1.0, 0.65)
const GOLD := Term.AMBER
const DIM := Term.DIM


## The window frame: dark backdrop + Term panel + the title band. Returns the VBox to fill.
static func window(parent: CanvasLayer, title: String, accent: Color, width: float) -> VBoxContainer:
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.0, 0.02, 0.03, 0.82)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(backdrop)
	var panel := PanelContainer.new()
	panel.theme = Term.theme()
	panel.add_theme_stylebox_override("panel", Term.panel(8, 0.97))
	parent.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.custom_minimum_size.x = width
	panel.add_child(box)
	box.add_child(title_band(title, accent, width))
	panel.add_child(Term.scanlines())
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	return box


## The title band: a full-width slab in the accent with the title in ink.
static func title_band(title: String, accent: Color, width: float) -> Control:
	var band := PanelContainer.new()
	var s := Broadcast.box(accent.darkened(0.15), Vector4(8, 1, 8, 1))
	s.corner_radius_top_left = 2
	s.corner_radius_top_right = 2
	band.add_theme_stylebox_override("panel", s)
	band.custom_minimum_size = Vector2(width, 0)
	var t := Broadcast.label(title.to_upper(), 12, Color(0.02, 0.05, 0.06), &"head", HORIZONTAL_ALIGNMENT_CENTER)
	t.add_theme_constant_override("line_spacing", -4)
	t.clip_text = true
	band.add_child(t)
	return band


## A row of wallet tiles: one per (value, caption) pair; the value is big, the caption small.
static func wallet_tiles(pairs: Array) -> HBoxContainer:
	# Flow so the chips wrap instead of pushing the window taller than the 360 px viewport.
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	row.custom_minimum_size = Vector2(0, 16)
	for pair: Array in pairs:
		row.add_child(tile(str(pair[0]), str(pair[1])))
	return row


## One wallet tile: a compact chip ("$400 GOLD") that shares the strip's row.
static func tile(value: String, caption: String, accent: Color = GOLD) -> Button:
# The chip is one Button whose label IS the text: the Theme's button styleboxes draw the chip,
# so nothing inside can collapse or re-flow (the shop lives in a 640x360 viewport).
	var b := Button.new()
	b.text = "%s %s" % [value, caption.to_upper()]
	b.focus_mode = Control.FOCUS_NONE
	b.disabled = true
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.custom_minimum_size = Vector2(0, 16)
	b.add_theme_font_size_override("font_size", Term.size(8))
	b.add_theme_color_override("font_color", accent)
	b.add_theme_color_override("font_disabled_color", accent.darkened(0.15))
	var s := Broadcast.box(Color(accent, 0.1), Vector4(4, 0, 4, 0))
	s.border_color = accent
	s.border_width_bottom = 2
	s.set_corner_radius_all(2)
	b.add_theme_stylebox_override("normal", s)
	b.add_theme_stylebox_override("disabled", s)
	b.add_theme_stylebox_override("hover", s)
	b.add_theme_stylebox_override("focus", s)
	b.add_theme_stylebox_override("pressed", s)
	return b


## The segmented tab bar: one button per tab; the active one is filled with its accent.
## Returns {bar: HBoxContainer, buttons: Dictionary}.
static func tab_bar(labels: Dictionary, ids: Array, active: String, accent: Color, width: float) -> Dictionary:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 2)
	bar.add_theme_constant_override("margin_left", 0)
	bar.custom_minimum_size = Vector2(width, 16)
	var buttons := {}
	for id: String in ids:
		var b := make_tab_button(str(labels.get(id, id)).to_upper(), id == active, accent)
		bar.add_child(b)
		buttons[id] = b
	return {"bar": bar, "buttons": buttons}


## One tab button (also used to restyle the bar when the tab changes).
static func make_tab_button(text: String, on: bool, accent: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", Term.size(9))
	b.add_theme_stylebox_override("normal", _tab_style(accent if on else Term.MID.darkened(0.5), on))
	b.add_theme_stylebox_override("hover", _tab_style(accent.darkened(0.3), true))
	b.add_theme_stylebox_override("pressed", _tab_style(accent.darkened(0.1), true))
	b.add_theme_color_override("font_color", Term.tint(accent).lightened(0.3) if on else Term.MID)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	return b


static func tab_style(col: Color, active: bool) -> StyleBoxFlat:
	return _tab_style(col, active)


static func _tab_style(col: Color, active: bool) -> StyleBoxFlat:
	var s := Broadcast.box(Color(col, 0.16 if active else 0.05), Vector4(4, 2, 4, 2))
	s.border_color = col if active else Color(col, 0.4)
	s.border_width_bottom = 2 if active else 1
	s.set_corner_radius_all(2)
	return s


## The status line under the list: one clipped line (the window is only 360 px tall).
static func status_line(width: float) -> Label:
	var l := Broadcast.label("", 7, Color(1.0, 0.75, 0.4))
	l.clip_text = true
	l.custom_minimum_size = Vector2(width, 12)
	return l


## The hint line at the very bottom.
static func hint(text: String) -> Label:
	var l := Broadcast.label(text, 6, Term.DIM, &"body", HORIZONTAL_ALIGNMENT_CENTER)
	l.clip_text = true
	l.custom_minimum_size.y = 10
	return l


## A list box of fixed height that follows focus (the shop's one-window-no-resize rule).
static func list_box(width: float, height: float) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(width, height)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	sc.follow_focus = true
	return sc


## A shop row button: the name on the left, dimmed when unaffordable (price <= 0 hides the price).
static func row_button(name: String, price: int, color: Color, width: float, gold: int) -> Button:
	var b := Button.new()
	var affordable := price <= 0 or gold >= price
	b.add_theme_font_size_override("font_size", Term.size(9))
	b.add_theme_color_override("font_color", Term.tint(color) if affordable else Term.tint(color).darkened(0.5))
	var s := Term.inset(3.0)
	s.border_color = Color(Term.tint(color), 0.5) if affordable else Color(Term.MID, 0.2)
	s.border_width_left = 2
	b.add_theme_stylebox_override("normal", s)
	b.add_theme_stylebox_override("hover", _tab_style(color, true))
	b.add_theme_stylebox_override("focus", _tab_style(color, true))
	b.add_theme_stylebox_override("pressed", _tab_style(color, true))
	var lit := Term.tint(color).lightened(0.35) if affordable else Term.tint(color).darkened(0.2)
	b.add_theme_color_override("font_focus_color", lit)
	b.add_theme_color_override("font_hover_color", lit)
	b.add_theme_color_override("font_pressed_color", lit)
	b.add_theme_color_override("font_hover_pressed_color", lit)
	b.text = "%s  -  $%d" % [name, price] if price > 0 else name
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = true
	b.custom_minimum_size = Vector2(width, 15)
	return b

## A flat label that draws its own accent rule under the text (the wallet chip). The text is drawn
## by hand at the control's real size: a Label's own minimum width can collapse inside a flow row
## and clip the text away entirely.
class WalletLabel extends Label:
	var accent := Color.WHITE

	func _init() -> void:
		size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

	func _draw() -> void:
		draw_rect(Rect2(0, size.y - 2, size.x, 2), Color(accent, 0.6))
		var f: Font = get_theme_font("font", "Label")
		var fs: int = get_theme_font_size("font_size", "Label")
		draw_string(f, Vector2(0, size.y - (size.y - fs) * 0.5 - 1), text, HORIZONTAL_ALIGNMENT_CENTER,
			size.x, fs, get_theme_color("font_color", "Label"))
