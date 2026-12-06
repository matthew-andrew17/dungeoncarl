class_name Broadcast
## The "Broadcast Moments" style (Matt's pick, 2026-12-06) for the show-runners' beats: the run summary, the
## level-up / Casting Call cards and the on-screen tips. Network TV graphics: a LIVE bug, a big chyron with a
## slanted white tag, stat tiles, sponsor cards and a ticker bar. Menus stay System Terminal (Term): the
## System AI speaks in the console, the show speaks on air. Fonts: Bebas Neue (headlines) and Chakra Petch.

const RED := Color(0.88, 0.13, 0.18)
const ORANGE := Color(1.0, 0.54, 0.12)
const BLUE := Color(0.11, 0.37, 0.88)
const GREEN := Color(0.16, 0.7, 0.36)
const PINK := Color(1.0, 0.42, 0.9)
const NAVY := Color(0.03, 0.05, 0.12)
const INK := Color(0.06, 0.07, 0.12)
const PALE := Color(0.72, 0.78, 0.9)
const HEAD_PATH := "res://assets/fonts/BebasNeue-Regular.ttf"
const BODY_PATH := "res://assets/fonts/ChakraPetch-Regular.ttf"
const BOLD_PATH := "res://assets/fonts/ChakraPetch-Bold.ttf"

static var _fonts := {}


static func font(kind: StringName = &"body") -> Font:
	if not _fonts.has(kind):
		var path: String = {&"head": HEAD_PATH, &"bold": BOLD_PATH}.get(kind, BODY_PATH)
		_fonts[kind] = load(path) as Font if ResourceLoader.exists(path) else ThemeDB.fallback_font
	return _fonts[kind]


## A label in one of the broadcast fonts (head = Bebas Neue, body / bold = Chakra Petch).
static func label(text: String, size: int, color: Color, kind: StringName = &"body",
		align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.add_theme_font_override("font", font(kind))
	l.add_theme_font_size_override("font_size", UiUtil.font_size(size))
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("outline_size", 0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func wrapped(text: String, size: int, color: Color, width: float, kind: StringName = &"body") -> Label:
	var l := label(text, size, color, kind)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	return l


static func box(bg: Color, margin := Vector4(6, 2, 6, 1), skew := 0.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.skew = Vector2(skew, 0)
	s.content_margin_left = margin.x
	s.content_margin_top = margin.y
	s.content_margin_right = margin.z
	s.content_margin_bottom = margin.w
	return s


## A solid slab of colour with a headline in it (chyron pieces, LIVE bug, ticker label).
static func slab(text: String, size: int, bg: Color, fg: Color, skew := 0.0, margin := Vector4(6, 2, 6, 0)) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(bg, margin, skew))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(label(text, size, fg, &"head"))
	return p


## The big lower third: a coloured headline slab and a slanted white tag beside it.
static func chyron(headline: String, tag: String, color: Color, size: int = 34) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(slab(headline, size, color, Color.WHITE, 0.0, Vector4(10, 3, 10, 0)))
	if tag != "":
		var t := slab(tag, roundi(size * 0.45), Color.WHITE, INK, -0.25, Vector4(8, 0, 18, 0))
		t.size_flags_vertical = Control.SIZE_FILL
		var l := t.get_child(0) as Label
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.size_flags_vertical = Control.SIZE_EXPAND_FILL
		row.add_child(t)
	return row


## "● LIVE" plus an optional segment name.
static func live_bug(segment: String = "") -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(slab("●  LIVE", 12, RED, Color.WHITE))
	if segment != "":
		var seg := slab(segment, 12, NAVY, Color.WHITE)
		var s := seg.get_theme_stylebox("panel") as StyleBoxFlat
		s.border_color = RED
		s.set_border_width_all(1)
		s.border_width_left = 0
		row.add_child(seg)
	return row


## A full-width ticker bar: a coloured label box, then the running text.
static func ticker(tag: String, text: String, color: Color) -> PanelContainer:
	var bar := PanelContainer.new()
	var style := box(Color(0.04, 0.06, 0.14, 0.97), Vector4(0, 0, 6, 0))
	style.border_color = color
	style.border_width_top = 2
	bar.add_theme_stylebox_override("panel", style)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	bar.add_child(row)
	row.add_child(slab(tag, 13, color, INK, 0.0, Vector4(8, 3, 8, 0)))
	var l := label(text, 8, Color(0.88, 0.91, 1.0))
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(l)
	return bar


## A stat tile: a big number over a small caption, with an accent rule on top.
static func tile(value: String, caption: String, accent: Color = ORANGE, width: float = 70.0) -> PanelContainer:
	var p := PanelContainer.new()
	var s := box(Color(0.03, 0.05, 0.13, 0.9), Vector4(6, 3, 6, 4))
	s.border_color = accent
	s.border_width_top = 2
	p.add_theme_stylebox_override("panel", s)
	p.custom_minimum_size.x = width
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", -2)
	p.add_child(col)
	col.add_child(label(value, 22, Color.WHITE, &"head"))
	var cap := label(caption.to_upper(), 6, PALE)
	cap.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cap.custom_minimum_size.x = width - 12
	col.add_child(cap)
	return p


## A sponsor card's frame: navy, with an accent glow when it's the one picked.
static func card_style(accent: Color, selected: bool) -> StyleBoxFlat:
	var s := box(Color(0.05, 0.08, 0.2, 0.97) if selected else Color(0.04, 0.06, 0.15, 0.93), Vector4(0, 0, 0, 6))
	s.border_color = ORANGE if selected else Color(accent, 0.35)
	s.set_border_width_all(2 if selected else 1)
	s.shadow_color = Color(ORANGE, 0.35) if selected else Color(0, 0, 0, 0.5)
	s.shadow_size = 6 if selected else 3
	s.set_corner_radius_all(3)
	return s
