class_name Keybinds
extends RefCounted
## Rebindable keyboard + mouse controls (two slots per action), persisted to user://keybinds.cfg.
## Bindings are strings: "key:<physical keycode>" or "mouse:<button index>"; "" is an empty slot.
## Gamepad buttons are fixed for now. Esc (pause) and the F-key admin tools are never rebindable.

const SLOTS := 2
const DEFAULT_PATH := "user://keybinds.cfg"
## [action, label, defaults]. Order is the order shown in the pause menu.
const ACTIONS := [
	[&"move_up", "Move up", ["key:%d" % KEY_W, "key:%d" % KEY_UP]],
	[&"move_down", "Move down", ["key:%d" % KEY_S, "key:%d" % KEY_DOWN]],
	[&"move_left", "Move left", ["key:%d" % KEY_A, "key:%d" % KEY_LEFT]],
	[&"move_right", "Move right", ["key:%d" % KEY_D, "key:%d" % KEY_RIGHT]],
	[&"attack", "Basic attack (hold; bows: hold to draw)", ["mouse:%d" % MOUSE_BUTTON_LEFT, "key:%d" % KEY_J]],
	[&"skill_1", "Skill 1 (aimed skills: hold, then release or attack)", ["mouse:%d" % MOUSE_BUTTON_RIGHT, "key:%d" % KEY_Q]],
	[&"skill_2", "Skill 2", ["key:%d" % KEY_R, ""]],
	[&"skill_3", "Skill 3", ["key:%d" % KEY_G, ""]],
	[&"skill_4", "Skill 4", ["key:%d" % KEY_V, ""]],
	[&"dodge", "Dodge roll", ["key:%d" % KEY_SPACE, "key:%d" % KEY_SHIFT]],
	[&"sneak", "Sneak (hold)", ["key:%d" % KEY_CTRL, "key:%d" % KEY_C]],
	[&"interact", "Stairs / shop / interact", ["key:%d" % KEY_E, "key:%d" % KEY_ENTER]],
	[&"potion", "Drink a health potion", ["key:%d" % KEY_F, ""]],
	[&"mana_potion", "Drink a mana potion", ["key:%d" % KEY_T, ""]],
	[&"level_up", "Level up (spend a pick)", ["key:%d" % KEY_L, ""]],
	[&"ammo", "Cycle special ammo (bows)", ["key:%d" % KEY_X, ""]],
	[&"character", "Character & inventory", ["key:%d" % KEY_I, "key:%d" % KEY_K]],
	[&"guide", "Field Guide (skills, armory, bestiary)", ["key:%d" % KEY_B, ""]],
	[&"map", "Map (big / small)", ["key:%d" % KEY_TAB, "key:%d" % KEY_M]],
]
const RESERVED := [KEY_ESCAPE, KEY_F1, KEY_F2, KEY_F3, KEY_F4, KEY_F5, KEY_F6, KEY_F7, KEY_F8, KEY_PAGEUP, KEY_PAGEDOWN]

## Where bindings are saved; empty disables saving (tests).
static var path := DEFAULT_PATH
static var _binds := {}
static var _loaded := false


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


static func bindings(action: StringName) -> PackedStringArray:
	_ensure_loaded()
	return _binds.get(action, PackedStringArray(["", ""]))


static func is_pressed(action: StringName, include_mouse: bool = true) -> bool:
	for code in bindings(action):
		if code.begins_with("key:"):
			if Input.is_physical_key_pressed(int(code.substr(4)) as Key):
				return true
		elif include_mouse and code.begins_with("mouse:"):
			if Input.is_mouse_button_pressed(int(code.substr(6)) as MouseButton):
				return true
	return false


## True if a press event triggers the action (for _unhandled_input handlers).
static func matches(action: StringName, event: InputEvent) -> bool:
	if event is InputEventKey and (event as InputEventKey).echo:
		return false
	if not event.is_pressed():
		return false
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


static func is_reserved(code: String) -> bool:
	return code.begins_with("key:") and int(code.substr(4)) in RESERVED


## Binds a slot. The same input is removed from every other slot, so one press never means two things.
## Returns false (and changes nothing) for reserved keys.
static func set_binding(action: StringName, slot: int, code: String) -> bool:
	_ensure_loaded()
	if is_reserved(code) or slot < 0 or slot >= SLOTS or not _binds.has(action):
		return false
	if code != "":
		for other: StringName in _binds:
			var list: PackedStringArray = _binds[other]
			for i in list.size():
				if list[i] == code:
					list[i] = ""
			_binds[other] = list
	var mine: PackedStringArray = _binds[action]
	mine[slot] = code
	_binds[action] = mine
	save()
	return true


static func reset_defaults() -> void:
	_binds.clear()
	for a in actions():
		_binds[a] = defaults(a)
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
static func short_label(action: StringName) -> String:
	for code in bindings(action):
		if code != "":
			return code_label(code)
	return "unbound"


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
	return "-"


static func save() -> void:
	if path == "":
		return
	var cfg := ConfigFile.new()
	for a: StringName in _binds:
		cfg.set_value("bindings", String(a), Array(_binds[a]))
	cfg.save(path)


## Reloads from disk (missing or malformed entries fall back to defaults).
static func load_bindings() -> void:
	_binds.clear()
	var cfg := ConfigFile.new()
	var ok := path != "" and cfg.load(path) == OK
	for a in actions():
		var list := defaults(a)
		if ok and cfg.has_section_key("bindings", String(a)):
			var stored: Variant = cfg.get_value("bindings", String(a))
			if stored is Array and (stored as Array).size() == SLOTS:
				list = PackedStringArray(stored)
		_binds[a] = list
	_loaded = true


static func _ensure_loaded() -> void:
	if not _loaded:
		load_bindings()
