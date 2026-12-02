class_name PauseMenu
extends PanelContainer
## The pause screen (owned by the HUD; shown while the tree is paused and no modal is open).
## Sidebar: Resume, Character (stats, skills, equipment and bag: wear / take off / sell), Controls (rebindable keys), Bestiary, Notebook, Settings, New Season, Quit to
## Title, Exit Game. Works with mouse, keyboard (arrows / Enter) and gamepad (D-pad / A).
## Destructive entries ask for a second press. Rebinding: click a slot, press the new key or mouse
## button (Esc cancels, Backspace clears the slot).

const PAGE_WIDTH := 420.0
const PAGE_HEIGHT := 262.0
const CONFIRM_TIME := 3.0
const GOLD := Color(1.0, 0.85, 0.3)
const DIM := Color(0.55, 0.55, 0.6)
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
		{"id": "character", "label": "Character", "page": true},
		{"id": "controls", "label": "Controls", "page": true},
		{"id": "bestiary", "label": "Bestiary", "page": true},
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
	_page = id
	_cancel_capture()
	_refresh_labels()
	for child in _page_box.get_children():
		child.free()
	_scroll.scroll_vertical = 0
	match id:
		"character": _build_character_page()
		"controls": _build_controls_page()
		"bestiary": _build_bestiary_page()
		"notebook": _build_notebook_page()
		"settings": _build_settings_page()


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

## Opens straight onto the Character page (the "character" key).
func open_character() -> void:
	_page = "character"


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
		if def == null:
			_page_box.add_child(_text("[%s] -- empty --" % key, 8, DIM))
			continue
		_page_box.add_child(_text("[%s] %s  rank %d/%d  -  %d mana, %.1fs" % [key, def.display_name, b.rank(def.id), def.max_rank,
			int(def.mana_cost), pc.cooldown_total(def)], 8, def.color))
		_page_box.add_child(_wrapped("      " + def.summary(b.rank(def.id)), 7, Color(0.8, 0.8, 0.85)))
	if not b.perks.is_empty():
		var perk_names := PackedStringArray()
		for id: StringName in b.perks:
			perk_names.append("%s x%d" % [Perks.find(id).get("name", String(id)), b.perk_count(id)])
		_page_box.add_child(_wrapped("Perks: " + ", ".join(perk_names), 8, Color(1.0, 0.8, 0.6)))

	_page_box.add_child(_text("EQUIPPED  (click to take off)", 9, GOLD))
	for slot: StringName in Item.SLOTS:
		var item := b.equipped(slot)
		if item == null:
			_page_box.add_child(_text("%s: -" % Item.SLOT_LABELS[slot], 8, DIM))
			continue
		var take_off := _button("%s: %s  (%s)" % [Item.SLOT_LABELS[slot], item.name, item.rarity_name()], 8)
		take_off.add_theme_color_override("font_color", item.color())
		take_off.tooltip_text = "\n".join(item.describe_lines())
		take_off.pressed.connect(func() -> void:
			if b.unequip(slot):
				pc.refresh_build()
			else:
				_status.text = "Bag full. Sell something; I take a cut."
			_show_page("character"))
		_page_box.add_child(take_off)
		_page_box.add_child(_wrapped("      " + ", ".join(item.describe_lines()), 7, Color(0.8, 0.8, 0.85)))

	_page_box.add_child(_text("BAG  %d/%d  (selling pays the System AI's buyback rate, anywhere)" % [b.bag.size(), CharacterBuild.BAG_SIZE], 9, GOLD))
	if b.bag.is_empty():
		_page_box.add_child(_text("Empty. Like your promises.", 8, DIM))
	for i in b.bag.size():
		var item: Item = b.bag[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		var wear := _button("Wear", 8)
		wear.pressed.connect(func() -> void:
			b.equip_from_bag(i)
			pc.refresh_build()
			_show_page("character"))
		row.add_child(wear)
		var sell := _button("Sell $%d" % item.sell_value(), 8)
		sell.pressed.connect(func() -> void:
			var paid := b.sell_from_bag(i)
			pc.gold += paid
			_status.text = "Sold for $%d. A steal. For me." % paid
			_show_page("character"))
		row.add_child(sell)
		var label := _text("%s %s  (%s, %s)" % ["+" if item.score() > _score_of(b.equipped(item.slot)) else " ", item.name,
			item.rarity_name(), Item.SLOT_LABELS[item.slot]], 8, item.color())
		label.tooltip_text = "\n".join(item.describe_lines())
		row.add_child(label)
		_page_box.add_child(row)
		_page_box.add_child(_wrapped("      " + ", ".join(item.describe_lines()), 7, Color(0.8, 0.8, 0.85)))


func _score_of(item: Item) -> float:
	return item.score() if item else -1.0


func _casting_floor() -> int:
	var director := get_tree().get_first_node_in_group("run_director") as RunDirector
	return director.org.casting_call_floor if director else 2


# --- Bestiary and notebook ---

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
