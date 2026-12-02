extends Node2D
## Game scene: builds a procedurally generated floor (default) or the M0 wave arena (--arena), then
## wires players, fog, camera, feedback and UI together (all built in code).
##
## Command-line options (after "--"):
##   --seed=N          run seed (each floor is generated from the run seed plus its depth)
##   --depth=N         start on floor N (default 1)
##   --arena           the M0 wave arena instead of a generated floor
##   --bot             player 1 is controlled by the bot
##   --players=N       spawn N bot players (co-op)
##   --lazy-bot        bots ignore telegraphs (difficulty probe)
##   --debug           start with the F3 debug overlay and hitboxes on
##   --genview         start with the F6 generation visualizer on
##   --fog=MODE        fog of war: hybrid (default on floors: line of sight + a short see-around-corners
##                     radius), los, radius (default in the arena), off. F4 cycles.
##   --vision=PX       fog vision radius in pixels (default 280). PageUp/PageDown adjust in game.
##   --smoke-test      bots play. Floors: exit 0 after taking the stairs --floors=N times (default 1).
##                     Arena: exit 0 when every wave is cleared. Exit 1 on timeout.
##   --screenshot=PATH save a screenshot after --screenshot-frames=N frames, then quit

const MAX_PLAYERS := 4
const SMOKE_TIMEOUT := 900.0
const CONTESTANT: CharacterDefinition = preload("res://data/characters/contestant.tres")
const GRUNT: EnemyDefinition = preload("res://data/enemies/unpaid_intern.tres")
const SPITTER: EnemyDefinition = preload("res://data/enemies/sewer_spitter.tres")
const BIOME: BiomeDefinition = preload("res://data/biomes/sewers.tres")

## Survives scene reloads (stairs, debug regenerate). Full run state arrives with M2's run loop.
static var _carry: Dictionary = {}

var map: ArenaMap
var world: Node2D
var decals: Node2D
var effects_root: Node2D
var camera: GameCamera
var spawner: WaveSpawner
var fog: FogOfWar
## The generated floor (null in arena mode).
var plan: FloorPlan
var run_seed := 0
var depth := 1
var _options: Dictionary = {}
var _stats := {"elapsed": 0.0, "kills": 0, "deaths": 0, "damage_taken": 0, "floors": 0}
var _frames := 0
var _leaving := false


func _ready() -> void:
	_parse_args()
	var carry := _carry
	_carry = {}
	GameFeel.reset()
	if _options.has("debug"):
		DebugFlags.show_overlay = true
		DebugFlags.show_hitboxes = true
	if _options.has("genview"):
		DebugFlags.show_generation = true
	run_seed = int(carry.get("seed", _options.get("seed", Time.get_ticks_usec() % 1000000)))
	depth = int(carry.get("depth", _options.get("depth", 1)))
	if carry.has("stats"):
		_stats = carry.stats
	else:
		ProgressTracker.start_run()
	if FieldNotes.active == null:
		# Automated runs (bots, smoke tests, screenshots) never touch the player's saved notes.
		var automated := _options.has("bot") or _options.has("lazy-bot") or _options.has("smoke-test") \
			or _options.has("players") or _options.has("screenshot")
		FieldNotes.active = FieldNotes.new() if automated else FieldNotes.load_from()
		FieldNotes.active.persist = not automated
	Rng.seed_run(hash("%d:%d" % [run_seed, depth]))

	map = ArenaMap.new()
	map.name = "Map"
	add_child(map)
	decals = Node2D.new()
	decals.name = "FloorDecals"
	add_child(decals)
	world = Node2D.new()
	world.name = "World"
	world.y_sort_enabled = true
	add_child(world)
	if _is_arena():
		map.build(world)
	else:
		plan = FloorGenerator.new(BIOME).generate(depth, run_seed)
		map.build(world, Array(plan.rows))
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
	add_child(ProgressTracker.new())
	var hud := Hud.new()
	var roster: Array[EnemyDefinition] = [GRUNT, SPITTER]
	if not _is_arena():
		roster.clear()
		for def: EnemyDefinition in BIOME.enemies.values():
			if not roster.has(def):
				roster.append(def)
	hud.roster = roster
	add_child(hud)

	var bots := int(_options.get("players", 0))
	if _options.has("bot") or _options.has("lazy-bot") or _options.has("smoke-test"):
		bots = maxi(bots, 1)
	if bots > 0:
		for i in bots:
			spawn_player(PlayerInput.Source.BOT)
	else:
		spawn_player(PlayerInput.Source.ANY)
	var gold: Array = carry.get("gold", [])
	for p in PlayerRegistry.get_players():
		var pc := p as PlayerCharacter
		if pc.player_index < gold.size():
			pc.gold = int(gold[pc.player_index])

	fog = FogOfWar.new()
	add_child(fog)
	fog.build(map, _fog_mode(), float(_options.get("vision", FogOfWar.DEFAULT_VISION_RADIUS)))
	if plan:
		FloorBuilder.populate(plan, BIOME, map, world, decals)
	camera = GameCamera.new()
	add_child(camera)
	camera.snap_to_players()

	var overlay := DebugOverlay.new()
	if _is_arena():
		spawner = WaveSpawner.new()
		spawner.world = world
		spawner.map = map
		spawner.enemy_defs = {&"grunt": GRUNT, &"spitter": SPITTER}
		add_child(spawner)
		overlay.spawner = spawner
		spawner.start()
	else:
		var minimap := Minimap.new()
		minimap.setup(map, fog, plan)
		add_child(minimap)
		var tools := FloorDebugTools.new()
		tools.setup(self, map, plan)
		add_child(tools)
	overlay.plan = plan
	add_child(overlay)

	EventBus.player_died.connect(_on_player_died)
	EventBus.damage_dealt.connect(_on_damage_dealt)
	EventBus.entity_died.connect(_on_entity_died)
	EventBus.arena_cleared.connect(_on_arena_cleared)
	EventBus.stairs_used.connect(_on_stairs_used)
	if plan:
		EventBus.floor_started.emit(depth, BIOME.display_name, run_seed)
		print("[floor] seed=%d depth=%d size=%dx%d rooms=%d enemies=%d attempts=%d players=%d" % [run_seed, depth,
			plan.width, plan.height, plan.rooms.size(), plan.enemy_count(), plan.attempts, PlayerRegistry.count()])
	else:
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


## Rebuilds the scene with a new floor (stairs and the debug regenerate keys use this).
func load_floor(p_seed: int, p_depth: int, keep_progress: bool = true) -> void:
	if _leaving:
		return
	_leaving = true
	var gold: Array = []
	for p in PlayerRegistry.get_players():
		gold.append((p as PlayerCharacter).gold)
	_carry = {"seed": p_seed, "depth": maxi(1, p_depth)}
	if keep_progress:
		_carry.gold = gold
		_carry.stats = _stats
	get_tree().paused = false
	get_tree().reload_current_scene.call_deferred()


func _physics_process(delta: float) -> void:
	_stats.elapsed += delta
	if _options.has("smoke-test") and _stats.elapsed > SMOKE_TIMEOUT:
		_finish(1, "timeout")


func _process(_delta: float) -> void:
	_frames += 1
	if _options.has("screenshot") and _frames == int(_options.get("screenshot-frames", 240)):
		var path := String(_options["screenshot"])
		get_viewport().get_texture().get_image().save_png(path)
		print("[game] screenshot saved: %s" % path)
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


func _on_player_died(_p: Node) -> void:
	_stats.deaths += 1


func _on_damage_dealt(target: Node, result: DamageResult, _source: Node) -> void:
	if target is PlayerCharacter:
		_stats.damage_taken += result.amount


func _on_entity_died(entity: Node, _killer: Node) -> void:
	if entity is EnemyBase:
		_stats.kills += 1


func _on_arena_cleared() -> void:
	if _options.has("smoke-test"):
		_finish(0, "cleared")


func _on_stairs_used(used_depth: int) -> void:
	_stats.floors += 1
	print("[floor] depth %d done at %.1fs (enemies left %d)" % [used_depth, _stats.elapsed, get_tree().get_nodes_in_group("enemies").size()])
	if _options.has("smoke-test") and _stats.floors >= int(_options.get("floors", 1)):
		_finish(0, "descended")
		return
	load_floor(run_seed, used_depth + 1)


func _finish(code: int, reason: String) -> void:
	print("[smoke] result=%s time=%.1fs floors=%d kills=%d deaths=%d damage_taken=%d players=%d" % [reason,
		_stats.elapsed, _stats.floors, _stats.kills, _stats.deaths, _stats.damage_taken, PlayerRegistry.count()])
	get_tree().quit(code)


func _is_arena() -> bool:
	return _options.has("arena")


func _fog_mode() -> VisionGrid.Mode:
	match String(_options.get("fog", "radius" if _is_arena() else "hybrid")):
		"off":
			return VisionGrid.Mode.OFF
		"radius":
			return VisionGrid.Mode.RADIUS
		"los":
			return VisionGrid.Mode.LINE_OF_SIGHT
	return VisionGrid.Mode.HYBRID


func _parse_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if not arg.begins_with("--"):
			continue
		var parts := arg.substr(2).split("=", true, 1)
		_options[parts[0]] = parts[1] if parts.size() > 1 else true
