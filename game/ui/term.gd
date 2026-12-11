class_name Term
## The "System Terminal" menu style (Matt's pick, 2026-12-06): the System AI's own console. Cyan CRT text in
## VT323 on near-black, thin rules with heavy corner brackets (TermBox), scanlines, amber headings and
## "> SYSTEM:" asides. Every menu (title, pause pages, shop, Lot booths, settings, controls) builds through these
## helpers; show-runner moments (run summary, level-up cards, rules tips) use Broadcast instead.
## Menus set `theme = Term.theme()` on their root, size fonts with Term.size(base) (VT323 runs small, so
## FONT_SCALE keeps the old layout sizes) and pass their colours through Term.tint().

const BG := Color(0.012, 0.031, 0.047)
const CYAN := Color(0.5, 0.965, 1.0)
const TEXT := Color(0.68, 0.93, 0.95)
const MID := Color(0.4, 0.76, 0.8)
const DIM := Color(0.25, 0.6, 0.64)
const AMBER := Color(1.0, 0.81, 0.29)
const GREEN := Color(0.49, 1.0, 0.66)
const RED := Color(1.0, 0.36, 0.42)
const MAGENTA := Color(1.0, 0.42, 0.9)
## VT323's capitals are ~70% the height of the old default font's at the same size.
const FONT_SCALE := 1.4
## Below this VT323 stops being legible at the 640x360 base resolution.
const MIN_SIZE := 10
const FONT_PATH := "res://assets/fonts/VT323-Regular.ttf"
const SCANLINE_SHADER := "shader_type canvas_item;\nuniform float strength = 0.22;\nvoid fragment() {\n\tCOLOR = vec4(0.0, 0.0, 0.0, mod(FRAGCOORD.y, 3.0) < 1.0 ? strength : 0.0);\n}\n"

static var _font: Font
static var _theme: Theme
static var _scan_material: ShaderMaterial


static func font() -> Font:
	if _font == null:
		_font = load(FONT_PATH) as Font if ResourceLoader.exists(FONT_PATH) else ThemeDB.fallback_font
	return _font


## A menu font size: the old layout size, scaled for VT323 and the player's text size setting.
static func size(base: int) -> int:
	return UiUtil.font_size(maxi(MIN_SIZE, roundi(base * FONT_SCALE)))


## Maps the old menu palette onto the terminal: whites and greys become cyan by brightness, gold becomes
## amber, real colours (rarity, gains, losses, org accents) stay.
static func tint(c: Color) -> Color:
	if c.s < 0.32:
		var v := c.v
		var out := CYAN if v >= 0.97 else TEXT if v >= 0.8 else MID if v >= 0.64 else DIM
		return Color(out, c.a)
	if c.h > 0.09 and c.h < 0.18 and c.s > 0.45 and c.v > 0.85:
		return Color(AMBER, c.a)
	return c


## The bracketed panel. `bg_alpha` 0 draws only the frame.
static func panel(margin: float = 6.0, bg_alpha: float = 0.95, brackets: bool = true) -> TermBox:
	var box := TermBox.new()
	box.bg = Color(BG, bg_alpha)
	if not brackets:
		box.bracket = Color(0, 0, 0, 0)
	box.set_content_margin_all(margin)
	return box


## A quiet sub-panel: dashed-looking dim rule, no brackets.
static func inset(margin: float = 4.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.02, 0.09, 0.11, 0.85)
	s.border_color = Color(CYAN, 0.22)
	s.set_border_width_all(1)
	s.set_content_margin_all(margin)
	return s


## Terminal button looks. solid: the focused row is a cyan bar with dark text (menus, lists); otherwise a cyan
## outline (grid cells whose text colour carries meaning, like item rarity).
static func style_button(b: Button, solid: bool = true, margin_left: float = 5.0) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0, 0, 0, 0)
	normal.set_content_margin_all(1)
	normal.content_margin_left = margin_left
	normal.content_margin_right = 4
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(CYAN, 0.14)
	var focus := normal.duplicate() as StyleBoxFlat
	if solid:
		focus.bg_color = CYAN
	else:
		focus.bg_color = Color(CYAN, 0.12)
		focus.border_color = CYAN
		focus.set_border_width_all(1)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("pressed", focus)
	b.add_theme_stylebox_override("focus", focus)
	b.add_theme_stylebox_override("disabled", normal)
	if solid:
		# A hovered button draws its hover colour even while focused, and menus grab focus on hover: cyan
		# text on the solid cyan focus box vanished (playtest 2026-12-10). Hover looks like the selection.
		b.add_theme_stylebox_override("hover", focus)
		b.add_theme_color_override("font_hover_color", BG)
		b.add_theme_color_override("font_focus_color", BG)
		b.add_theme_color_override("font_pressed_color", BG)
		b.add_theme_color_override("font_hover_pressed_color", BG)
	else:
		b.add_theme_stylebox_override("hover", hover)
		b.add_theme_color_override("font_hover_color", CYAN)
	b.add_theme_color_override("font_disabled_color", Color(DIM, 0.6))


## A scanline overlay for a menu's root (mouse-transparent, drawn on top).
static func scanlines() -> ColorRect:
	if _scan_material == null:
		var shader := Shader.new()
		shader.code = SCANLINE_SHADER
		_scan_material = ShaderMaterial.new()
		_scan_material.shader = shader
	var rect := ColorRect.new()
	rect.name = "Scanlines"
	rect.material = _scan_material
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.focus_mode = Control.FOCUS_NONE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	return rect


## The shared theme: VT323, cyan text with a faint glow, terminal buttons, bracketed panels, thin scrollbars.
static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = size(9)
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_shadow_color", "Label", Color(CYAN, 0.14))
	t.set_constant("shadow_offset_x", "Label", 0)
	t.set_constant("shadow_offset_y", "Label", 0)
	t.set_constant("shadow_outline_size", "Label", 2)
	t.set_constant("line_spacing", "Label", -1)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", CYAN)
	t.set_color("font_focus_color", "Button", BG)
	t.set_color("font_pressed_color", "Button", BG)
	t.set_color("font_disabled_color", "Button", Color(DIM, 0.6))
	var probe := Button.new()
	style_button(probe)
	for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		t.set_stylebox(state, "Button", probe.get_theme_stylebox(state))
	probe.free()
	t.set_stylebox("panel", "PanelContainer", panel())
	t.set_stylebox("panel", "Panel", panel())
	var rule := StyleBoxLine.new()
	rule.color = Color(CYAN, 0.25)
	rule.thickness = 1
	t.set_stylebox("separator", "HSeparator", rule)
	t.set_constant("separation", "HSeparator", 5)
	for bar: String in ["VScrollBar", "HScrollBar"]:
		var track := StyleBoxFlat.new()
		track.bg_color = Color(CYAN, 0.06)
		track.set_content_margin_all(1)
		var grab := StyleBoxFlat.new()
		grab.bg_color = Color(CYAN, 0.45)
		grab.set_content_margin_all(1)
		var grab_hi := grab.duplicate() as StyleBoxFlat
		grab_hi.bg_color = CYAN
		t.set_stylebox("scroll", bar, track)
		t.set_stylebox("grabber", bar, grab)
		t.set_stylebox("grabber_highlight", bar, grab_hi)
		t.set_stylebox("grabber_pressed", bar, grab_hi)
	var field := inset(2)
	t.set_stylebox("normal", "LineEdit", field)
	var field_focus := field.duplicate() as StyleBoxFlat
	field_focus.border_color = CYAN
	t.set_stylebox("focus", "LineEdit", field_focus)
	t.set_color("font_color", "LineEdit", CYAN)
	t.set_color("caret_color", "LineEdit", CYAN)
	_theme = t
	return t
