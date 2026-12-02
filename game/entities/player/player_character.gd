class_name PlayerCharacter
extends Actor
## A contestant. Consumes intents from its PlayerInput and never reads devices directly.
## Hurt is an overlay (flash + i-frames), not a state, so there is no stun-lock.

enum State { IDLE, MOVE, ATTACK, SKILL, DODGE, DEAD }
enum Phase { WINDUP, ACTIVE, RECOVERY }

const COLORS: Array[Color] = [Color("3fc1c9"), Color("f5a623"), Color("c77dff"), Color("7ed957")]
## Folding-chair combo. "lunge" is forward speed (px/s) during the active frames.
const COMBO := [
	{"damage": 10.0, "knockback": 80.0, "windup": 0.08, "active": 0.10, "recovery": 0.15,
		"hitstop": 0.04, "shake": 0.0, "lunge": 120.0, "reach": 13.0, "radius": 15.0},
	{"damage": 10.0, "knockback": 80.0, "windup": 0.08, "active": 0.10, "recovery": 0.15,
		"hitstop": 0.04, "shake": 0.0, "lunge": 120.0, "reach": 13.0, "radius": 15.0},
	{"damage": 18.0, "knockback": 200.0, "windup": 0.10, "active": 0.12, "recovery": 0.25,
		"hitstop": 0.08, "shake": 2.5, "lunge": 180.0, "reach": 15.0, "radius": 18.0},
]
const ATTACK_BUFFER := 0.2
const COMBO_WINDOW := 0.3
const CHAIN_FROM_RECOVERY := 0.4
const ATTACK_MOVE_FACTOR := 0.25
const DODGE_DURATION := 0.25
const DODGE_IFRAMES := 0.2
const DODGE_COOLDOWN := 0.6
const DODGE_SPEED := 280.0
const SKILL_COOLDOWN := 4.0
const SKILL_CAST_TIME := 0.15
const GRENADE_FLIGHT := 0.4
const GRENADE_RADIUS := 36.0
const GRENADE_DAMAGE := 25.0
const GRENADE_MIN_RANGE := 30.0
const GRENADE_MAX_RANGE := 130.0
const HIT_GRACE := 0.5
const RESPAWN_DELAY := 1.0
const RESPAWN_GRACE := 1.5
## Noise radii (px) for perception: a chair swing is loud, a grenade is louder.
const MELEE_NOISE := 110.0
const GRENADE_NOISE := 220.0

signal state_changed(state: State)

var player_index: int = 0
var input: PlayerInput
var definition: CharacterDefinition
var world: Node2D
var spawn_position: Vector2
var color: Color = COLORS[0]
var state: State = State.IDLE
var gold: int = 0
var skill_cooldown: float = 0.0
var dodge_cooldown: float = 0.0
var melee_hitbox: Hitbox

var _phase: Phase = Phase.WINDUP
var _phase_time: float = 0.0
var _combo_index: int = 0
var _combo_window: float = 0.0
var _attack_buffer: float = 0.0
var _swing_dir: Vector2 = Vector2.RIGHT
var _state_time: float = 0.0
var _dodge_dir: Vector2 = Vector2.RIGHT


func setup(p_index: int, p_input: PlayerInput, p_definition: CharacterDefinition, p_spawn: Vector2, p_world: Node2D) -> void:
	player_index = p_index
	input = p_input
	definition = p_definition
	spawn_position = p_spawn
	world = p_world
	position = p_spawn
	color = COLORS[p_index % COLORS.size()]
	name = "Player%d" % (p_index + 1)


func _ready() -> void:
	add_to_group("players")
	body_radius = 5.0
	_setup_actor(definition.to_stats(), Faction.PLAYER, 7.0, Vector2(0, -9))
	collision_layer = Layers.PLAYERS
	collision_mask = Layers.WORLD | Layers.PITS
	health.grace_period = HIT_GRACE
	input.name = "Input"
	add_child(input)

	melee_hitbox = Hitbox.new()
	melee_hitbox.name = "MeleeHitbox"
	add_child(melee_hitbox)
	melee_hitbox.setup(Faction.PLAYER, 15.0)
	melee_hitbox.origin_node = self
	add_child(OcclusionSilhouette.new().setup(self, color, 23.0, 6.0))

	PlayerRegistry.register(self)
	EventBus.player_spawned.emit(self)


func _exit_tree() -> void:
	PlayerRegistry.unregister(self)


func can_dodge() -> bool:
	return state != State.DEAD and dodge_cooldown <= 0.0


func is_attack_active() -> bool:
	return state == State.ATTACK and _phase == Phase.ACTIVE


func collect_pickup(kind: StringName, amount: int) -> void:
	match kind:
		Pickup.GOLD:
			gold += amount
		Pickup.HEALTH:
			health.heal(amount)
	EventBus.pickup_collected.emit(self, kind, amount)


func _physics_process(delta: float) -> void:
	input.poll(self, delta)
	_tick_timers(delta)
	if input.attack_pressed:
		_attack_buffer = ATTACK_BUFFER

	var move_velocity := Vector2.ZERO
	match state:
		State.DEAD:
			_process_dead()
		State.IDLE, State.MOVE:
			move_velocity = _process_free()
		State.ATTACK:
			move_velocity = _process_attack(delta)
		State.SKILL:
			move_velocity = input.move * _speed() * 0.5
			if _state_time >= SKILL_CAST_TIME:
				_set_state(State.IDLE)
		State.DODGE:
			move_velocity = _process_dodge()

	velocity = Tuning.iso(move_velocity) + _tick_knockback(delta)
	move_and_slide()
	_update_visibility()
	queue_redraw()


func _tick_timers(delta: float) -> void:
	_state_time += delta
	_tick_flash(delta)
	skill_cooldown = maxf(0.0, skill_cooldown - delta)
	dodge_cooldown = maxf(0.0, dodge_cooldown - delta)
	_attack_buffer = maxf(0.0, _attack_buffer - delta)
	_combo_window = maxf(0.0, _combo_window - delta)


func _speed() -> float:
	return stats.get_value(StatBlock.MOVE_SPEED)


func _process_free() -> Vector2:
	if input.aim.length() > 0.1:
		facing = input.aim
	if _try_dodge():
		return Vector2.ZERO
	if _attack_buffer > 0.0 or input.attack_held:
		_start_attack((_combo_index + 1) % COMBO.size() if _combo_window > 0.0 else 0)
		return Vector2.ZERO
	if input.skill_pressed and skill_cooldown <= 0.0:
		_start_skill()
		return Vector2.ZERO
	_set_state(State.MOVE if input.move.length() > 0.1 else State.IDLE)
	return input.move * _speed()


func _start_attack(index: int) -> void:
	_combo_index = index
	_phase = Phase.WINDUP
	_phase_time = 0.0
	_attack_buffer = 0.0
	if input.aim.length() > 0.1:
		facing = input.aim
	_swing_dir = facing
	_set_state(State.ATTACK)


func _process_attack(delta: float) -> Vector2:
	_phase_time += delta
	var step: Dictionary = COMBO[_combo_index]
	match _phase:
		Phase.WINDUP:
			if _try_dodge():
				return Vector2.ZERO
			if _phase_time >= step.windup:
				_phase = Phase.ACTIVE
				_phase_time = 0.0
				_activate_melee(step)
				EventBus.noise_emitted.emit(global_position, MELEE_NOISE, self)
		Phase.ACTIVE:
			if _phase_time >= step.active:
				melee_hitbox.deactivate()
				_phase = Phase.RECOVERY
				_phase_time = 0.0
			else:
				return _swing_dir * float(step.lunge)
		Phase.RECOVERY:
			if _try_dodge():
				return Vector2.ZERO
			var wants_next := _attack_buffer > 0.0 or input.attack_held
			if wants_next and _combo_index < COMBO.size() - 1 and _phase_time >= step.recovery * CHAIN_FROM_RECOVERY:
				_start_attack(_combo_index + 1)
				return Vector2.ZERO
			if _phase_time >= step.recovery:
				_combo_window = COMBO_WINDOW
				_set_state(State.IDLE)
			return input.move * _speed() * ATTACK_MOVE_FACTOR
	return Vector2.ZERO


func _activate_melee(step: Dictionary) -> void:
	var spec := DamageSpec.new(float(step.damage) * stats.get_value(StatBlock.DAMAGE), float(step.knockback))
	spec.crit_chance = stats.get_value(StatBlock.CRIT_CHANCE)
	spec.crit_multiplier = stats.get_value(StatBlock.CRIT_MULTIPLIER)
	spec.hitstop = step.hitstop
	spec.shake = step.shake
	spec.source = self
	melee_hitbox.position = _swing_dir * float(step.reach) + Vector2(0, -6)
	melee_hitbox.set_radius(step.radius)
	melee_hitbox.activate(spec)


func _try_dodge() -> bool:
	if not input.dodge_pressed or not can_dodge():
		return false
	melee_hitbox.deactivate()
	_dodge_dir = input.move.normalized() if input.move.length() > 0.1 else facing
	dodge_cooldown = DODGE_COOLDOWN
	health.invulnerable = true
	_set_state(State.DODGE)
	if world:
		world.add_child(Puff.new().setup(global_position, Color(0.8, 0.75, 0.65)))
	EventBus.player_dodged.emit(self)
	return true


func _process_dodge() -> Vector2:
	if _state_time >= DODGE_IFRAMES:
		health.invulnerable = false
	if _state_time >= DODGE_DURATION:
		health.invulnerable = false
		_set_state(State.IDLE)
		return Vector2.ZERO
	var t := _state_time / DODGE_DURATION
	return _dodge_dir * DODGE_SPEED * lerpf(1.2, 0.6, t)


func _start_skill() -> void:
	skill_cooldown = SKILL_COOLDOWN
	_set_state(State.SKILL)
	var spec := DamageSpec.new(GRENADE_DAMAGE * stats.get_value(StatBlock.DAMAGE), 160.0)
	spec.crit_chance = stats.get_value(StatBlock.CRIT_CHANCE)
	spec.crit_multiplier = stats.get_value(StatBlock.CRIT_MULTIPLIER)
	spec.hitstop = 0.06
	spec.shake = 3.0
	spec.source = self
	var distance := clampf(input.aim_distance, GRENADE_MIN_RANGE, GRENADE_MAX_RANGE)
	var target := global_position + facing * distance
	var grenade := LobbedProjectile.new().setup(Faction.PLAYER, global_position + Vector2(0, -1), target,
		GRENADE_FLIGHT, GRENADE_RADIUS, spec, Color(1.0, 0.55, 0.15))
	world.add_child(grenade)


func _on_died() -> void:
	melee_hitbox.deactivate()
	health.invulnerable = false
	_set_state(State.DEAD)
	EventBus.player_died.emit(self)


func _process_dead() -> void:
	if _state_time >= RESPAWN_DELAY and (input.attack_pressed or input.interact_pressed):
		respawn()


func respawn() -> void:
	global_position = spawn_position
	reset_physics_interpolation()
	_knockback = Vector2.ZERO
	health.revive()
	health.grant_grace(RESPAWN_GRACE)
	_attack_buffer = 0.0
	_set_state(State.IDLE)
	EventBus.player_respawned.emit(self)


func _set_state(new_state: State) -> void:
	if state == new_state:
		return
	state = new_state
	_state_time = 0.0
	state_changed.emit(state)


func _update_visibility() -> void:
	var blinking := state != State.DODGE and state != State.DEAD and health.is_invulnerable()
	modulate.a = 0.45 if blinking and int(Time.get_ticks_msec() / 70.0) % 2 == 0 else 1.0


func _draw() -> void:
	if state == State.DEAD:
		_draw_shadow(8.0)
		draw_rect(Rect2(-8, -4, 16, 5), color.darkened(0.5))
		draw_circle(Vector2(9, -2), 3.0, Color("e8c39e").darkened(0.3))
		return
	_draw_shadow(7.0)
	var body := _body_color(color)
	if state == State.DODGE:
		var spin := _state_time * 30.0
		draw_circle(Vector2(0, -6), 6.0, body)
		draw_line(Vector2(0, -6), Vector2(0, -6) + Vector2.from_angle(spin) * 5.0, body.darkened(0.4), 2.0)
		return

	var skin := _body_color(Color("e8c39e"))
	var bob := sin(_state_time * 18.0) if state == State.MOVE else 0.0
	draw_rect(Rect2(-4, -6, 3, 6), body.darkened(0.45))
	draw_rect(Rect2(1, -6 + absf(bob) * 0.5, 3, 6 - absf(bob) * 0.5), body.darkened(0.45))
	draw_rect(Rect2(-5, -16, 10, 11), body)
	draw_rect(Rect2(-5, -9, 10, 1), body.darkened(0.3))
	draw_circle(Vector2(0, -19), 4.0, skin)
	draw_circle(Vector2(facing.x * 2.0, -19.5 + facing.y), 1.0, Color.BLACK)

	# The folding chair: the unclassed contestant's gimmick weapon.
	var angle := facing.angle()
	if state == State.ATTACK:
		var swing := -1.0 if _combo_index == 1 else 1.0
		var t := 0.0
		match _phase:
			Phase.WINDUP: t = -1.0
			Phase.ACTIVE: t = lerpf(-1.0, 1.0, _phase_time / float(COMBO[_combo_index].active))
			Phase.RECOVERY: t = 1.0
		angle = _swing_dir.angle() + t * 1.1 * swing
	draw_set_transform(Vector2(0, -11), angle)
	draw_rect(Rect2(5, -3, 9, 6), Color("9aa0a6"))
	draw_rect(Rect2(5, -3, 9, 6), Color("5f6368"), false, 1.0)
	draw_set_transform(Vector2.ZERO)

	if is_attack_active():
		var step: Dictionary = COMBO[_combo_index]
		var a := _swing_dir.angle()
		var r := float(step.reach) + float(step.radius) * 0.6
		draw_arc(Vector2(0, -6), r, a - 1.1, a + 1.1, 14, Color(1, 1, 1, 0.85), 3.0)

	if PlayerRegistry.count() > 1:
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(-6, -26), "P%d" % (player_index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, color)
