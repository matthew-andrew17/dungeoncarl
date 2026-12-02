class_name Hud
extends CanvasLayer
## Player panels, wave banner, announcer/achievement toasts, death/victory text, pause.
## Pause/restart live here because UI owns menu input (and it must run while paused).

const TOAST_TIME := 3.5
const MAX_TOASTS := 4
## [action, keyboard + mouse, gamepad]. Keep in sync with player_input.gd and README "Controls".
const CONTROLS := [
	["Move", "WASD / Arrows", "Left stick / D-pad"],
	["Aim", "Mouse", "Right stick"],
	["Attack (combo, hold)", "LMB / J", "X / RT"],
	["Skill: Sponsor Grenade", "RMB / K / Q", "Y / RB"],
	["Dodge roll", "Space / Shift", "A / LB"],
	["Respawn when dead", "Attack", "Attack"],
	["Join as new player", "-", "START"],
	["Pause / Restart", "Esc / R", "-"],
	["Map (big / small)", "Tab", "-"],
	["Take the stairs (on the hatch)", "E / Enter", "B"],
	["Debug overlay", "F3", "-"],
	["Add bot player", "F2", "-"],
	["Cycle fog mode", "F4", "-"],
	["Fog radius +/-", "PgUp / PgDn", "-"],
	["New floor (Shift: same seed)", "F5", "-"],
	["Generation view / Type seed", "F6 / F7", "-"],
	["Skip to next floor", "F8", "-"],
]

var _root: Control
var _panels: Dictionary = {}
var _wave_label: Label
var _center_label: Label
var _sub_label: Label
var _toasts: VBoxContainer
var _pause_panel: PanelContainer
var _cleared := false
var _floor_title := ""


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_wave_label = _make_label(12, HORIZONTAL_ALIGNMENT_CENTER)
	_wave_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_wave_label.offset_top = 4
	_center_label = _make_label(28, HORIZONTAL_ALIGNMENT_CENTER)
	_center_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_sub_label = _make_label(10, HORIZONTAL_ALIGNMENT_CENTER)
	_sub_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_sub_label.offset_top = 22

	_toasts = VBoxContainer.new()
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toasts.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_toasts.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_toasts.offset_left = 6
	_toasts.offset_bottom = -6
	_toasts.custom_minimum_size = Vector2(300, 0)
	_root.add_child(_toasts)
	_pause_panel = _build_pause_panel()

	PlayerRegistry.player_registered.connect(_add_panel)
	PlayerRegistry.player_unregistered.connect(_remove_panel)
	for p in PlayerRegistry.get_players():
		_add_panel(p)
	EventBus.wave_started.connect(func(i: int, total: int) -> void: _wave_label.text = "WAVE %d/%d" % [i, total])
	EventBus.wave_cleared.connect(func(i: int, total: int) -> void:
		if i < total:
			_wave_label.text = "WAVE %d/%d CLEARED" % [i, total])
	EventBus.arena_cleared.connect(_on_arena_cleared)
	EventBus.floor_started.connect(func(depth: int, biome_name: String, _seed: int) -> void:
		_floor_title = "%s - FLOOR %d" % [biome_name.to_upper(), depth])
	EventBus.achievement_unlocked.connect(func(title: String, desc: String) -> void:
		show_toast("ACHIEVEMENT: %s" % title, desc, Color(1.0, 0.85, 0.3)))
	EventBus.announcer_line.connect(func(text: String) -> void: show_toast("", text, Color(0.8, 0.9, 1.0)))


func show_toast(title: String, body: String, color: Color) -> void:
	var label := Label.new()
	label.text = ("%s\n%s" % [title, body]) if title != "" else "\"%s\"" % body
	label.add_theme_font_size_override("font_size", 9)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 3)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toasts.add_child(label)
	while _toasts.get_child_count() > MAX_TOASTS:
		_toasts.get_child(0).free()
	var tween := label.create_tween()
	tween.tween_interval(TOAST_TIME)
	tween.tween_property(label, "modulate:a", 0.0, 0.5)
	tween.tween_callback(label.queue_free)


func _process(_delta: float) -> void:
	if _floor_title != "":
		_wave_label.text = "%s   ENEMIES %d" % [_floor_title, get_tree().get_nodes_in_group("enemies").size()]
	_pause_panel.visible = get_tree().paused and get_tree().get_first_node_in_group("modal_prompt") == null
	if get_tree().paused:
		_set_center("", "")
	elif _cleared:
		_set_center("TRIAL COMPLETE", "R: restart. Or don't. I'm not your mother.")
	elif PlayerRegistry.count() > 0 and PlayerRegistry.get_alive_players().is_empty():
		_set_center("DECEASED", "Press Attack to respawn. Try harder this time.")
	else:
		_set_center("", "")


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_ESCAPE:
			get_tree().paused = not get_tree().paused
		KEY_R:
			get_tree().paused = false
			GameFeel.reset()
			get_tree().reload_current_scene()


func _on_arena_cleared() -> void:
	_cleared = true
	_wave_label.text = "ALL WAVES CLEARED"


func _set_center(title: String, sub: String) -> void:
	_center_label.text = title
	_sub_label.text = sub


func _add_panel(player: Node2D) -> void:
	var pc := player as PlayerCharacter
	if pc == null or _panels.has(pc):
		return
	var panel := PlayerPanel.new()
	panel.player = pc
	_root.add_child(panel)
	_panels[pc] = panel
	_layout_panels()


func _remove_panel(player: Node2D) -> void:
	if _panels.has(player):
		(_panels[player] as Node).queue_free()
		_panels.erase(player)
		_layout_panels()


func _layout_panels() -> void:
	var view := Vector2(640, 360)
	for pc: PlayerCharacter in _panels:
		var panel: PlayerPanel = _panels[pc]
		var i := pc.player_index
		var x := 4.0 if i % 2 == 0 else view.x - PlayerPanel.PANEL_SIZE.x - 4.0
		var y := 4.0 if i < 2 else view.y - PlayerPanel.PANEL_SIZE.y - 4.0
		panel.position = Vector2(x, y)


func _build_pause_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.04, 0.08, 0.85)
	style.border_color = Color(1.0, 0.85, 0.3)
	style.set_border_width_all(1)
	style.set_content_margin_all(8)
	panel.add_theme_stylebox_override("panel", style)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)
	box.add_child(_text("PAUSED", 20, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER))
	box.add_child(_text("Esc: resume   R: restart", 9, Color(0.8, 0.8, 0.8), HORIZONTAL_ALIGNMENT_CENTER))

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 1)
	box.add_child(grid)
	var header := Color(1.0, 0.85, 0.3)
	for heading: String in ["CONTROLS", "Keyboard + mouse", "Gamepad"]:
		grid.add_child(_text(heading, 9, header))
	for row: Array in CONTROLS:
		grid.add_child(_text(row[0], 8, Color(0.9, 0.9, 1.0)))
		grid.add_child(_text(row[1], 8, Color.WHITE))
		grid.add_child(_text(row[2], 8, Color.WHITE))

	_root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.visible = false
	return panel


func _text(text: String, font_size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = align
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _make_label(font_size: int, align: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.horizontal_alignment = align
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_root.add_child(label)
	return label
