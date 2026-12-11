class_name Keybinds
extends RefCounted
## Rebindable controls, persisted to user://keybinds.cfg: two keyboard/mouse slots and two gamepad
## slots per action. Keyboard bindings are "key:<physical keycode>" or "mouse:<button index>"; gamepad
## bindings are "pad:<JoyButton>" or "axis:<JoyAxis>" (a trigger pulled past halfway); "" is empty.
## Never rebindable: Esc and Start (pause), the F-key admin tools, the sticks (move / aim) and menu
## navigation (D-pad / left stick, A confirm, B back). Defaults cover every Steam Deck button
## (back grips L4/L5/R4/R5 = SDL paddles, touchpad click).

const SLOTS := 2
const DEFAULT_PATH := "user://keybinds.cfg"
## [action, label, key defaults, pad defaults]. Order is the order shown in the controls page.
const ACTIONS := [
	[&"move_up", "Move up", ["key:%d" % KEY_W, "key:%d" % KEY_UP], ["", ""]],
	[&"move_down", "Move down", ["key:%d" % KEY_S, "key:%d" % KEY_DOWN], ["", ""]],
	[&"move_left", "Move left", ["key:%d" % KEY_A, "key:%d" % KEY_LEFT], ["", ""]],
	[&"move_right", "Move right", ["key:%d" % KEY_D, "key:%d" % KEY_RIGHT], ["", ""]],
	[&"attack", "Basic attack (hold; bows: hold to draw)", ["mouse:%d" % MOUSE_BUTTON_LEFT, "key:%d" % KEY_J], ["pad:%d" % JOY_BUTTON_X, ""]],
	[&"skill_1", "Skill 1 (aimed skills: hold, then release or attack)", ["mouse:%d" % MOUSE_BUTTON_RIGHT, "key:%d" % KEY_Q], ["pad:%d" % JOY_BUTTON_RIGHT_SHOULDER, ""]],
	[&"skill_2", "Skill 2", ["key:%d" % KEY_R, ""], ["pad:%d" % JOY_BUTTON_Y, ""]],
	[&"skill_3", "Skill 3", ["key:%d" % KEY_G, ""], ["pad:%d" % JOY_BUTTON_LEFT_SHOULDER, ""]],
	[&"skill_4", "Skill 4", ["key:%d" % KEY_V, ""], ["axis:%d" % JOY_AXIS_TRIGGER_RIGHT, ""]],
	[&"dodge", "Dodge roll", ["key:%d" % KEY_SPACE, "key:%d" % KEY_SHIFT], ["pad:%d" % JOY_BUTTON_A, "pad:%d" % JOY_BUTTON_PADDLE1]],
	[&"sneak", "Sneak (hold)", ["key:%d" % KEY_CTRL, "key:%d" % KEY_C], ["axis:%d" % JOY_AXIS_TRIGGER_LEFT, "pad:%d" % JOY_BUTTON_PADDLE2]],
	[&"interact", "Stairs / shop / interact", ["key:%d" % KEY_E, "key:%d" % KEY_ENTER], ["pad:%d" % JOY_BUTTON_B, ""]],
	[&"potion", "Drink a health potion", ["key:%d" % KEY_F, ""], ["pad:%d" % JOY_BUTTON_DPAD_UP, "pad:%d" % JOY_BUTTON_PADDLE3]],
	[&"mana_potion", "Drink a mana potion", ["key:%d" % KEY_T, ""], ["pad:%d" % JOY_BUTTON_DPAD_DOWN, "pad:%d" % JOY_BUTTON_PADDLE4]],
	[&"level_up", "Level up (spend a pick)", ["key:%d" % KEY_L, ""], ["pad:%d" % JOY_BUTTON_DPAD_RIGHT, ""]],
	[&"ammo", "Cycle special ammo (bows)", ["key:%d" % KEY_X, ""], ["pad:%d" % JOY_BUTTON_DPAD_LEFT, ""]],
	[&"finisher", "Finisher (when the hype meter is full)", ["key:%d" % KEY_H, ""], ["pad:%d" % JOY_BUTTON_LEFT_STICK, ""]],
	[&"character", "Character & inventory", ["key:%d" % KEY_I, "key:%d" % KEY_K], ["pad:%d" % JOY_BUTTON_BACK, ""]],
	[&"guide", "Field Guide (skills, armory, bestiary)", ["key:%d" % KEY_B, ""], ["pad:%d" % JOY_BUTTON_MISC1, ""]],
	[&"map", "Map (big / small)", ["key:%d" % KEY_TAB, "key:%d" % KEY_M], ["pad:%d" % JOY_BUTTON_RIGHT_STICK, "pad:%d" % JOY_BUTTON_TOUCHPAD]],
]
const RESERVED := [KEY_ESCAPE, KEY_F1, KEY_F2, KEY_F3, KEY_F4, KEY_F5, KEY_F6, KEY_F7, KEY_F8, KEY_PAGEUP, KEY_PAGEDOWN]
## Start pauses; Guide belongs to the OS / Steam.
const RESERVED_PAD := [JOY_BUTTON_START, JOY_BUTTON_GUIDE]
## Triggers count as pressed past this.
const TRIGGER_THRESHOLD := 0.5
## Button names, Xbox layout with the Steam Deck name where it differs.
const PAD_NAMES := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_BACK: "View", JOY_BUTTON_GUIDE: "Guide", JOY_BUTTON_START: "Menu",
	JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3", JOY_BUTTON_LEFT_SHOULDER: "LB",
	JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_DPAD_UP: "D-Up", JOY_BUTTON_DPAD_DOWN: "D-Down",
	JOY_BUTTON_DPAD_LEFT: "D-Left", JOY_BUTTON_DPAD_RIGHT: "D-Right", JOY_BUTTON_MISC1: "Share",
	JOY_BUTTON_PADDLE1: "R4", JOY_BUTTON_PADDLE2: "L4", JOY_BUTTON_PADDLE3: "R5", JOY_BUTTON_PADDLE4: "L5",
	JOY_BUTTON_TOUCHPAD: "Touchpad",
}
const AXIS_NAMES := {JOY_AXIS_TRIGGER_LEFT: "LT", JOY_AXIS_TRIGGER_RIGHT: "RT"}

## Where bindings are saved; empty disables saving (tests).
static var path := DEFAULT_PATH
static var _binds := {}
static var _pad := {}
static var _loaded := false
## Which device player 1 used last (PlayerInput updates it); drives prompts in "auto" mode.
static var last_input_pad := false


## Godot's default UI actions have no gamepad confirm / back: add A and B so focused buttons press
## with A and menus can go back with B. Safe to call more than once.
static func install_ui_actions() -> void:
	for pair: Array in [[&"ui_accept", JOY_BUTTON_A], [&"ui_cancel", JOY_BUTTON_B]]:
		var has := false
		for e in InputMap.action_get_events(pair[0]):
			if e is InputEventJoypadButton and (e as InputEventJoypadButton).button_index == pair[1]:
				has = true
		if not has:
			var ev := InputEventJoypadButton.new()
			ev.button_index = pair[1]
			ev.device = -1
			InputMap.action_add_event(pair[0], ev)


static func actions() -> Array[StringName]:
	var out: Array[StringName] = []
	for a: Array in ACTIONS:
		out.append(a[0])
	return out


static func action_label(action: StringName) -> String:
	for a: Array in ACTIONS:
		if a[0] == action:
			return a[1]
	return String(action)


static func defaults(action: StringName) -> PackedStringArray:
	for a: Array in ACTIONS:
		if a[0] == action:
			return PackedStringArray(a[2])
	return PackedStringArray(["", ""])


static func pad_defaults(action: StringName) -> PackedStringArray:
	for a: Array in ACTIONS:
		if a[0] == action:
			return PackedStringArray(a[3])
	return PackedStringArray(["", ""])


static func bindings(action: StringName) -> PackedStringArray:
	_ensure_loaded()
	return _binds.get(action, PackedStringArray(["", ""]))


static func pad_bindings(action: StringName) -> PackedStringArray:
	_ensure_loaded()
	return _pad.get(action, PackedStringArray(["", ""]))


static func is_pressed(action: StringName, include_mouse: bool = true) -> bool:
	for code in bindings(action):
		if code.begins_with("key:"):
			if Input.is_physical_key_pressed(int(code.substr(4)) as Key):
				return true
		elif include_mouse and code.begins_with("mouse:"):
			if Input.is_mouse_button_pressed(int(code.substr(6)) as MouseButton):
				return true
	return false


static func is_pad_pressed(action: StringName, device: int) -> bool:
	for code in pad_bindings(action):
		if code.begins_with("pad:"):
			if Input.is_joy_button_pressed(device, int(code.substr(4)) as JoyButton):
				return true
		elif code.begins_with("axis:"):
			if Input.get_joy_axis(device, int(code.substr(5)) as JoyAxis) > TRIGGER_THRESHOLD:
				return true
	return false


## True if a press event triggers the action (for _unhandled_input handlers): keys, mouse and pad buttons.
static func matches(action: StringName, event: InputEvent) -> bool:
	if event is InputEventKey and (event as InputEventKey).echo:
		return false
	if not event.is_pressed():
		return false
	if event is InputEventJoypadButton:
		return pad_bindings(action).has(pad_code_for_event(event))
	var code := code_for_event(event)
	return code != "" and bindings(action).has(code)


## Binding string for a key or mouse press, or "" if the event can't be bound.
static func code_for_event(event: InputEvent) -> String:
	var key := event as InputEventKey
	if key:
		var physical := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
		return "" if physical == KEY_NONE else "key:%d" % physical
	var mouse := event as InputEventMouseButton
	if mouse and mouse.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE,
			MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2]:
		return "mouse:%d" % mouse.button_index
	return ""


## Binding string for a gamepad button press or a trigger pulled past halfway, else "".
static func pad_code_for_event(event: InputEvent) -> String:
	var button := event as InputEventJoypadButton
	if button and button.pressed:
		return "pad:%d" % button.button_index
	var motion := event as InputEventJoypadMotion
	if motion and AXIS_NAMES.has(motion.axis) and motion.axis_value > TRIGGER_THRESHOLD:
		return "axis:%d" % motion.axis
	return ""


static func is_reserved(code: String) -> bool:
	if code.begins_with("pad:"):
		return int(code.substr(4)) in RESERVED_PAD
	return code.begins_with("key:") and int(code.substr(4)) in RESERVED


static func is_pad_code(code: String) -> bool:
	return code.begins_with("pad:") or code.begins_with("axis:")


## Binds a slot (keyboard codes go to the key slots, pad codes to the pad slots). The same input is
## removed from every other slot, so one press never means two things. Returns false (and changes
## nothing) for reserved inputs.
static func set_binding(action: StringName, slot: int, code: String, pad: bool = false) -> bool:
	_ensure_loaded()
	pad = pad or is_pad_code(code)
	var table: Dictionary = _pad if pad else _binds
	if is_reserved(code) or slot < 0 or slot >= SLOTS or not table.has(action):
		return false
	if code != "":
		for other: StringName in table:
			var list: PackedStringArray = table[other]
			for i in list.size():
				if list[i] == code:
					list[i] = ""
			table[other] = list
	var mine: PackedStringArray = table[action]
	mine[slot] = code
	table[action] = mine
	save()
	return true


static func reset_defaults() -> void:
	_binds.clear()
	_pad.clear()
	for a in actions():
		_binds[a] = defaults(a)
		_pad[a] = pad_defaults(a)
	_loaded = true
	save()


## Human-readable bindings for prompts, e.g. "E / Enter".
static func label(action: StringName) -> String:
	var names := PackedStringArray()
	for code in bindings(action):
		if code != "":
			names.append(code_label(code))
	return " / ".join(names) if not names.is_empty() else "unbound"


## The first binding only (compact world prompts).
## The prompt for an action, as shown on the HUD and in hints: the keyboard / mouse binding, or the
## gamepad one when prompts are set to Controller (or Auto and a pad was used last).
static func short_label(action: StringName) -> String:
	return prompt_label(action, pad_prompts())


## The keyboard / mouse or the gamepad binding of an action (first non-empty slot).
static func prompt_label(action: StringName, pad: bool) -> String:
	var codes := pad_bindings(action) if pad else bindings(action)
	for code in codes:
		if code != "":
			return code_label(code)
	return "unbound"


## True when prompts should name gamepad buttons (Settings "prompts": auto / keyboard / controller).
static func pad_prompts() -> bool:
	match String(Settings.get_value("prompts")):
		"controller": return true
		"keyboard": return false
	return last_input_pad


## pad_prompts for one player's menu: the setting wins, then that player's device (P1 is an
## ANY-device player, so its source alone doesn't say whether a pad is in use).
static func pad_prompts_for(input: Object) -> bool:
	match String(Settings.get_value("prompts")):
		"controller": return true
		"keyboard": return false
	if input == null:
		return last_input_pad
	return bool(input.call(&"is_using_gamepad"))


## Short HUD names for actions that live on the d-pad by default.
const DPAD_NAMES := {&"potion": "Potion", &"mana_potion": "Mana", &"level_up": "Lvl up", &"ammo": "Ammo",
	&"finisher": "Finisher", &"interact": "Use", &"dodge": "Dodge", &"sneak": "Sneak", &"character": "Bag", &"guide": "Guide", &"map": "Map"}


## What each d-pad direction does right now, in [up, down, left, right] order ("" = nothing bound).
static func dpad_actions() -> Array[String]:
	var out: Array[String] = []
	for action in dpad_action_ids():
		out.append("" if action == &"" else String(DPAD_NAMES.get(action, action_label(action).get_slice(" ", 0))))
	return out


## The action on each d-pad direction (up, down, left, right; &"" when none): the HUD's quick-action
## legend names these with their pad arrows or their keyboard keys.
static func dpad_action_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for button in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
		var found := &""
		for action in actions():
			if pad_bindings(action).has("pad:%d" % button):
				found = action
				break
		out.append(found)
	return out


static func pad_label(action: StringName) -> String:
	var names := PackedStringArray()
	for code in pad_bindings(action):
		if code != "":
			names.append(code_label(code))
	return " / ".join(names) if not names.is_empty() else "-"


static func code_label(code: String) -> String:
	if code.begins_with("key:"):
		return OS.get_keycode_string(int(code.substr(4)) as Key)
	if code.begins_with("mouse:"):
		match int(code.substr(6)):
			MOUSE_BUTTON_LEFT: return "LMB"
			MOUSE_BUTTON_RIGHT: return "RMB"
			MOUSE_BUTTON_MIDDLE: return "MMB"
			MOUSE_BUTTON_XBUTTON1: return "Mouse 4"
			MOUSE_BUTTON_XBUTTON2: return "Mouse 5"
	if code.begins_with("pad:"):
		var b := int(code.substr(4))
		return PAD_NAMES.get(b, "Pad %d" % b)
	if code.begins_with("axis:"):
		var a := int(code.substr(5))
		return AXIS_NAMES.get(a, "Axis %d" % a)
	return "-"


static func save() -> void:
	if path == "":
		return
	var cfg := ConfigFile.new()
	for a: StringName in _binds:
		cfg.set_value("bindings", String(a), Array(_binds[a]))
	for a: StringName in _pad:
		cfg.set_value("pad", String(a), Array(_pad[a]))
	cfg.save(path)


## Reloads from disk (missing or malformed entries fall back to defaults).
static func load_bindings() -> void:
	_binds.clear()
	_pad.clear()
	var cfg := ConfigFile.new()
	var ok := path != "" and cfg.load(path) == OK
	for a in actions():
		_binds[a] = _stored(cfg, ok, "bindings", a, defaults(a))
		_pad[a] = _stored(cfg, ok, "pad", a, pad_defaults(a))
	_loaded = true


static func _stored(cfg: ConfigFile, ok: bool, section: String, action: StringName, fallback: PackedStringArray) -> PackedStringArray:
	if ok and cfg.has_section_key(section, String(action)):
		var stored: Variant = cfg.get_value(section, String(action))
		if stored is Array and (stored as Array).size() == SLOTS:
			return PackedStringArray(stored)
	return fallback


static func _ensure_loaded() -> void:
	if not _loaded:
		load_bindings()