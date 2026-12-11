class_name PlayerInput
extends Node
## Turns one device (or a bot) into intents. Characters only consume intents, so local co-op is
## "another PlayerInput" and online co-op is "intents arriving over the network".

enum Source { ANY, KEYBOARD_MOUSE, GAMEPAD, BOT }

const DEADZONE := 0.25
const STICK_AIM_DISTANCE := 90.0
## Right-stick deflection as a 0..1 reach (stick_reach; kept for menus and bots, aimed skills now slide
## a target with aim_stick instead); this much tilt is "full".
const STICK_FULL_TILT := 0.9
## stick_reach falls at most this fast per second, so letting the stick spring back to centre
## (on release) barely shortens the throw.
const STICK_REACH_FALL := 2.5
const SKILL_SLOTS := 4

var source: Source = Source.ANY
## Joypad device id when source is GAMEPAD (or the pad used in ANY mode).
var device: int = 0
var bot: BotBrain = null
## While a menu (level-up picker, Casting Call) owns this player's buttons, gameplay intents go
## neutral; raw buttons are still tracked so releasing them afterwards doesn't fire anything.
var menu_lock: bool = false

# Intents (read by the character each physics tick).
var move: Vector2 = Vector2.ZERO
var aim: Vector2 = Vector2.RIGHT
var aim_distance: float = STICK_AIM_DISTANCE
## Gamepad range control: 0 = an aimed skill's minimum range, 1 = its full reach.
var stick_reach: float = 0.6
## Raw right stick past the deadzone (gamepad only; ZERO otherwise): slides the aimed-skill target.
var aim_stick: Vector2 = Vector2.ZERO
var attack_held: bool = false
var attack_pressed: bool = false
## Per skill slot (skill_1..skill_4).
var skill_held: Array[bool] = [false, false, false, false]
var skill_pressed: Array[bool] = [false, false, false, false]
var dodge_pressed: bool = false
var interact_pressed: bool = false
var potion_pressed: bool = false
var mana_potion_pressed: bool = false
var level_up_pressed: bool = false
var ammo_pressed: bool = false
var finisher_pressed: bool = false
var sneak_held: bool = false
## True when aim_distance comes from a pointer (mouse, bot) rather than a stick.
var aim_is_pointer: bool = false
## Raw menu buttons of a gamepad this frame (for menus that read this player's pad).
var pad_menu := {"left": false, "right": false, "up": false, "down": false, "confirm": false, "back": false}

var _prev: Dictionary = {}
var _using_gamepad: bool = false
var _last_mouse: Vector2 = Vector2.ZERO
## Set when a menu click unpauses the game, so that click doesn't also attack.
static var _mouse_blocked := false


## Ignore mouse-bound actions until every mouse button has been released.
static func block_mouse_until_release() -> void:
	_mouse_blocked = true


## A neutral raw-input dictionary (also the shape a BotBrain fills in).
static func blank_raw() -> Dictionary:
	return {"move": Vector2.ZERO, "aim": Vector2.ZERO, "aim_distance": STICK_AIM_DISTANCE,
		"attack": false, "skill_1": false, "skill_2": false, "skill_3": false, "skill_4": false,
		"dodge": false, "interact": false, "sneak": false, "potion": false, "mana_potion": false,
		"level_up": false, "ammo": false, "finisher": false, "pointer": false, "reach": -1.0, "stick": Vector2.ZERO}


static func _any_button(raw: Dictionary) -> bool:
	for key: String in ["attack", "skill_1", "skill_2", "skill_3", "skill_4", "dodge", "interact", "sneak",
			"potion", "mana_potion", "level_up", "ammo", "finisher"]:
		if raw[key]:
			return true
	return false


func poll(owner_node: Node2D, delta: float) -> void:
	var raw := blank_raw()
	match source:
		Source.BOT:
			raw.pointer = true
			if bot:
				bot.think(owner_node, delta, raw)
		Source.KEYBOARD_MOUSE:
			_read_kbm(owner_node, raw)
		Source.GAMEPAD:
			_read_pad(device, raw)
		Source.ANY:
			var pad := raw.duplicate()
			_read_pad(device, pad)
			var pad_active: bool = pad.move != Vector2.ZERO or pad.aim != Vector2.ZERO or _any_button(pad)
			var mouse_pos := owner_node.get_global_mouse_position()
			var kbm_moved := mouse_pos.distance_squared_to(_last_mouse) > 4.0
			_last_mouse = mouse_pos
			_read_kbm(owner_node, raw)
			var kbm_active: bool = kbm_moved or raw.move != Vector2.ZERO or _any_button(raw)
			if pad_active:
				_using_gamepad = true
			elif kbm_active:
				_using_gamepad = false
			Keybinds.last_input_pad = _using_gamepad
			if _using_gamepad:
				raw = pad
	if source == Source.GAMEPAD or (source == Source.ANY and _using_gamepad):
		_read_pad_menu(device)
	_apply(raw, delta)
	if is_using_gamepad() and not menu_lock:
		_assist_aim(owner_node)


## Bends a stick's aim toward the enemy nearest to where it points (Settings "aim_assist").
func _assist_aim(owner_node: Node2D) -> void:
	var strength := Settings.aim_assist()
	if strength == "off":
		return
	var targets: Array[Vector2] = []
	for node in owner_node.get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Actor
		if enemy and enemy.is_alive() and enemy.visible:
			targets.append(enemy.global_position)
	aim = AimAssist.bend(aim, owner_node.global_position, targets, strength)


func _apply(raw: Dictionary, delta: float = 0.0) -> void:
	if menu_lock:
		for key: String in ["attack", "skill_1", "skill_2", "skill_3", "skill_4", "dodge", "interact",
				"potion", "mana_potion", "level_up", "ammo", "finisher"]:
			_edge(StringName(key), raw[key])
		move = Vector2.ZERO
		aim_stick = Vector2.ZERO
		attack_held = false
		attack_pressed = false
		sneak_held = false
		dodge_pressed = false
		interact_pressed = false
		potion_pressed = false
		mana_potion_pressed = false
		level_up_pressed = false
		ammo_pressed = false
		finisher_pressed = false
		for i in SKILL_SLOTS:
			skill_held[i] = false
			skill_pressed[i] = false
		return
	var m: Vector2 = raw.move
	move = m.limit_length(1.0)
	var a: Vector2 = raw.aim
	if a.length() > 0.1:
		aim = a.normalized()
		aim_distance = raw.aim_distance
	elif move.length() > 0.1 and (_using_gamepad or source == Source.GAMEPAD):
		aim = move.normalized()
	aim_is_pointer = raw.pointer
	aim_stick = raw.stick
	var reach: float = raw.reach
	if reach >= 0.0:
		stick_reach = reach if reach > stick_reach else move_toward(stick_reach, reach, STICK_REACH_FALL * delta)
	attack_held = raw.attack
	sneak_held = raw.sneak
	attack_pressed = _edge(&"attack", raw.attack)
	for i in SKILL_SLOTS:
		var key := "skill_%d" % (i + 1)
		skill_held[i] = raw[key]
		skill_pressed[i] = _edge(StringName(key), raw[key])
	dodge_pressed = _edge(&"dodge", raw.dodge)
	interact_pressed = _edge(&"interact", raw.interact)
	potion_pressed = _edge(&"potion", raw.potion)
	mana_potion_pressed = _edge(&"mana_potion", raw.mana_potion)
	level_up_pressed = _edge(&"level_up", raw.level_up)
	ammo_pressed = _edge(&"ammo", raw.ammo)
	finisher_pressed = _edge(&"finisher", raw.finisher)


func _edge(action: StringName, state: bool) -> bool:
	var was: bool = _prev.get(action, false)
	_prev[action] = state
	return state and not was


func _read_kbm(owner_node: Node2D, raw: Dictionary) -> void:
	if _mouse_blocked and not (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
			or Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE)):
		_mouse_blocked = false
	var mouse := not _mouse_blocked
	raw.move = Vector2(float(Keybinds.is_pressed(&"move_right", mouse)) - float(Keybinds.is_pressed(&"move_left", mouse)),
		float(Keybinds.is_pressed(&"move_down", mouse)) - float(Keybinds.is_pressed(&"move_up", mouse)))
	var to_mouse := owner_node.get_global_mouse_position() - (owner_node.global_position + Vector2(0, -8))
	raw.aim = to_mouse
	raw.aim_distance = to_mouse.length()
	raw.pointer = true
	raw.attack = Keybinds.is_pressed(&"attack", mouse)
	for i in SKILL_SLOTS:
		var key := "skill_%d" % (i + 1)
		raw[key] = Keybinds.is_pressed(StringName(key), mouse)
	raw.dodge = Keybinds.is_pressed(&"dodge", mouse)
	raw.interact = Keybinds.is_pressed(&"interact", mouse)
	raw.sneak = Keybinds.is_pressed(&"sneak", mouse)
	raw.potion = Keybinds.is_pressed(&"potion", mouse)
	raw.mana_potion = Keybinds.is_pressed(&"mana_potion", mouse)
	raw.level_up = Keybinds.is_pressed(&"level_up", mouse)
	raw.ammo = Keybinds.is_pressed(&"ammo", mouse)
	raw.finisher = Keybinds.is_pressed(&"finisher", mouse)


func _read_pad(pad: int, raw: Dictionary) -> void:
	var stick := Vector2(Input.get_joy_axis(pad, JOY_AXIS_LEFT_X), Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y))
	if stick.length() < DEADZONE:
		stick = Vector2.ZERO
	var buttons := Vector2(float(Keybinds.is_pad_pressed(&"move_right", pad)) - float(Keybinds.is_pad_pressed(&"move_left", pad)),
		float(Keybinds.is_pad_pressed(&"move_down", pad)) - float(Keybinds.is_pad_pressed(&"move_up", pad)))
	raw.move = stick if stick != Vector2.ZERO else buttons
	var right := Vector2(Input.get_joy_axis(pad, JOY_AXIS_RIGHT_X), Input.get_joy_axis(pad, JOY_AXIS_RIGHT_Y))
	if right.length() >= DEADZONE:
		raw.aim = right
		raw.stick = right.limit_length(1.0)
		raw.reach = clampf(inverse_lerp(DEADZONE, STICK_FULL_TILT, right.length()), 0.0, 1.0)
	raw.aim_distance = STICK_AIM_DISTANCE
	for key: String in ["attack", "skill_1", "skill_2", "skill_3", "skill_4", "dodge", "interact", "sneak",
			"potion", "mana_potion", "level_up", "ammo", "finisher"]:
		raw[key] = Keybinds.is_pad_pressed(StringName(key), pad)

func _read_pad_menu(pad: int) -> void:
	var x := Input.get_joy_axis(pad, JOY_AXIS_LEFT_X)
	var y := Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y)
	pad_menu.left = Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_LEFT) or x < -0.6
	pad_menu.right = Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_RIGHT) or x > 0.6
	pad_menu.up = Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_UP) or y < -0.6
	pad_menu.down = Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_DOWN) or y > 0.6
	pad_menu.confirm = Input.is_joy_button_pressed(pad, JOY_BUTTON_A)
	pad_menu.back = Input.is_joy_button_pressed(pad, JOY_BUTTON_B)


## True on the frame a pad menu button goes down (menus call this once per frame per button).
func pad_menu_pressed(button: String) -> bool:
	return _edge(StringName("menu_" + button), bool(pad_menu.get(button, false)))


## ANY-source players: true while the gamepad is the device in use.
func is_using_gamepad() -> bool:
	return source == Source.GAMEPAD or (source == Source.ANY and _using_gamepad)