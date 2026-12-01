extends Node2D
## M0 test arena: wires map, players, waves, feedback and UI together (all built in code).
##
## Command-line options (after "--"):
##   --seed=N          fixed run seed
##   --bot             player 1 is controlled by the bot
##   --players=N       spawn N bot players (co-op spike)
##   --lazy-bot        bots ignore telegraphs (difficulty probe)
##   --debug           start with the F3 debug overlay and hitboxes on
##   --fog=MODE        fog of war: radius (default), los (line of sight), off. F4 cycles in game.
##   --vision=PX       fog vision radius in pixels (default 280). PageUp/PageDown adjust in game.
##   --smoke-test      bot(s) play; exit 0 if the arena is cleared in time, 1 otherwise
##   --screenshot=PATH save a screenshot after --screenshot-frames=N frames, then quit

const MAX_PLAYERS := 4
const SMOKE_TIMEOUT := 600.0
const CONTESTANT: CharacterDefinition = preload("res://data/characters/contestant.tres")
const GRUNT: EnemyDefinition = preload("res://data/enemies/unpaid_intern.tres")
const SPITTER: EnemyDefinition = preload("res://data/enemies/sewer_spitter.tres")

var map: ArenaMap
var world: Node2D
var effects_root: Node2D
var camera: GameCamera
var spawner: WaveSpawner
var _options: Dictionary = {}
var _elapsed := 0.0
var _frames := 0
var _deaths := 0
var _kills := 0
var _damage_taken := 0


func _ready() -> void:
	_parse_args()
	GameFeel.reset()
	if _options.has("debug"):
		DebugFlags.show_overlay = true
		DebugFlags.show_hitboxes = true
	var run_seed := int(_options.get("seed", Time.get_ticks_usec() % 1000000))
	Rng.seed_run(run_seed)

	map = ArenaMap.new()
	map.name = "Map"
	add_child(map)
	world = Node2D.new()
	world.name = "World"
	world.y_sort_enabled = true
	add_child(world)
	map.build(world)
	effects_root = Node2D.new()
	effects_root.name = "Effects"
	add_child(effects_root)

	var fx := CombatEffects.new()
	fx.effects_root = effects_root
	add_child(fx)
	var loot := LootDropper.new()
	loot.world = world
	add_child(loot)
	add_child(Announcer.new())
	add_child(Hud.new())

	var bots := int(_options.get("players", 0))
	if _options.has("bot") or _options.has("lazy-bot") or _options.has("smoke-test"):
		bots = maxi(bots, 1)
	if bots > 0:
		for i in bots:
			spawn_player(PlayerInput.Source.BOT)
	else:
		spawn_player(PlayerInput.Source.ANY)

	var fog := FogOfWar.new()
	add_child(fog)
	fog.build(map, _fog_mode(), float(_options.get("vision", FogOfWar.DEFAULT_VISION_RADIUS)))
	camera = GameCamera.new()
	add_child(camera)
	camera.snap_to_players()

	spawner = WaveSpawner.new()
	spawner.world = world
	spawner.map = map
	spawner.enemy_defs = {&"grunt": GRUNT, &"spitter": SPITTER}
	add_child(spawner)
	var overlay := DebugOverlay.new()
	overlay.spawner = spawner
	add_child(overlay)
	spawner.start()

	EventBus.player_died.connect(func(_p: Node) -> void: _deaths += 1)
	EventBus.damage_dealt.connect(func(t: Node, r: DamageResult, _s: Node) -> void:
		if t is PlayerCharacter:
			_damage_taken += r.amount)
	EventBus.entity_died.connect(func(e: Node, _k: Node) -> void:
		if e is EnemyBase:
			_kills += 1)
	EventBus.arena_cleared.connect(_on_arena_cleared)
	print("[arena] seed=%d players=%d" % [run_seed, PlayerRegistry.count()])


func spawn_player(source: PlayerInput.Source, device: int = 0) -> PlayerCharacter:
	var index := PlayerRegistry.count()
	if index >= MAX_PLAYERS:
		return null
	var input := PlayerInput.new()
	input.source = source
	input.device = device
	if source == PlayerInput.Source.BOT:
		input.bot = BotBrain.new()
		input.bot.avoids_danger = not _options.has("lazy-bot")
	var player := PlayerCharacter.new()
	player.setup(index, input, CONTESTANT, map.spawn_position(index), world)
	world.add_child(player)
	return player


func _physics_process(delta: float) -> void:
	_elapsed += delta
	if _options.has("smoke-test") and _elapsed > SMOKE_TIMEOUT:
		_finish(1, "timeout")


func _process(_delta: float) -> void:
	_frames += 1
	if _options.has("screenshot") and _frames == int(_options.get("screenshot-frames", 240)):
		var path := String(_options["screenshot"])
		get_viewport().get_texture().get_image().save_png(path)
		print("[arena] screenshot saved: %s" % path)
		get_tree().quit(0)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.keycode == KEY_F2:
		spawn_player(PlayerInput.Source.BOT)
	var pad := event as InputEventJoypadButton
	if pad and pad.pressed and pad.button_index == JOY_BUTTON_START:
		_join_gamepad(pad.device)


## Drop-in local co-op: a pad pressing START gets its own player; P1 keeps keyboard+mouse.
func _join_gamepad(device: int) -> void:
	for p in PlayerRegistry.get_players():
		var pc := p as PlayerCharacter
		if pc.input.source == PlayerInput.Source.GAMEPAD and pc.input.device == device:
			return
	for p in PlayerRegistry.get_players():
		var pc := p as PlayerCharacter
		if pc.input.source == PlayerInput.Source.ANY:
			pc.input.source = PlayerInput.Source.KEYBOARD_MOUSE
	spawn_player(PlayerInput.Source.GAMEPAD, device)


func _on_arena_cleared() -> void:
	if _options.has("smoke-test"):
		_finish(0, "cleared")


func _finish(code: int, reason: String) -> void:
	print("[smoke] result=%s time=%.1fs kills=%d deaths=%d damage_taken=%d players=%d" % [reason, _elapsed, _kills, _deaths, _damage_taken, PlayerRegistry.count()])
	get_tree().quit(code)


func _fog_mode() -> VisionGrid.Mode:
	match String(_options.get("fog", "radius")):
		"off":
			return VisionGrid.Mode.OFF
		"los":
			return VisionGrid.Mode.LINE_OF_SIGHT
	return VisionGrid.Mode.RADIUS


func _parse_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if not arg.begins_with("--"):
			continue
		var parts := arg.substr(2).split("=", true, 1)
		_options[parts[0]] = parts[1] if parts.size() > 1 else true
