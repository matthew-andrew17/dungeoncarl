class_name Announcer
extends Node
## Routes event-bus events to the two voices (GAME_DESIGN §6 "Voices"), with every line in data
## (BarkBook, data/barks/*.json):
## - the System AI: the dungeon's administrator. Sarcastic, insulting and bureaucratic; it runs the
##   game and doesn't care about the show. Its lines go out as announcer_line (HUD toasts); routine
##   chatter (ASIDES) goes out as announcer_aside, at most one per ASIDE_GAP seconds.
## - the season's show-runner (one voice per org): cares only about the show (ratings, hype, the
##   edit). Its lines go out as showrunner_line (the HUD's ON AIR banner).
## Achievements, bestiary and notebook are awarded by ProgressTracker.

const LOW_HP := 0.3
## System AI events that are colour, not information: rate-limited and dropped by a busy HUD.
const ASIDES: Array[String] = ["super_effective", "resisted", "alert", "trap", "secret", "ambush", "wave", "level", "panic", "ghoul",
	"ally", "leader_kill", "dark_floor", "patron_signed", "box_awarded"]
const ASIDE_GAP := 20.0
## Seconds into a floor before the storyline's beat is told on the ON AIR banner (automated runs).
const STORY_DELAY := 1.0
## Seconds into a floor before the beat's dialogue box opens (a person playing): at once, so the floor
## doesn't start, run for a moment and then stop (Dec 8 playtest).
const STORY_DIALOGUE_DELAY := 0.0

var book: BarkBook
## The season's storyline (StoryBook): told at each floor's intro, when its prop is found and at the boss.
var story: StoryBook
var _time := 0.0
var _last_aside := -INF


func _ready() -> void:
	var org_id := RunState.current.org_id if RunState.current else &""
	book = BarkBook.load_for(GameContent.org(org_id).id)
	story = StoryBook.for_run(RunState.current)
	EventBus.player_died.connect(func(_p: Node) -> void:
		_system("death")
		_showrunner("death"))
	EventBus.player_respawned.connect(func(p: Node) -> void:
		if (p as PlayerCharacter) and (p as PlayerCharacter).bailouts < 0:
			_system("respawn"))
	EventBus.bailout_used.connect(func(_p: Node) -> void: _system("bailout"))
	EventBus.player_leveled.connect(func(_p: Node, _level: int) -> void: _system("level"))
	EventBus.boss_phase_changed.connect(func(_b: Node, phase: int) -> void:
		if phase == 2:
			_system("boss_phase"))
	EventBus.boss_arena_sealed.connect(func(_b: Node) -> void: _system("arena_sealed"))
	EventBus.wave_started.connect(func(index: int, _total: int) -> void: _system("wave", {}, index - 1))
	EventBus.floor_started.connect(func(depth: int, biome_name: String, _seed: int) -> void:
		var vars := {"biome": biome_name, "depth": depth}
		_system("floor", vars)
		var resumed := RunState.current != null and str(RunState.current.checkpoint.get("spawn", "")) == "green_room"
		if story.has_chapter(depth) and not resumed:
			_story(story.floor_dialogue(depth), story.floor_beat(depth), STORY_DELAY,
				str(story.chapter(depth).get("title", "")), story.objective(depth), STORY_DIALOGUE_DELAY)
		else:
			_showrunner("floor", vars)
		if LightMap.current:
			get_tree().create_timer(4.0).timeout.connect(func() -> void:
				_system("dark_floor")
				_showrunner("dark_floor")))
	EventBus.damage_dealt.connect(_on_damage)
	EventBus.enemy_alerted.connect(func(_e: Node, _t: Node) -> void: _system("alert"))
	EventBus.trap_triggered.connect(func(_t: Node) -> void: _system("trap"))
	EventBus.secret_found.connect(func(_k: String, _p: Vector2) -> void: _system("secret"))
	EventBus.entity_died.connect(_on_died)
	EventBus.enemy_feared.connect(func(_e: Node) -> void:
		_system("panic")
		_showrunner("panic"))
	EventBus.ghoul_raised.connect(func(_g: Node, _t: StringName) -> void:
		_system("ghoul")
		_showrunner("ghoul"))
	EventBus.loot_box_awarded.connect(func(_p: Node, tier: int, _r: String) -> void:
		_system("box_awarded", {"box": LootBox.name_of(tier)}))
	EventBus.loot_box_opened.connect(func(_p: Node, _tier: int, _c: Dictionary) -> void: _showrunner("box_opened"))
	EventBus.patron_signed.connect(func(_p: Node, _id: StringName) -> void: _system("patron_signed"))
	EventBus.ally_summoned.connect(func(_o: Node, _a: Node) -> void: _system("ally"))
	EventBus.hype_tier_changed.connect(func(_p: Node, tier: int) -> void:
		if tier >= HypeMeter.TIER_NAMES.size() - 1:
			_showrunner("hype_viral"))
	EventBus.finisher_used.connect(func(_p: Node, _k: int) -> void: _showrunner("finisher"))
	EventBus.green_room_entered.connect(func(_p: Node) -> void: _showrunner("green_room"))
	EventBus.story_found.connect(func(_p: Node, _org: StringName, depth: int) -> void:
		if story.has_chapter(depth):
			_story(story.found_dialogue(depth), story.found_beat(depth), 0.6))


func _process(delta: float) -> void:
	_time += delta


func _on_damage(target: Node, result: DamageResult, source: Node) -> void:
	if result.is_ambush and source is PlayerCharacter:
		_system("ambush")
	elif source != null and target is EnemyBase:
		if result.effectiveness > 1.0:
			_system("super_effective", {"type": String(result.damage_type), "target": (target as EnemyBase).definition.display_name})
		elif result.effectiveness < 1.0:
			_system("resisted", {"type": String(result.damage_type), "target": (target as EnemyBase).definition.display_name})
	var pc := target as PlayerCharacter
	if pc and pc.is_alive() and float(pc.health.current) / float(pc.health.max_health) < LOW_HP:
		_showrunner("low_hp")


func _on_died(entity: Node, _killer: Node) -> void:
	var enemy := entity as EnemyBase
	if enemy == null:
		return
	if enemy.definition.behavior == &"boss":
		var run := RunState.current
		if story.finale != "" and run != null and run.is_final_floor():
			_story(story.finale_lines(), story.finale, 1.0, "Finale")
		elif run != null and not story.boss_dialogue(run.depth).is_empty():
			var lines := story.boss_dialogue(run.depth)
			var banner := str(lines[0].get("text", ""))
			for l in lines:
				if str(l.get("speaker", "")) == story.host:
					banner = str(l.get("text", ""))
					break
			_story(lines, banner, 1.0)
		else:
			_showrunner("boss_kill")
	elif enemy.is_leader:
		_system("leader_kill")
		_showrunner("leader_kill")


func _system(event: String, vars: Dictionary = {}, index: int = -1) -> void:
	var aside := event in ASIDES
	if aside and _time - _last_aside < ASIDE_GAP:
		return
	var text := book.line("system", event, _time, Rng.stream(&"announcer"), Settings.max_spice(), index, vars)
	if text == "":
		return
	if aside:
		_last_aside = _time
		EventBus.announcer_aside.emit(text)
	else:
		EventBus.announcer_line.emit(text)


func _showrunner(event: String, vars: Dictionary = {}) -> void:
	var text := book.line("showrunner", event, _time, Rng.stream(&"announcer"), Settings.max_spice(), -1, vars)
	if text != "":
		EventBus.showrunner_line.emit(text)


## A storyline beat: with a person playing (StoryDialogue.enabled) it stops the action as a dialogue
## (EventBus.story_dialogue); otherwise it goes on the ON AIR banner as one line (`banner`).
## `dialogue_delay` (if >= 0) replaces `delay` for the dialogue box.
func _story(lines: Array[Dictionary], banner: String, delay: float, heading: String = "", goal: String = "",
		dialogue_delay: float = -1.0) -> void:
	if not StoryDialogue.enabled:
		_tell([banner], delay)
		return
	if lines.is_empty():
		return
	var wait := dialogue_delay if dialogue_delay >= 0.0 else delay
	# Not process_always: the dialogue waits out the premiere splash and any other pause. Deferred by
	# a frame at least, so the floor (and a premiere splash) is built first.
	get_tree().create_timer(maxf(wait, 0.01), false).timeout.connect(func() -> void: EventBus.story_dialogue.emit(lines, heading, goal))


## Tells storyline beats on the ON AIR banner one after another, each held long enough to read.
func _tell(lines: Array, delay: float) -> void:
	var at := delay
	var title := story.title
	for text: String in lines:
		if text == "":
			continue
		var hold := StoryBook.read_time(text)
		# Not process_always: the lines wait out the premiere splash and any other pause.
		get_tree().create_timer(at, false).timeout.connect(func() -> void: EventBus.story_line.emit(text, title, hold))
		at += hold + 0.3
