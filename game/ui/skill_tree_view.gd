class_name SkillTreeView
extends Control
## The Field Guide's graphical skill tree for one group (a class, or the general skills): square skill
## icons on tiers (the kit on top, then what each skill unlocks underneath), connector lines, a rank
## badge and pips, and a short name under each icon. Icons are drawn from the skill's delivery
## (programmer art until M6). Each node is a transparent, focusable button, so pad and mouse both
## work; focusing or hovering one emits node_focused for the detail panel.

signal node_focused(id: StringName)

const ICON := 26.0
const TIER_H := 48.0
const MAX_COL_W := 52.0
const TOP := 20.0
const LEFT := 26.0
const BOTTOM := 14.0
const GOLD := Color(1.0, 0.85, 0.3)
const GREEN := Color(0.5, 1.0, 0.55)
const LOCKED := Color(0.42, 0.42, 0.48)

## One state per skill id: {"known", "held", "available", "rank", "max_rank"}.
var states: Dictionary = {}
var group: Dictionary = {}
var _nodes: Array[Dictionary] = []
var _centres: Dictionary = {}
var _tiers := 1
var _col_w := MAX_COL_W
var _lit: StringName = &""


func setup(p_group: Dictionary, p_states: Dictionary, width: float) -> SkillTreeView:
	group = p_group
	states = p_states
	var out := SkillTree.layout(group.rows)
	_nodes = out.nodes
	_tiers = int(out.tiers)
	_col_w = minf(MAX_COL_W, (width - LEFT - 6.0) / maxf(1.0, float(out.cols)))
	custom_minimum_size = Vector2(width, TOP + _tiers * TIER_H + BOTTOM)
	var band := float(out.cols) * _col_w
	var x0 := LEFT + (width - LEFT - band) * 0.5
	for n: Dictionary in _nodes:
		var id: StringName = n.row.id
		var centre := Vector2(x0 + (float(n.col) + 0.5) * _col_w, TOP + int(n.tier) * TIER_H + ICON * 0.5)
		_centres[id] = centre
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_ALL
		b.position = centre - Vector2(ICON, ICON) * 0.5 - Vector2(2, 2)
		b.size = Vector2(ICON + 4, ICON + 4)
		var clear := StyleBoxEmpty.new()
		for s: String in ["normal", "hover", "pressed", "disabled", "focus"]:
			b.add_theme_stylebox_override(s, clear)
		b.focus_entered.connect(_light.bind(id))
		b.mouse_entered.connect(b.grab_focus)
		b.pressed.connect(_light.bind(id))
		add_child(b)
	return self


## The first node's button (for initial focus).
func first_button() -> Button:
	for c in get_children():
		if c is Button:
			return c as Button
	return null


func _light(id: StringName) -> void:
	_lit = id
	queue_redraw()
	node_focused.emit(id)


func _state(id: StringName) -> Dictionary:
	return states.get(id, {"known": false, "held": false, "available": false, "rank": 0, "max_rank": 1})


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var accent: Color = group.get("color", Color.WHITE)
	var bg := Rect2(Vector2.ZERO, size)
	_panel(bg, Color(0.05, 0.045, 0.08, 0.92), accent.darkened(0.45))
	draw_rect(Rect2(2, 2, size.x - 4, 13), Color(accent, 0.1))
	draw_line(Vector2(2, 15), Vector2(size.x - 2, 15), Color(accent, 0.35), 1.0)
	for tier in _tiers:
		if tier % 2 == 1:
			draw_rect(Rect2(2, TOP + tier * TIER_H - 7.0, size.x - 4, TIER_H), Color(1, 1, 1, 0.018))
	draw_string(font, Vector2(8, 11), str(group.get("title", "")), HORIZONTAL_ALIGNMENT_LEFT, size.x - 16, 8, accent)
	for tier in _tiers:
		var y := TOP + tier * TIER_H + ICON * 0.5
		var label := "KIT" if tier == 0 and _has_kit() else _roman(tier + (0 if _has_kit() else 1))
		draw_string(font, Vector2(5, y + 2), label, HORIZONTAL_ALIGNMENT_LEFT, LEFT - 6, 5, Color(0.5, 0.5, 0.58))
		if tier > 0:
			var line_y := TOP + tier * TIER_H - 7.0
			draw_line(Vector2(4, line_y), Vector2(size.x - 4, line_y), Color(1, 1, 1, 0.04), 1.0)
	for n: Dictionary in _nodes:
		if n.parent != &"" and _centres.has(n.parent):
			_connector(_centres[n.parent], _centres[n.row.id], _state(n.row.id))
	for n: Dictionary in _nodes:
		_node(n, font, accent)
	draw_string(font, Vector2(6, size.y - 4), str(group.get("source", "")), HORIZONTAL_ALIGNMENT_LEFT, size.x - 12, 5,
		Color(0.55, 0.55, 0.62))


func _has_kit() -> bool:
	return _nodes.any(func(n: Dictionary) -> bool: return int(n.tier) == 0 and (n.row.role == SkillTree.WEAPON or n.row.role == SkillTree.DODGE))


func _connector(from: Vector2, to: Vector2, state: Dictionary) -> void:
	var color := GOLD if state.held else (GREEN if state.available else Color(0.35, 0.35, 0.42))
	var width := 2.0 if state.held or state.available else 1.0
	var a := from + Vector2(0, ICON * 0.5 + 9.0)
	var b := to - Vector2(0, ICON * 0.5 + 1.0)
	var mid := (a.y + b.y) * 0.5
	var points := PackedVector2Array([a, Vector2(a.x, mid), Vector2(b.x, mid), b])
	draw_polyline(points, Color(0, 0, 0, 0.6), width + 2.0)
	draw_polyline(points, color, width)
	draw_colored_polygon(PackedVector2Array([b, b + Vector2(-3, -4), b + Vector2(3, -4)]), color)


func _node(n: Dictionary, font: Font, accent: Color) -> void:
	var id: StringName = n.row.id
	var st := _state(id)
	var def := GameContent.skill(id)
	var centre: Vector2 = _centres[id]
	var rect := Rect2(centre - Vector2(ICON, ICON) * 0.5, Vector2(ICON, ICON))
	var lit := _lit == id
	var skill_color := def.color if def and st.known else LOCKED
	var frame := GOLD if st.held else (GREEN if st.available else (accent.darkened(0.3) if st.known else LOCKED.darkened(0.3)))
	if lit:
		draw_rect(rect.grow(3), Color(frame, 0.25))
	var fill := Color(0.09, 0.08, 0.13) if st.known else Color(0.06, 0.06, 0.08)
	if st.held:
		fill = skill_color.darkened(0.72)
	_panel(rect, fill, frame.lightened(0.25) if lit else frame, 2 if st.held or lit else 1)
	# Inner bevel.
	draw_line(rect.position + Vector2(2, 2), rect.position + Vector2(rect.size.x - 2, 2), Color(1, 1, 1, 0.08), 1.0)
	if st.known and def:
		_icon(def, rect.grow(-5), skill_color if st.held or st.available else skill_color.darkened(0.35))
	else:
		draw_string(font, rect.position + Vector2(0, 18), "?", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 13, LOCKED)
	if st.held and int(st.max_rank) > 1:
		var badge := "%d/%d" % [st.rank, st.max_rank]
		var bw := font.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 5).x + 3.0
		var br := Rect2(rect.end - Vector2(bw - 2, 6), Vector2(bw, 8))
		draw_rect(br, Color(0.02, 0.02, 0.04, 0.95))
		draw_rect(br, GOLD, false, 1.0)
		draw_string(font, br.position + Vector2(1.5, 6.5), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 5, GOLD)
	var name := def.display_name if def and st.known else "???"
	draw_string(font, Vector2(centre.x - _col_w * 0.5, rect.end.y + 8), name, HORIZONTAL_ALIGNMENT_CENTER, _col_w, 5,
		(Color.WHITE if lit else Color(0.82, 0.82, 0.88)) if st.known else LOCKED)


## Programmer-art icons by delivery: arrows for shots, rings for novas, jaws for traps, and so on.
func _icon(def: SkillDefinition, r: Rect2, c: Color) -> void:
	paint_icon(self, def, r, c)


## The same icon drawn on any canvas item (the Field Guide's skill list uses it too).
static func paint_icon(ci: CanvasItem, def: SkillDefinition, r: Rect2, c: Color) -> void:
	var m := r.get_center()
	var s := r.size.x * 0.5
	match def.delivery:
		&"projectile":
			ci.draw_line(m + Vector2(-s, s), m + Vector2(s * 0.7, -s * 0.7), c, 2.0)
			ci.draw_colored_polygon(PackedVector2Array([m + Vector2(s, -s), m + Vector2(s * 0.2, -s * 0.75), m + Vector2(s * 0.75, -s * 0.2)]), c)
			ci.draw_line(m + Vector2(-s, s * 0.4), m + Vector2(-s * 0.55, s), c, 1.0)
		&"lob":
			var arc := PackedVector2Array()
			for i in 9:
				var t := i / 8.0
				arc.append(m + Vector2(-s + 2.0 * s * t, s * 0.6 - 4.0 * s * 0.9 * t * (1.0 - t)))
			ci.draw_polyline(arc, c, 1.0)
			ci.draw_circle(m + Vector2(s * 0.6, s * 0.35), s * 0.35, c)
		&"nova":
			ci.draw_arc(m, s * 0.45, 0, TAU, 16, c, 2.0)
			for i in 8:
				var d := Vector2.from_angle(i * TAU / 8.0)
				ci.draw_line(m + d * s * 0.65, m + d * s, c, 1.0)
		&"zone":
			ci.draw_rect(Rect2(m - Vector2(s, s * 0.45), Vector2(s * 2, s * 0.9)), Color(c, 0.35))
			for i in 3:
				var x := m.x - s * 0.6 + i * s * 0.6
				ci.draw_line(Vector2(x, m.y + s * 0.4), Vector2(x, m.y - s * 0.8), c, 1.5)
		&"trap":
			ci.draw_arc(m + Vector2(0, s * 0.1), s * 0.8, PI, TAU, 10, c, 1.5)
			ci.draw_arc(m + Vector2(0, -s * 0.1), s * 0.8, 0, PI, 10, c, 1.5)
			for i in 4:
				var x := m.x - s * 0.6 + i * s * 0.4
				ci.draw_line(Vector2(x, m.y - s * 0.3), Vector2(x, m.y + s * 0.3), c, 1.0)
		&"dash", &"dodge":
			for i in 3:
				var x := m.x - s * 0.8 + i * s * 0.6
				ci.draw_polyline(PackedVector2Array([Vector2(x, m.y - s * 0.6), Vector2(x + s * 0.5, m.y), Vector2(x, m.y + s * 0.6)]),
					Color(c, 0.45 + 0.27 * i), 1.5)
		&"buff":
			ci.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -s), m + Vector2(s * 0.8, 0), m + Vector2(s * 0.3, 0),
				m + Vector2(s * 0.3, s), m + Vector2(-s * 0.3, s), m + Vector2(-s * 0.3, 0), m + Vector2(-s * 0.8, 0)]), c)
		&"summon":
			ci.draw_circle(m + Vector2(0, s * 0.35), s * 0.42, c)
			for p: Vector2 in [Vector2(-0.6, -0.25), Vector2(-0.22, -0.65), Vector2(0.22, -0.65), Vector2(0.6, -0.25)]:
				ci.draw_circle(m + p * s, s * 0.18, c)
		&"remote_view":
			var eye := PackedVector2Array()
			for i in 13:
				var a := i * TAU / 12.0
				eye.append(m + Vector2(cos(a) * s, sin(a) * s * 0.5))
			ci.draw_polyline(eye, c, 1.5)
			ci.draw_circle(m, s * 0.3, c)
		&"remote_charge":
			ci.draw_rect(Rect2(m - Vector2(s * 0.7, s * 0.3), Vector2(s * 1.4, s * 0.9)), c)
			ci.draw_line(m + Vector2(s * 0.3, -s * 0.3), m + Vector2(s * 0.6, -s), c, 1.0)
			ci.draw_circle(m + Vector2(s * 0.6, -s), 1.5, Color(1, 0.4, 0.3))
		_:
			# Melee: a blade (strike, melee_combo and anything new).
			ci.draw_line(m + Vector2(-s * 0.8, s * 0.8), m + Vector2(s * 0.85, -s * 0.85), c, 2.5)
			ci.draw_line(m + Vector2(-s * 0.75, s * 0.15), m + Vector2(-s * 0.15, s * 0.75), c, 2.0)
			ci.draw_line(m + Vector2(-s, s), m + Vector2(-s * 0.6, s * 0.6), c.darkened(0.3), 3.0)


func _panel(rect: Rect2, fill: Color, border: Color, border_width: int = 1) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(3)
	draw_style_box(style, rect)


static func _roman(n: int) -> String:
	return ["I", "II", "III", "IV", "V", "VI", "VII", "VIII"][clampi(n - 1, 0, 7)]
