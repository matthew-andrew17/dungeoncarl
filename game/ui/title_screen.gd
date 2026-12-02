class_name TitleScreen
extends Control
## Season select: start a new Velocorp season or continue the saved one. Built in code.
## Keyboard: Enter new season, C continue, Q/E (or arrows) species, Esc quit. Gamepad: A new, Y continue,
## LB/RB or D-pad species. The species applies to new contestants (RunState.chosen_race).

const GAME_SCENE := "res://world/main.tscn"
const ORG: OrgDefinition = preload("res://data/orgs/velocorp.tres")
const SYSTEM_LINES := [
	"Welcome, contestant. Your consent was implied by your continued existence.",
	"Please remain calm. Calm contestants are easier to process.",
	"Reminder: the dungeon is not responsible for you. Nobody is.",
]

var _saved: RunState
var _status: Label
var _race_label: Label
var _race_text: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_saved = RunState.load_from() if RunState.has_save() else null
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.04, 0.08)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(box)

	box.add_child(_label("DUNGEON CRAWLER", 30, Color(1.0, 0.85, 0.3)))
	box.add_child(_label("(working title)", 9, Color(0.6, 0.6, 0.65)))
	box.add_child(_label(SYSTEM_LINES[Time.get_ticks_usec() % SYSTEM_LINES.size()], 9, Color(0.85, 0.9, 1.0)))
	box.add_child(_spacer(10))
	box.add_child(_label("THIS SEASON: %s  -  %d floors" % [ORG.display_name.to_upper(), ORG.season_floors], 10, Color.WHITE))
	var pitch := _label("\"%s\"" % ORG.tagline, 8, Color(1.0, 0.55, 0.85))
	pitch.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pitch.custom_minimum_size = Vector2(420, 0)
	box.add_child(pitch)
	box.add_child(_spacer(10))
	_race_label = _label("", 10, Color(0.75, 0.9, 1.0))
	box.add_child(_race_label)
	_race_text = _label("", 8, Color(0.7, 0.75, 0.8))
	_race_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_race_text.custom_minimum_size = Vector2(440, 0)
	box.add_child(_race_text)
	_show_race()
	box.add_child(_spacer(6))
	box.add_child(_label("[Enter / A]  New season" + ("  (replaces your saved run)" if _saved else ""), 10, Color(1.0, 0.95, 0.7)))
	if _saved:
		var p := _saved.player(0)
		var level := Experience.new(PlayerCharacter.LEVEL_CURVE, int(p.xp)).level
		var where := "Green Room" if _saved.checkpoint.spawn == "green_room" else "floor start"
		box.add_child(_label("[C / Y]  Continue: floor %d/%d (%s), level %d, $%d, %s played" % [_saved.depth, _saved.season_floors,
			where, level, int(p.gold), StrikeClock.format(_saved.elapsed)], 10, Color(0.6, 1.0, 0.7)))
	box.add_child(_label("[Esc]  Quit", 10, Color(0.7, 0.7, 0.75)))
	_status = _label("", 8, Color(1.0, 0.6, 0.4))
	box.add_child(_status)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	var pad := event as InputEventJoypadButton
	var action := ""
	if key and key.pressed and not key.echo:
		match key.keycode:
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: action = "new"
			KEY_C: action = "continue"
			KEY_Q, KEY_LEFT, KEY_A: action = "race-"
			KEY_E, KEY_RIGHT, KEY_D: action = "race+"
			KEY_ESCAPE: action = "quit"
	elif pad and pad.pressed:
		match pad.button_index:
			JOY_BUTTON_A, JOY_BUTTON_START: action = "new"
			JOY_BUTTON_Y: action = "continue"
			JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_DPAD_LEFT: action = "race-"
			JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_DPAD_RIGHT: action = "race+"
	match action:
		"race-", "race+":
			var races := GameContent.race_list()
			var i := 0
			for j in races.size():
				if (races[j] as RaceDefinition).id == RunState.chosen_race:
					i = j
			RunState.chosen_race = (races[posmod(i + (1 if action == "race+" else -1), races.size())] as RaceDefinition).id
			_show_race()
		"new":
			RunState.delete_save()
			RunState.current = RunState.create(Time.get_ticks_usec() % 1000000, ORG)
			ProgressTracker.start_run()
			get_tree().change_scene_to_file(GAME_SCENE)
		"continue":
			if _saved == null:
				_status.text = "No saved season. You'd remember. Probably."
				return
			RunState.current = _saved
			ProgressTracker.run_book = AchievementBook.from_dict(_saved.achievements)
			get_tree().change_scene_to_file(GAME_SCENE)
		"quit":
			get_tree().quit()


func _show_race() -> void:
	var race := GameContent.race(RunState.chosen_race)
	if race == null:
		race = GameContent.race(GameContent.DEFAULT_RACE)
		RunState.chosen_race = race.id
	_race_label.text = "[Q/E]  Species:  <  %s  >" % race.display_name.to_upper()
	_race_text.text = "%s\n%s  (Class comes later, at the Casting Call.)" % [race.description, race.passive_text]


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _spacer(height: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, height)
	return c
