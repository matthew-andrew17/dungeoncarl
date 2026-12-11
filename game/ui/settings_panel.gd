class_name SettingsPanel
extends VBoxContainer
## Sound, video or play settings rows (section "sound" / "video" / "play"), used by the title screen's Options tabs
## and the pause menu's Settings page. Every row is buttons, so mouse, keyboard and gamepad all work:
## "-" / "+" step a value, a toggle flips, a cycle button steps through choices. Saves immediately.

signal status(text: String)

const GOLD := Term.AMBER
const DIM := Term.DIM
const TEXT := Term.TEXT
const NAME_WIDTH := 150.0
const COMMENTARY_LABELS := {"mild": "Mild (family hour)", "snarky": "Snarky", "uncensored": "Uncensored (crude)"}
const PROMPT_LABELS := {"auto": "Auto (last device used)", "keyboard": "Keyboard & mouse", "controller": "Controller"}
const AIM_LABELS := {"off": "Off", "light": "Light", "strong": "Strong"}
const WINDOW_LABELS := {"fullscreen": "Fullscreen", "borderless": "Borderless window", "windowed": "Windowed"}

var section := "sound"
## Key of the button to refocus after a rebuild.
var _refocus := ""
var _buttons := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_theme_constant_override("separation", 4)
	_build()


func focus_first() -> void:
	for child in get_children():
		var b := _first_button(child)
		if b:
			b.grab_focus()
			return


func _first_button(node: Node) -> Button:
	if node is Button:
		return node
	for child in node.get_children():
		var b := _first_button(child)
		if b:
			return b
	return null


func _build() -> void:
	UiUtil.clear(self)
	_buttons.clear()
	if section == "sound":
		add_child(_text("SOUND", 9, GOLD))
		_stepper("master_volume", "Master volume", Settings.VOLUME_STEP)
		_stepper("music_volume", "Music", Settings.VOLUME_STEP)
		_stepper("sfx_volume", "Effects", Settings.VOLUME_STEP)
		_toggle("mute", "Mute everything")
		_cycle("commentary", "Commentary", Settings.COMMENTARY, COMMENTARY_LABELS)
		add_child(_wrapped("The show has no sound yet. The System AI is still negotiating the royalties, and " +
			"losing. Your levels are kept for when it gives in. Commentary sets how rude the System AI and the " +
			"show-runners may get.", 7, DIM))
	elif section == "play":
		add_child(_text("PLAY", 9, GOLD))
		_difficulty()
		_cycle("aim_assist", "Aim assist (gamepad)", Settings.AIM_ASSIST, AIM_LABELS)
		add_child(_wrapped("Difficulty scales the damage you take; enemies, loot and Residuals stay the same, " +
			"so nobody has to know. Aim assist nudges a stick's aim toward the enemy nearest to where it points; " +
			"the mouse never needs it.", 7, DIM))
	else:
		add_child(_text("VIDEO", 9, GOLD))
		_cycle("window_mode", "Window", Settings.WINDOW_MODES, WINDOW_LABELS)
		_cycle("resolution", "Window size", Settings.RESOLUTIONS, {})
		_text_size()
		_toggle("vsync", "VSync")
		_toggle("pixel_perfect", "Pixel-perfect scaling")
		_stepper("screen_shake", "Screen shake", Settings.SHAKE_STEP, 1.5)
		_toggle("hitstop", "Hit-stop (freeze on big hits)")
		_cycle("prompts", "On-screen prompts", Settings.PROMPT_STYLES, PROMPT_LABELS)
		_toggle("dpad_legend", "Quick-action legend on the HUD")
		_toggle("tips", "Orientation tips")
		var again := _button("Show every tip again", 8)
		again.pressed.connect(func() -> void:
			if Profile.active:
				Profile.active.reset_tips()
				Profile.active.save()
			status.emit("Every tip will be explained again. Slowly, and with feeling."))
		_buttons["tips_again"] = again
		add_child(again)
		add_child(_wrapped("Window size applies in windowed mode; fullscreen uses your screen's resolution. " +
			"Text size scales menus, the shop, the notebook and notifications. " +
			"Pixel-perfect keeps every pixel square (may leave a border); off fills the screen. " +
			"Screen shake 0% turns it off. Prompts: which buttons the HUD and hints name. The quick-action legend " +
			"under your panel names the potion, mana, ammo and level-up keys (d-pad arrows on a controller). Orientation tips explain each mechanic the " +
			"first time it comes up; the Notebook's Rulebook keeps them.", 7, DIM))
	var reset := _button("Reset %s to defaults" % section, 8)
	reset.pressed.connect(func() -> void:
		for key: String in _keys():
			Settings.set_value(key, Settings.DEFAULTS[key])
		status.emit("%s settings reset." % section.capitalize())
		_rebuild("reset"))
	_buttons["reset"] = reset
	add_child(reset)
	_link_rows()
	if _refocus != "" and _buttons.has(_refocus):
		UiUtil.focus_later(_buttons[_refocus] as Button)
	_refocus = ""


func _keys() -> Array[String]:
	if section == "sound":
		return ["master_volume", "music_volume", "sfx_volume", "mute", "commentary"]
	if section == "play":
		return ["difficulty", "aim_assist"]
	return ["window_mode", "resolution", "text_size", "vsync", "pixel_perfect", "screen_shake", "hitstop", "prompts", "dpad_legend", "tips"]


## Left / right stay inside a row (wrapping at its ends). Without this Godot's geometric focus search
## jumps from a row's "<" to a nearer button on the row below instead of the ">" across the value.
func _link_rows() -> void:
	for row in get_children():
		if not row is HBoxContainer:
			continue
		var row_buttons: Array[Button] = []
		for child in row.get_children():
			if child is Button and (child as Button).focus_mode != Control.FOCUS_NONE:
				row_buttons.append(child)
		var n := row_buttons.size()
		for i in n:
			var b := row_buttons[i]
			b.focus_neighbor_left = b.get_path_to(row_buttons[posmod(i - 1, n)])
			b.focus_neighbor_right = b.get_path_to(row_buttons[posmod(i + 1, n)])


func _rebuild(focus_key: String) -> void:
	_refocus = focus_key
	_build.call_deferred()


func _row(label: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var name_label := _text(label, 8, TEXT)
	name_label.custom_minimum_size = Vector2(NAME_WIDTH, 0)
	row.add_child(name_label)
	add_child(row)
	return row


func _stepper(key: String, label: String, step: float, top: float = 1.0) -> void:
	var row := _row(label)
	var value := float(Settings.get_value(key))
	for dir: float in [-1.0, 1.0]:
		var b := _button("-" if dir < 0.0 else "+", 8)
		b.custom_minimum_size = Vector2(20, 0)
		b.pressed.connect(func() -> void:
			Settings.set_value(key, clampf(value + step * dir, 0.0, top))
			status.emit("%s: %s" % [label, Settings.percent(float(Settings.get_value(key)))])
			_rebuild(key + str(dir)))
		_buttons[key + str(dir)] = b
		row.add_child(b)
		if dir < 0.0:
			var shown := _text(Settings.percent(value), 8, GOLD)
			shown.custom_minimum_size = Vector2(36, 0)
			shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			row.add_child(shown)


func _toggle(key: String, label: String) -> void:
	var row := _row(label)
	var on := bool(Settings.get_value(key))
	var b := _button("On" if on else "Off", 8)
	b.custom_minimum_size = Vector2(60, 0)
	b.add_theme_color_override("font_color", GOLD if on else DIM)
	b.pressed.connect(func() -> void:
		Settings.set_value(key, not on)
		status.emit("%s: %s" % [label, "off" if on else "on"])
		_rebuild(key))
	_buttons[key] = b
	row.add_child(b)


func _cycle(key: String, label: String, options: Array[String], labels: Dictionary) -> void:
	var row := _row(label)
	var current := String(Settings.get_value(key))
	var b := _button(String(labels.get(current, current)), 8)
	b.custom_minimum_size = Vector2(120, 0)
	b.pressed.connect(func() -> void:
		var next := options[(options.find(current) + 1) % options.size()]
		Settings.set_value(key, next)
		status.emit("%s: %s" % [label, labels.get(next, next)])
		_rebuild(key))
	_buttons[key] = b
	row.add_child(b)


func _difficulty() -> void:
	var row := _row("Difficulty")
	var options := Settings.DIFFICULTIES
	var current := float(Settings.get_value("difficulty"))
	for dir: int in [-1, 1]:
		var b := _button("<" if dir < 0 else ">", 8)
		b.custom_minimum_size = Vector2(20, 0)
		b.pressed.connect(func() -> void:
			var i := clampi(options.find(current) + dir, 0, options.size() - 1)
			Settings.set_value("difficulty", options[i])
			status.emit("Difficulty: %s" % Settings.difficulty_label(options[i]))
			_rebuild("difficulty" + str(dir)))
		_buttons["difficulty" + str(dir)] = b
		row.add_child(b)
		if dir < 0:
			var shown := _text(Settings.difficulty_label(current), 8, GOLD)
			shown.custom_minimum_size = Vector2(170, 0)
			shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			row.add_child(shown)


func _text_size() -> void:
	var row := _row("Text size")
	var current := Settings.text_scale()
	var b := _button(Settings.percent(current), 8)
	b.custom_minimum_size = Vector2(120, 0)
	b.pressed.connect(func() -> void:
		var sizes := Settings.TEXT_SIZES
		var next := sizes[(sizes.find(current) + 1) % sizes.size()]
		Settings.set_value("text_size", next)
		status.emit("Text size: %s" % Settings.percent(next))
		_rebuild("text_size"))
	_buttons["text_size"] = b
	row.add_child(b)


func _button(label: String, font_size: int) -> Button:
	var b := Button.new()
	b.text = label
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_size_override("font_size", Term.size(font_size))
	return b


func _wrapped(text: String, font_size: int, color: Color) -> Label:
	var label := _text(text, font_size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(390, 0)
	return label


func _text(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", Term.size(font_size))
	label.add_theme_color_override("font_color", Term.tint(color))
	return label
