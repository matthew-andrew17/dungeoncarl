class_name PauseMenu
extends PanelContainer
## The pause screen (owned by the HUD; shown while the tree is paused and no modal is open).
## Sidebar: Resume, Inventory (equipment and bag: compare, wear, take off, sell at the remote
## buyback rate), Character (stats and skills), Controls (rebindable keys), Bestiary, Notebook,
## Settings, New Season, Quit to Title, Exit Game. Works with mouse, keyboard (arrows / Enter) and gamepad (D-pad / A).
## Destructive entries ask for a second press. Rebinding: click a slot, press the new key or mouse
## button (Esc cancels, Backspace clears the slot).

const PAGE_WIDTH := 420.0
const PAGE_HEIGHT := 262.0
const CONFIRM_TIME := 3.0
const GOLD := Color(1.0, 0.85, 0.3)
const DIM := Color(0.55, 0.55, 0.6)
const SKILL_LABEL_WIDTH := 250.0
const GUIDE_TABS := [["skills", "Skills"], ["armory", "Armory"], ["bestiary", "Bestiary"]]
## Selling from the pause menu pays this share; the Green Room Concierge pays in full.
const REMOTE_SELL_RATE := 0.5
## Fixed (not rebindable) keys: [action, keyboard, gamepad].
const FIXED_CONTROLS := [
	["Aim", "Mouse", "Right stick"],
	["Move (gamepad)", "-", "Left stick / D-pad"],
	["Inspect enemy", "Hover / hit it", "Hit it"],
	["Use a Sponsor Bailout when dead", "Attack", "Attack"],
	["Join as new player", "-", "START"],
	["Pause menu", "Esc", "-"],
]
const ADMIN_CONTROLS := [
	["Debug overlay", "F3"],
	["Add bot player", "F2"],
	["Cycle fog mode", "F4"],
	["Fog radius +/-", "PgUp / PgDn"],
	["New floor (Shift: same seed)", "F5"],
	["Generation view / Type seed", "F6 / F7"],
	["Skip to next floor", "F8"],
]
## Gamepad buttons per rebindable action (fixed for now).
const PAD := {
	&"move_up": "Left stick / D-pad", &"move_down": "Left stick / D-pad", &"move_left": "Left stick / D-pad",
	&"move_right": "Left stick / D-pad", &"attack": "X", &"skill_1": "RB", &"skill_2": "Y", &"skill_3": "LB",
	&"skill_4": "RT", &"dodge": "A", &"sneak": "LT (hold)", &"interact": "B", &"potion": "Back",
	&"mana_potion": "R3", &"level_up": "L3", &"character": "-", &"map": "-",
}

## Enemy types for the bestiary page.
var roster: Array[EnemyDefinition] = []
var _sections: Array[Dictionary] = []
var _page := "controls"
var _page_box: VBoxContainer
var _scroll: ScrollContainer
var _info: Label
var _status: Label
var _buttons := {}
## [action, slot] while waiting for a key press to rebind; empty otherwise.
var _capture: Array = []
var _capture_button: Button
var _confirm_id := ""
var _confirm_left := 0.0
## Whose sheet the Character page shows.
var _char_index := 0
var _guide_tab := "skills"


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
		{"id": "controls", "label": "Controls", "page": true},
		{"id": "guide", "label": "Field Guide", "page": true},
		{"id": "notebook", "label": "Notebook", "page": true},
		{"id": "settings", "label": "Settings", "page": true},
		{"id": "new_season", "label": "New Season", "confirm": "Abandon this run and start over?"},
		{"id": "title", "label": "Quit to Title", "confirm": "Back to the title? You'll resume from the last save."},
		{"id": "exit", "label": "Exit Game", "confirm": "Quit to desktop? You'll resume from the last save."},
	]
	for s in _sections:
		if s.id == "new_season":
			side.add_child(HSeparator.new())
		var b := _button(s.label)
		b.pressed.connect(_on_section.bind(String(s.id)))
		side.add_child(b)
		_buttons[s.id] = b

	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(PAGE_WIDTH + 12, PAGE_HEIGHT)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	row.add_child(_scroll)
	_page_box = VBoxContainer.new()
	_page_box.add_theme_constant_override("separation", 3)
	_scroll.add_child(_page_box)
	_status = _text("", 8, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	outer.add_child(_status)
	visibility_changed.connect(_on_visibility_changed)


func is_capturing() -> bool:
	return not _capture.is_empty()


func _on_visibility_changed() -> void:
	if not visible:
		_cancel_capture()
		_confirm_id = ""
		return
	_refresh_info()
	_show_page(_page)
	(_buttons.resume as Button).grab_focus.call_deferred()


func _process(delta: float) -> void:
	if not visible:
		return
	if _confirm_left > 0.0:
		_confirm_left -= delta
		if _confirm_left <= 0.0:
			_confirm_id = ""
			_status.text = ""
			_refresh_labels()


func _input(event: InputEvent) -> void:
	if not visible or _capture.is_empty():
		return
	var key := event as InputEventKey
	if key and key.pressed and not key.echo:
		if key.keycode == KEY_ESCAPE:
			_cancel_capture()
		elif key.keycode == KEY_BACKSPACE or key.keycode == KEY_DELETE:
			_bind("")
		else:
			_bind(Keybinds.code_for_event(event))
		get_viewport().set_input_as_handled()
		return
	var mouse := event as InputEventMouseButton
	if mouse and mouse.pressed:
		var code := Keybinds.code_for_event(event)
		if code != "":
			_bind(code)
			get_viewport().set_input_as_handled()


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
			PlayerInput.block_mouse_until_release()
			get_tree().paused = false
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
	_page = id
	_cancel_capture()
	_refresh_labels()
	for child in _page_box.get_children():
		child.free()
	match id:
		"inventory": _build_inventory_page()
		"character": _build_character_page()
		"controls": _build_controls_page()
		"guide": _build_guide_page()
		"notebook": _build_notebook_page()
		"settings": _build_settings_page()
	_restore_scroll.call_deferred(keep_scroll)


func _restore_scroll(value: int) -> void:
	_scroll.scroll_vertical = value


# --- Controls (rebinding) ---

func _build_controls_page() -> void:
	_page_box.add_child(_wrapped("Click a key to rebind it, then press the new key or mouse button. Esc cancels, Backspace clears. Saved automatically.", 8, Color(0.7, 0.7, 0.75)))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 1)
	_page_box.add_child(grid)
	for heading: String in ["Action", "Key", "Alt key", "Gamepad"]:
		grid.add_child(_text(heading, 9, GOLD))
	for action in Keybinds.actions():
		grid.add_child(_text(Keybinds.action_label(action), 8, Color(0.9, 0.9, 1.0)))
		var codes := Keybinds.bindings(action)
		for slot in Keybinds.SLOTS:
			var b := _button(Keybinds.code_label(codes[slot]) if codes[slot] != "" else "-", 8)
			b.custom_minimum_size = Vector2(58, 0)
			b.pressed.connect(_start_capture.bind(action, slot, b))
			grid.add_child(b)
		grid.add_child(_text(PAD.get(action, "-"), 8, DIM))
	for row: Array in FIXED_CONTROLS:
		grid.add_child(_text(row[0], 8, Color(0.9, 0.9, 1.0)))
		grid.add_child(_text(row[1], 8, DIM))
		grid.add_child(_text("", 8, DIM))
		grid.add_child(_text(row[2], 8, DIM))
	var reset := _button("Reset to defaults", 8)
	reset.pressed.connect(func() -> void:
		Keybinds.reset_defaults()
		_status.text = "Controls reset. Your muscle memory is your own problem."
		_show_page("controls"))
	_page_box.add_child(reset)
	_page_box.add_child(_text("ADMIN / DEBUG (fixed)", 9, GOLD))
	var admin := GridContainer.new()
	admin.columns = 2
	admin.add_theme_constant_override("h_separation", 14)
	_page_box.add_child(admin)
	for row: Array in ADMIN_CONTROLS:
		admin.add_child(_text(row[0], 8, Color(0.9, 0.9, 1.0)))
		admin.add_child(_text(row[1], 8, DIM))


func _start_capture(action: StringName, slot: int, button: Button) -> void:
	_cancel_capture()
	_capture = [action, slot]
	_capture_button = button
	button.text = "press..."
	_status.text = "Press a key or mouse button for '%s' (Esc cancels, Backspace clears)." % Keybinds.action_label(action)


func _bind(code: String) -> void:
	if _capture.is_empty():
		return
	if code != "" and Keybinds.is_reserved(code):
		_status.text = "%s is reserved. Pick something else." % Keybinds.code_label(code)
		return
	var action: StringName = _capture[0]
	Keybinds.set_binding(action, int(_capture[1]), code)
	_status.text = "%s: %s" % [Keybinds.action_label(action), Keybinds.label(action)]
	_capture = []
	_capture_button = null
	_show_page.call_deferred("controls")


func _cancel_capture() -> void:
	if _capture.is_empty():
		return
	_capture = []
	if is_instance_valid(_capture_button):
		_show_page.call_deferred("controls")
	_capture_button = null


# --- Settings ---

func _build_settings_page() -> void:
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


# --- Character (build, equipment, bag) ---

## Opens straight onto the Inventory page (the "character" key).
func open_character() -> void:
	open_page("inventory")


## Selects a page for the next time the menu shows (it rebuilds when the game pauses).
## "guide_armory" etc. open the Field Guide on that tab.
func open_page(id: String) -> void:
	if id.begins_with("guide_"):
		_guide_tab = id.trim_prefix("guide_")
		id = "guide"
	_page = id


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
	head.add_child(_text("P%d  %s %s  -  level %d  -  $%d" % [pc.player_index + 1, b.race_def().display_name,
		b.class_def().display_name, pc.experience.level, pc.gold], 10, GOLD))
	if PlayerRegistry.count() > 1:
		var next := _button("Next contestant >", 8)
		next.pressed.connect(func() -> void:
			_char_index += 1
			_show_page("character"))
		head.add_child(next)
	_page_box.add_child(head)
	if b.picks > 0:
		_page_box.add_child(_text("%d level-up pick(s) banked: press %s in game." % [b.picks, Keybinds.short_label(&"level_up")],
			8, Color(0.55, 1.0, 0.75)))
	elif not b.has_class():
		_page_box.add_child(_text("Unclassed. The Casting Call comes on floor %d." % _casting_floor(), 8, DIM))

	var s := pc.stats
	var attrs := PackedStringArray()
	for a in Attributes.ALL:
		attrs.append("%s %d" % [Attributes.SHORT[a], int(s.get_value(a))])
	_page_box.add_child(_text("   ".join(attrs), 9, Color(0.75, 0.9, 1.0)))
	_page_box.add_child(_text("HP %d  |  Mana %d (+%.1f/s)  |  Armor %d  |  Damage x%.2f  |  Crit %d%%  |  Attack speed x%.2f" % [
		pc.health.max_health, int(pc.mana.maximum), s.get_value(StatBlock.MANA_REGEN), int(s.get_value(StatBlock.ARMOR)),
		s.get_value(StatBlock.DAMAGE), roundi(s.get_value(StatBlock.CRIT_CHANCE) * 100.0), s.get_value(StatBlock.ATTACK_SPEED)],
		8, Color.WHITE))
	_page_box.add_child(_text("Cooldowns x%.2f  |  Gold find +%d%%  |  Shop prices x%.2f  |  Speed %d" % [
		s.get_value(StatBlock.COOLDOWN_RATE), roundi((s.get_value(StatBlock.GOLD_FIND) - 1.0) * 100.0),
		Attributes.price_multiplier(s), int(s.get_value(StatBlock.MOVE_SPEED))], 8, Color.WHITE))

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


# --- Field Guide (skills, armory, bestiary) and notebook ---

func _build_guide_page() -> void:
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	_page_box.add_child(tabs)
	for tab: Array in GUIDE_TABS:
		var b := _button(tab[1], 9)
		b.add_theme_color_override("font_color", GOLD if _guide_tab == tab[0] else Color.WHITE)
		b.pressed.connect(func() -> void:
			_guide_tab = tab[0]
			_show_page("guide"))
		tabs.add_child(b)
	match _guide_tab:
		"armory": _build_armory_tab()
		"bestiary": _build_bestiary_tab()
		_: _build_skills_tab()


func _build_skills_tab() -> void:
	var pc := _character_player()
	if pc == null:
		_page_box.add_child(_text("No contestants. Bleak.", 9, DIM))
		return
	var b := pc.build
	_page_box.add_child(_wrapped("Your licensed abilities, as filed with the System AI. Numbers are at your current rank and stats.", 8, Color(0.7, 0.7, 0.75)))
	var known: Array[StringName] = [b.basic_attack()]
	for s in b.slots:
		if s != &"":
			known.append(s)
	known.append_array(b.unslotted_skills())
	for id in known:
		_skill_entry(pc, GameContent.skill(id), true)
	var unknown: Array[StringName] = []
	for id in b.class_def().skill_pool:
		if not b.knows(id):
			unknown.append(id)
	for id in GameContent.generic_skills():
		if not b.knows(id) and not unknown.has(id):
			unknown.append(id)
	if not unknown.is_empty():
		_page_box.add_child(_text("NOT YET LEARNED (level-up cards, licenses)", 9, GOLD))
		for id in unknown:
			_skill_entry(pc, GameContent.skill(id), false)


func _skill_entry(pc: PlayerCharacter, def: SkillDefinition, known: bool) -> void:
	if def == null:
		return
	var b := pc.build
	var rank := maxi(1, b.rank(def.id))
	var where := ""
	if def.id == b.basic_attack():
		where = "basic attack [%s]" % Keybinds.short_label(&"attack")
	elif b.slots.has(def.id):
		where = "slot %d [%s]" % [b.slots.find(def.id) + 1, Keybinds.short_label(StringName("skill_%d" % (b.slots.find(def.id) + 1)))]
	elif known:
		where = "skill book"
	var head := "%s   rank %d/%d" % [def.display_name.to_upper(), b.rank(def.id), def.max_rank] if known else def.display_name.to_upper()
	if where != "":
		head += "   -   " + where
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
			line += "   " + probe.speed_text()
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


func _build_bestiary_tab() -> void:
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
	_page_box.add_child(_text("DISCOVERIES", 9, GOLD))
	for id: String in FieldNotes.NOTEBOOK:
		if notes and notes.discoveries.has(id):
			_page_box.add_child(_text(FieldNotes.NOTEBOOK[id][0], 8, Color(0.9, 0.9, 1.0)))
			_page_box.add_child(_wrapped(FieldNotes.NOTEBOOK[id][1], 8, Color.WHITE))
		else:
			_page_box.add_child(_text("??? - undiscovered", 8, Color(0.5, 0.5, 0.55)))
	var run := ProgressTracker.run_book
	_page_box.add_child(_text("THIS RUN: %d kills, %d floors, %d deaths" % [run.count(&"kills"), run.count(&"floors"),
		run.count(&"deaths")], 9, GOLD))
	_page_box.add_child(_wrapped(_achievement_list(run, Achievements.RUN), 8, Color.WHITE))
	if notes:
		_page_box.add_child(_text("CAREER: %d kills, %d floors, %d deaths, %d species" % [notes.career.count(&"kills"),
			notes.career.count(&"floors"), notes.career.count(&"deaths"), notes.species_count()], 9, GOLD))
		_page_box.add_child(_wrapped(_achievement_list(notes.career, Achievements.CAREER), 8, Color.WHITE))


func _achievement_list(book: AchievementBook, defs: Array) -> String:
	var titles: PackedStringArray = []
	for def: Dictionary in defs:
		if book.is_unlocked(StringName(def.id)):
			titles.append(def.title)
	var locked := defs.size() - titles.size()
	var text := ", ".join(titles) if not titles.is_empty() else "Nothing yet. Shocking."
	return "%s   (%d still locked)" % [text, locked]


# --- Widgets ---

func _button(label: String, font_size: int = 9) -> Button:
	var b := Button.new()
	b.text = label
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", font_size)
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
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
