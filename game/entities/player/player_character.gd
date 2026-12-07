class_name PlayerCharacter
extends Actor
## A contestant. Consumes intents from its PlayerInput and never reads devices directly.
## Hurt is an overlay (flash + i-frames), not a state, so there is no stun-lock.
## What the attack button and the four skill slots do comes from the CharacterBuild (race, class,
## skills, items): the weapon picks the basic attack, the class its signature version and its dodge.
## Deliveries that move the body (combos, strikes, dashes, dodges, bow draws) are states here,
## everything else goes through SkillCaster.

enum State { IDLE, MOVE, ATTACK, SKILL, DODGE, DEAD, AIM, DRAW, DASH }
enum Phase { WINDUP, ACTIVE, RECOVERY }

const COLORS: Array[Color] = [Color("3fc1c9"), Color("f5a623"), Color("c77dff"), Color("7ed957")]
const CHARACTER: CharacterDefinition = preload("res://data/characters/contestant.tres")
## An attack pressed between shots or mid-cast waits this long instead of being dropped.
const ATTACK_BUFFER := 0.35
## Shortest gamepad aim distance (stick barely tilted) for aimed skills without a min_range.
const STICK_MIN_AIM := 40.0
## Gamepad aiming: the right stick slides the target this fast (px/s at full tilt), so it can be
## parked exactly on a spot; it starts at this fraction of the way from the minimum to the reach.
## Holding the stick ramps up to PAD_CURSOR_FAST over PAD_CURSOR_RAMP seconds, so long throws are
## quick while a small nudge stays precise. (Playtest: 120 px/s felt slow.)
const PAD_CURSOR_SPEED := 200.0
const PAD_CURSOR_FAST := 360.0
const PAD_CURSOR_RAMP := 0.35
const PAD_CURSOR_START := 0.6
## Item base or family -> held-weapon drawing (see weapon_look).
const WEAPON_LOOKS := {&"folding_chair": "chair", &"claw_hammer": "hammer", &"rusty_longsword": "sword",
	&"mop_staff": "staff", &"hobby_bow": "bow", &"bootleg_katana": "katana", &"sledgehammer": "sledgehammer",
	&"tire_iron": "tire_iron", &"selfie_stick": "selfie_stick", &"compound_bow": "compound_bow",
	&"repo_crossbow": "crossbow", &"sword": "sword", &"blunt": "hammer", &"staff": "staff", &"bow": "bow"}
## Half-arc (radians) each weapon sweeps through a melee swing: heavy things swing wide.
const SWING_ARCS := {"chair": 1.4, "hammer": 1.5, "sledgehammer": 1.7, "tire_iron": 1.3, "sword": 1.1,
	"katana": 1.25, "staff": 0.7, "selfie_stick": 0.7, "bow": 0.5, "compound_bow": 0.5, "crossbow": 0.4, "fists": 0.5}
## How far each held weapon reaches from the grip (px): the swing smear is drawn out to it.
const WEAPON_LENGTHS := {"chair": 14.0, "hammer": 16.0, "sledgehammer": 21.0, "tire_iron": 17.0, "sword": 19.0,
	"katana": 23.0, "staff": 18.0, "selfie_stick": 18.0, "fists": 9.0}
## Weapon looks drawn by _draw_bow, and the ones held upright at rest like a walking stick.
const BOW_LOOKS: Array[String] = ["bow", "compound_bow", "crossbow"]
const STAFF_LOOKS: Array[String] = ["staff", "selfie_stick"]
## A swing pulls back this much (fraction of its arc) past the wind-up angle before the sweep, and
## overshoots the end by SWING_OVERSHOOT before settling in recovery.
const SWING_PULLBACK := 0.25
const SWING_OVERSHOOT := 0.15
## How fast a weapon that isn't mid-swing turns to where it should be (exponential, per second).
const WEAPON_TURN_SPEED := 18.0
## Seconds a cast pushes the held weapon toward the aim (staff thrust, tip flare).
const CAST_KICK_TIME := 0.18
## Seconds a skill's pose lasts (weapon raised for a shout, pointed for a spell).
const POSE_TIME := 0.35
## Seconds the swing smear lingers after the active window.
const SMEAR_FADE := 0.1
const SPRITE_SHEET := &"contestant"
## Sneaking squashes the sprite to this height.
const SNEAK_CROUCH := 0.75
## Seconds the death animation takes to topple.
const DEATH_ANIM_TIME := 0.45
const COMBO_WINDOW := 0.3
const CHAIN_FROM_RECOVERY := 0.4
const ATTACK_MOVE_FACTOR := 0.25
## A dodge pressed while it can't happen yet (mid-swing, mid-cast, on cooldown) waits this long.
const DODGE_BUFFER := 0.4
## Same for a skill press (mid-swing, mid-roll, or a cooldown about to end); only longer waits complain.
const SKILL_BUFFER := 0.4
const SKILL_CAST_TIME := 0.15
const AIM_MOVE_FACTOR := 0.45
const DRAW_MOVE_FACTOR := 0.5
## A bow released this early is a plain shot.
const MIN_DRAW := 0.12
## Sneaking: slower, and enemies only notice you at a fraction of their usual distance.
const SNEAK_SPEED_FACTOR := 0.45
const SNEAK_DETECTION_FACTOR := 0.4
## Melee damage multiplier against enemies that haven't noticed anyone yet.
const AMBUSH_MULTIPLIER := 2.5
const HIT_GRACE := 0.5
const RESPAWN_DELAY := 1.0
const RESPAWN_GRACE := 1.5
## Noise radius (px) of a melee swing when the skill doesn't say.
const MELEE_NOISE := 110.0
const LEVEL_CURVE: LevelCurve = preload("res://data/progression/contestant_curve.tres")
## Co-op: XP picked up by one contestant goes in full to every living contestant this close.
const XP_SHARE_RADIUS := 400.0
## Seconds between "not enough mana" complaints.
const DENY_COOLDOWN := 0.8
## The finisher (full hype): a big nova around the contestant. Damage = base x level factor x DAMAGE
## stat; kills within FINISHER_WINDOW seconds count toward its multikill.
const FINISHER_RADIUS := 120.0
const FINISHER_DAMAGE := 32.0
const FINISHER_PER_LEVEL := 0.12
const FINISHER_WINDOW := 0.5
const FINISHER_TITLES: Array[String] = ["SEASON FINALE!", "CLIFFHANGER!", "PLOT TWIST!", "SWEEPS WEEK!",
	"THE BIG REVEAL!", "SHOCK ELIMINATION!", "RATINGS GOLD!", "UNSCRIPTED!"]

signal state_changed(state: State)

var player_index: int = 0
var input: PlayerInput
var definition: CharacterDefinition
var world: Node2D
var spawn_position: Vector2
var color: Color = COLORS[0]
var state: State = State.IDLE
var gold: int = 0
var experience := Experience.new(LEVEL_CURVE)
var potions: int = 0
var mana_potions: int = 0
## Sponsor Bailouts (revives) left; -1 means unlimited (the M0 arena has no run).
var bailouts: int = -1
## Inside a Green Room: union rules, so no attacking and no taking damage.
var safe: bool = false
var dodge_cooldown: float = 0.0
## Set before the node enters the tree to override the default (title-screen race, unclassed).
var build: CharacterBuild
var mana := ResourcePool.new()
## skill id -> seconds left.
var cooldowns: Dictionary = {}
## skill id -> RemoteCharge waiting for its detonation press.
var remote_charges: Dictionary = {}
var melee_hitbox: Hitbox
var _aim_guide: Node2D
var _offer_rng := RandomNumberGenerator.new()

var _phase: Phase = Phase.WINDUP
var _phase_time: float = 0.0
## The swing being performed: combo steps (basic attack) or a single strike step (a skill).
var _attack_def: SkillDefinition
var _attack_params: Dictionary = {}
var _combo: Array = []
var _combo_index: int = 0
var _attack_chains: bool = false
var _attack_speed: float = 1.0
var _combo_window: float = 0.0
var _attack_buffer: float = 0.0
## Set when the attack button fired an aimed skill: no basic attack until that button is released.
var _attack_spent := false
var _swing_dir: Vector2 = Vector2.RIGHT
## The held weapon's drawn angle (see _update_weapon_angle), a cast's thrust and a skill's pose.
var _weapon_angle: float = 0.0
var _cast_kick: float = 0.0
var _pose: StringName = &""
var _pose_time: float = 0.0
var _pose_color: Color = Color.WHITE
## The swing smear: from the angle the sweep started at to the weapon's latest, fading after.
var _active_start: float = 0.0
var _smear_from: float = 0.0
var _smear_to: float = 0.0
var _smear_left: float = 0.0
var _smear_length: float = 16.0
var _smear_color: Color = Color.WHITE
var _state_time: float = 0.0
var _sprite: ActorSprite
## The species-and-gear look the sprite wears; rebuilt (null) whenever the build changes.
var _look: ContestantLook = null
var _weapon_layer: Node2D
var _overlay: Node2D
var _dodge_dir: Vector2 = Vector2.RIGHT
var _dodge_def: SkillDefinition
var _dodge_params: Dictionary = {}
var _dodge_buffer: float = 0.0
var _skill_buffer: Array[float] = []
## Tumble rank 3: the next bow shot within this many seconds is fully drawn.
var _quickdraw: float = 0.0
var _shot_timer: float = 0.0
## Bow follow-through: seconds left of the release (string snap, recoil, streak) and how drawn it was.
var _loosed: float = 0.0
var _loosed_power: float = 0.0
const LOOSE_TIME := 0.3
var _aim_slot: int = -1
var _dash_def: SkillDefinition
var _dash_params: Dictionary = {}
var _dash_dir: Vector2 = Vector2.RIGHT
var _dash_spec: DamageSpec
## skill id -> {"time": left, "heal_rate": hp/s, "acc": fractional hp}.
## Unopened loot boxes (LootBox tiers), opened at the Green Room terminal.
var boxes: Array[int] = []
var hype := HypeMeter.new()
## Sponsoring patron id (PatronDefinition) or &"" and favour points with them.
var patron: StringName = &""
var favour: int = 0
## Highest favour tier reached with this patron (each new tier pays a box once).
var patron_best: int = 0
## Kills counted for the finisher in flight (ShowTracker adds them while finisher_window > 0).
var finisher_window: float = 0.0
## The finisher being performed (its effect node) and how long the contestant is still locked in it.
var _finisher: Finisher = null
var _finisher_lock: float = 0.0
var finisher_kills: int = 0
var _hype_tier: int = 0
var _buffs: Dictionary = {}
var _deny_timer: float = 0.0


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
	if build == null:
		build = CharacterBuild.create(RunState.chosen_race)
	_setup_actor(definition.to_stats(), Faction.PLAYER, 7.0, Vector2(0, -9))
	collision_layer = Layers.PLAYERS
	collision_mask = Layers.WORLD | Layers.PITS
	health.grace_period = HIT_GRACE
	health.player = true
	input.name = "Input"
	add_child(input)
	_offer_rng.seed = hash("offers:%d" % player_index)
	_apply_level_stats()
	health.set_current(health.max_health)
	mana.fill()

	melee_hitbox = Hitbox.new()
	melee_hitbox.name = "MeleeHitbox"
	add_child(melee_hitbox)
	melee_hitbox.setup(Faction.PLAYER, 15.0)
	melee_hitbox.origin_node = self
	add_child(OcclusionSilhouette.new().setup(self, color, 26.0, 6.0))
	_sprite = ActorSprite.create(SPRITE_SHEET)
	add_child(_sprite)
	_weapon_layer = Node2D.new()
	_weapon_layer.name = "Weapon"
	_weapon_layer.draw.connect(_draw_weapon)
	add_child(_weapon_layer)
	_overlay = Node2D.new()
	_overlay.name = "Overlay"
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	_update_sprite(0.0)
	_aim_guide = Node2D.new()
	_aim_guide.name = "AimGuide"
	_aim_guide.z_index = 6
	_aim_guide.draw.connect(_draw_aim_guide)
	add_child(_aim_guide)

	PlayerRegistry.register(self)
	EventBus.player_spawned.emit(self)


func _exit_tree() -> void:
	PlayerRegistry.unregister(self)


func can_dodge() -> bool:
	return state != State.DEAD and state != State.DASH and dodge_cooldown <= 0.0


func is_attack_active() -> bool:
	return state == State.ATTACK and _phase == Phase.ACTIVE


## Aiming, drawing and casting stay stealthy; only what the skill does makes noise.
func is_sneaking() -> bool:
	var quiet_state := state in [State.IDLE, State.MOVE, State.AIM, State.SKILL, State.DRAW]
	return quiet_state and input != null and input.sneak_held


# --- Build queries --------------------------------------------------------------------------------

## The attack button right now: a signature attack that costs mana (Fire Bolt) falls back to the
## weapon's plain attack (Staff Zap) while you can't pay for it.
func basic_def() -> SkillDefinition:
	var def := GameContent.skill(build.basic_attack())
	if def.mana_cost > 0.0 and mana != null and not mana.can_spend(def.mana_cost):
		return GameContent.skill(build.plain_attack())
	return def


func basic_params() -> Dictionary:
	return basic_def().params_at(build.basic_rank)


func dodge_def() -> SkillDefinition:
	return GameContent.skill(build.dodge_skill())


func dodge_params() -> Dictionary:
	return dodge_def().params_at(build.dodge_rank)


## Seconds between dodges for the class dodge at its rank (cooldown rate applies).
func dodge_cooldown_total() -> float:
	var def := dodge_def()
	return cooldown_total(def) * float(dodge_params().get("cooldown_scale", 1.0))


func slot_def(slot: int) -> SkillDefinition:
	if slot < 0 or slot >= build.slots.size() or build.slots[slot] == &"":
		return null
	return GameContent.skill(build.slots[slot])


func cooldown_left(skill_id: StringName) -> float:
	return float(cooldowns.get(skill_id, 0.0))


## Seconds the skill's full cooldown takes with the current cooldown rate.
func cooldown_total(def: SkillDefinition) -> float:
	return def.cooldown / maxf(0.1, stats.get_value(StatBlock.COOLDOWN_RATE))


func has_charge_out(skill_id: StringName) -> bool:
	return remote_charges.has(skill_id) and is_instance_valid(remote_charges[skill_id])


func can_cast(def: SkillDefinition) -> bool:
	return def != null and cooldown_left(def.id) <= 0.0 and mana.can_spend(def.mana_cost)


## The skill being aimed (AIM state), or null.
## Gamepad aim target relative to the contestant while aiming (ZERO = not placed yet).
var _pad_cursor := Vector2.ZERO
## Seconds the aim stick has been pushed past half tilt (drives the cursor speed ramp).
var _pad_cursor_hold := 0.0


func aiming_def() -> SkillDefinition:
	return slot_def(_aim_slot) if state == State.AIM else null


## Bow draw progress 0..1 (DRAW state), else 0.
func draw_charge() -> float:
	if state != State.DRAW:
		return 0.0
	var draw_time := float(basic_params().get("charge_time", 1.0)) / basic_attack_speed()
	return clampf(_state_time / maxf(0.05, draw_time), 0.0, 1.0)


func draw_range() -> float:
	var p := basic_params()
	return float(p.range) * lerpf(1.0, float(p.get("charge_range", 1.0)), draw_charge())


## Reach of the skill being aimed: grows from max_range to charged_range for chargeable throws.
func aim_range() -> float:
	var def := aiming_def()
	if def == null:
		return 0.0
	var p := def.params_at(build.rank(def.id))
	var reach := float(p.max_range)
	if p.has("charged_range") and p.has("charge_time"):
		var t := clampf(_state_time / float(p.charge_time), 0.0, 1.0)
		reach = lerpf(reach, float(p.charged_range), t)
	return reach


func aim_target() -> Vector2:
	var def := aiming_def()
	if def == null:
		return global_position + facing * PlayerInput.STICK_AIM_DISTANCE
	var p := def.params_at(build.rank(def.id))
	var reach := aim_range()
	var distance := reach
	if input.aim_is_pointer:
		distance = clampf(input.aim_distance, float(p.get("min_range", 0.0)), reach)
	else:
		return global_position + _clamp_cursor(_pad_cursor if _pad_cursor != Vector2.ZERO else facing * reach, p, reach)
	return global_position + facing * distance


func _clamp_cursor(offset: Vector2, p: Dictionary, reach: float) -> Vector2:
	var near := minf(maxf(float(p.get("min_range", 0.0)), STICK_MIN_AIM), reach)
	var dir := offset.normalized() if offset.length() > 0.01 else facing
	return dir * clampf(offset.length(), near, reach)


## Gamepad: the right stick nudges the target point (slowly, proportional to tilt) instead of
## snapping it to stick direction x range; the left stick only walks.
func _steer_pad_cursor(def: SkillDefinition) -> void:
	var p := def.params_at(build.rank(def.id))
	var reach := aim_range()
	if _pad_cursor == Vector2.ZERO:
		var near := minf(maxf(float(p.get("min_range", 0.0)), STICK_MIN_AIM), reach)
		_pad_cursor = facing * lerpf(near, reach, PAD_CURSOR_START)
	var delta := get_physics_process_delta_time()
	_pad_cursor_hold = _pad_cursor_hold + delta if input.aim_stick.length() > 0.5 else 0.0
	var speed := lerpf(PAD_CURSOR_SPEED, PAD_CURSOR_FAST, clampf(_pad_cursor_hold / PAD_CURSOR_RAMP, 0.0, 1.0))
	_pad_cursor = _clamp_cursor(_pad_cursor + input.aim_stick * speed * delta, p, reach)
	facing = _pad_cursor.normalized()


# --- Pickups, XP and level-ups ----------------------------------------------------------------------

func collect_pickup(kind: StringName, amount: int) -> void:
	match kind:
		Pickup.GOLD:
			amount = roundi(amount * maxf(0.0, stats.get_value(StatBlock.GOLD_FIND)))
			gold += amount
		Pickup.HEALTH:
			health.heal(amount)
		Pickup.XP:
			for p in PlayerRegistry.get_alive_players():
				if p == self or p.global_position.distance_to(global_position) <= XP_SHARE_RADIUS:
					(p as PlayerCharacter).gain_xp(amount)
	EventBus.pickup_collected.emit(self, kind, amount)


## Picks up an item: worn at once if its slot is empty, otherwise bagged. Returns "equipped",
## "bagged" or "full" (left on the floor).
func take_item(item: Item) -> String:
	var result := build.take(item)
	if result == "equipped":
		refresh_build()
	if world and result != "full":
		world.add_child(FloatingText.new().setup(global_position + Vector2(0, -28), item.name,
			item.color(), 9, 1.4))
	EventBus.item_found.emit(self, item, result)
	return result


func gain_xp(amount: int) -> void:
	if amount <= 0 or not is_alive():
		return
	var levels := experience.add(amount)
	EventBus.xp_gained.emit(self, amount)
	if levels <= 0:
		return
	var before := health.max_health
	build.on_level(experience.level)
	_apply_level_stats()
	health.heal(health.max_health - before + int(health.max_health * LEVEL_CURVE.heal_on_level))
	mana.fill()
	if world:
		world.add_child(FloatingText.new().setup(global_position + Vector2(0, -30), "LEVEL %d" % experience.level,
			Color(0.55, 1.0, 0.75), 12, 1.2))
	EventBus.player_leveled.emit(self, experience.level)


## The open level-up offer (rolled on first look; [] if no pick is banked).
func open_offer() -> Array:
	return build.open_offer(_offer_rng)


## A fresh level-up hand (bought at the Concierge).
func reroll_offer() -> bool:
	return build.reroll_offer(_offer_rng)


## Banishes a card from the open offer for the rest of the season (bought at the Concierge).
func banish_offer(index: int) -> bool:
	return build.banish(index, _offer_rng)


func choose_offer(index: int) -> bool:
	if not build.choose(index):
		return false
	refresh_build()
	return true


## Re-derives stats after the build changed (offer, class, equipment). Keeps health and mana ratios.
func refresh_build() -> void:
	_look = null
	_apply_level_stats()
	# A new weapon mid-swing or mid-draw: drop the old attack rather than finish it with the new one.
	if (state == State.DRAW or (state == State.ATTACK and _attack_chains)) and _attack_def != basic_def():
		melee_hitbox.deactivate()
		_combo_window = 0.0
		_set_state(State.IDLE)
	EventBus.build_changed.emit(self)


## Spends one banked attribute point (level-up screen, character page).
func spend_stat_point(attribute: StringName) -> bool:
	if not build.spend_stat(attribute):
		return false
	refresh_build()
	return true


func _apply_level_stats() -> void:
	experience.apply_to(stats)
	build.apply_to(stats, experience.level)
	stats.remove_modifiers_from(&"patron")
	var sponsor := patron_def()
	if sponsor:
		for m in ModifierText.parse_all(sponsor.powers_at(sponsor.tier_for(favour)), &"patron"):
			stats.add_modifier(m)
	var ratio := float(health.current) / float(maxi(1, health.max_health))
	var new_max := int(stats.get_value(StatBlock.MAX_HEALTH))
	if new_max != health.max_health:
		health.set_max(new_max)
		if is_alive():
			health.set_current(maxi(1, roundi(new_max * ratio)))
	mana.set_max(stats.get_value(StatBlock.MAX_MANA))
	mana.regen = stats.get_value(StatBlock.MANA_REGEN)


func drink_potion() -> bool:
	if potions <= 0 or not is_alive() or health.current >= health.max_health:
		return false
	potions -= 1
	health.heal(int(ceil(health.max_health * ShopCatalog.POTION_HEAL)))
	if world:
		world.add_child(Puff.new().setup(global_position, Color(0.9, 0.2, 0.3)))
	EventBus.potion_used.emit(self)
	return true


func drink_mana_potion() -> bool:
	if mana_potions <= 0 or not is_alive() or mana.ratio() >= 1.0:
		return false
	mana_potions -= 1
	mana.restore(mana.maximum * ShopCatalog.MANA_POTION_RESTORE)
	if world:
		world.add_child(Puff.new().setup(global_position, Color(0.3, 0.5, 1.0)))
	EventBus.potion_used.emit(self)
	return true


## Restores this contestant from the run state (floor start or resume). A contestant who ended the
## last floor dead comes back at half health.
func load_record(record: Dictionary) -> void:
	gold = int(record.gold)
	potions = int(record.potions)
	mana_potions = int(record.get("mana_potions", 0))
	bailouts = int(record.bailouts)
	var stored: Dictionary = record.get("build", {})
	if not stored.is_empty():
		build = CharacterBuild.from_dict(stored)
	boxes.assign(Array(record.get("boxes", [])))
	hype.value = float(record.get("hype", 0.0))
	patron = StringName(String(record.get("patron", ""))) if Features.SPONSORS else &""
	favour = int(record.get("favour", 0))
	patron_best = int(record.get("patron_best", 0))
	_hype_tier = hype.tier()
	experience.set_total(int(record.xp))
	build.on_level(experience.level)
	# _ready already dressed the sprite from the fresh default build; dress it from the loaded one.
	_look = null
	_apply_level_stats()
	var ratio := float(record.health) if bool(record.alive) and float(record.health) > 0.0 else 0.5
	health.set_current(maxi(1, roundi(health.max_health * ratio)))
	mana.fill()


func save_record(record: Dictionary) -> void:
	record.gold = gold
	record.potions = potions
	record.mana_potions = mana_potions
	record.bailouts = bailouts
	record.xp = experience.total
	record.alive = is_alive()
	record.health = float(health.current) / float(health.max_health)
	record.build = build.to_dict()
	record.boxes = boxes.duplicate()
	record.hype = hype.value
	record.patron = String(patron)
	record.favour = favour
	record.patron_best = patron_best


## The signed patron's definition, or null.
func patron_def() -> PatronDefinition:
	return GameContent.patron(patron) if patron != &"" else null


func patron_tier() -> int:
	var def := patron_def()
	return def.tier_for(favour) if def else 0


## The signed patron while their finisher contract is unlocked (best tier this run reached its
## finisher_tier), else null: no contract, no finisher at all (GAME_DESIGN §12).
func finisher_contract() -> PatronDefinition:
	var def := patron_def()
	return def if def and patron_best >= def.finisher_tier else null


## Adds hype for a show moment (HypeMeter.GAINS) and announces tier changes.
func add_hype(event: StringName, mult: float = 1.0) -> void:
	hype.add(event, mult)
	_check_hype_tier()


func _tick_hype(delta: float) -> void:
	hype.tick(delta)
	_check_hype_tier()
	if finisher_window > 0.0:
		finisher_window = maxf(0.0, finisher_window - delta)
		if finisher_window <= 0.0:
			EventBus.finisher_used.emit(self, finisher_kills)


func _check_hype_tier() -> void:
	var t := hype.tier()
	if t != _hype_tier:
		_hype_tier = t
		EventBus.hype_tier_changed.emit(self, t)


## True while finishers can't air yet: a season's first floor (HypeMeter.FINISHER_FLOOR).
func finisher_locked() -> bool:
	return RunState.current != null and RunState.current.depth < HypeMeter.FINISHER_FLOOR


## Spends full hype on the finisher. False (with a nudge) if the meter isn't full or it's too early.
func try_finisher() -> bool:
	if not is_alive() or safe or finisher_window > 0.0 or state in [State.DODGE, State.DASH]:
		return false
	if finisher_locked():
		if _deny_timer <= 0.0 and world:
			_deny_timer = DENY_COOLDOWN
			world.add_child(FloatingText.new().setup(global_position + Vector2(0, -28),
				"Finishers air from floor %d. Pilots don't get one." % HypeMeter.FINISHER_FLOOR, Color(0.8, 0.8, 0.9), 7, 1.0))
		return false
	var contract := finisher_contract()
	if contract == null:
		# Finishers are a sponsor's: nobody starts with one (playtest 2026-12-07, evening).
		if _deny_timer <= 0.0 and world:
			_deny_timer = DENY_COOLDOWN
			world.add_child(FloatingText.new().setup(global_position + Vector2(0, -28),
				"No sponsor, no finisher. Sign one at the Concierge." if patron == &"" else "Your sponsor's contract tier isn't reached yet.",
				Color(0.8, 0.8, 0.9), 7, 1.0))
		return false
	if not hype.is_full():
		if _deny_timer <= 0.0 and world:
			_deny_timer = DENY_COOLDOWN
			world.add_child(FloatingText.new().setup(global_position + Vector2(0, -28),
				"HYPE %d%%: the audience isn't ready" % roundi(hype.ratio() * 100.0), Color(0.8, 0.8, 0.9), 7, 0.8))
		return false
	hype.spend()
	_check_hype_tier()
	var kind: StringName = contract.finisher_kind
	finisher_kills = 0
	finisher_window = Finisher.duration_of(kind) + FINISHER_WINDOW * 0.4
	# The contestant stands and performs: any swing or draw in progress is dropped.
	if state != State.IDLE:
		melee_hitbox.deactivate()
		_combo_window = 0.0
		_set_state(State.IDLE)
	_finisher_lock = Finisher.lock_of(kind)
	var spec := DamageSpec.new(finisher_damage(), 260.0)
	spec.damage_type = contract.finisher_type()
	spec.status = contract.finisher_status.duplicate()
	spec.crit_chance = stats.get_value(StatBlock.CRIT_CHANCE)
	spec.crit_multiplier = stats.get_value(StatBlock.CRIT_MULTIPLIER)
	spec.hitstop = 0.08
	spec.shake = 7.0
	spec.source = self
	if world:
		_finisher = Finisher.new().setup(kind, global_position, FINISHER_RADIUS, spec, _finisher_targets(),
			Rng.stream(&"finisher").randi())
		var name_text: String = contract.finisher_name
		var pick := Rng.stream(&"announcer").randi() % FINISHER_TITLES.size()
		var tag := FINISHER_TITLES[pick]
		if tag.begins_with(name_text.to_upper()):
			# "SEASON FINALE - SEASON FINALE!" stutters: the next tag instead.
			tag = FINISHER_TITLES[(pick + 1) % FINISHER_TITLES.size()]
		_finisher.title = "%s  -  %s" % [name_text.to_upper(), tag]
		_finisher.title_color = contract.color.lightened(0.25)
		_finisher.billing = contract.finisher_billing
		_finisher.billing_color = contract.color
		world.add_child(_finisher)
	health.heal(ceili(health.max_health * 0.15))
	if contract.finisher_refund > 0.0:
		hype.add_points(HypeMeter.MAX * contract.finisher_refund)
		_check_hype_tier()
	GameFeel.shake(4.0, 0.2)
	return true


## Living enemies inside the finisher's reach, nearest first (arrows and fireworks aim at them).
func _finisher_targets() -> Array[Vector2]:
	var found: Array = []
	for node in get_tree().get_nodes_in_group("enemies"):
		var e := node as Node2D
		if e == null or not is_instance_valid(e) or e.is_queued_for_deletion():
			continue
		var d := e.global_position.distance_to(global_position)
		if d <= FINISHER_RADIUS and (not e.has_method("is_alive") or e.call("is_alive")):
			found.append([d, e.global_position])
	found.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var out: Array[Vector2] = []
	for f: Array in found:
		out.append(f[1])
	return out


## Finisher damage before armour (base x level factor x DAMAGE stat).
func finisher_damage() -> float:
	return FINISHER_DAMAGE * (1.0 + FINISHER_PER_LEVEL * (experience.level - 1)) * stats.get_value(StatBlock.DAMAGE)


func can_respawn() -> bool:
	return bailouts != 0


# --- Frame ------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	input.poll(self, delta)
	_tick_timers(delta)
	safe = state != State.DEAD and GreenRoom.is_safe(get_tree(), global_position)
	health.shielded = safe or _finisher_lock > 0.0
	if not input.attack_held:
		_attack_spent = false
	if input.attack_pressed and not safe and state != State.AIM:
		_attack_buffer = ATTACK_BUFFER
	if input.dodge_pressed and state != State.DEAD:
		_dodge_buffer = DODGE_BUFFER
	_skill_buffer.resize(PlayerInput.SKILL_SLOTS)
	for i in PlayerInput.SKILL_SLOTS:
		if input.skill_pressed[i] and state != State.DEAD and not (state == State.AIM and i == _aim_slot):
			_skill_buffer[i] = SKILL_BUFFER
	if state != State.DEAD:
		if input.potion_pressed:
			drink_potion()
		if input.mana_potion_pressed:
			drink_mana_potion()
		if input.level_up_pressed:
			EventBus.level_up_requested.emit(self)
		if input.ammo_pressed:
			cycle_ammo()
		if input.finisher_pressed:
			try_finisher()

	var move_velocity := Vector2.ZERO
	if _finisher_lock > 0.0 and state != State.DEAD:
		# Performing: rooted, and nothing queued up fires afterwards.
		_attack_buffer = 0.0
		_dodge_buffer = 0.0
		_skill_buffer.fill(0.0)
	else:
		move_velocity = _process_state(delta)

	velocity = Tuning.iso(move_velocity) + _tick_knockback(delta)
	move_and_slide()
	_update_visibility()
	_update_sprite(delta)
	queue_redraw()
	_weapon_layer.queue_redraw()
	_overlay.queue_redraw()
	_aim_guide.queue_redraw()


func _process_state(delta: float) -> Vector2:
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
		State.AIM:
			move_velocity = _process_aim()
		State.DRAW:
			move_velocity = _process_draw()
		State.DODGE:
			move_velocity = _process_dodge()
		State.DASH:
			move_velocity = _process_dash()
	return move_velocity


func _tick_timers(delta: float) -> void:
	_state_time += delta
	_tick_flash(delta)
	dodge_cooldown = maxf(0.0, dodge_cooldown - delta)
	_attack_buffer = maxf(0.0, _attack_buffer - delta)
	_dodge_buffer = maxf(0.0, _dodge_buffer - delta)
	for i in _skill_buffer.size():
		_skill_buffer[i] = maxf(0.0, _skill_buffer[i] - delta)
	_quickdraw = maxf(0.0, _quickdraw - delta)
	_combo_window = maxf(0.0, _combo_window - delta)
	_shot_timer = maxf(0.0, _shot_timer - delta)
	_loosed = maxf(0.0, _loosed - delta)
	_cast_kick = maxf(0.0, _cast_kick - delta)
	_pose_time = maxf(0.0, _pose_time - delta)
	_smear_left = maxf(0.0, _smear_left - delta)
	_deny_timer = maxf(0.0, _deny_timer - delta)
	_finisher_lock = maxf(0.0, _finisher_lock - delta)
	for id: StringName in cooldowns.keys():
		cooldowns[id] = maxf(0.0, float(cooldowns[id]) - delta)
	if is_alive():
		mana.tick(delta)
	_tick_buffs(delta)
	_tick_hype(delta)


func _speed() -> float:
	return stats.get_value(StatBlock.MOVE_SPEED)


func _free_speed(factor: float = 1.0) -> float:
	return _speed() * (minf(factor, SNEAK_SPEED_FACTOR) if input.sneak_held else factor)


func _process_free() -> Vector2:
	if input.aim.length() > 0.1:
		facing = input.aim
	if _try_dodge():
		return Vector2.ZERO
	if _try_buffered_skill(safe):
		return Vector2.ZERO
	if not safe:
		if _attack_buffer > 0.0 or (input.attack_held and not _attack_spent):
			if _try_basic_attack():
				return Vector2.ZERO
	_set_state(State.MOVE if input.move.length() > 0.1 else State.IDLE)
	return input.move * _free_speed()


# --- Basic attack -----------------------------------------------------------------------------------

## What the attack button does depends on the weapon (and the class's signature attack for it): a
## melee combo, a shot every interval, or (the Hunter's bow) hold to draw, release to loose.
func _try_basic_attack() -> bool:
	var def := basic_def()
	var p := basic_params()
	match def.delivery:
		&"melee_combo":
			var steps: Array = []
			for step: Dictionary in p.combo:
				var s := step.duplicate()
				s.damage = float(step.damage) * def.damage_factor(build.rank(def.id))
				steps.append(s)
			var next := (_combo_index + 1) % steps.size() if _combo_window > 0.0 and _attack_def == def else 0
			_start_attack(def, p, steps, next, true)
			return true
		&"projectile":
			if _shot_timer > 0.0:
				return false
			_attack_buffer = 0.0
			if p.has("charge_time"):
				if _quickdraw > 0.0:
					_loose_arrow()
					return false
				_set_state(State.DRAW)
				return true
			if def.tags.has("bow"):
				var shot := p.duplicate()
				var spec := SkillCaster.make_spec(self, def, p, float(p.damage))
				SkillCaster.apply_ammo(self, def, shot, spec)
				SkillCaster.fire_projectiles(self, def, shot, spec, facing)
				_loosed = LOOSE_TIME
				_loosed_power = 0.3
				if def.noise > 0.0:
					EventBus.noise_emitted.emit(global_position, def.noise, self)
			else:
				SkillCaster.cast(self, def, build.rank(def.id), Vector2.ZERO)
				_cast_kick = CAST_KICK_TIME
			mana.spend(def.mana_cost)
			_shot_timer = float(p.interval) / _attack_speed_stat()
			return false
	return false


## Loads the next special ammo you hold (the "ammo" key).
func cycle_ammo() -> void:
	build.cycle_ammo()
	var def := build.loaded_ammo()
	if world:
		world.add_child(FloatingText.new().setup(global_position + Vector2(0, -28),
			def.display_name if def else "Plain arrows", def.color if def else Color(0.85, 0.8, 0.7), 8, 0.9))
	EventBus.build_changed.emit(self)


## True when the basic attack fires something special ammo fits (bows, for now).
func uses_ammo() -> bool:
	var def := GameContent.skill(build.basic_attack())
	return def != null and def.tags.has("bow")


func collect_ammo(id: StringName, rounds: int) -> void:
	var def := GameContent.ammo_def(id)
	if def == null:
		return
	# Never switches what is loaded: the contestant picks their ammo (the ammo key or the Inventory).
	build.add_ammo(id, rounds)
	if FieldNotes.active:
		FieldNotes.active.record_item(id)
	if world:
		world.add_child(FloatingText.new().setup(global_position + Vector2(0, -28),
			"+%d %s [%s]" % [rounds, def.display_name, Keybinds.short_label(&"ammo")], def.color, 8, 1.0))
	EventBus.build_changed.emit(self)


func _attack_speed_stat() -> float:
	return basic_attack_speed()


## Basic attack speed: the weapon's own speed times the ATTACK_SPEED stat.
func basic_attack_speed() -> float:
	var weapon := build.equipped(&"weapon")
	var weapon_speed := weapon.attack_speed if weapon else 1.0
	return maxf(0.1, weapon_speed * stats.get_value(StatBlock.ATTACK_SPEED))


## The attack button's numbers for the Character page: damage per hit (each combo step, or a fully
## drawn shot), hits per second and average damage per second with crits, before enemy armor.
func basic_attack_report() -> Dictionary:
	var def := basic_def()
	var p := basic_params()
	var aspd := basic_attack_speed()
	var hits: Array[int] = []
	var cycle := 0.0
	if def.delivery == &"melee_combo":
		for step: Dictionary in p.combo:
			var s := p.duplicate()
			s.merge(step, true)
			hits.append(roundi(SkillCaster.make_spec(self, def, s, float(step.damage) * def.damage_factor(build.rank(def.id))).amount))
			cycle += (float(step.windup) + float(step.active) + float(step.recovery) * CHAIN_FROM_RECOVERY) / aspd
	else:
		var dmg := float(p.get("damage", 0.0))
		if p.has("charge_time"):
			dmg *= float(p.get("charge_damage", 1.0))
			cycle += float(p.charge_time) / aspd
		cycle += float(p.get("interval", 1.0)) / aspd
		for i in maxi(1, int(p.get("count", 1))):
			hits.append(roundi(SkillCaster.make_spec(self, def, p, dmg).amount))
	var total := 0
	for h in hits:
		total += h
	cycle = maxf(0.05, cycle)
	var crit := stats.get_value(StatBlock.CRIT_CHANCE) * maxf(0.0, stats.get_value(StatBlock.CRIT_MULTIPLIER) - 1.0)
	return {"name": def.display_name, "hits": hits, "per_second": hits.size() / cycle, "dps": total / cycle * (1.0 + crit),
		"type": String(def.damage_type_in(p)), "mana": def.mana_cost, "combo": def.delivery == &"melee_combo"}


func _process_draw() -> Vector2:
	if input.aim.length() > 0.1:
		facing = input.aim
	if _try_dodge():
		return Vector2.ZERO
	if safe:
		_set_state(State.IDLE)
		return Vector2.ZERO
	if not input.attack_held:
		_loose_arrow()
		_set_state(State.IDLE)
		return Vector2.ZERO
	return input.move * _free_speed(DRAW_MOVE_FACTOR)


func _loose_arrow() -> void:
	var def := basic_def()
	var p := basic_params()
	var t := draw_charge() if state == State.DRAW and _state_time >= MIN_DRAW else 0.0
	_loosed = LOOSE_TIME
	_loosed_power = maxf(t, 0.3)
	if _quickdraw > 0.0:
		t = 1.0
		_quickdraw = 0.0
	var shot := p.duplicate()
	shot.range = float(p.range) * lerpf(1.0, float(p.get("charge_range", 1.0)), t)
	if t >= 1.0 and p.has("charged_pierce"):
		shot.pierce = int(p.charged_pierce)
	var spec := SkillCaster.make_spec(self, def, p, float(p.damage) * lerpf(1.0, float(p.get("charge_damage", 1.0)), t))
	SkillCaster.apply_ammo(self, def, shot, spec)
	SkillCaster.fire_projectiles(self, def, shot, spec, facing)
	_shot_timer = float(p.interval) / _attack_speed_stat()
	if def.noise > 0.0:
		EventBus.noise_emitted.emit(global_position, def.noise, self)


## Starts a swing. Basic combos chain and speed up with attack speed; a strike skill is one step.
func _start_attack(def: SkillDefinition, p: Dictionary, steps: Array, index: int, chains: bool) -> void:
	_attack_def = def
	_attack_params = p
	_combo = steps
	_combo_index = index
	_attack_chains = chains
	_attack_speed = _attack_speed_stat() if chains else 1.0
	_phase = Phase.WINDUP
	_phase_time = 0.0
	_attack_buffer = 0.0
	if input.aim.length() > 0.1:
		facing = input.aim
	_swing_dir = facing
	_set_state(State.ATTACK)


func _process_attack(delta: float) -> Vector2:
	_phase_time += delta * _attack_speed
	var step: Dictionary = _combo[_combo_index]
	match _phase:
		Phase.WINDUP:
			if _try_dodge():
				return Vector2.ZERO
			if _phase_time >= float(step.windup):
				_phase = Phase.ACTIVE
				_phase_time = 0.0
				_activate_melee(step)
		Phase.ACTIVE:
			if _phase_time >= float(step.active):
				melee_hitbox.deactivate()
				# Noise after the swing lands, so an ambush hits before the pack hears it.
				var noise := _attack_def.noise if _attack_def.noise > 0.0 else MELEE_NOISE
				EventBus.noise_emitted.emit(global_position, noise, self)
				_phase = Phase.RECOVERY
				_phase_time = 0.0
			else:
				return _swing_dir * float(step.get("lunge", 0.0))
		Phase.RECOVERY:
			if _try_dodge():
				return Vector2.ZERO
			if not safe and _try_buffered_skill():
				melee_hitbox.deactivate()
				return Vector2.ZERO
			if _attack_chains:
				var wants_next := _attack_buffer > 0.0 or input.attack_held
				if wants_next and _combo_index < _combo.size() - 1 and _phase_time >= float(step.recovery) * CHAIN_FROM_RECOVERY:
					_start_attack(_attack_def, _attack_params, _combo, _combo_index + 1, true)
					return Vector2.ZERO
			if _phase_time >= float(step.recovery):
				_combo_window = COMBO_WINDOW if _attack_chains else 0.0
				_set_state(State.IDLE)
			return input.move * _speed() * ATTACK_MOVE_FACTOR
	return Vector2.ZERO


func _activate_melee(step: Dictionary) -> void:
	var p := _attack_params.duplicate()
	p.merge(step, true)
	var spec := SkillCaster.make_spec(self, _attack_def, p, float(step.damage))
	melee_hitbox.position = _swing_dir * float(step.reach) + Vector2(0, -6)
	melee_hitbox.set_radius(float(step.radius))
	melee_hitbox.activate(spec)


# --- Skills -----------------------------------------------------------------------------------------

## Casts the first skill whose press is still buffered and can go now. A press that can't (no mana,
## or a cooldown longer than the buffer) complains once and is dropped; a short wait stays queued.
## In a safe room (safe_only) only skills allowed there go off (SkillDefinition.safe_room_ok: a heal
## like Hydration Break); the rest stay buffered and lapse.
func _try_buffered_skill(safe_only: bool = false) -> bool:
	for i in _skill_buffer.size():
		if _skill_buffer[i] <= 0.0:
			continue
		var def := slot_def(i)
		if def == null:
			_skill_buffer[i] = 0.0
			continue
		if safe_only and not def.safe_room_ok():
			continue
		var castable := can_cast(def) or (def.delivery == &"remote_charge" and has_charge_out(def.id))
		if not castable:
			if cooldown_left(def.id) > _skill_buffer[i] or (cooldown_left(def.id) <= 0.0 and not mana.can_spend(def.mana_cost)):
				_skill_buffer[i] = 0.0
				_deny(def)
			continue
		_skill_buffer[i] = 0.0
		if _try_skill(i):
			return true
	return false


func _try_skill(slot: int) -> bool:
	var def := slot_def(slot)
	if def == null:
		return false
	if def.delivery == &"remote_charge" and has_charge_out(def.id):
		(remote_charges[def.id] as RemoteCharge).detonate()
		remote_charges.erase(def.id)
		return true
	if not can_cast(def):
		_deny(def)
		return false
	if input.aim.length() > 0.1:
		facing = input.aim
	if def.is_aimed():
		_aim_slot = slot
		_pad_cursor = Vector2.ZERO
		_set_state(State.AIM)
		return true
	var p := def.params_at(build.rank(def.id))
	_pay(def)
	match def.delivery:
		&"strike":
			var step := {"damage": float(p.damage), "windup": p.windup, "active": p.active, "recovery": p.recovery,
				"reach": p.reach, "radius": p.radius, "lunge": float(p.get("lunge", 0.0))}
			_start_attack(def, p, [step], 0, false)
		&"dash":
			_start_dash(def, p)
		_:
			SkillCaster.cast(self, def, build.rank(def.id), aim_target())
			_set_state(State.SKILL)
			_start_pose(def)
	return true


## A skill's body language: a buff (War Cry, Hydration Break) raises the weapon with a shout ring;
## anything else is thrust toward the aim.
func _start_pose(def: SkillDefinition) -> void:
	_pose = &"raise" if def.delivery == &"buff" else &"point"
	_pose_time = POSE_TIME
	_pose_color = def.color
	if _pose == &"point":
		_cast_kick = CAST_KICK_TIME


func _pay(def: SkillDefinition) -> void:
	mana.spend(def.mana_cost)
	if def.cooldown > 0.0:
		cooldowns[def.id] = cooldown_total(def)
	EventBus.skill_cast.emit(self, def.id)


## A short complaint when a skill can't go off (once per DENY_COOLDOWN).
func _deny(def: SkillDefinition) -> void:
	if _deny_timer > 0.0 or world == null:
		return
	_deny_timer = DENY_COOLDOWN
	var text := "NO MANA" if cooldown_left(def.id) <= 0.0 else "COOLDOWN"
	world.add_child(FloatingText.new().setup(global_position + Vector2(0, -28), text, Color(0.6, 0.7, 1.0), 8, 0.6))


func _process_aim() -> Vector2:
	var def := aiming_def()
	if input.aim_is_pointer:
		if input.aim.length() > 0.1:
			facing = input.aim
	elif def != null:
		_steer_pad_cursor(def)
	if _try_dodge():
		return Vector2.ZERO
	if safe or def == null:
		_set_state(State.IDLE)
		return Vector2.ZERO
	# Fires on releasing the skill key, or on the attack button while still holding it.
	if not input.skill_held[_aim_slot] or input.attack_pressed:
		if input.attack_pressed:
			_attack_spent = true
			_attack_buffer = 0.0
		var target := aim_target()
		if not can_cast(def):
			_set_state(State.IDLE)
			return Vector2.ZERO
		_pay(def)
		var rank := build.rank(def.id)
		if def.delivery == &"lob":
			SkillCaster.cast(self, def, rank, target)
		else:
			SkillCaster.cast(self, def, rank, SkillCaster.aimed_point(self, target, aim_range()))
		_set_state(State.SKILL)
		_start_pose(def)
		return Vector2.ZERO
	return input.move * _free_speed(AIM_MOVE_FACTOR)


func _start_dash(def: SkillDefinition, p: Dictionary) -> void:
	_dash_def = def
	_dash_params = p
	_dash_dir = input.move.normalized() if input.move.length() > 0.1 else facing
	facing = _dash_dir
	_dash_spec = SkillCaster.make_spec(self, def, p, float(p.damage))
	health.invulnerable = true
	melee_hitbox.position = Vector2(0, -6)
	melee_hitbox.set_radius(float(p.radius))
	melee_hitbox.activate(_dash_spec)
	_set_state(State.DASH)
	if world:
		world.add_child(Puff.new().setup(global_position, def.color))


func _process_dash() -> Vector2:
	var speed := float(_dash_params.get("speed", 400.0))
	if _state_time >= float(_dash_params.distance) / speed:
		_end_dash()
		return Vector2.ZERO
	return _dash_dir * speed


func _end_dash() -> void:
	melee_hitbox.deactivate()
	health.invulnerable = false
	if _dash_params.has("end_blast") and world:
		world.add_child(Explosion.new().setup(Faction.PLAYER, global_position, float(_dash_params.end_blast),
			_dash_spec, _dash_def.color))
	if _dash_def.noise > 0.0:
		EventBus.noise_emitted.emit(global_position, _dash_def.noise, self)
	_set_state(State.IDLE)


## A timed buff: stat modifiers under its own source, plus healing spread over the duration.
func apply_buff(def: SkillDefinition, p: Dictionary) -> void:
	var source := StringName("buff:" + String(def.id))
	var duration := float(p.duration)
	stats.replace_source(source, ModifierText.parse_all(PackedStringArray(p.get("modifiers", [])), source))
	var heal := float(p.get("heal", 0.0)) * health.max_health * Attributes.scaling(stats, def.scaling)
	_buffs[def.id] = {"time": duration, "heal_rate": heal / maxf(0.1, duration), "acc": 0.0}
	_refresh_pools()
	if world:
		world.add_child(FloatingText.new().setup(global_position + Vector2(0, -30), def.display_name.to_upper(),
			def.color, 9, 1.0))


func has_buff(skill_id: StringName) -> bool:
	return _buffs.has(skill_id)


func _tick_buffs(delta: float) -> void:
	if _buffs.is_empty():
		return
	for id: StringName in _buffs.keys():
		var b: Dictionary = _buffs[id]
		b.time = float(b.time) - delta
		if is_alive() and float(b.heal_rate) > 0.0:
			b.acc = float(b.acc) + float(b.heal_rate) * delta
			if float(b.acc) >= 1.0:
				health.heal(int(b.acc))
				b.acc = float(b.acc) - floorf(float(b.acc))
		if float(b.time) <= 0.0:
			stats.remove_modifiers_from(StringName("buff:" + String(id)))
			_buffs.erase(id)
			_refresh_pools()


func _refresh_pools() -> void:
	health.set_max(int(stats.get_value(StatBlock.MAX_HEALTH)))
	mana.set_max(stats.get_value(StatBlock.MAX_MANA))
	mana.regen = stats.get_value(StatBlock.MANA_REGEN)


# --- Dodge, death, respawn --------------------------------------------------------------------------

## The class dodge (a movement skill): roll, Shoulder Check (hits what it touches), Blink (silent
## teleport) or Tumble. Pressed too early (mid-swing, mid-cast, on cooldown) it's buffered and goes
## off as soon as it can.
func _try_dodge() -> bool:
	if _dodge_buffer <= 0.0 or not can_dodge():
		return false
	_dodge_buffer = 0.0
	melee_hitbox.deactivate()
	_dodge_def = dodge_def()
	_dodge_params = dodge_params()
	_dodge_dir = input.move.normalized() if input.move.length() > 0.1 else facing
	dodge_cooldown = dodge_cooldown_total()
	health.invulnerable = true
	_set_state(State.DODGE)
	if world:
		world.add_child(Puff.new().setup(global_position, _dodge_def.color))
	var p := _dodge_params
	if p.has("blink"):
		_blink(float(p.blink))
	elif p.has("radius") and _dodge_def.damage > 0.0:
		var spec := SkillCaster.make_spec(self, _dodge_def, p, float(p.damage))
		if p.has("root_time"):
			spec.status = {"root_time": float(p.root_time)}
		melee_hitbox.position = Vector2(0, -6)
		melee_hitbox.set_radius(float(p.radius))
		melee_hitbox.activate(spec)
	if _dodge_def.noise > 0.0:
		EventBus.noise_emitted.emit(global_position, _dodge_def.noise, self)
	EventBus.player_dodged.emit(self)
	return true


## Teleports up to `distance` along the dodge direction, stopping at walls and pits.
func _blink(distance: float) -> void:
	var motion := Tuning.iso(_dodge_dir * distance)
	var hit := move_and_collide(motion, true)
	global_position += hit.get_travel() if hit else motion
	reset_physics_interpolation()
	if world:
		world.add_child(Puff.new().setup(global_position, _dodge_def.color))
	if _dodge_params.has("arrival_blast") and world:
		var spec := SkillCaster.make_spec(self, _dodge_def, _dodge_params, float(_dodge_params.damage))
		world.add_child(Explosion.new().setup(Faction.PLAYER, global_position, float(_dodge_params.arrival_blast),
			spec, _dodge_def.color))


func _process_dodge() -> Vector2:
	var p := _dodge_params
	var duration := float(p.duration)
	if _state_time >= float(p.iframes):
		health.invulnerable = false
	if _state_time >= duration:
		health.invulnerable = false
		melee_hitbox.deactivate()
		if p.has("quickdraw") and uses_ammo():
			_quickdraw = float(p.quickdraw)
			if world:
				world.add_child(FloatingText.new().setup(global_position + Vector2(0, -26), "READY", _dodge_def.color, 7, 0.6))
		_set_state(State.IDLE)
		return Vector2.ZERO
	if p.has("blink"):
		return Vector2.ZERO
	var t := _state_time / duration
	return _dodge_dir * float(p.speed) * lerpf(1.2, 0.6, t)


func _on_died() -> void:
	melee_hitbox.deactivate()
	health.invulnerable = false
	_set_state(State.DEAD)
	EventBus.player_died.emit(self)


func _process_dead() -> void:
	if _state_time >= RESPAWN_DELAY and can_respawn() and (input.attack_pressed or input.interact_pressed):
		respawn()


## Back on your feet at the spawn point (floor start or the last Green Room). Spends a Sponsor
## Bailout unless they're unlimited.
func respawn() -> void:
	if bailouts > 0:
		bailouts -= 1
		EventBus.bailout_used.emit(self)
	global_position = spawn_position
	reset_physics_interpolation()
	_knockback = Vector2.ZERO
	health.revive()
	health.grant_grace(RESPAWN_GRACE)
	mana.fill()
	_attack_buffer = 0.0
	_set_state(State.IDLE)
	EventBus.player_respawned.emit(self)


func _set_state(new_state: State) -> void:
	if state == new_state:
		return
	if (state == State.DASH or state == State.DODGE) and new_state != State.IDLE:
		melee_hitbox.deactivate()
		health.invulnerable = false
	state = new_state
	_state_time = 0.0
	state_changed.emit(state)


func _update_visibility() -> void:
	var blinking := state != State.DODGE and state != State.DASH and state != State.DEAD \
		and health.is_invulnerable() and not safe and not DevTools.god_mode
	modulate.a = 0.45 if blinking and int(Time.get_ticks_msec() / 70.0) % 2 == 0 else 1.0


# --- Drawing ----------------------------------------------------------------------------------------

## The sprite (ActorSprite, a child) shows the body; the parent draws what lies under it.
func _draw() -> void:
	_draw_shadow(8.0 if state == State.DEAD else 7.0)
	if state == State.DASH:
		for i in 3:
			draw_circle(Vector2(0, -6) - _dash_dir * (6.0 + i * 5.0), 4.0 - i, Color(_dash_def.color, 0.5 - i * 0.15))


## Picks the sprite's animation, view and colours from the contestant's state: the jacket is the
## player colour, the skin the species', the collar the class accent (the jacket's own when unclassed).
func _update_sprite(delta: float) -> void:
	var crouch := SNEAK_CROUCH if is_sneaking() else 1.0
	if _look == null or _look.outfit != color:
		_look = look()
		_sprite.set_look(_look)
	_sprite.scale = Vector2(_look.width, _look.height * crouch)
	_sprite.set_facing(_swing_dir if state == State.ATTACK else facing)
	match state:
		State.DEAD:
			_sprite.show_progress(&"death", _state_time / DEATH_ANIM_TIME)
		State.DODGE, State.DASH:
			_sprite.play(&"roll")
			_sprite.advance(delta)
		State.ATTACK:
			_sprite.show_progress(&"attack", _attack_progress())
		State.SKILL, State.AIM, State.DRAW:
			_sprite.play(&"cast")
			_sprite.advance(delta)
		State.MOVE:
			_sprite.play(&"run")
			_sprite.advance(delta, 0.6 if crouch < 1.0 else 1.0)
		_:
			_sprite.play(&"idle")
			_sprite.advance(delta)
	if _finisher_lock > 0.0 and state != State.DEAD:
		_sprite.play(&"cast")
	# The finisher's jump (the shadow stays on the floor).
	var lift := _finisher.lift() if is_instance_valid(_finisher) else 0.0
	_sprite.position.y = -lift
	_weapon_layer.position.y = -lift
	if _flash > 0.0 and state in [State.IDLE, State.MOVE]:
		_sprite.show_progress(&"hurt", 0.0)
	_sprite.set_flash(1.0 if _flash > 0.0 else 0.0)
	_sprite.show_status(self)
	if crouch < 1.0 and not (is_burning() or is_rooted() or is_slowed()):
		_sprite.set_tint(Color.BLACK, 0.25)
	# The weapon goes behind the body when facing away from the camera, and when raised overhead
	# (so a wind-up or a shout doesn't draw the weapon across the face).
	_update_weapon_angle(delta)
	var behind := _sprite.view == 1 or (not BOW_LOOKS.has(weapon_look()) and sin(_weapon_angle) < -0.6)
	if (_weapon_layer.get_index() < _sprite.get_index()) != behind:
		move_child(_weapon_layer, _sprite.get_index() if behind else _sprite.get_index() + 1)
	_weapon_layer.visible = state not in [State.DEAD, State.DODGE, State.DASH]


## How this contestant looks now: species, player colour, class accent and worn gear.
func look() -> ContestantLook:
	return ContestantLook.for_build(build, color, GameContent.item_bases())


## 0..1 through the attack animation: wind-up on the first frame, the active window across the
## middle two, recovery on the last.
## Backhand steps (odd combo steps swing the other way) play it in reverse, so the arm starts low
## and finishes raised instead of the weapon hanging across the body from a raised hand.
func _attack_progress() -> float:
	var p := 0.9
	match _phase:
		Phase.WINDUP:
			p = 0.0
		Phase.ACTIVE:
			p = 0.25 + 0.49 * clampf(_phase_time / float(_combo[_combo_index].active), 0.0, 1.0)
	if _combo_index % 2 == 1 and not _is_spin_step():
		p = 0.99 - p if p > 0.0 else 0.9
	return p


## Above the sprite: the swing smear, a shout ring and, in co-op, the player tag.
func _draw_overlay() -> void:
	_draw_smear()
	if _pose == &"raise" and _pose_time > 0.0:
		# A shout (War Cry and other buffs): rings burst out from the raised weapon.
		var k := 1.0 - _pose_time / POSE_TIME
		var lift := _finisher.lift() if is_instance_valid(_finisher) else 0.0
		for i in 2:
			var kk := clampf(k * 1.3 - i * 0.3, 0.0, 1.0)
			if kk > 0.0:
				_overlay.draw_arc(Vector2(0, -14 - lift), 6.0 + 26.0 * kk, 0.0, TAU, 24, Color(_pose_color, 0.9 * (1.0 - kk)), 2.0 - i)
	if PlayerRegistry.count() > 1 and state != State.DEAD:
		var font := ThemeDB.fallback_font
		_overlay.draw_string(font, Vector2(-6, -31 * _sprite.scale.y), "P%d" % (player_index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, color)


## The swing smear: a translucent wedge that trails the weapon's head from where the sweep started
## to where the weapon is now (a full ring for the spin), brightest at the blade, fading out just
## after the active window.
func _draw_smear() -> void:
	if _smear_left <= 0.0 or state != State.ATTACK:
		return
	var span := _smear_to - _smear_from
	if absf(span) < 0.05:
		return
	var fade := clampf(_smear_left / SMEAR_FADE, 0.0, 1.0)
	var pivot := _weapon_pivot(_smear_to) + _weapon_layer.position
	var outer := _smear_length + 1.5
	var inner := _smear_length * 0.45
	var n := clampi(int(absf(span) / 0.12), 4, 40)
	for i in n:
		var a0 := _smear_from + span * float(i) / n
		var a1 := _smear_from + span * float(i + 1) / n
		var alpha := 0.6 * fade * pow(float(i + 1) / n, 1.5)
		var pts := PackedVector2Array([pivot + Vector2.from_angle(a0) * inner, pivot + Vector2.from_angle(a0) * outer,
			pivot + Vector2.from_angle(a1) * outer, pivot + Vector2.from_angle(a1) * inner])
		_overlay.draw_colored_polygon(pts, Color(_smear_color, alpha))
	# The leading edge, where the weapon's head is.
	var tip := Vector2.from_angle(_smear_to)
	_overlay.draw_line(pivot + tip * inner, pivot + tip * outer, Color(1, 1, 1, 0.7 * fade), 1.0)


## What the contestant visibly holds: the worn weapon's base (or family), else the basic attack's
## own prop. Placeholder shapes until the art milestone gives each weapon sprites and animations.
func weapon_look() -> String:
	var item := build.equipped(&"weapon") if build else null
	if item:
		if WEAPON_LOOKS.has(item.base):
			return WEAPON_LOOKS[item.base]
		if WEAPON_LOOKS.has(item.family):
			return WEAPON_LOOKS[item.family]
	return str(basic_params().get("weapon", "chair"))


## Where the weapon's grip pivots for a given angle: the drawing hand, pulled back so the shapes
## (which start a few pixels out) sit in it, plus a cast's thrust toward the aim.
func _weapon_pivot(angle: float) -> Vector2:
	var thrust := 4.0 * (_cast_kick / CAST_KICK_TIME)
	return _sprite.hand_anchor() - Vector2.from_angle(angle) * (4.0 - thrust)


## 1 for a contestant facing right (the sprite's own side), -1 facing left.
func _facing_side() -> float:
	return 1.0 if cos(facing.angle()) >= 0.0 else -1.0


func _ease_out(x: float) -> float:
	return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), 3.0)


## True on the step of a combo that hits all around (Longsword rank 3: no reach).
func _is_spin_step() -> bool:
	return state == State.ATTACK and _combo_index < _combo.size() and float(_combo[_combo_index].get("reach", 1.0)) <= 0.0


## The weapon's angle through a swing: pulled back past the wind-up angle (anticipation), a fast
## eased sweep through the active window that overshoots, then settles in recovery. Combo steps
## alternate sides; a strike skill swings wider; the spin goes all the way round.
func _swing_angle(weapon: String) -> float:
	var step: Dictionary = _combo[_combo_index]
	var side := -1.0 if _combo_index % 2 == 1 else 1.0
	var arc := float(SWING_ARCS.get(weapon, 1.1)) * (1.0 if _attack_chains else 1.25)
	var base := _swing_dir.angle()
	var start := base - side * arc * (1.0 + SWING_PULLBACK)
	match _phase:
		Phase.WINDUP:
			var w := _ease_out(_phase_time / maxf(0.01, float(step.windup)))
			return base - side * arc * (1.0 + SWING_PULLBACK * w)
		Phase.ACTIVE:
			var u := _ease_out(_phase_time / maxf(0.01, float(step.active)))
			if _is_spin_step():
				return start + side * TAU * u
			return lerpf(start, base + side * arc * (1.0 + SWING_OVERSHOOT), u)
	if _is_spin_step():
		return start + side * TAU
	var r := _ease_out(minf(1.0, _phase_time / maxf(0.01, float(step.recovery)) * 2.0))
	return base + side * arc * (1.0 + SWING_OVERSHOOT * (1.0 - r))


## Where the weapon points when not swinging: raised for a finisher or a shout, at the aim while
## aiming, casting or shooting, otherwise carried at rest (blades and clubs low and forward, a staff
## upright like a walking stick).
func _weapon_target_angle(weapon: String) -> float:
	var side := _facing_side()
	if _finisher_lock > 0.0 or (_pose == &"raise" and _pose_time > 0.0):
		return -PI * 0.5 + 0.3 * side
	var shooting := input != null and input.attack_held and basic_def().delivery == &"projectile"
	if state in [State.AIM, State.SKILL, State.DRAW] or _cast_kick > 0.0 or _pose_time > 0.0 or shooting:
		return facing.angle()
	if STAFF_LOOKS.has(weapon):
		return -PI * 0.5 + 0.25 * side
	return PI * 0.5 - 0.9 * side


## Turns the drawn weapon toward where it should be: swings are drawn exactly; everything else
## (back to rest after a swing, raising for a shout) turns smoothly so nothing pops.
func _update_weapon_angle(delta: float) -> void:
	var weapon := weapon_look()
	if BOW_LOOKS.has(weapon):
		return
	if state == State.ATTACK and _phase != Phase.WINDUP:
		var a := _swing_angle(weapon)
		if _phase == Phase.ACTIVE:
			if _smear_left <= 0.0 or not is_equal_approx(_smear_from, _active_start):
				_smear_from = _active_start
			_smear_to = a
			_smear_left = SMEAR_FADE
			_smear_length = float(WEAPON_LENGTHS.get(weapon, 16.0))
			_smear_color = Color(1, 1, 1) if _attack_chains else _attack_def.color
		_weapon_angle = a
		return
	var target := _swing_angle(weapon) if state == State.ATTACK else _weapon_target_angle(weapon)
	if state == State.ATTACK:
		_active_start = _swing_dir.angle() - (-1.0 if _combo_index % 2 == 1 else 1.0) \
			* float(SWING_ARCS.get(weapon, 1.1)) * (1.0 if _attack_chains else 1.25) * (1.0 + SWING_PULLBACK)
	var speed := 40.0 if state == State.ATTACK else WEAPON_TURN_SPEED
	_weapon_angle = lerp_angle(_weapon_angle, target, 1.0 - exp(-speed * delta))


func _draw_weapon() -> void:
	var weapon := weapon_look()
	if BOW_LOOKS.has(weapon):
		var raised := _finisher_lock > 0.0 or (_pose == &"raise" and _pose_time > 0.0)
		_draw_bow(-PI * 0.5 + 0.35 * _facing_side() if raised else facing.angle(), weapon, raised)
		return
	var angle := _weapon_angle
	_weapon_layer.draw_set_transform(_weapon_pivot(angle), angle)
	var kick := _cast_kick / CAST_KICK_TIME
	match weapon:
		"sword":
			_weapon_layer.draw_rect(Rect2(4, -1, 3, 3), Color("8d6e63"))
			_weapon_layer.draw_rect(Rect2(7, -3, 1, 7), Color("bdbdbd"))
			_weapon_layer.draw_rect(Rect2(8, -1, 11, 2), Color("e0e0e0"))
			_weapon_layer.draw_line(Vector2(8, -1), Vector2(18, -1), Color("fafafa"), 1.0)
		"katana":
			# Longer and thinner than the longsword: a wrapped grip, a small square guard, a curved edge.
			_weapon_layer.draw_rect(Rect2(3, -1, 5, 2), Color("3b2a2a"))
			_weapon_layer.draw_line(Vector2(4, -1), Vector2(4, 1), Color("b71c1c"), 1.0)
			_weapon_layer.draw_line(Vector2(6, -1), Vector2(6, 1), Color("b71c1c"), 1.0)
			_weapon_layer.draw_rect(Rect2(8, -2, 1, 4), Color("d4af37"))
			_weapon_layer.draw_polyline(PackedVector2Array([Vector2(9, 0), Vector2(15, 0), Vector2(20, -1), Vector2(23, -2.5)]),
				Color("eceff1"), 1.5)
			_weapon_layer.draw_line(Vector2(10, 0.8), Vector2(19, 0), Color("90a4ae"), 1.0)
		"staff", "selfie_stick":
			_draw_staff(weapon, kick)
		"hammer":
			_weapon_layer.draw_line(Vector2(2, 0), Vector2(13, 0), Color("8d6e63"), 2.0)
			_weapon_layer.draw_rect(Rect2(12, -4, 4, 8), Color("9e9e9e"))
			_weapon_layer.draw_rect(Rect2(12, -4, 4, 8), Color("616161"), false, 1.0)
			_weapon_layer.draw_line(Vector2(12, 4), Vector2(10, 6), Color("616161"), 1.0)
		"sledgehammer":
			# A long handle and a head twice the claw hammer's: it swings wider (SWING_ARCS).
			_weapon_layer.draw_line(Vector2(1, 0), Vector2(18, 0), Color("a1887f"), 2.0)
			_weapon_layer.draw_line(Vector2(2, 0), Vector2(5, 0), Color("4e342e"), 2.0)
			_weapon_layer.draw_rect(Rect2(16, -5, 6, 10), Color("8a8f94"))
			_weapon_layer.draw_rect(Rect2(16, -5, 6, 10), Color("4f5357"), false, 1.0)
			_weapon_layer.draw_line(Vector2(17, -4), Vector2(17, 4), Color("c5cacf"), 1.0)
		"tire_iron":
			# An L-shaped lug wrench: a dark bar, the bend, and the socket on the end.
			var steel := Color("5f6368")
			_weapon_layer.draw_line(Vector2(2, 0), Vector2(14, 0), steel, 2.0)
			_weapon_layer.draw_line(Vector2(3, -0.5), Vector2(13, -0.5), Color("9aa0a6"), 1.0)
			_weapon_layer.draw_line(Vector2(14, 0), Vector2(16, -4), steel, 2.0)
			_weapon_layer.draw_rect(Rect2(14.5, -7, 3, 3), Color("3c4043"))
			_weapon_layer.draw_rect(Rect2(2, -1, 2, 2), Color("3c4043"))
		"fists":
			# Bare knuckles: a fist that jabs out on the active frames.
			var jab := 6.0 if state == State.ATTACK and _phase == Phase.ACTIVE else 0.0
			_weapon_layer.draw_circle(Vector2(5 + jab, 0), 2.5, Color("e0b48c"))
			_weapon_layer.draw_arc(Vector2(5 + jab, 0), 2.5, 0.0, TAU, 8, Color("8d6e63"), 1.0)
		_:
			# The folding chair: the unclassed contestant's gimmick weapon (seat, back and legs).
			_weapon_layer.draw_line(Vector2(3, 0), Vector2(6, 0), Color("5f6368"), 1.0)
			_weapon_layer.draw_rect(Rect2(5, -3, 9, 6), Color("9aa0a6"))
			_weapon_layer.draw_rect(Rect2(5, -3, 9, 6), Color("5f6368"), false, 1.0)
			_weapon_layer.draw_line(Vector2(6, -1), Vector2(13, -1), Color("c4c8cc"), 1.0)
			_weapon_layer.draw_line(Vector2(7, 3), Vector2(12, 5), Color("5f6368"), 1.0)
	_weapon_layer.draw_set_transform(Vector2.ZERO)


## A staff (or the selfie stick) with its tip: a cast thrusts it toward the aim (the pivot moves,
## see _weapon_pivot) and flares the orb; the selfie stick's phone flashes instead.
func _draw_staff(weapon: String, kick: float) -> void:
	var glow := basic_def().color
	if weapon == "selfie_stick":
		_weapon_layer.draw_line(Vector2(2, 0), Vector2(16, 0), Color("b0b6bb"), 1.0)
		_weapon_layer.draw_line(Vector2(2, 0), Vector2(6, 0), Color("37474f"), 2.0)
		_weapon_layer.draw_rect(Rect2(16, -3, 2, 6), Color("263238"))
		_weapon_layer.draw_rect(Rect2(16.5, -2.5, 1, 5), Color("4fc3f7"))
		if kick > 0.0:
			_weapon_layer.draw_circle(Vector2(18, 0), 2.0 + 5.0 * kick, Color(1, 1, 1, 0.8 * kick))
			_weapon_layer.draw_circle(Vector2(18, 0), 1.5 + 2.0 * kick, Color(glow, 0.9 * kick))
		return
	_weapon_layer.draw_line(Vector2(2, 0), Vector2(16, 0), Color("8d6e63"), 2.0)
	_weapon_layer.draw_line(Vector2(15, -2), Vector2(15, 2), Color("bcaaa4"), 1.0)
	if kick > 0.0:
		_weapon_layer.draw_circle(Vector2(17, 0), 2.5 + 4.0 * kick, Color(glow, 0.35 * kick))
	_weapon_layer.draw_circle(Vector2(17, 0), 2.5 + 1.0 * kick, glow)
	_weapon_layer.draw_circle(Vector2(17, 0), 1.2 + 0.6 * kick, glow.lightened(0.6))


## The bow's three beats: carried low at rest; raised and drawn (limbs bend, the string and the
## drawing hand come back, an arrow is nocked, a tremble and a glint at full draw); then the
## release (the string snaps and quivers, the bow kicks back, a streak follows the arrow out).
## The compound bow has straight limbs with cams and a cable; the crossbow is a stock with a prod
## across it: its string is cranked back (no drawing hand) and a bolt sits in the groove.
func _draw_bow(angle: float, look_id: String = "bow", raised: bool = false) -> void:
	var c := draw_charge()
	var drawing := state == State.DRAW
	var r := _loosed / LOOSE_TIME
	var at := _sprite.hand_anchor() - Vector2.from_angle(angle) * 4.0
	if not raised and not drawing and r <= 0.0 and state != State.ATTACK:
		# Carried at the side, tipped toward the floor.
		angle += 0.75 * (1.0 if cos(angle) >= 0.0 else -1.0)
	elif not raised and sin(angle) > 0.6:
		# Aimed at the camera: held lower and out to the side, so it doesn't cover the chest.
		at += Vector2(3.0 * _facing_side(), 2.0)
	if drawing and c >= 1.0:
		at += Vector2(0, sin(_state_time * 55.0) * 0.6)
	at -= Vector2.from_angle(angle) * 2.5 * r
	_weapon_layer.draw_set_transform(at, angle)
	if look_id == "crossbow":
		_draw_crossbow(c, drawing, r)
		_weapon_layer.draw_set_transform(Vector2.ZERO)
		return
	var wood := Color("a1887f") if look_id == "bow" else Color("455a64")
	var span := lerpf(1.25, 1.0, c)
	var bend := lerpf(7.0, 6.0, c)
	var top := Vector2(6, 0) + Vector2.from_angle(-span) * bend
	var bottom := Vector2(6, 0) + Vector2.from_angle(span) * bend
	if look_id == "compound_bow":
		# A machined riser (deflexed, with a dark grip), short limbs swept back to elliptical cams, the
		# cables running cam to cam in front of the string, a cable guard and a stabiliser with a
		# weight out front, so it reads as a compound bow at rest, not a stick. The limbs flex in
		# (the cams roll) as it draws.
		var flex := 1.5 * c
		var t2 := Vector2(5.5 + flex, -9.0 + flex * 0.4)
		var b2 := Vector2(5.5 + flex, 9.0 - flex * 0.4)
		var metal := wood.lightened(0.15)
		_weapon_layer.draw_polyline(PackedVector2Array([Vector2(8.5, -6), Vector2(11, -2.5), Vector2(11, 2.5), Vector2(8.5, 6)]), metal, 2.0)
		_weapon_layer.draw_line(Vector2(11.5, -1.5), Vector2(11.5, 1.5), Color("1c1c1c"), 2.0)
		_weapon_layer.draw_line(Vector2(8.5, -6), t2, wood, 1.5)
		_weapon_layer.draw_line(Vector2(8.5, 6), b2, wood, 1.5)
		# Stabiliser and its weight; a sight pin.
		_weapon_layer.draw_line(Vector2(12, 0.5), Vector2(17, 0.5), Color("263238"), 1.0)
		_weapon_layer.draw_rect(Rect2(16.5, -0.5, 2, 2), Color("90a4ae"))
		_weapon_layer.draw_rect(Rect2(11.5, -4.5, 1.5, 1), Color("ffca28"))
		# Cables (forward of the string, crossing) and the cable guard holding them aside.
		var cable := Color(0.6, 0.65, 0.7, 0.75)
		_weapon_layer.draw_line(t2 + Vector2(1.2, 0.8), b2 + Vector2(2.4, -0.6), cable, 1.0)
		_weapon_layer.draw_line(t2 + Vector2(2.4, 0.6), b2 + Vector2(1.2, -0.8), cable, 1.0)
		_weapon_layer.draw_line(Vector2(9.5, 1.5), Vector2(6.5, 1.5), Color("37474f"), 1.0)
		for tip: Vector2 in [t2, b2]:
			_weapon_layer.draw_set_transform(at + tip.rotated(angle), angle + 0.6 * (1.0 if tip.y < 0.0 else -1.0) + c * 2.0, Vector2(1.0, 0.7))
			_weapon_layer.draw_circle(Vector2.ZERO, 1.9, Color("cfd8dc"))
			_weapon_layer.draw_circle(Vector2(0.5, -0.3), 0.7, Color("455a64"))
			_weapon_layer.draw_set_transform(at, angle)
		top = t2
		bottom = b2
	else:
		_weapon_layer.draw_arc(Vector2(6, 0), bend, -span, span, 10, wood, 1.5)
		_weapon_layer.draw_rect(Rect2(11, -1, 2, 2), wood.darkened(0.4))
	var pull := 2.0 + 6.0 * c if drawing else sin(r * 26.0) * 2.5 * r
	var nock := Vector2(top.x - pull, 0)
	var string := Color(1, 1, 1, 0.85)
	if look_id == "compound_bow" and not drawing:
		# Slack, the string is a thin line behind the cables, not the bow's outline.
		string = Color(0.85, 0.85, 0.8, 0.45)
	_weapon_layer.draw_line(top, nock, string, 1.0)
	_weapon_layer.draw_line(nock, bottom, string, 1.0)
	if drawing:
		_draw_nocked_arrow(nock, 15.0, c)
		_weapon_layer.draw_circle(nock + Vector2(-1, 0), 1.6, look().skin)
	elif r > 0.0:
		_draw_release_streak(r, 10.0)
	_weapon_layer.draw_set_transform(Vector2.ZERO)


func _draw_crossbow(c: float, drawing: bool, r: float) -> void:
	var wood := Color("6d4c41")
	_weapon_layer.draw_line(Vector2(1, 1), Vector2(15, 0), wood, 2.5)
	_weapon_layer.draw_rect(Rect2(1, 0, 3, 3), wood.darkened(0.3))
	_weapon_layer.draw_arc(Vector2(10, 0), 6.0, -1.15, 1.15, 8, Color("90a4ae"), 1.5)
	var top := Vector2(10, 0) + Vector2.from_angle(-1.15) * 6.0
	var bottom := Vector2(10, 0) + Vector2.from_angle(1.15) * 6.0
	# The string sits forward when slack and is cranked back to the latch as the draw charges.
	var back := lerpf(0.0, 7.0, c) if drawing else (7.0 * (1.0 - r * 3.0) if r > 0.66 else sin(r * 30.0) * r)
	var nock := Vector2(top.x - back, 0)
	_weapon_layer.draw_line(top, nock, Color(1, 1, 1, 0.85), 1.0)
	_weapon_layer.draw_line(nock, bottom, Color(1, 1, 1, 0.85), 1.0)
	if drawing and c > 0.25:
		_draw_nocked_arrow(nock, 11.0, c)
	elif r > 0.0:
		_draw_release_streak(r, 12.0)
	if drawing and c < 1.0:
		# The crank turning on the stock.
		var spin := Vector2.from_angle(_state_time * 25.0) * 2.0
		_weapon_layer.draw_line(Vector2(3, 3), Vector2(3, 3) + spin, Color("cfd8dc"), 1.0)


func _draw_nocked_arrow(nock: Vector2, length: float, c: float) -> void:
	var shaft := Color("d7ccc8")
	var tip := nock + Vector2(length, 0)
	_weapon_layer.draw_line(nock, tip, shaft, 1.0)
	_weapon_layer.draw_colored_polygon(PackedVector2Array([tip + Vector2(2, 0), tip + Vector2(-1, -1.5), tip + Vector2(-1, 1.5)]), Color("cfd8dc"))
	var fletch := basic_def().color
	_weapon_layer.draw_line(nock + Vector2(1, 0), nock + Vector2(-1, -2), fletch, 1.0)
	_weapon_layer.draw_line(nock + Vector2(1, 0), nock + Vector2(-1, 2), fletch, 1.0)
	if c >= 1.0:
		var glint := 0.5 + 0.5 * sin(_state_time * 12.0)
		_weapon_layer.draw_circle(tip + Vector2(1, 0), 1.5 + glint, Color(1, 1, 0.8, 0.35 + 0.4 * glint))


func _draw_release_streak(r: float, from_x: float) -> void:
	var reach := 10.0 + 22.0 * _loosed_power
	var gone := (1.0 - r) * reach
	for i in 3:
		var y := float(i - 1) * 1.5
		_weapon_layer.draw_line(Vector2(from_x + gone, y), Vector2(from_x + gone + reach * 0.5 * (1.0 - absf(y) * 0.2), y),
			Color(1, 1, 0.9, 0.6 * r * (1.0 if i == 1 else 0.5)), 1.0)


## Aiming previews: reach ring plus the landing area (lob arc, zone line, trap, scouting circle),
## or the bow's current range while drawing.
func _draw_aim_guide() -> void:
	if state == State.DRAW:
		var reach := draw_range()
		var col := basic_def().color
		var full := draw_charge() >= 1.0
		_aim_guide.draw_arc(Vector2.ZERO, reach, 0.0, TAU, 48, Color(1, 1, 1, 0.35 if full else 0.18), 1.0)
		var dir := facing
		var from := Vector2(0, -7)
		for i in 12:
			if i % 2 == 0:
				_aim_guide.draw_line(from + dir * reach * i / 12.0, from + dir * reach * (i + 1) / 12.0, Color(col, 0.7), 1.0)
		return
	var def := aiming_def()
	if def == null:
		return
	var p := def.params_at(build.rank(def.id))
	var reach := aim_range()
	var col := def.color
	var charged := not p.has("charged_range") or reach >= float(p.charged_range) - 0.5
	_aim_guide.draw_arc(Vector2.ZERO, reach, 0.0, TAU, 48, Color(1, 1, 1, 0.35 if charged else 0.18), 1.0)
	var space := get_world_2d().direct_space_state
	var target: Vector2
	if def.delivery == &"lob":
		target = LobbedProjectile.impact_point(space, global_position + Vector2(0, -1), aim_target()) - global_position
		var start := Vector2(0, -10)
		var segments := 10
		for i in segments:
			if i % 2 == 1:
				continue
			var a := float(i) / segments
			var b := float(i + 1) / segments
			var arc_a := start.lerp(target, a) + Vector2(0, -sin(a * PI) * 24.0)
			var arc_b := start.lerp(target, b) + Vector2(0, -sin(b * PI) * 24.0)
			_aim_guide.draw_line(arc_a, arc_b, Color(col, 0.8), 1.0)
	else:
		target = SkillCaster.aimed_point(self, aim_target(), reach) - global_position
		_aim_guide.draw_line(Vector2(0, -6), target, Color(col, 0.35), 1.0)
	var radius := float(p.get("radius", p.get("vision_radius", 12.0)))
	if def.delivery == &"remote_view":
		radius = float(p.vision_radius)
	var centers := PackedVector2Array([Vector2.ZERO])
	if def.delivery == &"zone":
		centers = SkillCaster.zone_offsets(self, target + global_position, p)
	for c in centers:
		_aim_guide.draw_circle(target + c, radius, Color(col, 0.15))
		_aim_guide.draw_arc(target + c, radius, 0.0, TAU, 32, Color(col, 0.9), 1.0)
	if p.has("lure"):
		# Throw Rock: who will hear it.
		_aim_guide.draw_arc(target, float(p.lure), 0.0, TAU, 48, Color(col, 0.4), 1.0)
