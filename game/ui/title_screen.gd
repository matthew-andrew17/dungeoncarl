class_name TitleScreen
extends Control
## Title and season select, built in code. A menu on the left (Continue, New Season, Show, Species, Quit),
## an info panel on the right that explains whatever is highlighted, and a drawn "on air" backdrop.
## Mouse: hover and click (right-click a picker to go back). Keyboard: W/S or arrows move, Enter /
## Space press, A/D or Q/E or left/right change the focused picker (species otherwise), C continues,
## Esc quits. Gamepad: D-pad, A press, LB/RB picker, Y continue. The show-runner and airing (season and
## rerun) apply to the next new season (RunState.chosen_org / chosen_season / chosen_rerun), the species
## to new contestants (RunState.chosen_race).
## Final art (painted key art, logo, music sting) is planned in ROADMAP "Title screen".

const GAME_SCENE := "res://world/main.tscn"
const GOLD := Term.AMBER
const DIM := Term.DIM
const SYSTEM_LINES := [
	"Welcome, contestant. Your consent was implied by your continued existence.",
	"Please remain calm. Calm contestants are easier to process.",
	"Reminder: the dungeon is not responsible for you. Nobody is.",
	"Your participation is mandatory. Your enjoyment is optional and untracked.",
]
const MENU_X := 36.0
## Top of the menu column, under the logo.
const MENU_Y := 92.0
const ROW_HEIGHT := 18.0
const ROW_FONT := 10
const INFO_X := 300.0
const INFO_WIDTH := 304.0
## The info panel never grows: long text scrolls inside it (right stick / wheel).
const INFO_HEIGHT := 222.0
const INFO_SCROLL_SPEED := 240.0

var _saved: RunState
var _buttons: Array[Button] = []
var _new_button: Button
var _race_button: Button
var _season_button: Button
var _org_button: Button
var _info_title: Label
var _info_body: Label
var _info_scroll: ScrollContainer
var _status: Label
var _confirm_new := false
var _time := 0.0
var _shot_path := ""
var _shot_frames := 0
var _options: PanelContainer
var _options_panel: ControlsPanel
var _options_pages := {}
var _options_tabs := {}
var _options_tab := "sound"
const OPTION_TABS: Array[String] = ["sound", "video", "controls", "game"]
var _options_status: Label
## Options tab to reopen after the title rebuilds itself (a career reset).
static var _reopen_tab := ""


func _ready() -> void:
	Keybinds.install_ui_actions()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = Term.theme()
	_saved = RunState.load_from() if RunState.has_save() else null
	Profile.ensure(false)
	DevTools.launch = {}
	add_child(TipTracker.new())
	var tips := TipCard.new()
	tips.spot = Rect2(300, 30, 304, 0)  # between the ON AIR sign and the info panel
	add_child(tips)
	get_tree().create_timer(0.3).timeout.connect(_title_tip)
	if _reopen_tab != "":
		_options_tab = _reopen_tab
		_reopen_tab = ""
		_open_options.call_deferred()
	for arg in OS.get_cmdline_user_args():
		if arg == "--dev-tools":
			Settings.override("dev_tools", true)
		if arg.begins_with("--screenshot="):
			_shot_path = arg.trim_prefix("--screenshot=")
		if arg.begins_with("--open=options"):
			var tab := arg.trim_prefix("--open=options").trim_prefix("_")
			if OPTION_TABS.has(tab):
				_options_tab = tab
			_open_options.call_deferred()

	var head := VBoxContainer.new()
	head.add_theme_constant_override("separation", -4)
	head.position = Vector2(MENU_X, 12)
	add_child(head)
	head.add_child(_label("// SYSTEM AI  -  CONTESTANT INTAKE TERMINAL", 8, DIM))
	for word: String in ["DUNGEON", "CRAWLER"]:
		var logo := _label(word, 22, Term.CYAN)
		logo.add_theme_color_override("font_shadow_color", Color(Term.MAGENTA, 0.55))
		logo.add_theme_constant_override("shadow_offset_x", 2)
		logo.add_theme_constant_override("shadow_offset_y", 0)
		logo.add_theme_constant_override("shadow_outline_size", 0)
		head.add_child(logo)
	head.add_child(_label("> working_title.exe", 9, GOLD))

	var menu := VBoxContainer.new()
	menu.add_theme_constant_override("separation", 1)
	menu.position = Vector2(MENU_X, MENU_Y)
	menu.custom_minimum_size.x = 220
	add_child(menu)
	if _saved:
		_add_button(menu, "Continue", Color(0.6, 1.0, 0.7), _continue, _info_continue)
	_new_button = _add_button(menu, "New Season", Color(1.0, 0.95, 0.7), _new_season, _info_new)
	_add_button(menu, "The Lot", Color(1.0, 0.7, 0.85), _go_to_lot, _info_lot)
	_org_button = _add_button(menu, "", Color(1.0, 0.75, 0.6), _cycle_org.bind(1), _info_org)
	_org_button.gui_input.connect(_on_picker_input.bind(_cycle_org))
	_season_button = _add_button(menu, "", Color(1.0, 0.85, 0.5), _cycle_season.bind(1), _info_season)
	_season_button.gui_input.connect(_on_picker_input.bind(_cycle_season))
	_race_button = _add_button(menu, "", Color(0.75, 0.9, 1.0), _cycle_race.bind(1), _info_race)
	_race_button.gui_input.connect(_on_picker_input.bind(_cycle_race))
	_add_button(menu, "Options", Color(0.85, 0.8, 1.0), _open_options, _info_options)
	_add_button(menu, "Quit", Color(0.75, 0.75, 0.8), get_tree().quit, _info_quit)
	_status = _label("", 8, Color(1.0, 0.6, 0.4))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.x = 220
	menu.add_child(_status)

	var info := PanelContainer.new()
	info.add_theme_stylebox_override("panel", Term.panel(10, 0.9))
	info.position = Vector2(INFO_X, 96)
	info.custom_minimum_size = Vector2(INFO_WIDTH, INFO_HEIGHT)
	info.size = info.custom_minimum_size
	info.clip_contents = true
	add_child(info)
	var info_box := VBoxContainer.new()
	info_box.add_theme_constant_override("separation", 6)
	info.add_child(info_box)
	_info_title = _label("", 12, GOLD)
	info_box.add_child(_info_title)
	_info_scroll = ScrollContainer.new()
	_info_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_info_scroll.custom_minimum_size = Vector2(INFO_WIDTH - 20, INFO_HEIGHT - 48)
	info_box.add_child(_info_scroll)
	_info_body = _label("", 8, Color(0.85, 0.87, 0.95))
	_info_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_body.custom_minimum_size.x = INFO_WIDTH - 32
	_info_scroll.add_child(_info_body)

	var line := _label("> SYSTEM: " + SYSTEM_LINES[Time.get_ticks_usec() % SYSTEM_LINES.size()], 8, GOLD)
	line.position = Vector2(MENU_X, 330)
	add_child(line)
	var hint := _label("Mouse, or W/S + Enter.  A/D: change show / species.  Esc: quit.  Pad: D-pad, A, left/right or LB/RB change, Y continue.", 7, DIM)
	hint.position = Vector2(MENU_X, 344)
	add_child(hint)

	_refresh_race()
	_refresh_org()
	_buttons[0].grab_focus()


func _add_button(parent: Control, text: String, color: Color, on_press: Callable, on_focus: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	# Rows sized so the whole menu (up to nine rows with Continue) fits above the System line at the
	# 640x360 base resolution, at any text size (playtest 2026-12-07: rows ran off the screen).
	var font := Term.size(ROW_FONT)
	b.custom_minimum_size = Vector2(220, maxf(ROW_HEIGHT, font + 4))
	b.add_theme_font_size_override("font_size", font)
	Term.style_button(b, true, 10)
	b.add_theme_color_override("font_color", Term.MID if color.s < 0.5 else color.darkened(0.15))
	b.pressed.connect(on_press)
	b.focus_entered.connect(on_focus)
	b.mouse_entered.connect(b.grab_focus)
	b.focus_exited.connect(func() -> void:
		if b == _new_button and _confirm_new:
			_confirm_new = false
			_new_button.text = "New Season")
	parent.add_child(b)
	_buttons.append(b)
	return b


# --- Actions ---

func _new_season() -> void:
	if _saved and not _confirm_new:
		_confirm_new = true
		_new_button.text = "New Season: sure?"
		_status.text = "Press again to replace your saved season. It will not be missed. By me."
		return
	begin_season()
	get_tree().change_scene_to_file(GAME_SCENE)


## A fresh season on the chosen show (title screen, The Lot's Stage Door). The caller changes scene.
static func begin_season() -> void:
	RunState.delete_save()
	var org := GameContent.org(RunState.chosen_org)
	var pick := chosen_airing(org.id)
	RunState.current = RunState.create(Time.get_ticks_usec() % 1000000, org, pick[0], pick[1])
	LotHub.pending = false
	ProgressTracker.start_run()


static func resume_season(saved: RunState) -> void:
	RunState.current = saved
	LotHub.pending = false
	ProgressTracker.run_book = AchievementBook.from_dict(saved.achievements)


## Options > Game > Launch season (Dev tools).
func _dev_launch(cfg: Dictionary) -> void:
	DevTools.launch_season(cfg)
	get_tree().change_scene_to_file(GAME_SCENE)


func _continue() -> void:
	if _saved == null:
		_status.text = "No saved season. You'd remember. Probably."
		return
	resume_season(_saved)
	get_tree().change_scene_to_file(GAME_SCENE)


func _go_to_lot() -> void:
	RunState.current = null
	LotHub.pending = true
	get_tree().change_scene_to_file(GAME_SCENE)


## [season, rerun] the next new season airs: the title screen's pick when it's still open to this
## profile, else the career's default (the next unwon season, or the hardest rerun open).
static func chosen_airing(org: StringName) -> Array[int]:
	if Profile.active == null:
		return [1, 0]
	if _airing_index(airings(org), RunState.chosen_season, RunState.chosen_rerun) >= 0:
		return [RunState.chosen_season, RunState.chosen_rerun]
	return [Profile.active.story_season(org), Profile.active.default_rerun(org)]


static func _airing_index(options: Array[Array], season: int, rerun: int) -> int:
	for i in options.size():
		if int(options[i][0]) == season and int(options[i][1]) == rerun:
			return i
	return -1


## Every [season, rerun] this profile may air on a show: each season up to the next unwon one, and each
## won season's reruns up to Profile.rerun_cap.
static func airings(org: StringName) -> Array[Array]:
	var out: Array[Array] = []
	for season in range(1, Profile.active.story_season(org) + 1):
		for rerun in Profile.active.rerun_cap(org, season) + 1:
			out.append([season, rerun])
	return out


func _cycle_season(step: int) -> void:
	step_airing(RunState.chosen_org, step)
	_refresh_season()
	_season_button.grab_focus()
	_info_season()


## Steps the next season's airing (season / rerun) through airings(org). Shared with the Stage Door.
static func step_airing(org: StringName, step: int) -> void:
	var options := airings(org)
	var now := chosen_airing(org)
	var pick: Array = options[posmod(_airing_index(options, now[0], now[1]) + step, options.size())]
	RunState.chosen_season = int(pick[0])
	RunState.chosen_rerun = int(pick[1])


## Steps only the season (1 .. the next unwon one), keeping the rerun where the new season allows it.
static func step_season(org: StringName, step: int) -> void:
	var now := chosen_airing(org)
	var count := Profile.active.story_season(org) if Profile.active else 1
	var season := posmod(now[0] - 1 + step, count) + 1
	RunState.chosen_season = season
	RunState.chosen_rerun = mini(now[1], Profile.active.rerun_cap(org, season) if Profile.active else 0)


## Steps only the rerun (0 = first airing .. Profile.rerun_cap for the chosen season).
static func step_rerun(org: StringName, step: int) -> void:
	var now := chosen_airing(org)
	var cap := Profile.active.rerun_cap(org, now[0]) if Profile.active else 0
	RunState.chosen_season = now[0]
	RunState.chosen_rerun = posmod(now[1] + step, cap + 1)


## "Season 1" / "Season 1  Rerun 2": the airing the next new season on a show uses.
static func airing_text(org: StringName) -> String:
	var pick := chosen_airing(org)
	return "Season %d%s" % [pick[0], "  Rerun %d" % pick[1] if pick[1] > 0 else ""]


func _refresh_season() -> void:
	var text := airing_text(RunState.chosen_org)
	_season_button.text = "Airing:  < %s >" % text if airings(RunState.chosen_org).size() > 1 else "Airing:  %s" % text


func _info_season() -> void:
	_show_info("AIRING", airing_detail(RunState.chosen_org) + "\n\nClick or D: next.  Right-click or A: previous.")


## What the chosen airing is: the season, its logline, and a rerun's difficulty and pay.
static func airing_detail(org_id: StringName) -> String:
	var pick := chosen_airing(org_id)
	var story := StoryBook.load_for(org_id, pick[0], pick[1])
	if story.is_empty():
		return "This show has no storyline yet. It airs anyway."
	var body := "%s\n\"%s\"" % [story.season_label(), story.blurb]
	if story.is_rerun():
		body += "\n\nRERUN %d: enemies have +%d%% health and +%d%% damage and are %d level(s) higher. XP and Residuals x%.2f, and winning it adds to your Fame." % [
			story.rerun, roundi((story.health_mult() / story.enemy_health - 1.0) * 100), roundi((story.damage_mult() / story.enemy_damage - 1.0) * 100),
			story.rerun * StoryBook.RERUN_LEVEL, story.reward_mult()]
	else:
		body += "\n\nA first airing. Win it and its reruns open: same story, harder, better paid."
	var cap := Profile.active.rerun_cap(org_id, pick[0]) if Profile.active else 0
	return body + "\n\nReruns open for this season: %d of %d. Each win on this show opens the next one." % [cap, StoryBook.MAX_RERUN]


func _cycle_race(step: int) -> void:
	var races := Profile.active.available_races()
	RunState.chosen_race = races[posmod(maxi(0, races.find(RunState.chosen_race)) + step, races.size())]
	_refresh_race()
	_race_button.grab_focus()
	_info_race()


func _refresh_race() -> void:
	var race := GameContent.race(RunState.chosen_race)
	if race == null or not Profile.active.is_available(&"race", race.id):
		race = GameContent.race(GameContent.DEFAULT_RACE)
		RunState.chosen_race = race.id
	_race_button.text = "Species:  < %s >" % race.display_name


func _cycle_org(step: int) -> void:
	var list := Profile.active.available_orgs()
	RunState.chosen_org = list[posmod(maxi(0, list.find(RunState.chosen_org)) + step, list.size())]
	RunState.chosen_season = -1
	RunState.chosen_rerun = -1
	_refresh_org()
	_org_button.grab_focus()
	_info_org()


func _refresh_org() -> void:
	var org := GameContent.org(RunState.chosen_org)
	if not Profile.active.is_available(&"org", org.id):
		org = GameContent.org(Profile.active.available_orgs()[0])
	RunState.chosen_org = org.id
	_org_button.text = "Show:  < %s >" % org.display_name.get_slice(" ", 0)
	_org_button.add_theme_color_override("font_color", org.accent)
	_org_button.add_theme_color_override("font_hover_color", org.accent)
	_refresh_season()


## Right click steps back; left / right (D-pad, stick, arrow keys) cycle. Handled here, on the button,
## because otherwise the GUI's focus navigation takes ui_left / ui_right and jumps to another button.
func _on_picker_input(event: InputEvent, cycle: Callable) -> void:
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
		cycle.call(-1)
		accept_event()
	elif event.is_action_pressed(&"ui_left", true):
		cycle.call(-1)
		accept_event()
	elif event.is_action_pressed(&"ui_right", true):
		cycle.call(1)
		accept_event()


# --- Info panel ---

func _show_info(title: String, body: String) -> void:
	_info_title.text = title
	_info_body.text = body
	_info_scroll.scroll_vertical = 0


func _info_continue() -> void:
	var p := _saved.player(0)
	var level := Experience.new(PlayerCharacter.LEVEL_CURVE, int(p.xp)).level
	var where := "the Green Room" if _saved.checkpoint.spawn == "green_room" else "the start of the floor"
	_show_info("CONTINUE", "Floor %d of %d, at %s.\nLevel %d, $%d, %s on the clock.\n\nYour season is exactly where you left it. %s" % [
		_saved.depth, _saved.season_floors, where, level, int(p.gold), StrikeClock.format(_saved.elapsed),
		"Unlike your dignity."])


func _info_new() -> void:
	var org := GameContent.org(RunState.chosen_org)
	var body := "THIS SEASON: %s, %d floors.\n\"%s\"\n\nYou start with your species' weapon (a folding chair, for humans) and nothing else. Class comes at the Casting Call after floor 1; skills come from level-ups and the Green Room concierge." % [
		org.display_name, org.season_floors, org.tagline]
	if _saved:
		body += "\n\nStarting over replaces your saved season."
	_show_info("NEW SEASON", body)


func _info_lot() -> void:
	var p := Profile.active
	_show_info("THE LOT", "The studio backlot between seasons. Walk around, spend Residuals at Accounts Payable, visit the retirees' Training Guild and Merch Store, check the Wall of Fame and start a season from the Stage Door.\n\nResiduals: R%d.  Fame: %d (%s).  Seasons: %d.  Retirees: %d." % [
		p.residuals, p.fame(), p.fame_title(), p.seasons, p.retirees.size()])


func _locked_note(kind: StringName) -> String:
	var shown := Profile.active.available_races().size() if kind == &"race" else Profile.active.available_orgs().size()
	var total := GameContent.race_list().size() if kind == &"race" else GameContent.org_list().size()
	return "" if shown >= total else "\n\n%d more on offer at Accounts Payable in The Lot." % (total - shown)


func _info_race() -> void:
	var race := GameContent.race(RunState.chosen_race)
	if race == null:
		return
	_show_info("SPECIES: %s" % race.display_name.to_upper(), "%s\n\n%s\n\nMIG %d  AGI %d  INT %d  VIT %d  CHA %d\n\nClick or D: next.  Right-click or A: previous. Applies to new seasons." % [
		race.description, race.passive_text, race.might, race.agility, race.intellect, race.vitality, race.charisma] + _locked_note(&"race"))


## What the show-runner changes, in plain numbers.
static func org_summary(org: OrgDefinition) -> String:
	var lines := PackedStringArray()
	lines.append("%d floors, %d:%02d on the strike clock at floor 1." % [org.season_floors,
		int(org.strike_time(1)) / 60, int(org.strike_time(1)) % 60])
	lines.append("Monsters: health x%.2f, damage x%.2f; %d%% of packs have a leader." % [
		org.enemy_health_mult, org.enemy_damage_mult, roundi(org.elite_chance * 100)])
	lines.append("Loot x%.2f%s, XP x%.2f, prices x%.2f, density x%.2f." % [org.loot_mult,
		" (rarer finds)" if org.rarity_bonus > 0.0 else "", org.xp_mult, org.shop_price_mult, org.budget_mult])
	if org.darkness > 0.0:
		lines.append("Shot by available light: dark floors shrink your sight (and the monsters') away from lamps.")
	return "\n".join(lines)


func _info_org() -> void:
	var org := GameContent.org(RunState.chosen_org)
	_show_info("SHOW: %s" % org.display_name.to_upper(), "%s. Show-runner: %s.\n\"%s\"\n\n%s\n\nClick or D: next.  Right-click or A: previous. Applies to new seasons." % [
		org.genre, org.showrunner_name, org.tagline, org_summary(org)] + _locked_note(&"org"))


func _info_options() -> void:
	_show_info("OPTIONS", "Sound (volumes, mute), Video (window mode, VSync, pixel-perfect scaling, screen shake, hit-stop), Controls (rebind keys and gamepad buttons, Steam Deck back paddles included) and Game (reset the career to zero, reset everything to defaults, Dev tools). Sound and video are also on the pause menu's Settings page, controls on its Controls page. Changes save immediately.")


func _info_quit() -> void:
	_show_info("QUIT", "Leave the dungeon. The dungeon will not leave you. Progress saves at every floor start and Green Room visit.")


# --- Options overlay ---

func _open_options() -> void:
	if _options == null:
		_options = PanelContainer.new()
		_options.add_theme_stylebox_override("panel", Term.panel(8, 1.0))
		_options.position = Vector2(60, 12)
		_options.custom_minimum_size = Vector2(520, 336)
		add_child(_options)
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 4)
		_options.add_child(box)
		box.add_child(_label("> OPTIONS.CFG", 14, GOLD))
		var tabs := HBoxContainer.new()
		tabs.add_theme_constant_override("separation", 6)
		box.add_child(tabs)
		for id: String in OPTION_TABS:
			var tab := Button.new()
			tab.text = id.capitalize()
			tab.custom_minimum_size = Vector2(80, 0)
			tab.add_theme_font_size_override("font_size", Term.size(9))
			tab.pressed.connect(_show_options_tab.bind(id))
			tabs.add_child(tab)
			_options_tabs[id] = tab
		var scroll := ScrollContainer.new()
		scroll.custom_minimum_size = Vector2(504, 240)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
		scroll.follow_focus = true
		box.add_child(scroll)
		var pages := VBoxContainer.new()
		scroll.add_child(pages)
		_options_status = _label("", 8, GOLD)
		for id: String in ["sound", "video"]:
			var panel := SettingsPanel.new()
			panel.section = id
			panel.status.connect(func(text: String) -> void: _options_status.text = text)
			pages.add_child(panel)
			_options_pages[id] = panel
		_options_panel = ControlsPanel.new()
		_options_panel.show_admin = false
		pages.add_child(_options_panel)
		_options_pages["controls"] = _options_panel
		_options_panel.status.connect(func(text: String) -> void: _options_status.text = text)
		var game := GameOptionsPanel.new()
		game.status.connect(func(text: String) -> void: _options_status.text = text)
		game.launch_requested.connect(_dev_launch)
		game.lot_requested.connect(_go_to_lot)
		game.career_reset.connect(func() -> void:
			_reopen_tab = "game"
			get_tree().reload_current_scene.call_deferred())
		pages.add_child(game)
		_options_pages["game"] = game
		var back := Button.new()
		back.text = "Back (Esc / B)   Tabs: Q / E, LB / RB"
		back.add_theme_font_size_override("font_size", Term.size(9))
		back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		back.pressed.connect(_close_options)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.add_child(back)
		row.add_child(_options_status)
		box.add_child(row)
	_options.show()
	for b in _buttons:
		b.focus_mode = Control.FOCUS_NONE
	_show_options_tab(_options_tab)


func _show_options_tab(id: String) -> void:
	if _options_panel.is_capturing():
		return
	_options_tab = id
	for key: String in _options_pages:
		(_options_pages[key] as Control).visible = key == id
		var tab := _options_tabs[key] as Button
		tab.add_theme_color_override("font_color", GOLD if key == id else Color(0.75, 0.75, 0.8))
	_options_status.text = ""
	_options_pages[id].focus_first.call_deferred()


func _close_options() -> void:
	if _options == null or _options_panel.is_capturing():
		return
	_options.hide()
	_options_status.text = ""
	for b in _buttons:
		b.focus_mode = Control.FOCUS_ALL
		if b.text == "Options":
			b.grab_focus()


# --- Input ---

func _unhandled_input(event: InputEvent) -> void:
	if _options and _options.visible:
		var back := (event is InputEventKey and (event as InputEventKey).keycode == KEY_ESCAPE) \
			or (event is InputEventJoypadButton and (event as InputEventJoypadButton).button_index == JOY_BUTTON_B)
		if back and event.is_pressed():
			get_viewport().set_input_as_handled()
			_close_options()
			return
		var step := 0
		if event is InputEventKey and event.is_pressed() and not event.is_echo():
			step = {KEY_Q: -1, KEY_E: 1}.get((event as InputEventKey).keycode, 0)
		elif event is InputEventJoypadButton and event.is_pressed():
			step = {JOY_BUTTON_LEFT_SHOULDER: -1, JOY_BUTTON_RIGHT_SHOULDER: 1}.get((event as InputEventJoypadButton).button_index, 0)
		if step != 0 and not _options_panel.is_capturing():
			get_viewport().set_input_as_handled()
			_show_options_tab(OPTION_TABS[wrapi(OPTION_TABS.find(_options_tab) + step, 0, OPTION_TABS.size())])
		return
	var key := event as InputEventKey
	var pad := event as InputEventJoypadButton
	var action := ""
	if key and key.pressed and not key.echo:
		match key.keycode:
			KEY_C: action = "continue"
			KEY_Q, KEY_LEFT, KEY_A: action = "race-"
			KEY_E, KEY_RIGHT, KEY_D: action = "race+"
			KEY_W: action = "up"
			KEY_S: action = "down"
			KEY_ESCAPE: action = "quit"
	elif pad and pad.pressed:
		match pad.button_index:
			JOY_BUTTON_Y: action = "continue"
			JOY_BUTTON_LEFT_SHOULDER: action = "race-"
			JOY_BUTTON_RIGHT_SHOULDER: action = "race+"
	if action == "":
		return
	get_viewport().set_input_as_handled()
	var focus := get_viewport().gui_get_focus_owner()
	match action:
		"race-", "race+":
			var cycle := _cycle_org if focus == _org_button else (_cycle_season if focus == _season_button else _cycle_race)
			cycle.call(1 if action == "race+" else -1)
		"up", "down":
			var i := _buttons.find(focus)
			_buttons[wrapi(i + (1 if action == "down" else -1), 0, _buttons.size())].grab_focus()
		"continue":
			_continue()
		"quit":
			get_tree().quit()


# --- Backdrop ---

func _process(delta: float) -> void:
	_time += delta
	queue_redraw()
	if _options == null or not _options.visible:
		for device in Input.get_connected_joypads():
			var v := Input.get_joy_axis(device, JOY_AXIS_RIGHT_Y)
			if absf(v) > PlayerInput.DEADZONE:
				_info_scroll.scroll_vertical += int(v * INFO_SCROLL_SPEED * delta)
	if _shot_path != "":
		_shot_frames += 1
		if _shot_frames == 60:
			get_viewport().get_texture().get_image().save_png(_shot_path)
			print("[title] screenshot saved: %s" % _shot_path)
			get_tree().quit(0)


## Dark studio gradient, a scrolling isometric floor, flickering torches, scanlines and an ON AIR badge.
func _draw() -> void:
	var size_px := get_viewport_rect().size
	var bands := 24
	for i in bands:
		var t := float(i) / bands
		draw_rect(Rect2(0, size_px.y * t, size_px.x, size_px.y / bands + 1),
			Term.BG.lerp(Color(0.02, 0.07, 0.09), t * t))
	var horizon := 170.0
	var tile := Vector2(48, 24)
	var scroll := fmod(_time * 6.0, tile.y)
	for row in 10:
		var y := horizon + row * tile.y * 0.5 + scroll * 0.5
		var alpha := clampf((y - horizon) / 190.0, 0.0, 1.0) * 0.35
		var offset := tile.x * 0.5 if row % 2 else 0.0
		var x := -tile.x + offset
		while x < size_px.x + tile.x:
			var c := Vector2(x, y)
			var diamond := PackedVector2Array([c + Vector2(0, -tile.y * 0.5), c + Vector2(tile.x * 0.5, 0),
				c + Vector2(0, tile.y * 0.5), c + Vector2(-tile.x * 0.5, 0), c + Vector2(0, -tile.y * 0.5)])
			draw_polyline(diamond, Color(Term.CYAN, alpha * 0.5), 1.0)
			x += tile.x
	draw_circle(size_px * Vector2(0.3, 0.35), 260.0, Color(Term.CYAN, 0.025))
	for y in range(0, int(size_px.y), 3):
		draw_line(Vector2(0, y), Vector2(size_px.x, y), Color(0, 0, 0, 0.18), 1.0)
	var on := fmod(_time, 1.4) < 1.0
	var badge := Rect2(size_px.x - 84, 12, 72, 16)
	draw_rect(badge, Color(0.35, 0.02, 0.04, 0.9))
	draw_rect(badge, Color(1.0, 0.25, 0.25, 0.9), false, 1.0)
	draw_circle(badge.position + Vector2(10, 8), 3.5, Color(1.0, 0.2, 0.2) if on else Color(0.4, 0.1, 0.1))
	var font := get_theme_default_font()
	draw_string(font, badge.position + Vector2(19, 12), "ON AIR", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1, 0.9, 0.9))


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", Term.size(font_size))
	label.add_theme_color_override("font_color", Term.tint(color))
	return label


## Orientation: the first tip a new career sees.
func _title_tip() -> void:
	EventBus.tip_moment.emit("title")
