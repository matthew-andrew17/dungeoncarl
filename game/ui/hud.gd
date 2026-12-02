class_name Hud
extends CanvasLayer
## Player panels, wave banner, announcer/achievement toasts, death/victory text, pause.
## Pause/restart live here because UI owns menu input (and it must run while paused).

const TOAST_TIME := 3.5
const PAGES := ["CONTROLS", "BESTIARY", "NOTEBOOK"]
const PAGE_WIDTH := 430.0
const MAX_TOASTS := 4
const BOSS_BAR_WIDTH := 300.0
## [action, keyboard + mouse, gamepad]. Keep in sync with player_input.gd and README "Controls".
const CONTROLS := [
	["Move", "WASD / Arrows", "Left stick / D-pad"],
	["Aim", "Mouse", "Right stick"],
	["Inspect enemy", "Hover / hit it", "Hit it"],
	["Attack (combo, hold)", "LMB / J", "X / RT"],
	["Grenade (hold: aim + range, release: throw)", "RMB / K / Q", "Y / RB"],
	["Sneak (unaware foes take x2.5 melee)", "Ctrl / C (hold)", "LT (hold)"],
	["Dodge roll", "Space / Shift", "A / LB"],
	["Drink a health potion", "F", "Back"],
	["Use a Sponsor Bailout when dead", "Attack", "Attack"],
	["Join as new player", "-", "START"],
	["Pause (then R: new season, T: title)", "Esc", "-"],
	["Map (big / small)", "Tab", "-"],
	["Take the stairs (on the hatch) / shop", "E / Enter", "B"],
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
## Enemy types shown in the bestiary page (set by main before adding the HUD).
var roster: Array[EnemyDefinition] = []
var _page := 0
var _page_tabs: Array[Label] = []
var _page_box: VBoxContainer
var _was_paused := false
var _boss_bar: Control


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
	var target_frame := TargetFrame.new()
	_root.add_child(target_frame)
	target_frame.position = Vector2(320 - TargetFrame.SIZE.x * 0.5, 20)
	_boss_bar = Control.new()
	_boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_bar.position = Vector2(320 - BOSS_BAR_WIDTH * 0.5, 48)
	_boss_bar.size = Vector2(BOSS_BAR_WIDTH, 24)
	_boss_bar.draw.connect(_draw_boss_bar)
	_root.add_child(_boss_bar)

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
		var run := RunState.current
		_floor_title = "%s - FLOOR %d" % [biome_name.to_upper(), depth] + ("/%d" % run.season_floors if run else ""))
	EventBus.achievement_unlocked.connect(func(title: String, desc: String) -> void:
		show_toast("ACHIEVEMENT: %s" % title, desc, Color(1.0, 0.85, 0.3)))
	EventBus.announcer_line.connect(func(text: String) -> void: show_toast("", text, Color(0.8, 0.9, 1.0)))
	EventBus.run_saved.connect(func(_reason: String) -> void: show_toast("RUN SAVED", "Quit any time; you'll resume from this checkpoint.", Color(0.5, 1.0, 0.65)))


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
	var director := get_tree().get_first_node_in_group("run_director") as RunDirector
	if _floor_title != "":
		var text := "%s   ENEMIES %d" % [_floor_title, get_tree().get_nodes_in_group("enemies").size()]
		if director:
			if director.is_overtime():
				text += "   OVERTIME"
			else:
				text += "   STRIKE %s" % StrikeClock.format(director.clock.left)
			var urgent := director.is_overtime() or director.clock.left <= 60.0
			_wave_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.35) if urgent else Color.WHITE)
		_wave_label.text = text
	_boss_bar.queue_redraw()
	var modal := get_tree().get_first_node_in_group("modal_prompt") != null
	_pause_panel.visible = get_tree().paused and not modal
	if _pause_panel.visible and not _was_paused:
		_show_page(_page)
	_was_paused = _pause_panel.visible
	if get_tree().paused:
		_set_center("", "")
	elif _cleared:
		_set_center("TRIAL COMPLETE", "R: restart. Or don't. I'm not your mother.")
	elif PlayerRegistry.count() > 0 and PlayerRegistry.get_alive_players().is_empty():
		_set_center("DECEASED", _respawn_hint())
	else:
		_set_center("", "")


func _respawn_hint() -> String:
	var best := 0
	for p in PlayerRegistry.get_players():
		var pc := p as PlayerCharacter
		if pc.bailouts < 0:
			return "Press Attack to respawn. Try harder this time."
		best = maxi(best, pc.bailouts)
	if best > 0:
		return "Press Attack to cash in a Sponsor Bailout (%d left). Terms and conditions apply." % best
	return "Out of Sponsor Bailouts. Processing your termination paperwork..."


func _draw_boss_bar() -> void:
	var boss := get_tree().get_first_node_in_group("bosses") as Boss
	if boss == null or not boss.is_alive() or not boss.is_aware():
		return
	var font := ThemeDB.fallback_font
	var w := BOSS_BAR_WIDTH
	var title := boss.definition.display_name.to_upper() + ("   PHASE 2: ALL-HANDS MEETING" if boss.phase == 2 else "")
	_boss_bar.draw_string_outline(font, Vector2(0, 8), title, HORIZONTAL_ALIGNMENT_CENTER, w, 9, 3, Color.BLACK)
	_boss_bar.draw_string(font, Vector2(0, 8), title, HORIZONTAL_ALIGNMENT_CENTER, w, 9, Color(1.0, 0.8, 0.75))
	var ratio := float(boss.health.current) / float(boss.health.max_health)
	_boss_bar.draw_rect(Rect2(0, 12, w, 8), Color(0.15, 0.03, 0.03, 0.85))
	_boss_bar.draw_rect(Rect2(0, 12, w * ratio, 8), Color(0.85, 0.15, 0.15) if boss.phase == 1 else Color(1.0, 0.4, 0.1))
	_boss_bar.draw_line(Vector2(w * Boss.PHASE_TWO_AT, 12), Vector2(w * Boss.PHASE_TWO_AT, 20), Color(1, 1, 1, 0.6), 1.0)
	_boss_bar.draw_rect(Rect2(0, 12, w, 8), Color(0, 0, 0), false, 1.0)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if get_tree().get_first_node_in_group("modal_prompt") != null:
		return
	match key.keycode:
		KEY_ESCAPE:
			get_tree().paused = not get_tree().paused
		KEY_1, KEY_2, KEY_3:
			if _pause_panel.visible:
				_show_page(key.keycode - KEY_1)
		KEY_LEFT, KEY_RIGHT:
			if _pause_panel.visible:
				_show_page(wrapi(_page + (1 if key.keycode == KEY_RIGHT else -1), 0, PAGES.size()))
		KEY_R:
			if get_tree().paused or _cleared:
				var scene := get_tree().current_scene
				if scene.has_method("restart_run"):
					scene.restart_run()
		KEY_T:
			if get_tree().paused:
				var scene := get_tree().current_scene
				if scene.has_method("quit_to_title"):
					scene.quit_to_title()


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
	box.add_child(_text("Esc: resume   R: new season   T: title (resume later from the last save)   1/2/3: page", 9, Color(0.8, 0.8, 0.8), HORIZONTAL_ALIGNMENT_CENTER))

	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 18)
	box.add_child(tabs)
	for i in PAGES.size():
		var tab := _text("[%d] %s" % [i + 1, PAGES[i]], 9, Color.WHITE)
		tabs.add_child(tab)
		_page_tabs.append(tab)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(PAGE_WIDTH + 12, 250)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_page_box = VBoxContainer.new()
	_page_box.add_theme_constant_override("separation", 3)
	scroll.add_child(_page_box)

	_root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.visible = false
	return panel


func _show_page(index: int) -> void:
	_page = clampi(index, 0, PAGES.size() - 1)
	for i in _page_tabs.size():
		_page_tabs[i].add_theme_color_override("font_color", Color(1.0, 0.85, 0.3) if i == _page else Color(0.55, 0.55, 0.6))
	for child in _page_box.get_children():
		child.free()
	match _page:
		0: _build_controls_page()
		1: _build_bestiary_page()
		2: _build_notebook_page()


func _build_controls_page() -> void:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 1)
	_page_box.add_child(grid)
	var header := Color(1.0, 0.85, 0.3)
	for heading: String in ["Action", "Keyboard + mouse", "Gamepad"]:
		grid.add_child(_text(heading, 9, header))
	for row: Array in CONTROLS:
		grid.add_child(_text(row[0], 8, Color(0.9, 0.9, 1.0)))
		grid.add_child(_text(row[1], 8, Color.WHITE))
		grid.add_child(_text(row[2], 8, Color.WHITE))


func _build_bestiary_page() -> void:
	var notes := FieldNotes.active
	_page_box.add_child(_wrapped("Compiled by the System AI from your many poor decisions. Entries persist between runs.", 8, Color(0.7, 0.7, 0.75)))
	for def in roster:
		if notes == null or not notes.has_seen(def.id):
			_page_box.add_child(_text("??? - not yet encountered", 9, Color(0.5, 0.5, 0.55)))
			continue
		var entry: Dictionary = notes.bestiary[String(def.id)]
		_page_box.add_child(_text("%s   (seen %d, killed %d)" % [def.display_name.to_upper(), int(entry.seen), int(entry.kills)], 9, Color(1.0, 0.85, 0.75)))
		_page_box.add_child(_wrapped(def.description, 8, Color.WHITE))
		_page_box.add_child(_text("HP %d  |  hits for %d  |  notices you at %d px (%d sneaking)" % [def.max_health, def.damage,
			def.aggro_radius, def.aggro_radius * PlayerCharacter.SNEAK_DETECTION_FACTOR], 8, Color(0.75, 0.85, 1.0)))


func _build_notebook_page() -> void:
	var notes := FieldNotes.active
	var header := Color(1.0, 0.85, 0.3)
	_page_box.add_child(_text("DISCOVERIES", 9, header))
	for id: String in FieldNotes.NOTEBOOK:
		if notes and notes.discoveries.has(id):
			_page_box.add_child(_text(FieldNotes.NOTEBOOK[id][0], 8, Color(0.9, 0.9, 1.0)))
			_page_box.add_child(_wrapped(FieldNotes.NOTEBOOK[id][1], 8, Color.WHITE))
		else:
			_page_box.add_child(_text("??? - undiscovered", 8, Color(0.5, 0.5, 0.55)))
	var run := ProgressTracker.run_book
	_page_box.add_child(_text("THIS RUN: %d kills, %d floors, %d deaths" % [run.count(&"kills"), run.count(&"floors"),
		run.count(&"deaths")], 9, header))
	_page_box.add_child(_wrapped(_achievement_list(run, Achievements.RUN), 8, Color.WHITE))
	if notes:
		_page_box.add_child(_text("CAREER: %d kills, %d floors, %d deaths, %d species" % [notes.career.count(&"kills"),
			notes.career.count(&"floors"), notes.career.count(&"deaths"), notes.species_count()], 9, header))
		_page_box.add_child(_wrapped(_achievement_list(notes.career, Achievements.CAREER), 8, Color.WHITE))


func _achievement_list(book: AchievementBook, defs: Array) -> String:
	var titles: PackedStringArray = []
	for def: Dictionary in defs:
		if book.is_unlocked(StringName(def.id)):
			titles.append(def.title)
	var locked := defs.size() - titles.size()
	var text := ", ".join(titles) if not titles.is_empty() else "Nothing yet. Shocking."
	return "%s   (%d still locked)" % [text, locked]


func _wrapped(text: String, font_size: int, color: Color) -> Label:
	var label := _text(text, font_size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(PAGE_WIDTH, 0)
	return label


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
