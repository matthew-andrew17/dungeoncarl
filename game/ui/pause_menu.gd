class_name PauseMenu
extends PanelContainer
## The pause screen (owned by the HUD; shown while the tree is paused and no modal is open).
## Sidebar: Resume, Inventory (equipment and bag: compare, wear, take off, sell at the remote
## buyback rate), Character (stats and skills), The Show (season goals, show-runner quests, sets), Controls (rebindable keys), Bestiary, Notebook,
## Settings, New Season, Quit to Title, Exit Game. Works with mouse, keyboard (arrows / Enter) and gamepad (D-pad / A).
## Destructive entries ask for a second press. Controls rebinding lives in ControlsPanel. Gamepad: B
## inside a page goes back to the sidebar, B on the sidebar (or START) resumes.

const PAGE_WIDTH := 420.0
const PAGE_HEIGHT := 262.0
const CONFIRM_TIME := 3.0
const STICK_SCROLL_SPEED := 420.0
const GOLD := Color(1.0, 0.85, 0.3)
const DIM := Color(0.55, 0.55, 0.6)
const SKILL_LABEL_WIDTH := 250.0
const GUIDE_TABS := [["skills", "Skills"], ["tree", "Skill Tree"], ["armory", "Armory"], ["bestiary", "Bestiary"]]
## Skill Tree indent per level of requirement.
const TREE_VIEW_WIDTH := 240.0
const NOTEBOOK_TABS := [["notes", "Field Notes"], ["rules", "Rulebook"], ["season", "This Season"], ["career", "Career"]]
const BEAST_LIST_WIDTH := 130.0
const ENEMY_DIR := "res://data/enemies/"
const TAB_COLOR := Color(1.0, 0.92, 0.7)
const BEAST_COLOR := Color(1.0, 0.86, 0.78)
const BOSS_COLOR := Color(1.0, 0.68, 0.35)
## Selling from the pause menu pays this share; the Green Room Concierge pays in full.
const REMOTE_SELL_RATE := 0.5
## Enemy types for the bestiary page.
var roster: Array[EnemyDefinition] = []
var _sections: Array[Dictionary] = []
var _page := "controls"
## Fixed part of the page column (tabs, titles); _page_box below it scrolls.
var _page_head: VBoxContainer
var _page_box: VBoxContainer
var _scroll: ScrollContainer
var _info: Label
var _status: Label
var _buttons := {}
var _controls: ControlsPanel
var _confirm_id := ""
var _confirm_left := 0.0
## Whose sheet the Character page shows.
var _char_index := 0
var _guide_tab := "skills"
var _tree_group: StringName = &""
var _beast_family := "workforce"
var _beast_id: StringName = &""
var _notebook_tab := "notes"
var _dev_floor := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.04, 0.08, 0.92)
	style.border_color = GOLD
	style.set_border_width_all(1)
	style.set_content_margin_all(8)
	add_theme_stylebox_override("panel", style)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 4)
	add_child(outer)
	outer.add_child(_text("PAUSED", 18, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER))
	_info = _text("", 8, Color(0.75, 0.8, 0.9), HORIZONTAL_ALIGNMENT_CENTER)
	outer.add_child(_info)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	outer.add_child(row)
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 2)
	side.custom_minimum_size = Vector2(104, 0)
	row.add_child(side)
	_sections = [
		{"id": "resume", "label": "Resume"},
		{"id": "inventory", "label": "Inventory", "page": true},
		{"id": "character", "label": "Character", "page": true},
		{"id": "show", "label": "The Show", "page": true},
		{"id": "controls", "label": "Controls", "page": true},
		{"id": "guide", "label": "Field Guide", "page": true},
		{"id": "notebook", "label": "Notebook", "page": true},
		{"id": "settings", "label": "Settings", "page": true},
	]
	if DevTools.enabled():
		_sections.append({"id": "dev", "label": "Dev Tools", "page": true})
	_sections.append_array([
		{"id": "new_season", "label": "New Season", "confirm": "Abandon this run and start over?"},
		{"id": "title", "label": "Quit to Title", "confirm": "Back to the title? You'll resume from the last save."},
		{"id": "exit", "label": "Exit Game", "confirm": "Quit to desktop? You'll resume from the last save."},
	])
	for s in _sections:
		if s.id == "new_season":
			side.add_child(HSeparator.new())
		var b := _button(s.label)
		b.pressed.connect(_on_section.bind(String(s.id)))
		b.gui_input.connect(_on_sidebar_input.bind(String(s.id)))
		side.add_child(b)
		_buttons[s.id] = b

	# The page column has a fixed size: a header that stays put (page tabs, titles) over a scrolling body.
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	column.custom_minimum_size = Vector2(PAGE_WIDTH + 12, PAGE_HEIGHT)
	row.add_child(column)
	_page_head = VBoxContainer.new()
	_page_head.add_theme_constant_override("separation", 3)
	column.add_child(_page_head)
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(PAGE_WIDTH + 12, 0)
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	_scroll.follow_focus = true
	column.add_child(_scroll)
	_page_box = VBoxContainer.new()
	_page_box.add_theme_constant_override("separation", 3)
	_scroll.add_child(_page_box)
	_status = _text("", 8, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	outer.add_child(_status)
	visibility_changed.connect(_on_visibility_changed)


func is_capturing() -> bool:
	return is_instance_valid(_controls) and _controls.is_capturing()


func _on_visibility_changed() -> void:
	if not visible:
		if is_instance_valid(_controls):
			_controls.cancel_capture()
		_confirm_id = ""
		return
	_refresh_info()
	_show_page(_page)
	UiUtil.focus_later(_buttons.resume as Button)


func _process(delta: float) -> void:
	if not visible:
		return
	_stick_scroll(delta)
	if _confirm_left > 0.0:
		_confirm_left -= delta
		if _confirm_left <= 0.0:
			_confirm_id = ""
			_status.text = ""
			_refresh_labels()


## Right stick scrolls the page (for text-only pages where nothing takes focus).
func _stick_scroll(delta: float) -> void:
	var y := 0.0
	for device in Input.get_connected_joypads():
		var v := Input.get_joy_axis(device, JOY_AXIS_RIGHT_Y)
		if absf(v) > absf(y):
			y = v
	if absf(y) > PlayerInput.DEADZONE:
		_scroll.scroll_vertical += int(y * STICK_SCROLL_SPEED * delta)


func resume() -> void:
	if is_capturing():
		return
	PlayerInput.block_mouse_until_release()
	get_tree().paused = false


## Gamepad B: from inside a page back to its sidebar entry; from the sidebar, resume.
## LB / RB (or Q / E) step through the tabs of a tabbed page (Field Guide, Notebook).
func _unhandled_input(event: InputEvent) -> void:
	if not visible or is_capturing():
		return
	var step := 0
	var key := event as InputEventKey
	if key and key.pressed and not key.echo:
		step = {KEY_Q: -1, KEY_E: 1}.get(key.keycode, 0)
	var pad := event as InputEventJoypadButton
	if pad and pad.pressed:
		step = {JOY_BUTTON_LEFT_SHOULDER: -1, JOY_BUTTON_RIGHT_SHOULDER: 1}.get(pad.button_index, 0)
	if step != 0 and step_tab(step):
		get_viewport().set_input_as_handled()
		return
	if pad == null or not pad.pressed or pad.button_index != JOY_BUTTON_B:
		return
	get_viewport().set_input_as_handled()
	var focus := get_viewport().gui_get_focus_owner()
	if focus and (_scroll.is_ancestor_of(focus) or _page_head.is_ancestor_of(focus)) and _buttons.has(_page):
		(_buttons[_page] as Button).grab_focus()
	else:
		resume()


## Right from the sidebar enters the page at its first control (its tabs, or the top of the body), rather
## than wherever Godot's nearest-neighbour search lands, which was often a control higher up the page.
## Right on a page entry that isn't open yet opens it first.
func _on_sidebar_input(event: InputEvent, id: String) -> void:
	if not event.is_action_pressed(&"ui_right", true):
		return
	accept_event()
	var section: Dictionary = {}
	for s in _sections:
		if s.id == id:
			section = s
	if not section.get("page", false):
		return
	if _page != id:
		_show_page(id)
	_focus_page_start.call_deferred()


func _focus_page_start() -> void:
	var target := _first_focusable(_page_head)
	if target == null:
		target = _first_focusable(_page_box)
	if target:
		target.grab_focus()


## Moves the open tabbed page (Field Guide, Notebook) one tab left (-1) or right (+1), wrapping.
## False when the page has no tabs.
func step_tab(step: int) -> bool:
	var tabs: Array = []
	var current := ""
	match _page:
		"guide":
			tabs = GUIDE_TABS
			current = _guide_tab
		"notebook":
			tabs = NOTEBOOK_TABS
			current = _notebook_tab
		_:
			return false
	var i := 0
	for j in tabs.size():
		if tabs[j][0] == current:
			i = j
	var next: String = tabs[wrapi(i + step, 0, tabs.size())][0]
	if _page == "guide":
		_guide_tab = next
	else:
		_notebook_tab = next
	var focus := get_viewport().gui_get_focus_owner()
	var on_tab := focus != null and str(focus.get_meta("focus_key", "")).begins_with(_page + "_")
	_show_page(_page)
	if on_tab:
		# Focus follows the tab you moved to (queued after _show_page's own restore).
		_restore_focus.call_deferred({"key": "%s_%s" % [_page, next]})
	return true


func _on_section(id: String) -> void:
	var section: Dictionary = {}
	for s in _sections:
		if s.id == id:
			section = s
	if section.get("page", false):
		_show_page(id)
		return
	if section.has("confirm") and _confirm_id != id:
		_confirm_id = id
		_confirm_left = CONFIRM_TIME
		_status.text = "%s Press again to confirm." % section.confirm
		_refresh_labels()
		return
	_confirm_id = ""
	_status.text = ""
	var scene := get_tree().current_scene
	match id:
		"resume":
			resume()
		"new_season":
			if scene.has_method("restart_run"):
				scene.restart_run()
		"title":
			if scene.has_method("quit_to_title"):
				scene.quit_to_title()
		"exit":
			if FieldNotes.active:
				FieldNotes.active.save()
			get_tree().quit()


func _refresh_labels() -> void:
	for s in _sections:
		var b: Button = _buttons[s.id]
		b.text = ("> %s?" % s.label) if _confirm_id == s.id else String(s.label)
		var selected: bool = s.get("page", false) and s.id == _page
		b.add_theme_color_override("font_color", GOLD if selected or _confirm_id == s.id else Color.WHITE)


func _refresh_info() -> void:
	var run := RunState.current
	if run == null and LotHub.pending and Profile.active:
		_info.text = "The Lot, between seasons. Residuals R%d, Fame %d (%s). New Season starts the show picked at the Stage Door." % [
			Profile.active.residuals, Profile.active.fame(), Profile.active.fame_title()]
		return
	if run == null:
		_info.text = "Trial arena. Nothing here is saved, which is a mercy."
		return
	var level := 1
	for p in PlayerRegistry.get_players():
		level = maxi(level, (p as PlayerCharacter).experience.level)
	_info.text = "Floor %d/%d   |   Level %d   |   %s on the clock   |   Progress saves at each floor start and Green Room" % [
		run.depth, run.season_floors, level, StrikeClock.format(run.elapsed)]


func _show_page(id: String) -> void:
	# Rebuilding the page you're on (after a click) keeps your place; a new page starts at the top.
	var keep_scroll := _scroll.scroll_vertical if id == _page else 0
	var refocus := _focus_trail()
	_page = id
	_controls = null
	_refresh_labels()
	UiUtil.clear(_page_head)
	UiUtil.clear(_page_box)
	match id:
		"inventory": _build_inventory_page()
		"character": _build_character_page()
		"controls": _build_controls_page()
		"guide": _build_guide_page()
		"show": _build_show_page()
		"notebook": _build_notebook_page()
		"settings": _build_settings_page()
		"dev": _build_dev_page()
	_page_head.visible = _page_head.get_child_count() > 0
	_restore_scroll.call_deferred(keep_scroll)
	if not refocus.is_empty():
		_restore_focus.call_deferred(refocus)


func _restore_scroll(value: int) -> void:
	_scroll.scroll_vertical = value


## Where focus sits inside the page, so a rebuild (a tab or a button that redraws the page) can put
## it back: {key} for controls tagged with a "focus_key" meta, else the child-index path from the
## header or body. Empty when focus isn't in the page (the sidebar keeps its own focus).
func _focus_trail() -> Dictionary:
	var focus := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if focus == null:
		return {}
	if focus.has_meta("focus_key"):
		return {"key": focus.get_meta("focus_key")}
	for root: Control in [_page_head, _page_box]:
		if root.is_ancestor_of(focus):
			var path: Array[int] = []
			var node: Node = focus
			while node != root:
				path.push_front(node.get_index())
				node = node.get_parent()
			return {"root": root, "path": path}
	return {}


func _restore_focus(trail: Dictionary) -> void:
	if not visible:
		return
	var target: Control = null
	if trail.has("key"):
		target = _find_focus_key(self, trail.key)
	elif trail.has("root"):
		var node: Node = trail.root
		for i: int in trail.path:
			if i >= node.get_child_count():
				break
			node = node.get_child(i)
		target = node as Control if _focusable(node) else _first_focusable(node)
	if target == null:
		target = _first_focusable(_page_head)
	if target == null:
		target = _first_focusable(_page_box)
	if target:
		target.grab_focus()
	elif _buttons.has(_page):
		(_buttons[_page] as Button).grab_focus()


func _find_focus_key(node: Node, key: Variant) -> Control:
	for child in node.get_children():
		if child.has_meta("focus_key") and child.get_meta("focus_key") == key and _focusable(child):
			return child as Control
		var found := _find_focus_key(child, key)
		if found:
			return found
	return null


func _focusable(node: Node) -> bool:
	var c := node as Control
	return c != null and c.focus_mode == Control.FOCUS_ALL and c.is_visible_in_tree() and not (c is BaseButton and (c as BaseButton).disabled)


func _first_focusable(node: Node) -> Control:
	if node == null:
		return null
	for child in node.get_children():
		if _focusable(child):
			return child as Control
		var found := _first_focusable(child)
		if found:
			return found
	return null


# --- Controls (rebinding) ---

func _build_controls_page() -> void:
	_controls = ControlsPanel.new()
	_controls.status.connect(func(text: String) -> void: _status.text = text)
	_page_box.add_child(_controls)


# --- Settings ---

func _build_settings_page() -> void:
	for id: String in ["sound", "video"]:
		var panel := SettingsPanel.new()
		panel.section = id
		panel.status.connect(func(text: String) -> void: _status.text = text)
		_page_box.add_child(panel)
	var fog := get_tree().get_first_node_in_group("fog_of_war") as FogOfWar
	_page_box.add_child(_text("ADMIN SETTINGS", 9, GOLD))
	if fog == null:
		_page_box.add_child(_text("No fog of war on this floor.", 8, DIM))
		return
	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 8)
	mode_row.add_child(_text("Fog of war mode:", 8, Color(0.9, 0.9, 1.0)))
	var mode_button := _button(String(VisionGrid.Mode.keys()[fog.grid.mode]), 8)
	mode_button.pressed.connect(func() -> void:
		fog.cycle_mode()
		_show_page("settings"))
	mode_row.add_child(mode_button)
	_page_box.add_child(mode_row)
	var radius_row := HBoxContainer.new()
	radius_row.add_theme_constant_override("separation", 8)
	radius_row.add_child(_text("Vision radius: %d px" % int(fog.vision_radius), 8, Color(0.9, 0.9, 1.0)))
	for step: float in [-FogOfWar.VISION_RADIUS_STEP, FogOfWar.VISION_RADIUS_STEP]:
		var b := _button("-" if step < 0.0 else "+", 8)
		b.custom_minimum_size = Vector2(20, 0)
		b.pressed.connect(func() -> void:
			fog.set_vision_radius(fog.vision_radius + step)
			_show_page("settings"))
		radius_row.add_child(b)
	_page_box.add_child(radius_row)
	_page_box.add_child(_wrapped("HYBRID sees around corners a little; LINE_OF_SIGHT is strict; RADIUS ignores walls. Radius is clamped to %d-%d px. Also on F4 and PgUp / PgDn." % [
		int(FogOfWar.MIN_VISION_RADIUS), int(FogOfWar.MAX_VISION_RADIUS)], 8, Color(0.7, 0.7, 0.75)))


# --- Dev tools (Options > Game > Dev tools) ---

func _build_dev_page() -> void:
	var scene := get_tree().current_scene
	var run := RunState.current
	var players := PlayerRegistry.get_players()
	_page_box.add_child(_text("DEV TOOLS", 9, GOLD))
	_page_box.add_child(_wrapped("Test shortcuts. The season still counts toward your career (Options > Game > Reset career starts clean). Turn this page off in Options > Game.", 8, DIM))
	var grid := _dev_grid()
	_dev_button(grid, "God mode: %s" % ("ON" if DevTools.god_mode else "off"), func() -> String:
		DevTools.god_mode = not DevTools.god_mode
		return "God mode on. Nothing can hurt you. Except the reviews." if DevTools.god_mode else "God mode off. Mortality restored.")
	_dev_button(grid, "+1 level", func() -> String:
		for p in players:
			var pc := p as PlayerCharacter
			DevTools.reach_level(pc, pc.experience.level + 1)
		return "Everyone gained a level. Press the level-up key to spend it.")
	_dev_button(grid, "Full heal", func() -> String:
		for p in players:
			var pc := p as PlayerCharacter
			pc.health.heal(pc.health.max_health)
			pc.mana.fill()
		return "Health and mana full.")
	_dev_button(grid, "+$500", func() -> String:
		for p in players:
			(p as PlayerCharacter).gold += 500
		return "+$500 each. Don't spend it all on dignity.")
	_dev_button(grid, "Random item", func() -> String:
		for p in players:
			DevTools.grant_items(p as PlayerCharacter, 1, run.depth if run else 1)
		return "One random item each (worn if the slot was empty, else in the bag).")
	_dev_button(grid, "+10 ammo", func() -> String:
		for p in players:
			DevTools.grant_ammo(p as PlayerCharacter, 10)
		return "+10 of every special ammo.")
	_dev_button(grid, "Max hype", func() -> String:
		for p in players:
			(p as PlayerCharacter).add_hype(&"boss_kill", 3.0)
		return "The crowd is on its feet. Use the finisher.")
	_dev_button(grid, "Skills to rank 5", func() -> String:
		for p in players:
			DevTools.grant_ranks(p as PlayerCharacter, 5)
		return "Whole class skill pool learned at rank 5 (needs a class).")
	_dev_button(grid, "+R500 Residuals", func() -> String:
		Profile.active.residuals += 500
		Profile.active.residuals_total += 500
		Profile.active.save()
		return "+R500 Residuals (career). Spend them in The Lot.")
	if run == null or not scene.has_method("load_floor"):
		return
	_page_box.add_child(_text("THIS FLOOR", 9, GOLD))
	var floor_grid := _dev_grid()
	_dev_button(floor_grid, "Kill all enemies", func() -> String:
		return "%d enemies removed from the cast list." % DevTools.kill_all(get_tree()))
	_dev_button(floor_grid, "Reveal map", func() -> String:
		var fog := get_tree().get_first_node_in_group("fog_of_war") as FogOfWar
		if fog:
			fog.set_mode(VisionGrid.Mode.OFF)
		return "Fog off (Settings > Admin or F4 brings it back).")
	_dev_button(floor_grid, "Teleport to exit", func() -> String:
		var exit := get_tree().get_first_node_in_group("stairs") as Node2D
		if exit == null:
			return "No exit on this floor."
		for p in players:
			(p as Node2D).global_position = exit.global_position + Vector2(0, 24)
		return "Next to the exit. Resume and walk in.")
	if _dev_floor <= 0:
		_dev_floor = mini(run.depth + 1, run.season_floors)
	var jump := HBoxContainer.new()
	jump.add_theme_constant_override("separation", 4)
	_page_box.add_child(jump)
	jump.add_child(_text("Jump to floor:", 8, Color(0.9, 0.9, 1.0)))
	for step: int in [-1, 1]:
		var b := _button("-" if step < 0 else "+", 8)
		b.custom_minimum_size = Vector2(20, 0)
		b.pressed.connect(func() -> void:
			_dev_floor = clampi(_dev_floor + step, 1, run.season_floors)
			_show_page("dev"))
		jump.add_child(b)
	var go := _button("Go to floor %d of %d%s" % [_dev_floor, run.season_floors,
		" (finale)" if _dev_floor == run.season_floors else ""], 8)
	go.pressed.connect(func() -> void:
		var target := _dev_floor
		_dev_floor = 0
		scene.load_floor(run.run_seed, target))
	jump.add_child(go)


func _dev_grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 3)
	_page_box.add_child(grid)
	return grid


## A dev action button: runs `action` (which returns a status line) and redraws the page.
func _dev_button(parent: Control, label: String, action: Callable) -> void:
	var b := _button(label, 8)
	b.custom_minimum_size = Vector2(PAGE_WIDTH / 3.0 - 4.0, 0)
	b.pressed.connect(func() -> void:
		var line: String = action.call()
		if visible:
			_status.text = line
			_show_page("dev"))
	parent.add_child(b)


# --- Character (build, equipment, bag) ---

## Opens straight onto the Inventory page (the "character" key).
func open_character() -> void:
	open_page("inventory")


## Selects a page (shown now if the menu is open, else when the game pauses).
## "guide_armory" etc. open the Field Guide on that tab.
func open_page(id: String) -> void:
	if id.begins_with("guide_"):
		_guide_tab = id.trim_prefix("guide_")
		id = "guide"
	elif id.begins_with("notebook_"):
		_notebook_tab = id.trim_prefix("notebook_")
		id = "notebook"
	_page = id
	if visible:
		_show_page(id)


func _build_inventory_page() -> void:
	var pc := _character_player()
	if pc == null:
		_page_box.add_child(_text("No contestants. Bleak.", 9, DIM))
		return
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	var title := _text("", 10, GOLD)
	var refresh_title := func() -> void:
		title.text = "P%d  %s %s  -  $%d" % [pc.player_index + 1, pc.build.race_def().display_name,
			pc.build.class_def().display_name, pc.gold]
	refresh_title.call()
	head.add_child(title)
	if PlayerRegistry.count() > 1:
		var next := _button("Next contestant >", 8)
		next.pressed.connect(func() -> void:
			_char_index += 1
			_show_page("inventory"))
		head.add_child(next)
	_page_box.add_child(head)
	var panel := InventoryPanel.new().setup(pc, REMOTE_SELL_RATE)
	panel.changed.connect(refresh_title)
	panel.status.connect(func(text: String) -> void: _status.text = text)
	_page_box.add_child(panel)


func _character_player() -> PlayerCharacter:
	var players := PlayerRegistry.get_players()
	if players.is_empty():
		return null
	_char_index = posmod(_char_index, players.size())
	return players[_char_index] as PlayerCharacter


func _build_character_page() -> void:
	var pc := _character_player()
	if pc == null:
		_page_box.add_child(_text("No contestants. Bleak.", 9, DIM))
		return
	var b := pc.build
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	head.add_child(_text("P%d  %s %s  -  level %d  -  $%d" % [pc.player_index + 1, b.race_def().display_name,
		b.class_def().display_name, pc.experience.level, pc.gold], 10, GOLD))
	if PlayerRegistry.count() > 1:
		var next := _button("Next contestant >", 8)
		next.set_meta("focus_key", "next_contestant")
		next.pressed.connect(func() -> void:
			_char_index += 1
			_show_page("character"))
		head.add_child(next)
	_page_head.add_child(head)
	if b.picks > 0:
		_page_box.add_child(_text("%d level-up pick(s) banked: press %s in game." % [b.picks, Keybinds.short_label(&"level_up")],
			8, Color(0.55, 1.0, 0.75)))
	if b.stat_points > 0:
		var row := HBoxContainer.new()
		row.add_child(_text("%d attribute point(s):" % b.stat_points, 8, Color(0.55, 1.0, 0.75)))
		for a: StringName in Attributes.ALL:
			var plus := _button("+" + str(Attributes.SHORT[a]), 8)
			plus.pressed.connect(func() -> void:
				if pc.spend_stat_point(a):
					_show_page("character"))
			row.add_child(plus)
		_page_box.add_child(row)
	if not b.has_class():
		_page_box.add_child(_text("Unclassed. The Casting Call comes on floor %d." % _casting_floor(), 8, DIM))

	_page_box.add_child(_stat_table(pc))

	_page_box.add_child(_text("SKILLS", 9, GOLD))
	var basic := pc.basic_def()
	_page_box.add_child(_text("Attack [%s]: %s (rank %d)" % [Keybinds.short_label(&"attack"), basic.display_name,
		b.rank(basic.id)], 8, basic.color))
	for i in b.slots.size():
		var def := pc.slot_def(i)
		var key := Keybinds.short_label(StringName("skill_%d" % (i + 1)))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 3)
		_page_box.add_child(row)
		if def == null:
			var empty := _text("[%s] -- empty --" % key, 8, DIM)
			empty.custom_minimum_size = Vector2(SKILL_LABEL_WIDTH, 0)
			row.add_child(empty)
			continue
		var label := _text("[%s] %s  rank %d/%d  -  %d mana, %.1fs" % [key, def.display_name, b.rank(def.id), def.max_rank,
			int(def.mana_cost), pc.cooldown_total(def)], 8, def.color)
		label.custom_minimum_size = Vector2(SKILL_LABEL_WIDTH, 0)
		row.add_child(label)
		_slot_action(row, pc, "Up", i > 0, func() -> bool: return b.swap_slots(i, i - 1))
		_slot_action(row, pc, "Down", i < b.slots.size() - 1, func() -> bool: return b.swap_slots(i, i + 1))
		_slot_action(row, pc, "Remove", true, func() -> bool: return b.unslot(i))
		_page_box.add_child(_wrapped("      " + def.summary(b.rank(def.id)), 7, Color(0.8, 0.8, 0.85)))
	var book := b.unslotted_skills()
	if not book.is_empty():
		_page_box.add_child(_text("SKILL BOOK (known, not slotted)", 9, GOLD))
		for id in book:
			var def := GameContent.skill(id)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 3)
			_page_box.add_child(row)
			var label := _text("%s  rank %d/%d  -  %d mana" % [def.display_name, b.rank(id), def.max_rank, int(def.mana_cost)],
				8, def.color.darkened(0.15))
			label.custom_minimum_size = Vector2(SKILL_LABEL_WIDTH, 0)
			row.add_child(label)
			_slot_action(row, pc, "Equip" if b.free_slot() >= 0 else "Equip (slots full)", b.free_slot() >= 0,
				func() -> bool: return b.slot_skill(id))
	_page_box.add_child(_wrapped("Reorder with Up / Down; Remove sends a skill to the skill book (still known, ranks kept). Full details in the Field Guide.",
		7, DIM))
	if not b.perks.is_empty():
		var perk_names := PackedStringArray()
		for id: StringName in b.perks:
			perk_names.append("%s x%d" % [Perks.find(id).get("name", String(id)), b.perk_count(id)])
		_page_box.add_child(_wrapped("Perks: " + ", ".join(perk_names), 8, Color(1.0, 0.8, 0.6)))

	var worn := PackedStringArray()
	for slot: StringName in Item.SLOTS:
		var item := b.equipped(slot)
		if item:
			worn.append(item.name)
	_page_box.add_child(_text("GEAR", 9, GOLD))
	_page_box.add_child(_wrapped("Wearing: %s.  Bag %d/%d. Compare, wear and sell on the Inventory page (%s)." % [
		", ".join(worn) if not worn.is_empty() else "nothing", b.bag.size(), CharacterBuild.BAG_SIZE,
		Keybinds.short_label(&"character")], 8, Color(0.85, 0.85, 0.9)))

## The numbers that matter, in labelled blocks: what the attack button actually does (per hit, per
## second, with crits), then defense, resources, utility and attributes.
func _stat_table(pc: PlayerCharacter) -> Control:
	var s := pc.stats
	var r := pc.basic_attack_report()
	var hits: Array = r.hits
	var per_hit := ""
	if r.combo:
		per_hit = " / ".join(hits.map(func(h: int) -> String: return str(h))) + "  (combo)"
	elif not hits.is_empty():
		per_hit = str(hits[0]) + (" x%d" % hits.size() if hits.size() > 1 else "")
	var attack := [["Weapon attack", "%s [%s]" % [r.name, Keybinds.short_label(&"attack")]], ["Damage per hit", per_hit],
		["Hits per second", "%.1f" % r.per_second], ["Damage per second", "~%d" % roundi(r.dps)], ["Damage type", String(r.type).capitalize()]]
	if float(r.mana) > 0.0:
		attack.append(["Mana per attack", "%d" % int(r.mana)])
	var armor := s.get_value(StatBlock.ARMOR)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 6)
	var left := VBoxContainer.new()
	var right := VBoxContainer.new()
	for col: VBoxContainer in [left, right]:
		col.add_theme_constant_override("separation", 4)
		col.custom_minimum_size.x = (PAGE_WIDTH - 6) / 2.0
		columns.add_child(col)
	left.add_child(_stat_block("PRIMARY ATTACK", attack, Color(1.0, 0.75, 0.5)))
	left.add_child(_stat_block("OFFENSE", [["Damage", "x%.2f" % s.get_value(StatBlock.DAMAGE)],
		["Crit chance", "%d%%" % roundi(s.get_value(StatBlock.CRIT_CHANCE) * 100.0)],
		["Crit damage", "x%.2f" % s.get_value(StatBlock.CRIT_MULTIPLIER)],
		["Attack speed", "x%.2f" % pc.basic_attack_speed()], ["Skill cooldowns", "x%.2f" % s.get_value(StatBlock.COOLDOWN_RATE)]],
		Color(1.0, 0.6, 0.55)))
	right.add_child(_stat_block("DEFENSE", [["Health", "%d / %d" % [pc.health.current, pc.health.max_health]],
		["Armor", "%d  (-%d%% damage)" % [int(armor), roundi((1.0 - Damage.mitigate(1.0, armor)) * 100.0)]],
		["Dodge cooldown", "%.1fs" % pc.dodge_cooldown_total()]], Color(0.6, 0.85, 1.0)))
	right.add_child(_stat_block("RESOURCES & UTILITY", [["Mana", "%d (+%.1f/s)" % [int(pc.mana.maximum), s.get_value(StatBlock.MANA_REGEN)]],
		["Move speed", "%d" % int(s.get_value(StatBlock.MOVE_SPEED))],
		["Gold find", "+%d%%" % roundi((s.get_value(StatBlock.GOLD_FIND) - 1.0) * 100.0)],
		["Shop prices", "x%.2f" % Attributes.price_multiplier(s)]], Color(0.6, 1.0, 0.7)))
	var attrs: Array = []
	for a in Attributes.ALL:
		attrs.append([String(a).capitalize(), "%d" % int(s.get_value(a))])
	right.add_child(_stat_block("ATTRIBUTES", attrs, Color(0.85, 0.75, 1.0)))
	return columns


func _stat_block(title: String, rows: Array, color: Color) -> PanelContainer:
	var card := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.09, 0.14, 0.9)
	style.border_color = Color(color, 0.7)
	style.border_width_top = 1
	style.set_content_margin_all(3)
	style.content_margin_left = 5
	style.content_margin_right = 5
	card.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	card.add_child(box)
	box.add_child(_text(title, 8, color))
	for row: Array in rows:
		var line := HBoxContainer.new()
		var name := _text(row[0], 7, Color(0.7, 0.7, 0.78))
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(name)
		line.add_child(_text(row[1], 7, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT))
		box.add_child(line)
	return card


## A small button on a skill row: runs the edit, then re-derives the build and redraws the page.
func _slot_action(row: HBoxContainer, pc: PlayerCharacter, label: String, enabled: bool, edit: Callable) -> void:
	var b := _button(label, 7)
	b.disabled = not enabled
	b.pressed.connect(func() -> void:
		if edit.call():
			pc.refresh_build()
		_show_page(_page))
	row.add_child(b)


func _casting_floor() -> int:
	var director := get_tree().get_first_node_in_group("run_director") as RunDirector
	return director.org.casting_call_floor if director else 2


# --- The Show (season goals, floor quests, sets) ---

const STATE_COLORS := {&"info": Color(0.75, 0.85, 1.0), &"on_track": Color(0.5, 0.95, 0.55), &"blown": Color(1.0, 0.45, 0.4), &"done": GOLD}


func _build_show_page() -> void:
	var director := get_tree().get_first_node_in_group("run_director") as RunDirector
	if director == null or director.run == null:
		_page_box.add_child(_wrapped("No show tonight. This is the trial arena; nobody is watching, which is the nicest thing about it.", 8, Color.WHITE))
		return
	var org := director.org
	var run := director.run
	_page_head.add_child(_text(org.display_name.to_upper(), 11, org.accent))
	_page_head.add_child(_text("Show-runner: %s   |   %s   |   Floor %d of %d" % [org.showrunner_name, org.genre, run.depth, run.season_floors], 8, DIM))
	_page_box.add_child(_wrapped(org.tagline, 8, Color(0.85, 0.85, 0.9)))
	_page_box.add_child(_text("OBJECTIVES", 9, GOLD))
	for row: Dictionary in ShowObjectives.rows(org, run, director.floor_ambushes, director.clock.left, director.clock.duration, director.clean_exit_xp()):
		_page_box.add_child(_objective_card(row))
	_page_box.add_child(_text("THE SETS", 9, GOLD))
	var first := {}
	var last := {}
	for d in range(1, run.season_floors + 1):
		var b := org.biome_for(d)
		if not first.has(b):
			first[b] = d
		last[b] = d
	for b: BiomeDefinition in org.biomes:
		if not first.has(b):
			continue
		var here := org.biome_for(run.depth) == b
		var floors := "Floor %d" % first[b] if first[b] == last[b] else "Floors %d-%d" % [first[b], last[b]]
		var filmed: bool = run.depth >= int(first[b])
		_page_box.add_child(_text("%s:  %s%s" % [floors, b.display_name if filmed else "???", "   < you are here" if here else ""], 8,
			GOLD if here else (Color.WHITE if filmed else DIM)))
		if filmed and b.blurb != "":
			_page_box.add_child(_wrapped(b.blurb, 7, Color(0.7, 0.7, 0.78)))


func _objective_card(row: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	var color: Color = STATE_COLORS.get(row.state, Color.WHITE)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.09, 0.14, 0.9)
	style.border_color = color
	style.border_width_left = 2
	style.set_content_margin_all(3)
	style.content_margin_left = 6
	card.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	card.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	var title := _text(String(row.title), 9, Color.WHITE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	if String(row.status) != "":
		head.add_child(_text(String(row.status), 8, color, HORIZONTAL_ALIGNMENT_RIGHT))
	var text := _wrapped(String(row.text), 7, Color(0.82, 0.82, 0.88))
	text.custom_minimum_size.x = PAGE_WIDTH - 12
	box.add_child(text)
	return card


# --- Field Guide (skills, armory, bestiary) and notebook ---

func _build_guide_page() -> void:
	var tabs: Array = []
	var current := ""
	for tab: Array in GUIDE_TABS:
		var locked: bool = tab[0] == "tree" and not _tree_unlocked()
		tabs.append([tab[0], tab[1] + (" (?)" if locked else ""), DIM if locked else TAB_COLOR])
		if tab[0] == _guide_tab:
			current = tab[1]
	_head_title("FIELD GUIDE", current)
	_tab_row(tabs, _guide_tab, func(id: String) -> void:
		_guide_tab = id
		_show_page("guide"), "guide_")
	match _guide_tab:
		"armory": _build_armory_tab()
		"bestiary": _build_bestiary_tab()
		"tree": _build_tree_tab()
		_: _build_skills_tab()


func _build_skills_tab() -> void:
	var pc := _character_player()
	if pc == null:
		_page_box.add_child(_text("No contestants. Bleak.", 9, DIM))
		return
	var b := pc.build
	_page_box.add_child(_wrapped("Your licensed abilities, as filed with the System AI. Numbers are at your current rank and stats.", 8, Color(0.7, 0.7, 0.75)))
	var known: Array[StringName] = [b.basic_attack(), b.dodge_skill()]
	for s in b.slots:
		if s != &"":
			known.append(s)
	known.append_array(b.unslotted_skills())
	for id in known:
		_skill_entry(pc, GameContent.skill(id), true)
	var tree: Array[StringName] = []
	for id in b.class_def().skill_pool:
		if not b.knows(id):
			tree.append(id)
	var general: Array[StringName] = []
	for id in GameContent.generic_skills():
		if not b.knows(id) and not tree.has(id):
			general.append(id)
	if not tree.is_empty():
		_page_box.add_child(_text("%s TREE, NOT YET LEARNED (level-up cards)" % b.class_def().display_name.to_upper(), 9, GOLD))
		for id in tree:
			_skill_entry(pc, GameContent.skill(id), false)
	if not general.is_empty():
		_page_box.add_child(_text("GENERAL SKILLS, NOT YET LEARNED (level-up cards, licenses)", 9, GOLD))
		for id in general:
			_skill_entry(pc, GameContent.skill(id), false)


func _skill_entry(pc: PlayerCharacter, def: SkillDefinition, known: bool) -> void:
	if def == null:
		return
	var b := pc.build
	var rank := maxi(1, b.rank(def.id))
	var where := ""
	if def.id == b.basic_attack():
		where = "from your weapon [%s]" % Keybinds.short_label(&"attack")
	elif def.id == b.dodge_skill():
		where = "your dodge [%s]" % Keybinds.short_label(&"dodge")
	elif b.slots.has(def.id):
		where = "slot %d [%s]" % [b.slots.find(def.id) + 1, Keybinds.short_label(StringName("skill_%d" % (b.slots.find(def.id) + 1)))]
	elif known:
		where = "skill book"
	var head := "%s   rank %d/%d" % [def.display_name.to_upper(), b.rank(def.id), def.max_rank] if known else def.display_name.to_upper()
	head += "   -   " + def.category_name()
	if where != "":
		head += "   -   " + where
	elif not known and not b.requirement_met(def.id):
		head += "   -   " + def.requirement_text()
	_page_box.add_child(_text(head, 9, def.color if known else def.color.darkened(0.45)))
	if not known:
		_page_box.add_child(_wrapped(def.description, 8, DIM))
		return
	_page_box.add_child(_wrapped(def.description, 8, Color.WHITE))
	var facts := PackedStringArray()
	if def.cooldown > 0.0:
		facts.append("your cooldown %.1fs" % pc.cooldown_total(def))
	if def.damage > 0.0:
		var p := def.params_at(rank)
		var spec := SkillCaster.make_spec(pc, def, p, float(p.damage))
		facts.append("~%d damage per hit for you" % roundi(spec.amount))
	if def.scaling != &"":
		facts.append("scales with " + str(Attributes.SHORT.get(def.scaling, def.scaling)))
	if def.noise > 0.0:
		facts.append("noise %d px" % int(def.noise))
	if not facts.is_empty():
		_page_box.add_child(_text("   ".join(facts), 8, Color(0.75, 0.85, 1.0)))
	_page_box.add_child(_wrapped(def.summary(rank), 7, Color(0.8, 0.8, 0.85)))


func _tree_unlocked() -> bool:
	return FieldNotes.active != null and FieldNotes.active.discoveries.has("skill_tree")


## Every class's kit and tree plus the general skills, drawn as a graphical tree (SkillTreeView), one
## group at a time, with a detail pane for the focused skill. Unlocked by the first level-up; unseen
## skills stay "???".
func _build_tree_tab() -> void:
	if not _tree_unlocked():
		_page_box.add_child(_text("??? - Redacted", 9, Color(0.5, 0.5, 0.55)))
		_page_box.add_child(_wrapped("The org chart is released to contestants on their first level-up. Go earn one.", 8, DIM))
		return
	var notes := FieldNotes.active
	var pc := _character_player()
	if pc:
		var held: Array[StringName] = [pc.build.basic_attack(), pc.build.dodge_skill()]
		held.append_array(pc.build.skills.keys())
		for id in held:
			if not notes.has_skill(id):
				notes.record_skill(id)
	var own: StringName = (pc.build.klass if pc.build.klass != &"" else GameContent.UNCLASSED) if pc else &""
	# Your class first, then the general skills, then everyone else's.
	var groups: Array[Dictionary] = []
	for order in 3:
		for group: Dictionary in SkillTree.groups(_casting_floor()):
			if (0 if group.id == own else (1 if group.id == &"general" else 2)) == order:
				groups.append(group)
	if _tree_group == &"" or not groups.any(func(g: Dictionary) -> bool: return g.id == _tree_group):
		_tree_group = groups[0].id if not groups.is_empty() else &""
	var seen := 0
	var total := 0
	var picker := HBoxContainer.new()
	picker.add_theme_constant_override("separation", 3)
	_page_head.add_child(picker)
	var current: Dictionary = {}
	for group: Dictionary in groups:
		for row: Dictionary in group.rows:
			total += 1
			seen += 1 if notes.has_skill(row.id) else 0
		var title: String = String(group.title).capitalize() + (" (you)" if group.id == own else "")
		var selected: bool = group.id == _tree_group
		var b := _tab_button(title, selected, group.color, "tree_" + String(group.id), 7)
		if selected:
			current = group
		b.pressed.connect(func() -> void:
			_tree_group = group.id
			_show_page("guide"))
		picker.add_child(b)
	var row_box := HBoxContainer.new()
	row_box.add_theme_constant_override("separation", 6)
	_page_box.add_child(row_box)
	var states := {}
	for row: Dictionary in current.get("rows", []):
		states[row.id] = _tree_state(pc, row.id, current.id == &"general" or current.id == own)
	var view := SkillTreeView.new().setup(current, states, TREE_VIEW_WIDTH)
	row_box.add_child(view)
	var detail_scroll := ScrollContainer.new()
	detail_scroll.custom_minimum_size = Vector2(PAGE_WIDTH - TREE_VIEW_WIDTH - 6, view.custom_minimum_size.y)
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	row_box.add_child(detail_scroll)
	var detail := VBoxContainer.new()
	detail.add_theme_constant_override("separation", 1)
	detail_scroll.add_child(detail)
	var show_detail := func(id: StringName) -> void:
		UiUtil.clear(detail)
		_tree_detail(detail, pc, id, current, states.get(id, {}), current.id == &"general" or current.id == own)
	view.node_focused.connect(show_detail)
	var first: StringName = current.rows[0].id if not current.get("rows", []).is_empty() else &""
	for row: Dictionary in current.get("rows", []):
		if states[row.id].held:
			first = row.id
			break
	if first != &"":
		show_detail.call(first)
	_page_box.add_child(_text("Skills on file: %d / %d.   Gold frame: yours.   Green: you can learn it now.   Lines: what unlocks what." % [seen, total], 6, DIM))


## {known, held, available, rank, max_rank} for one skill node.
func _tree_state(pc: PlayerCharacter, id: StringName, relevant: bool) -> Dictionary:
	var def := GameContent.skill(id)
	var st := {"known": FieldNotes.active.has_skill(id), "held": false, "available": false, "rank": 0,
		"max_rank": def.max_rank if def else 1}
	if pc == null or def == null:
		return st
	var b := pc.build
	st.held = id == b.basic_attack() or id == b.dodge_skill() or (b.knows(id) and not def.basic and not def.is_movement())
	st.rank = b.rank(id) if st.held else 0
	st.available = relevant and not st.held and not def.basic and not def.is_movement() and b.learnable_skills().has(id)
	return st


func _tree_detail(box: VBoxContainer, pc: PlayerCharacter, id: StringName, group: Dictionary, st: Dictionary, relevant: bool) -> void:
	var def := GameContent.skill(id)
	if def == null:
		return
	var width := PAGE_WIDTH - TREE_VIEW_WIDTH - 14
	var known: bool = st.get("known", false)
	var row: Dictionary = {}
	for r: Dictionary in group.get("rows", []):
		if r.id == id:
			row = r
	box.add_child(_text(def.display_name.to_upper() if known else "??? (REDACTED)", 9, def.color if known else DIM))
	var kind := def.category_name()
	if str(row.get("note", "")) != "":
		kind += "  -  " + str(row.note)
	box.add_child(InventoryPanel.detail_label(kind, 6, Color(0.7, 0.7, 0.78), width))
	if def.requires != &"":
		var req := GameContent.skill(def.requires)
		var req_name := req.display_name if req and FieldNotes.active.has_skill(req.id) else "???"
		box.add_child(InventoryPanel.detail_label("Needs %s%s" % [req_name, " rank %d" % def.requires_rank if def.requires_rank > 1 else ""],
			6, Color(0.9, 0.7, 0.5), width))
	var status := _tree_status(pc, def, relevant)
	if status[0] != "":
		box.add_child(InventoryPanel.detail_label(status[0], 7, status[1], width))
	if not known:
		box.add_child(InventoryPanel.detail_label("Not on file. You'll see it once it's offered, held, or sold to you.", 6, DIM, width))
		return
	box.add_child(InventoryPanel.detail_label(def.description, 6, Color(0.88, 0.88, 0.92), width))
	var ranks: Array = def.breakpoint_text.keys()
	ranks.sort()
	for r: Variant in ranks:
		var reached: bool = int(st.get("rank", 0)) >= int(r)
		box.add_child(InventoryPanel.detail_label("Rank %d: %s" % [int(r), def.breakpoint_text[r]], 6,
			GOLD if reached else Color(0.75, 0.85, 1.0), width))

## [text, colour] of where this contestant stands with a skill (empty for other classes' skills).
func _tree_status(pc: PlayerCharacter, def: SkillDefinition, relevant: bool) -> Array:
	if pc == null:
		return ["", DIM]
	var b := pc.build
	var held := def.id == b.basic_attack() or def.id == b.dodge_skill() or (b.knows(def.id) and not def.basic and not def.is_movement())
	if held:
		var rank := b.rank(def.id)
		return ["Yours: rank %d/%d" % [rank, def.max_rank], GOLD]
	if not relevant or def.basic or def.is_movement():
		return ["", DIM]
	if b.learnable_skills().has(def.id):
		return ["Available now on level-up cards" + (" and as a license" if def.generic else ""), Color(0.55, 1.0, 0.6)]
	return ["Locked", Color(0.75, 0.5, 0.45)]


func _build_armory_tab() -> void:
	var notes := FieldNotes.active
	var pc := _character_player()
	if notes and pc:
		# Class kit and anything carried counts as found, even if it never dropped.
		var carried: Array[StringName] = []
		for item: Item in pc.build.equipment.values():
			carried.append(item.base)
		for item: Item in pc.build.bag:
			carried.append(item.base)
		for id: Variant in pc.build.ammo:
			carried.append(StringName(str(id)))
		for id in carried:
			if not notes.has_found(id):
				notes.record_item(id)
	_page_box.add_child(_wrapped("Every piece of equipment you've touched, catalogued so I can bill you for it later. Entries persist between runs.", 8, Color(0.7, 0.7, 0.75)))
	var bases: Array = GameContent.item_bases().values()
	bases.sort_custom(func(a: ItemBaseDefinition, c: ItemBaseDefinition) -> bool:
		var sa := Item.SLOTS.find(a.slot)
		var sc := Item.SLOTS.find(c.slot)
		return sa < sc if sa != sc else a.display_name < c.display_name)
	var found := 0
	var heading := &""
	for def: ItemBaseDefinition in bases:
		if def.slot != heading:
			heading = def.slot
			_page_box.add_child(_text(String(Item.SLOT_LABELS[def.slot]).to_upper(), 9, GOLD))
		if notes == null or not notes.has_found(def.id):
			_page_box.add_child(_text("??? - not yet found%s" % ("" if def.drops else " (class kit)"), 8, Color(0.5, 0.5, 0.55)))
			continue
		found += 1
		var line := "%s   (%s)" % [def.display_name, def.family]
		if def.slot == &"weapon":
			var probe := Item.new()
			probe.slot = def.slot
			probe.attack_speed = def.attack_speed
			line += "   " + probe.speed_text() + "   " + Item.attack_label(GameContent.skill(def.basic_attack))
		_page_box.add_child(_text(line, 8, def.color.lightened(0.3)))
		var mods := PackedStringArray()
		for m in def.implicits:
			mods.append(ModifierText.describe_text(m))
		_page_box.add_child(_wrapped("%s  -  %s" % [", ".join(mods), def.description], 7, Color(0.85, 0.85, 0.9)))
	_page_box.add_child(_text("SPECIAL AMMO", 9, GOLD))
	for ammo: AmmoDefinition in GameContent.ammo_list():
		if notes == null or not notes.has_found(ammo.id):
			_page_box.add_child(_text("??? - not yet found", 8, Color(0.5, 0.5, 0.55)))
			continue
		found += 1
		_page_box.add_child(_text("%s   %s" % [ammo.display_name, ammo.short_effect()], 8, ammo.color))
		_page_box.add_child(_wrapped(ammo.description, 7, Color(0.85, 0.85, 0.9)))
	_page_box.add_child(_text("Catalogued %d / %d." % [found, bases.size() + GameContent.ammo().size()], 8, DIM))


## Every species, filed by family (tabs in the header): a list on the left ("???" until met) and the
## focused one's page on the right. Entries persist between runs.
func _build_bestiary_tab() -> void:
	var notes := FieldNotes.active
	var all := _all_enemies()
	var fams: Array = []
	for id: StringName in EnemyDefinition.FAMILIES:
		var known := all.filter(func(d: EnemyDefinition) -> bool: return d.family == id and notes != null and notes.has_seen(d.id)).size()
		fams.append([String(id), String(EnemyDefinition.FAMILIES[id][0]).trim_prefix("The "), BEAST_COLOR if known > 0 else DIM])
	if not EnemyDefinition.FAMILIES.has(StringName(_beast_family)):
		_beast_family = "workforce"
	_tab_row(fams, _beast_family, func(id: String) -> void:
		_beast_family = id
		_show_page("guide"), "family_", 7)
	var family := StringName(_beast_family)
	var members := all.filter(func(d: EnemyDefinition) -> bool: return d.family == family)
	members.sort_custom(func(a: EnemyDefinition, c: EnemyDefinition) -> bool:
		var ab := a.behavior == &"boss"
		var cb := c.behavior == &"boss"
		return a.display_name < c.display_name if ab == cb else cb)
	_page_box.add_child(_wrapped(String(EnemyDefinition.FAMILIES[family][1]), 7, Color(0.7, 0.7, 0.75)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_page_box.add_child(row)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 2)
	list.custom_minimum_size.x = BEAST_LIST_WIDTH
	row.add_child(list)
	var detail := VBoxContainer.new()
	detail.add_theme_constant_override("separation", 2)
	detail.custom_minimum_size.x = PAGE_WIDTH - BEAST_LIST_WIDTH - 6
	row.add_child(detail)
	var sets := _enemy_sets()
	var show_entry := func(def: EnemyDefinition) -> void:
		_beast_id = def.id
		UiUtil.clear(detail)
		_bestiary_detail(detail, def, sets.get(def.id, []))
	var first: EnemyDefinition = null
	for def: EnemyDefinition in members:
		var known := notes != null and notes.has_seen(def.id)
		var b := _button((def.display_name if known else "???") + ("  (boss)" if known and def.behavior == &"boss" else ""), 8)
		b.custom_minimum_size.x = BEAST_LIST_WIDTH
		b.set_meta("focus_key", "beast_" + String(def.id))
		b.add_theme_color_override("font_color", (BOSS_COLOR if def.behavior == &"boss" else BEAST_COLOR) if known else DIM)
		b.focus_entered.connect(show_entry.bind(def))
		b.mouse_entered.connect(show_entry.bind(def))
		list.add_child(b)
		if first == null or def.id == _beast_id:
			first = def
	if first:
		show_entry.call(first)
	var seen := all.filter(func(d: EnemyDefinition) -> bool: return notes != null and notes.has_seen(d.id)).size()
	_page_box.add_child(_text("Species on file: %d / %d.   Numbers are base values; shows and deeper floors scale them up." % [seen, all.size()], 6, DIM))


func _bestiary_detail(box: VBoxContainer, def: EnemyDefinition, sets: Array) -> void:
	var notes := FieldNotes.active
	var width := PAGE_WIDTH - BEAST_LIST_WIDTH - 14
	var boss := def.behavior == &"boss"
	if notes == null or not notes.has_seen(def.id):
		box.add_child(_text("??? - NOT YET ENCOUNTERED", 9, DIM))
		var hint := "Filmed on %d set(s). It hasn't met you yet. Lucky it." % sets.size() if not sets.is_empty() \
			else "Turns up wherever someone raises the dead. Try not to be the reason."
		if boss:
			hint = "A season finale. You'll know it when it monologues at you."
		box.add_child(InventoryPanel.detail_label(hint, 7, DIM, width))
		return
	var entry: Dictionary = notes.bestiary[String(def.id)]
	box.add_child(_text(def.display_name.to_upper(), 10, def.color.lightened(0.35)))
	var tag := String(EnemyDefinition.FAMILIES[def.family][0]) + ("   -   SEASON BOSS" if boss else "")
	box.add_child(InventoryPanel.detail_label(tag, 7, BOSS_COLOR if boss else Color(0.7, 0.7, 0.78), width))
	box.add_child(InventoryPanel.detail_label(def.description, 7, Color(0.88, 0.88, 0.92), width))
	box.add_child(InventoryPanel.detail_label(def.attack_text(), 7, Color(1.0, 0.72, 0.55), width))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 0)
	var sneak := def.aggro_radius * PlayerCharacter.SNEAK_DETECTION_FACTOR
	for pair: Array in [["Health", "%d" % def.max_health], ["Hits for", "%d" % def.damage], ["Armor", "%d" % def.armor],
			["Speed", "%d" % def.move_speed], ["Notices", "%d px" % def.aggro_radius], ["Sneaking", "%d px" % sneak],
			["Seen", "%d" % int(entry.seen)], ["Killed", "%d" % int(entry.kills)]]:
		grid.add_child(_text(pair[0], 7, DIM))
		grid.add_child(_text(pair[1], 7, Color.WHITE))
	box.add_child(grid)
	if not sets.is_empty():
		box.add_child(InventoryPanel.detail_label("Filmed on: " + ", ".join(sets), 6, Color(0.75, 0.85, 1.0), width))
	elif def.family == &"rehired":
		box.add_child(InventoryPanel.detail_label("Filmed on: any set where someone raises the dead.", 6, Color(0.75, 0.85, 1.0), width))


## Every enemy on file, ghouls included (they aren't on any set's roster).
static func _all_enemies() -> Array[EnemyDefinition]:
	var out: Array[EnemyDefinition] = []
	var dir := DirAccess.open(ENEMY_DIR)
	if dir == null:
		return out
	for file in dir.get_files():
		file = file.trim_suffix(".remap")
		if file.ends_with(".tres"):
			var def := load(ENEMY_DIR + file) as EnemyDefinition
			if def:
				out.append(def)
	return out


## enemy id -> ["Set (Show)", ...]. A set's boss only counts on a show's final set (the only one it spawns on).
static func _enemy_sets() -> Dictionary:
	var out := {}
	for org: OrgDefinition in GameContent.org_list():
		for b: BiomeDefinition in org.biomes:
			var defs: Array = b.enemies.values()
			if b.boss and b == org.biomes.back():
				defs.append(b.boss)
			for d: Variant in defs:
				var def := d as EnemyDefinition
				if def == null:
					continue
				var where := "%s (%s)" % [b.display_name, org.display_name]
				var list: Array = out.get(def.id, [])
				if not list.has(where):
					list.append(where)
				out[def.id] = list
	return out


func _build_notebook_page() -> void:
	var current := ""
	for tab: Array in NOTEBOOK_TABS:
		if tab[0] == _notebook_tab:
			current = tab[1]
	_head_title("NOTEBOOK", current)
	var tabs: Array = []
	for tab: Array in NOTEBOOK_TABS:
		tabs.append([tab[0], tab[1], TAB_COLOR])
	_tab_row(tabs, _notebook_tab, func(id: String) -> void:
		_notebook_tab = id
		_show_page("notebook"), "notebook_")
	var notes := FieldNotes.active
	match _notebook_tab:
		"rules":
			_build_rulebook()
		"season":
			var run := ProgressTracker.run_book
			_page_box.add_child(_text("This season: %d kills   %d floors   %d deaths   %d ambushes" % [run.count(&"kills"),
				run.count(&"floors"), run.count(&"deaths"), run.count(&"ambushes")], 8, Color(0.85, 0.85, 0.95)))
			_achievement_section("ACHIEVEMENTS", run, Achievements.RUN)
			_one_off_section(run)
		"career":
			if notes == null:
				_page_box.add_child(_wrapped("No career on file. Nobody is keeping notes on this one.", 8, DIM))
				return
			_page_box.add_child(_text("Career: %d kills   %d floors   %d deaths   %d species" % [notes.career.count(&"kills"),
				notes.career.count(&"floors"), notes.career.count(&"deaths"), notes.species_count()], 8, Color(0.85, 0.85, 0.95)))
			_achievement_section("CAREER ACHIEVEMENTS", notes.career, Achievements.CAREER)
		_:
			_page_box.add_child(_wrapped("Things I have explained to you exactly once. Discover something and I file it here, under protest.", 7,
				Color(0.7, 0.7, 0.75)))
			for chapter: Array in FieldNotes.CHAPTERS:
				var ids: Array = chapter[1]
				var found := ids.filter(func(id: String) -> bool: return notes != null and notes.discoveries.has(id)).size()
				_page_box.add_child(_section_head(String(chapter[0]).to_upper(), "%d / %d" % [found, ids.size()]))
				for id: String in ids:
					if notes != null and notes.discoveries.has(id):
						_page_box.add_child(_objective_card({"title": FieldNotes.NOTEBOOK[id][0], "status": "", "state": &"info",
							"text": FieldNotes.NOTEBOOK[id][1]}))
					else:
						_page_box.add_child(_text("   ??? - undiscovered", 7, Color(0.5, 0.5, 0.55)))


## Orientation tips seen so far, by chapter, with the controls as currently bound.
func _build_rulebook() -> void:
	var seen: Dictionary = Profile.active.tips_seen if Profile.active else {}
	_page_box.add_child(_wrapped("Every rule I have explained to you, once, filed for the hard of hearing. Tips can be switched off or shown again in Settings > Video.", 7,
		Color(0.7, 0.7, 0.75)))
	for chapter: String in Orientation.CHAPTERS:
		var tips := Orientation.all().filter(func(t: Dictionary) -> bool: return str(t.get("chapter", "")) == chapter)
		var found := tips.filter(func(t: Dictionary) -> bool: return seen.has(str(t.id))).size()
		_page_box.add_child(_section_head(chapter.to_upper(), "%d / %d" % [found, tips.size()]))
		for tip: Dictionary in tips:
			if seen.has(str(tip.id)):
				_page_box.add_child(_objective_card({"title": TipCard.plain_text(str(tip.title)), "status": "", "state": &"info",
					"text": TipCard.plain_text(str(tip.text))}))
			else:
				_page_box.add_child(_text("   ??? - not explained yet", 7, Color(0.5, 0.5, 0.55)))


## Tiered achievements: unlocked ones as cards, locked ones as one line with progress.
func _achievement_section(title: String, book: AchievementBook, defs: Array) -> void:
	var unlocked := defs.filter(func(def: Dictionary) -> bool: return book.is_unlocked(StringName(def.id))).size()
	_page_box.add_child(_section_head(title, "%d / %d" % [unlocked, defs.size()]))
	if unlocked == 0:
		_page_box.add_child(_text("   Nothing yet. Shocking.", 7, DIM))
	for def: Dictionary in defs:
		if book.is_unlocked(StringName(def.id)):
			_page_box.add_child(_objective_card({"title": def.title, "status": "unlocked", "state": &"done", "text": def.text}))
	for def: Dictionary in defs:
		if not book.is_unlocked(StringName(def.id)):
			var counter := StringName(str(def.counter))
			_page_box.add_child(_text("   %s   -   %d / %d %s" % [def.title, mini(book.count(counter), int(def.at)), int(def.at),
				String(counter).replace("_", " ")], 7, Color(0.55, 0.55, 0.62)))


func _one_off_section(book: AchievementBook) -> void:
	var listed := Achievements.listed_one_offs()
	var got := listed.filter(func(id: String) -> bool: return book.is_unlocked(StringName(id))).size()
	_page_box.add_child(_section_head("ONE-OFFS", "%d / %d" % [got, listed.size()]))
	for id: String in listed:
		var entry: Array = Achievements.ONE_OFFS[id]
		if book.is_unlocked(StringName(id)):
			_page_box.add_child(_objective_card({"title": entry[0], "status": "unlocked", "state": &"done", "text": entry[1]}))
		else:
			_page_box.add_child(_text("   ??? - a secret, for now", 7, Color(0.5, 0.5, 0.55)))


# --- Header widgets ---

## Page title in the fixed header: "FIELD GUIDE  >  Bestiary", so it's always clear where you are.
func _head_title(title: String, sub: String = "") -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.add_child(_text(title, 10, GOLD))
	if sub != "":
		row.add_child(_text(">   " + sub, 9, Color(0.9, 0.88, 0.95)))
	_page_head.add_child(row)


## A row of tabs in the header. tabs: [id, label, colour]; picking one calls on_pick(id).
func _tab_row(tabs: Array, current: String, on_pick: Callable, prefix: String, font_size := 8) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	for tab: Array in tabs:
		var id: String = tab[0]
		var b := _tab_button(tab[1], id == current, tab[2], prefix + id, font_size)
		b.pressed.connect(func() -> void: on_pick.call(id))
		row.add_child(b)
	_page_head.add_child(row)
	return row


## A tab: the selected one is lit and underlined. Tagged with focus_key so focus survives the rebuild it triggers.
func _tab_button(label: String, selected: bool, color: Color, key: String, font_size := 8) -> Button:
	var b := _button(label, font_size)
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.set_meta("focus_key", key)
	b.add_theme_color_override("font_color", color if selected else color.darkened(0.4))
	b.add_theme_color_override("font_hover_color", color.lightened(0.2))
	b.add_theme_color_override("font_focus_color", color.lightened(0.25) if selected else Color.WHITE)
	if selected:
		for state: String in ["normal", "hover", "pressed", "focus"]:
			var style := (b.get_theme_stylebox(state) as StyleBoxFlat).duplicate() as StyleBoxFlat
			style.bg_color = Color(0.26, 0.21, 0.32, 0.95)
			style.border_color = GOLD if state == "focus" else color
			style.border_width_bottom = 2
			b.add_theme_stylebox_override(state, style)
	return b


## A chapter heading with a count on the right and a rule under it.
func _section_head(title: String, count: String) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	var row := HBoxContainer.new()
	var label := _text(title, 9, GOLD)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	row.add_child(_text(count, 8, DIM, HORIZONTAL_ALIGNMENT_RIGHT))
	row.custom_minimum_size.x = PAGE_WIDTH
	box.add_child(row)
	var rule := ColorRect.new()
	rule.color = Color(GOLD, 0.35)
	rule.custom_minimum_size = Vector2(PAGE_WIDTH, 1)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(rule)
	return box


# --- Widgets ---

func _button(label: String, font_size: int = 9) -> Button:
	var b := Button.new()
	b.text = label
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", UiUtil.font_size(font_size))
	b.focus_mode = Control.FOCUS_ALL
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.12, 0.1, 0.16, 0.9)
	normal.set_content_margin_all(2)
	normal.content_margin_left = 5
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.25, 0.2, 0.32, 0.95)
	var focus := hover.duplicate() as StyleBoxFlat
	focus.border_color = GOLD
	focus.set_border_width_all(1)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_stylebox_override("focus", focus)
	return b


func _wrapped(text: String, font_size: int, color: Color) -> Label:
	var label := _text(text, font_size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(PAGE_WIDTH, 0)
	return label


func _text(text: String, font_size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = align
	label.add_theme_font_size_override("font_size", UiUtil.font_size(font_size))
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
