class_name ControlsPanel
extends VBoxContainer
## Rebinding grid for keyboard/mouse and gamepad, used by the pause menu's Controls page and the
## title screen's Options. Select a slot (click or A), then press the new input: key slots take a
## key or mouse button, pad slots a gamepad button or trigger. Esc / START cancel, Backspace clears,
## pressing a pad slot's current button again clears it. Changes save immediately.

signal status(text: String)

const GOLD := Color(1.0, 0.85, 0.3)
const DIM := Color(0.55, 0.55, 0.6)
const TEXT := Color(0.9, 0.9, 1.0)
const NAME_WIDTH := 150.0
## Ignore input this soon after a capture starts (the A / click that started it).
const CAPTURE_GRACE := 0.12
## Fixed (not rebindable) controls: [action, keyboard, gamepad].
const FIXED_CONTROLS := [
	["Move", "(rebind above)", "Left stick"],
	["Aim", "Mouse", "Right stick"],
	["Aimed target", "Mouse position", "Right stick slides it"],
	["Pause / Resume", "Esc", "START"],
	["Join as new player", "-", "START (unused pad)"],
	["Menus: move / select / back", "Arrows / Enter / Esc", "D-pad / A / B"],
	["Menu tabs", "-", "LB / RB"],
	["Inspect enemy", "Hover / hit it", "Hit it"],
	["Use a Sponsor Bailout when dead", "Attack", "Attack"],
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

## Whether to list the admin / debug keys (hidden on the title screen).
var show_admin := true
## [action, slot, pad] while waiting for an input; empty otherwise.
var _capture: Array = []
var _capture_age := 0.0
## [action, slot, pad] of the slot to refocus after a rebuild.
var _refocus: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_theme_constant_override("separation", 3)
	_build()


func is_capturing() -> bool:
	return not _capture.is_empty()


func cancel_capture() -> void:
	if _capture.is_empty():
		return
	_refocus = _capture
	_capture = []
	status.emit("")
	_build.call_deferred()


## Focuses the first rebindable slot (for gamepad / keyboard navigation into the page).
func focus_first() -> void:
	var button := _find_slot(&"move_up", 0, false)
	if button:
		button.grab_focus()


func _process(delta: float) -> void:
	_capture_age += delta


func _input(event: InputEvent) -> void:
	if _capture.is_empty() or not is_visible_in_tree():
		return
	if event is InputEventMouseMotion or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) < Keybinds.TRIGGER_THRESHOLD):
		return
	var pad: bool = _capture[2]
	var key := event as InputEventKey
	if key and key.pressed and not key.echo:
		get_viewport().set_input_as_handled()
		if key.keycode == KEY_ESCAPE:
			cancel_capture()
		elif key.keycode == KEY_BACKSPACE or key.keycode == KEY_DELETE:
			_bind("")
		elif not pad:
			_bind(Keybinds.code_for_event(event))
		return
	if not event.is_pressed() and not event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()
		return
	if _capture_age < CAPTURE_GRACE:
		get_viewport().set_input_as_handled()
		return
	var mouse := event as InputEventMouseButton
	if mouse and not pad:
		var code := Keybinds.code_for_event(event)
		if code != "":
			get_viewport().set_input_as_handled()
			_bind(code)
		return
	var button := event as InputEventJoypadButton
	if button and button.button_index == JOY_BUTTON_START:
		get_viewport().set_input_as_handled()
		cancel_capture()
		return
	if pad and (button or event is InputEventJoypadMotion):
		var code := Keybinds.pad_code_for_event(event)
		if code == "":
			return
		get_viewport().set_input_as_handled()
		var current := Keybinds.pad_bindings(_capture[0])[int(_capture[1])]
		_bind("" if code == current else code)
	elif button:
		# A key slot is waiting: swallow pad presses so A doesn't re-trigger the slot.
		get_viewport().set_input_as_handled()


func _build() -> void:
	UiUtil.clear(self)
	add_child(_wrapped("Select a slot, then press the new input: key slots take a key or mouse button, pad slots a gamepad button or trigger. Esc / START cancel, Backspace clears (or press a pad slot's button again). Saved automatically.", 8, Color(0.7, 0.7, 0.75)))
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 1)
	add_child(grid)
	for heading: String in ["Action", "Key", "Alt key", "Pad", "Alt pad"]:
		grid.add_child(_text(heading, 9, GOLD))
	for action in Keybinds.actions():
		grid.add_child(_name(Keybinds.action_label(action)))
		for pad: bool in [false, true]:
			var codes := Keybinds.pad_bindings(action) if pad else Keybinds.bindings(action)
			for slot in Keybinds.SLOTS:
				var b := _button(Keybinds.code_label(codes[slot]) if codes[slot] != "" else "-", 8)
				b.custom_minimum_size = Vector2(50 if not pad else 44, 0)
				b.set_meta(&"slot", [action, slot, pad])
				b.pressed.connect(_start_capture.bind(action, slot, pad, b))
				grid.add_child(b)
	for row: Array in FIXED_CONTROLS:
		grid.add_child(_name(row[0]))
		grid.add_child(_text(row[1], 8, DIM))
		grid.add_child(_text("", 8, DIM))
		grid.add_child(_text(row[2], 8, DIM))
		grid.add_child(_text("", 8, DIM))
	var reset := _button("Reset to defaults", 8)
	reset.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	reset.pressed.connect(func() -> void:
		Keybinds.reset_defaults()
		status.emit("Controls reset. Your muscle memory is your own problem.")
		_build.call_deferred())
	add_child(reset)
	if show_admin:
		add_child(_text("ADMIN / DEBUG (keyboard, fixed)", 9, GOLD))
		var admin := GridContainer.new()
		admin.columns = 2
		admin.add_theme_constant_override("h_separation", 14)
		add_child(admin)
		for row: Array in ADMIN_CONTROLS:
			admin.add_child(_text(row[0], 8, TEXT))
			admin.add_child(_text(row[1], 8, DIM))
	if not _refocus.is_empty():
		var again := _find_slot(_refocus[0], _refocus[1], _refocus[2])
		_refocus = []
		if again:
			UiUtil.focus_later(again)


func _find_slot(action: StringName, slot: int, pad: bool) -> Button:
	for b in find_children("*", "Button", true, false):
		if b.has_meta(&"slot") and b.get_meta(&"slot") == [action, slot, pad]:
			return b
	return null


func _start_capture(action: StringName, slot: int, pad: bool, button: Button) -> void:
	_capture = [action, slot, pad]
	_capture_age = 0.0
	button.text = "press..."
	var what := "a gamepad button or trigger" if pad else "a key or mouse button"
	status.emit("Press %s for '%s' (Esc / START cancel, Backspace clears)." % [what, Keybinds.action_label(action)])


func _bind(code: String) -> void:
	if _capture.is_empty():
		return
	if code != "" and Keybinds.is_reserved(code):
		status.emit("%s is reserved. Pick something else." % Keybinds.code_label(code))
		return
	var action: StringName = _capture[0]
	var pad: bool = _capture[2]
	Keybinds.set_binding(action, int(_capture[1]), code, pad)
	status.emit("%s: %s" % [Keybinds.action_label(action), Keybinds.pad_label(action) if pad else Keybinds.label(action)])
	_refocus = _capture
	_capture = []
	_build.call_deferred()


func _button(label: String, font_size: int) -> Button:
	var b := Button.new()
	b.text = label
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_size_override("font_size", UiUtil.font_size(font_size))
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	return b


## Action names wrap in a fixed column so the grid fits the pause page.
func _name(text: String) -> Label:
	var label := _text(text, 8, TEXT)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(NAME_WIDTH, 0)
	return label


func _wrapped(text: String, font_size: int, color: Color) -> Label:
	var label := _text(text, font_size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(390, 0)
	return label


func _text(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", UiUtil.font_size(font_size))
	label.add_theme_color_override("font_color", color)
	return label
