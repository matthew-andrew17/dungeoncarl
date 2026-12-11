extends Node2D
## Game scene: builds a procedurally generated floor of the current season (default) or the M0
## wave arena (--arena), then wires players, fog, camera, feedback, the run director and UI
## together (all built in code). Without a run and without command-line run options it hands over
## to the title screen (new season / continue).
##
## Command-line options (after "--"):
##   --seed=N          run seed (each floor is generated from the run seed plus its depth); skips the title
##   --depth=N         start on floor N (default 1); skips the title
##   --arena           the M0 wave arena instead of a generated floor (no run: unlimited respawns)
##   --bot             player 1 is controlled by the bot
##   --players=N       spawn N bot players (co-op)
##   --lazy-bot        bots ignore telegraphs (difficulty probe)
##   --org=ID          show-runner for a new season (velocorp, gravemark; default: the title-screen pick)
##   --race=ID         species for new contestants (human, hill_dwarf, goblin; default: the title-screen pick)
##   --body=male|female body type for new contestants (default: the title-screen pick)
##   --class=A,B,..    give contestant i class i (cycling) from the start instead of at the Casting Call
##   --items=N         each new contestant starts with N random items (inventory testing)
##   --ranks=N         each new contestant learns its class's whole skill pool, every skill at rank N
##                     (skills past the four slots go to the skill book)
##   --bailouts=N      every contestant starts the season with N Sponsor Bailouts (default: the org's, 0)
##   --weapon=A,B,..   each new contestant wields a plain copy of weapon base A; the rest go in the bag (art checks)
##   --ammo=N          each new contestant gets N rounds of every special ammo, the first one loaded
##   --prompts=STYLE   on-screen prompts for this run only: auto, keyboard or controller
##   --dev-tools       Dev tools on for this session (title Options > Game launcher, pause-menu Dev Tools page)
##   --god             god mode: contestants take no damage (also on the Dev Tools page)
##   --debug           start with the F3 debug overlay and hitboxes on
##   --genview         start with the F6 generation visualizer on
##   --fog=MODE        fog of war: hybrid (default on floors: line of sight + a short see-around-corners
##                     radius), los, radius (default in the arena), off. F4 cycles.
##   --vision=PX       fog vision radius in pixels (default 280). PageUp/PageDown adjust in game.
##   --smoke-test      bots play. Floors: exit 0 after taking the stairs --floors=N times (default 1),
##                     or on winning the season; exit 1 if the run is lost. Arena: exit 0 when every
##                     wave is cleared. Exit 1 on timeout.
##   --screenshot=PATH save a screenshot after --screenshot-frames=N frames, then quit (works while paused)
##   --screenshot-burst=N  save N shots (PATH_000.png ...) every --screenshot-step=S frames (default 2), for animation captures
##   --lot             go to The Lot, the walkable hub between seasons (M5)
##   --demo-profile    automated runs use a sample career (Residuals, retirees, keys) instead of an empty one
##   --title           go to the title screen (with --screenshot=PATH: shoots it after 60 frames)
##   --open=WHAT       with --screenshot: 30 frames before the shot open "inventory", "character",
##                     "controls", "guide", "guide_tree" (unlocked for the shot), "guide_armory" or "guide_bestiary" (pause menu pages), "exit" (teleports P1 next to the floor exit), "shop" / "shop_gear" / "shop_sell" / "shop_boxes" / "shop_sponsors" / "shop_unbox" (opens a Gold box) (the Concierge, +$400, +3 boxes, +60 hype), "level_up" (grants XP, opens the picker), "summary_death" / "summary_win" (ends the run: the Broadcast run summary), "finisher" (top-tier patron, full hype: fires the finisher; --finisher=KIND swaps in any Finisher.KINDS style for art checks; --open-lead=N sets how many frames before the shot an --open fires, default 30),
##                     "guild" (teleports P1 to the floor's Guild Hall coach and opens it; needs depth >= 2),
##                     "green_room" / "guild_room" (teleports P1 into the Green Room / Guild Hall, no menu)
##                     or, in The Lot, "lot_stage" / "lot_tour" / "lot_accounts" / "lot_fame" / "lot_merch" / "lot_craft" / "lot_tavern" /
##                     "lot_help_merch" / "lot_help_craft" / "lot_help_tavern" / "lot_prop" (or its construction plot) / "lot_network" / "tavern_room" (stand in the Tavern)
##   --scenario=NAME   scripted in-game checks (ScenarioRunner: menus, show, title, lot, dev); exit 0 on pass
##   --story-season=N  play season N of the show's storyline (default: automated runs 1, players their career's next)
##   --rerun=N         air that season as rerun N (harder, pays more; default: automated runs 0, players their career's)
##   --premiere        show the season premiere splash even in an automated run (it's skipped for bots and screenshots)
##   --tips            show Orientation tips even in an automated run (they're off for bots and screenshots)
##   --crowd=N         spawn N hunting grunts/spitters around player 1 (stress test; pair with --perf and --god)
##   --perf=N          print FPS / frame time / node counts every second, quit after N seconds

const MAX_PLAYERS := 4
const SMOKE_TIMEOUT := 1800.0
const TITLE_SCENE := "res://ui/title_screen.tscn"
const CONTESTANT: CharacterDefinition = preload("res://data/characters/contestant.tres")
const GRUNT: EnemyDefinition = preload("res://data/enemies/unpaid_intern.tres")
const SPITTER: EnemyDefinition = preload("res://data/enemies/sewer_spitter.tres")

var map: ArenaMap
var world: Node2D
var decals: Node2D
var effects_root: Node2D
var camera: GameCamera
var spawner: WaveSpawner
var fog: FogOfWar
## The generated floor (null in arena mode).
var plan: FloorPlan
## The season in progress (RunState.current; null in arena mode).
var run: RunState
var director: RunDirector
## The season's show-runner (from the run; Velocorp in the arena).
var org: OrgDefinition
## The set this floor is shot on (org.biome_for(depth)); null in the arena.
var biome: BiomeDefinition
var _crowd_spawned := false
var run_seed := 0
var depth := 1
var _options: Dictionary = {}
## Arena-only stats (floors keep theirs in the RunState).
var _stats := {"elapsed": 0.0, "kills": 0, "deaths": 0, "damage_taken": 0}
var _shot_frames := 0
## Skill casts this scene (smoke-test output).
var _casts := 0
## Smoke-test show counters (static: they survive floor reloads).
static var _show := {"ghouls": 0, "allies": 0, "boxes": 0, "finishers": 0}
## The _show lambdas don't capture self, so they outlive the scene: connect them only once.
static var _show_connected := false
var _leaving := false
var _perf := {"t": 0.0, "frames": 0, "worst": 0.0, "total": 0.0}


func _ready() -> void:
	Keybinds.install_ui_actions()
	_parse_args()
	# Orientation tips are for people: automated runs skip them unless --tips asks (screenshots, demos).
	TipTracker.enabled = not _is_automated() or _options.has("tips")
	TipTracker.include_bots = _options.has("tips") and _bots_requested() > 0
	TipTracker.persist = not _is_automated()
	GameFeel.reset()
	EventBus.skill_cast.connect(func(_p: Node, _id: StringName) -> void: _casts += 1)
	if not _show_connected:
		_show_connected = true
		EventBus.ghoul_raised.connect(func(_g: Node, _t: StringName) -> void: _show.ghouls += 1)
		EventBus.ally_summoned.connect(func(_o: Node, _a: Node) -> void: _show.allies += 1)
		EventBus.loot_box_awarded.connect(func(_p: Node, _t: int, _r: String) -> void: _show.boxes += 1)
		EventBus.finisher_used.connect(func(_p: Node, _k: int) -> void: _show.finishers += 1)
	if str(_options.get("scenario", "")) == "lot" and not ScenarioRunner.title_started:
		# Like title: the runner lives on the root so it survives The Lot -> season -> The Lot.
		ScenarioRunner.title_started = true
		LotHub.arg_consumed = true
		LotHub.pending = true
		get_tree().root.add_child.call_deferred(ScenarioRunner.new().setup(self, "lot"))
	if str(_options.get("scenario", "")) in ["title", "dev"] and not ScenarioRunner.title_started:
		# The runner lives on the root so it survives title -> New Season -> game.
		ScenarioRunner.title_started = true
		get_tree().root.add_child.call_deferred(ScenarioRunner.new().setup(null, str(_options.scenario)))
		get_tree().change_scene_to_file.call_deferred(TITLE_SCENE)
		return
	if _options.has("title"):
		get_tree().change_scene_to_file.call_deferred(TITLE_SCENE)
		return
	if _options.has("lot") and not LotHub.arg_consumed:
		LotHub.arg_consumed = true
		LotHub.pending = true
		RunState.current = null
	if _options.has("screenshot"):
		get_tree().process_frame.connect(_on_frame)
	if not _is_arena() and not _is_lot() and RunState.current == null and not _is_automated() \
			and not _options.has("seed") and not _options.has("depth"):
		get_tree().change_scene_to_file.call_deferred(TITLE_SCENE)
		return
	if _options.has("debug"):
		DebugFlags.show_overlay = true
		DebugFlags.show_hitboxes = true
	if _options.has("race"):
		RunState.chosen_race = StringName(str(_options.race))
	if _options.has("body"):
		RunState.chosen_body = ContestantLook.body_or_default(_options.body)
	if _options.has("org"):
		RunState.chosen_org = StringName(str(_options.org))
	if _options.has("genview"):
		DebugFlags.show_generation = true
	if Profile.active == null and _options.has("demo-profile") and _is_automated():
		Profile.active = Profile.demo()
		FieldNotes.active = Profile.active.notes
	# Automated runs (bots, smoke tests, screenshots) never touch the player's saved profile or notes.
	Profile.ensure(_is_automated())
	if _is_lot():
		run_seed = 0
	elif _is_arena():
		run_seed = int(_options.get("seed", Time.get_ticks_usec() % 1000000))
		ProgressTracker.start_run()
	else:
		if RunState.current == null:
			_new_run(int(_options.get("seed", Time.get_ticks_usec() % 1000000)), int(_options.get("depth", 1)))
		run = RunState.current
		run_seed = run.run_seed
		depth = run.depth
	org = GameContent.org(run.org_id if run else &"")
	LootDropper.gold_mult = org.loot_mult if run else 1.0
	LootDropper.xp_mult = org.xp_mult * StoryBook.for_run(run).reward_mult() if run else 1.0
	LootDropper.rarity_bonus = org.rarity_bonus if run else 0.0
	LootDropper.item_mult = org.item_drop_mult if run else 1.0
	LootDropper.depth = depth
	StealthRules.configure(org if run else null)
	ShowObjectives.configure(org if run else null)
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
	if _is_lot():
		map.build(world, LotHub.ROWS, LotHub.biome())
	elif _is_arena():
		map.build(world)
	else:
		var story := StoryBook.for_run(run)
		biome = story.biome_for(org, depth)
		var gen := FloorGenerator.new(biome, org)
		# Every set's last floor has its boss at the exit; the season's final floor is the finale.
		gen.boss_floor = run.is_final_floor() or story.is_boss_floor(org, depth)
		gen.finale = run.is_final_floor()
		gen.with_guild = story.has_guild(org, depth)
		gen.with_green_room = story.has_green_room(org, depth) or str(_options.get("open", "")) == "green_room"
		plan = gen.generate(depth, run_seed)
		map.build(world, Array(plan.rows), biome)
	effects_root = Node2D.new()
	effects_root.name = "Effects"
	add_child(effects_root)

	var fx := CombatEffects.new()
	fx.effects_root = effects_root
	add_child(fx)
	var loot := LootDropper.new()
	loot.world = world
	add_child(loot)
	StoryDialogue.enabled = not _is_automated() or _options.has("premiere") or _options.has("dialogue")
	add_child(Announcer.new())
	EventBus.story_dialogue.connect(_on_story_dialogue)
	add_child(ProgressTracker.new())
	add_child(ShowTracker.new())
	add_child(TipTracker.new())
	add_child(TipCard.new())
	var hud := Hud.new()
	var roster: Array[EnemyDefinition] = [GRUNT, SPITTER]
	if _is_lot():
		roster.clear()
	if not _is_arena() and not _is_lot():
		roster.clear()
		for def: EnemyDefinition in biome.enemies.values():
			if not roster.has(def):
				roster.append(def)
			if def.behavior == &"generator":
				for raised in Generator.raised_defs():
					if not roster.has(raised):
						roster.append(raised)
		roster.append(biome.boss)
	hud.roster = roster
	hud.lot_mode = _is_lot()
	add_child(hud)

	_spawn_party()
	DevTools.launch = {}

	LightMap.current = null
	if plan and org.darkness > 0.0:
		var lights := LightMap.from_plan(plan, org.darkness)
		lights.map = map
		LightMap.current = lights
		for lamp: Dictionary in lights.lamps:
			var light := Lamp.new().setup(map.cell_to_world(lamp.cell), float(lamp.radius) * ArenaTiles.TILE_SIZE.x * 0.5, biome.lamp_style)
			decals.add_child(light)
			world.add_child(light.make_stand(_lamp_stand_position(lamp.cell)))
	fog = FogOfWar.new()
	add_child(fog)
	fog.build(map, _fog_mode(), float(_options.get("vision", FogOfWar.DEFAULT_VISION_RADIUS)))
	var built := {}
	if plan:
		fog.seal_hidden_rooms(plan)
		built = FloorBuilder.populate(plan, biome, map, world, decals, org, run.checkpoint, StoryBook.for_run(run))
		if run.checkpoint.spawn == "green_room":
			fog.restore_explored(RunState.unpack_bytes(run.checkpoint.fog))
	camera = GameCamera.new()
	add_child(camera)
	camera.snap_to_players()

	var overlay := DebugOverlay.new()
	if _is_lot():
		add_child(LotHub.new().setup(self, map, world))
	elif _is_arena():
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
		director = RunDirector.new()
		director.setup(self, run, org, plan, map, world, effects_root, fog, built)
		add_child(director)
	overlay.plan = plan
	add_child(overlay)

	EventBus.player_died.connect(_on_player_died)
	EventBus.damage_dealt.connect(_on_damage_dealt)
	EventBus.entity_died.connect(_on_entity_died)
	EventBus.arena_cleared.connect(_on_arena_cleared)
	if plan:
		EventBus.floor_started.emit(depth, biome.display_name, run_seed)
		var story := StoryBook.for_run(run)
		if not run.premiered and not story.is_empty() and (not _is_automated() or _options.has("premiere")):
			run.premiered = true
			add_child(SeasonPremiere.new().setup(org, story))
		if biome.blurb != "" and (depth == 1 or StoryBook.for_run(run).biome_for(org, depth - 1) != biome) and str(run.checkpoint.get("spawn", "")) != "green_room":
			get_tree().create_timer(2.0).timeout.connect(func() -> void: EventBus.announcer_line.emit(biome.blurb))
		print("[floor] seed=%d depth=%d/%d size=%dx%d rooms=%d enemies=%d budget=%d boss=%s attempts=%d players=%d level=%d" % [
			run_seed, depth, run.season_floors, plan.width, plan.height, plan.rooms.size(), plan.enemy_count(), plan.budget,
			not plan.boss.is_empty(), plan.attempts, PlayerRegistry.count(), director.max_level()])
	elif _is_lot():
		print("[lot] residuals=%d fame=%d retirees=%d players=%d" % [Profile.active.residuals, Profile.active.fame(),
			Profile.active.retirees.size(), PlayerRegistry.count()])
	else:
		print("[arena] seed=%d players=%d" % [run_seed, PlayerRegistry.count()])
	if _options.has("scenario") and director and not str(_options.scenario) in ["title", "lot", "dev"]:
		add_child(ScenarioRunner.new().setup(self, str(_options.scenario)))


## First floor of a run: players from the command line. Later floors and resumes: the run's records.
func _spawn_party() -> void:
	if run and not run.players.is_empty():
		for record in run.players:
			var source := int(record.get("source", -1))
			if source < 0:
				source = PlayerInput.Source.BOT if _bots_requested() > 0 else PlayerInput.Source.ANY
			spawn_player(source as PlayerInput.Source, int(record.get("device", 0)))
		return
	var bots := _bots_requested()
	if bots > 0:
		for i in bots:
			spawn_player(PlayerInput.Source.BOT)
	else:
		spawn_player(PlayerInput.Source.ANY)


func _bots_requested() -> int:
	var bots := int(_options.get("players", 0))
	if _options.has("bot") or _options.has("lazy-bot") or _options.has("smoke-test"):
		bots = maxi(bots, 1)
	return bots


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
	player.setup(index, input, CONTESTANT, _spawn_point(index), world)
	world.add_child(player)
	if run:
		var record := run.player(index)
		player.load_record(record)
		if (record.get("build", {}) as Dictionary).is_empty() and int(run.stats.floors) == 0:
			_outfit(player, index == 0)
			DevTools.outfit(player)
	var classes := str(_options.get("class", "")).split(",", false)
	if not classes.is_empty():
		var want := StringName(classes[index % classes.size()])
		if input.bot:
			input.bot.preferred_class = want
		if not player.build.has_class() and player.build.set_class(want):
			player.refresh_build()
	if _options.has("ranks"):
		DevTools.grant_ranks(player, int(_options.ranks))
	if _options.has("items"):
		DevTools.grant_items(player, int(_options["items"]), depth)
	if _options.has("ammo"):
		DevTools.grant_ammo(player, int(_options.ammo))
	if _options.has("weapon"):
		var bases := str(_options.weapon).split(",", false)
		for i in range(bases.size() - 1, -1, -1):
			DevTools.wield(player, StringName(bases[i]))
	return player


## A brand-new contestant's career bonuses (Training Guild drills and starting skill, Accounts Payable
## perks, and for player 1 the Merch Store pre-order and starting kit).
func _outfit(player: PlayerCharacter, first: bool) -> void:
	if Profile.active == null:
		return
	var extras := Profile.active.outfit(player.build, first)
	player.gold += int(extras.gold)
	player.bailouts += int(extras.bailouts)
	player.potions += int(extras.potions)
	player.mana_potions += int(extras.mana_potions)
	for item: Item in extras.items:
		player.take_item(item)
	if first:
		Profile.active.save()  # the pre-order and starting kit are used up
	player.refresh_build()


func _spawn_point(index: int) -> Vector2:
	if plan and run and run.checkpoint.spawn == "green_room" and plan.green_room >= 0:
		return RunDirector.green_spawn_point(map, plan, index)
	return map.spawn_position(index)


func _new_run(p_seed: int, p_depth: int) -> void:
	var org_def := GameContent.org(RunState.chosen_org)
	# Automated runs play season 1 (deterministic) unless --story-season=N / --rerun=N; players continue
	# their career.
	var season := 1
	var rerun := 0
	if Profile.active and not _is_automated():
		season = Profile.active.story_season(org_def.id)
		rerun = Profile.active.default_rerun(org_def.id)
	if _options.has("story-season"):
		season = maxi(1, int(_options["story-season"]))
	if _options.has("rerun"):
		rerun = maxi(0, int(_options["rerun"]))
	RunState.current = RunState.create(p_seed, org_def, season, rerun)
	RunState.current.persist = not _is_automated()
	if _options.has("bailouts"):
		RunState.current.default_bailouts = maxi(0, int(_options.bailouts))
	RunState.current.begin_floor(p_depth)
	ProgressTracker.start_run()


## Rebuilds the scene with a new floor. Stairs and F8 keep the run; the F5/F7 debug regenerate keys
## start a fresh run on that seed and depth.
func load_floor(p_seed: int, p_depth: int, keep_progress: bool = true) -> void:
	if _leaving or run == null:
		return
	_leaving = true
	if keep_progress:
		director.write_players()
		run.run_seed = p_seed
		run.begin_floor(p_depth)
	else:
		_new_run(p_seed, p_depth)
	get_tree().paused = false
	get_tree().reload_current_scene.call_deferred()


## Called by the run director after the stairs on a non-final floor.
func next_floor() -> void:
	print("[floor] depth %d done at %.1fs (enemies left %d)" % [depth, run.elapsed, get_tree().get_nodes_in_group("enemies").size()])
	if _options.has("smoke-test") and int(run.stats.floors) >= int(_options.get("floors", 1)):
		_finish(0, "descended")
		return
	load_floor(run_seed, depth + 1)


## Called by the run director when the season ends (the summary screen is already up).
func on_run_ended(victory: bool) -> void:
	if _options.has("smoke-test"):
		_finish(0 if victory else 1, "victory" if victory else "run_over")


## A new season with a fresh seed (HUD R key, pause menu). In The Lot: starts the chosen show.
func restart_run() -> void:
	if _is_lot():
		TitleScreen.begin_season()
	elif run:
		if run.persist:
			RunState.delete_save()
		_new_run(Time.get_ticks_usec() % 1000000, 1)
	get_tree().paused = false
	GameFeel.reset()
	get_tree().reload_current_scene.call_deferred()


## Back to the title screen. The save from the last checkpoint (if any) stays.
func quit_to_title() -> void:
	RunState.current = null
	LotHub.pending = false
	get_tree().paused = false
	get_tree().change_scene_to_file.call_deferred(TITLE_SCENE)


## The summary screen's way out: to The Lot (the season is already booked and its save deleted).
func go_to_lot() -> void:
	RunState.current = null
	LotHub.pending = true
	get_tree().paused = false
	GameFeel.reset()
	get_tree().reload_current_scene.call_deferred()


func _process(delta: float) -> void:
	if _options.has("crowd") and not _crowd_spawned and biome and map and PlayerRegistry.count() > 0:
		_spawn_crowd(int(_options.crowd))
	if _options.has("perf"):
		_tick_perf(delta)


## --crowd=N: N of the set's grunts and spitters around player 1, hunting (a performance stress scene).
func _spawn_crowd(count: int) -> void:
	_crowd_spawned = true
	var pc := PlayerRegistry.get_players()[0] as Node2D
	var defs: Array[EnemyDefinition] = []
	for kind: StringName in [&"grunt", &"spitter"]:
		var def: EnemyDefinition = biome.enemies.get(kind)
		if def:
			defs.append(def)
	if defs.is_empty():
		return
	var placed := 0
	for i in count * 8:
		if placed >= count:
			break
		var ring := 40.0 + 14.0 * float(i / 16)
		var spot := pc.global_position + Vector2.from_angle(TAU * float(i % 16) / 16.0 + float(i / 16) * 0.37) * ring
		if not map.layout.is_walkable(map.world_to_cell(spot)):
			continue
		var enemy := EnemyFactory.create(defs[placed % defs.size()], world, map, spot)
		enemy.always_aggro = true
		world.add_child(enemy)
		enemy.alert()
		placed += 1
	print("[game] crowd=%d" % placed)


## --perf=N: every second, log FPS, frame time and node counts; quit after N seconds.
func _tick_perf(_delta: float) -> void:
	# Wall-clock frame time: delta is scaled by slow motion and hit-stop (finishers), which hid real drops.
	var now := Time.get_ticks_usec()
	var real := (now - int(_perf.get("last", now))) / 1000000.0
	_perf.last = now
	_perf.t += real
	_perf.frames += 1
	_perf.worst = maxf(_perf.worst, real)
	if _perf.t < 1.0:
		return
	_perf.total += _perf.t
	print("[perf] t=%.0f fps=%.0f worst_ms=%.1f process_ms=%.1f physics_ms=%.1f nodes=%d enemies=%d effects=%d world=%d draw_calls=%d" % [_perf.total,
		_perf.frames / _perf.t, _perf.worst * 1000.0, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		get_tree().get_nodes_in_group("enemies").size(), effects_root.get_child_count() if effects_root else 0,
		world.get_child_count() if world else 0, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	_perf.t = 0.0
	_perf.frames = 0
	_perf.worst = 0.0
	if _perf.total >= float(_options.perf):
		get_tree().quit(0)


func _physics_process(delta: float) -> void:
	_stats.elapsed += delta
	var total: float = run.elapsed if run else _stats.elapsed
	if _options.has("smoke-test") and total > SMOKE_TIMEOUT:
		_finish(1, "timeout")


## SceneTree.process_frame also fires while paused (menus), so screenshots can capture them.
func _on_frame() -> void:
	_shot_frames += 1
	var at := int(_options.get("screenshot-frames", 240))
	if _shot_frames == at - int(_options.get("open-lead", 30)) and _options.has("open"):
		var pc := PlayerRegistry.get_players()[0] as PlayerCharacter if PlayerRegistry.count() > 0 else null
		match str(_options.open):
			"inventory", "character", "show", "notebook", "notebook_rules", "notebook_story", "show_quests", "show_cast", "controls", "guide", "guide_skills", "guide_tree", "guide_armory", "guide_bestiary", "dev":
				if str(_options.open) == "guide_tree" and FieldNotes.active:
					FieldNotes.active.record_discovery("skill_tree")
				var hud := get_tree().get_first_node_in_group("hud") as Hud
				if hud:
					hud.open_pause_page(str(_options.open))
			"shop", "shop_gear", "shop_sell", "shop_boxes", "shop_sponsors", "shop_unbox":
				if pc and director:
					pc.gold += 400
					pc.boxes.append_array([LootBox.Tier.BRONZE, LootBox.Tier.GOLD, LootBox.Tier.GOLD])
					pc.add_hype(&"boss_kill", 1.5)
					director.open_shop(pc)
					var shop := get_tree().get_first_node_in_group("fullscreen_menu") as ShopMenu
					if shop and str(_options.open) == "shop_unbox":
						shop.show_tab("boxes")
						shop._open_box(LootBox.Tier.GOLD)
						shop._reveal.skip()
					elif shop and str(_options.open) != "shop":
						shop.show_tab.call_deferred(str(_options.open).trim_prefix("shop_"))
			"exit":
				var exit := get_tree().get_first_node_in_group("stairs") as Node2D
				if pc and exit:
					pc.global_position = exit.global_position + Vector2(0, 24)
					camera.global_position = pc.global_position
					print("[game] exit style=%s" % exit.get("style"))
			"green_room", "guild_room":
				# A look at the safe room itself (furniture, signs): P1 stands in it, no menu.
				var group := "safe_zones" if str(_options.open) == "green_room" else "guild_halls"
				for node in get_tree().get_nodes_in_group(group):
					if node is GuildHall and group == "safe_zones":
						continue
					var room := node as GreenRoom
					if pc and room:
						pc.global_position = room.center() + Vector2(0, 20)
						camera.global_position = pc.global_position
						break
			"guild":
				var hall := get_tree().get_first_node_in_group("guild_halls") as GuildHall
				if pc and hall and hall.coach:
					pc.global_position = hall.coach.global_position + Vector2(0, 14)
					camera.global_position = pc.global_position
					hall.open_for(pc)
			"tavern_room":
				# The Lot with player 1 standing inside the Tavern, by its doorway.
				if pc and get_tree().get_first_node_in_group("lot_hub"):
					pc.global_position = map.cell_to_world(Vector2i(46, 19))
					camera.global_position = map.cell_to_world(Vector2i(48, 17))
			"lot_stage", "lot_tour", "lot_accounts", "lot_fame", "lot_merch", "lot_craft", "lot_tavern", "lot_help_merch", "lot_help_craft", "lot_help_tavern", "lot_prop", "lot_network":
				var hub := get_tree().get_first_node_in_group("lot_hub") as LotHub
				if hub:
					hub.open_booth(str(_options.open).trim_prefix("lot_"))
			"finisher":
				# The first sponsor's finisher at their top tier, mid-floor 2 (--open-lead picks the moment).
				if pc and director and RunState.current:
					RunState.current.depth = maxi(RunState.current.depth, HypeMeter.FINISHER_FLOOR)
					var sponsor: PatronDefinition = GameContent.patron_list()[0]
					if _options.has("finisher"):
						# The sponsor who owns that style; a style nobody has signed yet airs unbilled.
						var want := StringName(str(_options.finisher))
						var owner: PatronDefinition = null
						for p: PatronDefinition in GameContent.patron_list():
							if p.finisher_kind == want:
								owner = p
						if owner:
							sponsor = owner
						else:
							sponsor.finisher_kind = want
							sponsor.finisher_name = String(want).capitalize()
							sponsor.finisher_billing = ""
					director.sign_patron(pc, sponsor.id)
					var guard := 0
					while sponsor.tier_for(pc.favour) < sponsor.tier_thresholds.size() and guard < 500:
						ShowTracker.apply_tag(pc, sponsor.likes.keys()[0])
						guard += 1
					while not pc.hype.is_full():
						pc.add_hype(&"boss_kill")
					pc.try_finisher()
			"summary_death", "summary_win":
				if director:
					director.end_run(str(_options.open) == "summary_win")
			"level_up":
				if pc:
					while pc.build.picks == 0:
						pc.gain_xp(50)
					EventBus.level_up_requested.emit(pc)
	var burst := int(_options.get("screenshot-burst", 1))
	var step := maxi(1, int(_options.get("screenshot-step", 2)))
	if _shot_frames >= at and (_shot_frames - at) % step == 0:
		var shot := (_shot_frames - at) / step
		var path := String(_options["screenshot"])
		if burst > 1:
			path = "%s_%03d.%s" % [path.get_basename(), shot, path.get_extension()]
		get_viewport().get_texture().get_image().save_png(path)
		print("[game] screenshot saved: %s" % path)
		if shot >= burst - 1:
			get_tree().quit(0)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.keycode == KEY_F2:
		spawn_player(PlayerInput.Source.BOT)


## True if a player already reads this gamepad (its START then pauses instead of joining).
func owns_device(device: int) -> bool:
	for p in PlayerRegistry.get_players():
		var pc := p as PlayerCharacter
		if pc.input.device == device and pc.input.source in [PlayerInput.Source.GAMEPAD, PlayerInput.Source.ANY]:
			return true
	return false


## Drop-in local co-op: START on a pad nobody uses yet adds a player beside P1. A P1 who was on the
## pad keeps it; one on keyboard and mouse keeps those.
func join_gamepad(device: int) -> PlayerCharacter:
	if owns_device(device):
		return null
	for p in PlayerRegistry.get_players():
		var pc := p as PlayerCharacter
		if pc.input.source == PlayerInput.Source.ANY:
			pc.input.source = PlayerInput.Source.GAMEPAD if pc.input.is_using_gamepad() else PlayerInput.Source.KEYBOARD_MOUSE
	var anchor := PlayerRegistry.get_alive_players()
	var joined := spawn_player(PlayerInput.Source.GAMEPAD, device)
	if joined and not anchor.is_empty():
		joined.global_position = spawn_near(anchor[0].global_position)
		joined.reset_physics_interpolation()
	return joined


## A free floor spot close to a position (drop-in players appear next to their friend).
func spawn_near(pos: Vector2) -> Vector2:
	var origin := map.world_to_cell(pos)
	for r in range(1, 6):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var c := origin + Vector2i(dx, dy)
				if map.layout.is_walkable(c):
					return map.cell_to_world(c)
	return pos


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


func _finish(code: int, reason: String) -> void:
	if run:
		var levels := PackedStringArray()
		for entry in run.floor_log:
			levels.append(str(entry.level))
		var classes := PackedStringArray()
		for p in PlayerRegistry.get_players():
			classes.append(String((p as PlayerCharacter).build.klass))
		print("[smoke] result=%s time=%.1fs floors=%d kills=%d deaths=%d damage_taken=%d bailouts_used=%d players=%d levels=%s casts=%d items=%d classes=%s show=%s" % [
			reason, run.elapsed, int(run.stats.floors), int(run.stats.kills), int(run.stats.deaths), int(run.stats.damage_taken),
			int(run.stats.bailouts_used), PlayerRegistry.count(), ",".join(levels), _casts, int(run.stats.items_found), ",".join(classes),
			",".join(_show.keys().map(func(k: String) -> String: return "%s:%d" % [k, _show[k]]))])
	else:
		print("[smoke] result=%s time=%.1fs kills=%d deaths=%d damage_taken=%d players=%d" % [reason,
			_stats.elapsed, _stats.kills, _stats.deaths, _stats.damage_taken, PlayerRegistry.count()])
	get_tree().quit(code)


func _is_arena() -> bool:
	return _options.has("arena")


func _is_lot() -> bool:
	return LotHub.pending and not _is_arena()


## A storyline beat as dialogue: opens the dialogue box, or queues the lines on the one already up.
func _on_story_dialogue(lines: Array, heading: String, goal: String) -> void:
	var open := get_tree().get_first_node_in_group("story_dialogue") as StoryDialogue
	if open:
		open.add_lines(lines)
		return
	var accent := org.accent if org else Broadcast.ORANGE
	add_child(StoryDialogue.new().setup(StoryBook.for_run(RunState.current), lines, heading, goal, accent))


func _is_automated() -> bool:
	return _options.has("bot") or _options.has("lazy-bot") or _options.has("smoke-test") \
		or _options.has("players") or _options.has("screenshot") or _options.has("scenario")


## Lamps light a spot (the start, the stairs, a room's centre) but their stand goes on a free floor cell
## next to it, back from the camera where possible, so a candelabra never stands on the contestant.
func _lamp_stand_position(cell: Vector2i) -> Vector2:
	for d: Vector2i in [Vector2i(-1, -1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
		var c := cell + d
		if map.layout.is_walkable(c) and c != plan.start_cell and c != plan.stairs_cell:
			return map.cell_to_world(c)
	return map.cell_to_world(cell)


func _fog_mode() -> VisionGrid.Mode:
	if _is_lot():
		return VisionGrid.Mode.OFF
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
	Settings.gameplay_live = not _is_automated()
	if _options.has("prompts"):
		Settings.override("prompts", _options["prompts"])
	if _options.has("dev-tools"):
		Settings.override("dev_tools", true)
	if _options.has("god"):
		DevTools.god_mode = true
