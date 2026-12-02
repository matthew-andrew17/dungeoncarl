class_name PlayerInput
extends Node
## Turns one device (or a bot) into intents. Characters only consume intents, so local co-op is
## "another PlayerInput" and online co-op is "intents arriving over the network".

enum Source { ANY, KEYBOARD_MOUSE, GAMEPAD, BOT }

const DEADZONE := 0.25
const STICK_AIM_DISTANCE := 90.0

var source: Source = Source.ANY
## Joypad device id when source is GAMEPAD (or the pad used in ANY mode).
var device: int = 0
var bot: BotBrain = null

# Intents (read by the character each physics tick).
var move: Vector2 = Vector2.ZERO
var aim: Vector2 = Vector2.RIGHT
var aim_distance: float = STICK_AIM_DISTANCE
var attack_held: bool = false
var attack_pressed: bool = false
var skill_held: bool = false
var skill_pressed: bool = false
var dodge_pressed: bool = false
var interact_pressed: bool = false
var potion_pressed: bool = false
var sneak_held: bool = false
## True when aim_distance comes from a pointer (mouse, bot) rather than a stick.
var aim_is_pointer: bool = false

var _prev: Dictionary = {}
var _using_gamepad: bool = false
var _last_mouse: Vector2 = Vector2.ZERO
## Set when a menu click unpauses the game, so that click doesn't also attack.
static var _mouse_blocked := false


## Ignore mouse-bound actions until every mouse button has been released.
static func block_mouse_until_release() -> void:
	_mouse_blocked = true


func poll(owner_node: Node2D, delta: float) -> void:
	var raw := {"move": Vector2.ZERO, "aim": Vector2.ZERO, "aim_distance": STICK_AIM_DISTANCE,
		"attack": false, "skill": false, "dodge": false, "interact": false, "sneak": false,
		"potion": false, "pointer": false}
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
			var pad_active: bool = pad.move != Vector2.ZERO or pad.aim != Vector2.ZERO \
				or pad.attack or pad.skill or pad.dodge or pad.interact or pad.sneak or pad.potion
			var mouse_pos := owner_node.get_global_mouse_position()
			var kbm_moved := mouse_pos.distance_squared_to(_last_mouse) > 4.0
			_last_mouse = mouse_pos
			_read_kbm(owner_node, raw)
			var kbm_active: bool = kbm_moved or raw.move != Vector2.ZERO or raw.attack or raw.skill or raw.dodge or raw.sneak or raw.potion
			if pad_active:
				_using_gamepad = true
			elif kbm_active:
				_using_gamepad = false
			if _using_gamepad:
				raw = pad
	_apply(raw)


func _apply(raw: Dictionary) -> void:
	var m: Vector2 = raw.move
	move = m.limit_length(1.0)
	var a: Vector2 = raw.aim
	if a.length() > 0.1:
		aim = a.normalized()
		aim_distance = raw.aim_distance
	elif move.length() > 0.1 and (_using_gamepad or source == Source.GAMEPAD):
		aim = move.normalized()
	aim_is_pointer = raw.pointer
	attack_held = raw.attack
	skill_held = raw.skill
	sneak_held = raw.sneak
	attack_pressed = _edge(&"attack", raw.attack)
	skill_pressed = _edge(&"skill", raw.skill)
	dodge_pressed = _edge(&"dodge", raw.dodge)
	interact_pressed = _edge(&"interact", raw.interact)
	potion_pressed = _edge(&"potion", raw.potion)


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
	raw.skill = Keybinds.is_pressed(&"skill", mouse)
	raw.dodge = Keybinds.is_pressed(&"dodge", mouse)
	raw.interact = Keybinds.is_pressed(&"interact", mouse)
	raw.sneak = Keybinds.is_pressed(&"sneak", mouse)
	raw.potion = Keybinds.is_pressed(&"potion", mouse)


func _read_pad(pad: int, raw: Dictionary) -> void:
	var stick := Vector2(Input.get_joy_axis(pad, JOY_AXIS_LEFT_X), Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y))
	if stick.length() < DEADZONE:
		stick = Vector2.ZERO
	var dpad := Vector2(
		float(Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_RIGHT)) - float(Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_LEFT)),
		float(Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_DOWN)) - float(Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_UP)))
	raw.move = stick if stick != Vector2.ZERO else dpad
	var right := Vector2(Input.get_joy_axis(pad, JOY_AXIS_RIGHT_X), Input.get_joy_axis(pad, JOY_AXIS_RIGHT_Y))
	raw.aim = right if right.length() >= DEADZONE else Vector2.ZERO
	raw.aim_distance = STICK_AIM_DISTANCE
	raw.attack = Input.is_joy_button_pressed(pad, JOY_BUTTON_X) or Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_RIGHT) > 0.5
	raw.skill = Input.is_joy_button_pressed(pad, JOY_BUTTON_Y) or Input.is_joy_button_pressed(pad, JOY_BUTTON_RIGHT_SHOULDER)
	raw.dodge = Input.is_joy_button_pressed(pad, JOY_BUTTON_A) or Input.is_joy_button_pressed(pad, JOY_BUTTON_LEFT_SHOULDER)
	raw.interact = Input.is_joy_button_pressed(pad, JOY_BUTTON_B)
	raw.sneak = Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_LEFT) > 0.5
	raw.potion = Input.is_joy_button_pressed(pad, JOY_BUTTON_BACK)
