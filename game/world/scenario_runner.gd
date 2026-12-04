class_name ScenarioRunner
extends Node
## Scripted in-game checks (`--scenario=NAME`, run by `dev.gd -- scenario`). Unit tests cover pure
## logic and bots cover play, but neither presses menu buttons or forces rare runtime paths. These
## drive the real scene: every reachable menu button is pressed (the way a click would emit it), and
## the show systems (hype, finisher, patrons, boxes, ghouls) are pushed through their paths. Any
## script error fails the run (checked_run.gd); a failed expectation prints an ERROR and exits 1.
##
## Scenarios:
##   menus   Concierge (every tab and button, incl. opening every box tier), every pause page, level-up cards
##   show    hype to VIRAL + finisher, both patrons to their top tier, every box opened, ghouls raised
##           by an HR rep up to its cap, then one fired and replaced (the prune drops a dead ghoul)
##   title   title screen: race / org pickers, every Options tab and button, then New Season ->
##           the Casting Call class pick -> in play

## Buttons whose text contains one of these are never pressed (they leave the scene or quit).
const SKIP := ["Quit", "Exit", "New Season", "Continue", "Resume", "Leave", "Title"]
const MAX_PRESSES_PER_MENU := 160

## The title scenario starts from main once; main reloads after New Season and must not restart it.
static var title_started := false

var scenario := ""
var game: Node
var _failures: PackedStringArray = []
var _presses := 0


func setup(p_game: Node, p_scenario: String) -> ScenarioRunner:
	game = p_game
	scenario = p_scenario
	process_mode = Node.PROCESS_MODE_ALWAYS
	return self


func _ready() -> void:
	# Never touch the player's real controls or settings files.
	Keybinds.path = "user://scenario_keybinds.cfg"
	Settings.path = "user://scenario_settings.cfg"
	# ...nor the saved season (New Season deletes it) or the field notes.
	RunState.save_path = "user://scenario_run_save.json"
	RunState.delete_save()
	FieldNotes.active = FieldNotes.new()
	FieldNotes.active.persist = false
	_run.call_deferred()


func _run() -> void:
	await _frames(30)
	match scenario:
		"menus":
			await _menus()
		"show":
			await _show()
		"title":
			await _title()
		_:
			_fail("unknown scenario '%s'" % scenario)
	if _failures.is_empty():
		print("[scenario] %s result=pass presses=%d" % [scenario, _presses])
		get_tree().quit(0)
	else:
		print("[scenario] %s result=fail" % scenario)
		get_tree().quit(1)


# --- menus ---

func _menus() -> void:
	var pc := _player()
	var director := game.get("director") as RunDirector
	if pc == null or director == null:
		_fail("no player or director")
		return
	pc.gold = 99999
	for tier in LootBox.Tier.size():
		pc.boxes.append_array([tier, tier])
	director.open_shop(pc)
	await _frames(2)
	var shop := get_tree().get_first_node_in_group("fullscreen_menu") as ShopMenu
	_expect(shop != null, "the Concierge opens")
	if shop:
		for tab: String in ShopMenu.TABS:
			shop.show_tab(tab)
			await _frames(2)
			await _press_all(shop.get("_body") as Node, "shop " + tab)
		# A box press either opens the next box or skips the running reveal: keep pressing the real
		# Open buttons until the pile is gone (the original crash: the row freed itself mid-press).
		shop.show_tab("boxes")
		await _frames(2)
		var guard_boxes := 0
		while not pc.boxes.is_empty() and guard_boxes < 200:
			var open := _buttons(shop.get("_body") as Node).filter(func(b: Button) -> bool: return b.text.begins_with("Open:"))
			if open.is_empty():
				break
			(open[0] as Button).pressed.emit()
			_presses += 1
			guard_boxes += 1
			await _frames(2)
		_expect(pc.boxes.is_empty(), "every box opened from the Loot Boxes tab (left: %s)" % [pc.boxes])
		shop.close()
		await _frames(2)
	var hud := get_tree().get_first_node_in_group("hud") as Hud
	var pause := hud.get("_pause_menu") as PauseMenu if hud else null
	_expect(pause != null, "the pause menu exists")
	if pause:
		for page: String in ["inventory", "character", "show", "guide", "notebook", "controls", "settings"]:
			hud.open_pause_page(page)
			await _frames(2)
			if page == "show":
				var texts := (pause.get("_page_box") as Node).find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
				_expect(texts.has("Express Delivery") and texts.has("THE SETS"), "the Show page lists Velocorp's quest and its sets")
			await _press_all(pause.get("_page_box") as Node, "pause " + page)
			if pause.is_capturing():
				(pause.get("_controls") as ControlsPanel).cancel_capture()
		pause.resume()
		await _frames(2)
	while pc.build.picks == 0:
		pc.gain_xp(50)
	EventBus.level_up_requested.emit(pc)
	await _frames(2)
	var guard := 0
	while get_tree().get_first_node_in_group("card_pickers") != null and guard < 20:
		var picker := get_tree().get_first_node_in_group("card_pickers") as CardPicker
		_expect(not picker.cards.is_empty(), "the level-up picker has cards")
		if picker.cards.is_empty():
			break
		picker._choose(0)  # what a click / A / Enter on the first card does
		_presses += 1
		guard += 1
		await _frames(2)
	_expect(get_tree().get_first_node_in_group("card_pickers") == null, "the level-up picker closes after its picks")
	get_tree().paused = false


## Presses every enabled button under root once, re-scanning after each press (presses rebuild lists).
## `after` runs after each press (e.g. to cancel a key capture the press started).
func _press_all(root: Node, label: String, after: Callable = Callable()) -> void:
	if root == null:
		_fail("%s: no root" % label)
		return
	var i := 0
	var count := 0
	while count < MAX_PRESSES_PER_MENU and is_instance_valid(root):
		var buttons := _buttons(root)
		if i >= buttons.size():
			break
		var b := buttons[i]
		i += 1
		count += 1
		_presses += 1
		b.pressed.emit()
		await _frames(2)
		if after.is_valid():
			after.call()


func _buttons(root: Node) -> Array[Button]:
	var out: Array[Button] = []
	if root == null:
		return out
	for node in root.find_children("*", "Button", true, false):
		var b := node as Button
		if b.disabled or not b.is_visible_in_tree() or b.is_queued_for_deletion():
			continue
		var skip := false
		for s: String in SKIP:
			if b.text.contains(s):
				skip = true
		if not skip:
			out.append(b)
	return out


# --- show ---

func _show() -> void:
	var pc := _player()
	var director := game.get("director") as RunDirector
	if pc == null or director == null:
		_fail("no player or director")
		return
	var boxes_before := pc.boxes.size()
	while not pc.hype.is_full():
		pc.add_hype(&"boss_kill")
	_expect(pc.try_finisher(), "the finisher fires at full hype")
	_expect(not pc.hype.is_full(), "the finisher spends the hype")
	await _frames(60)
	for def: PatronDefinition in GameContent.patron_list():
		_expect(director.sign_patron(pc, def.id) == "", "signing %s" % def.id)
		var liked: StringName = def.likes.keys()[0]
		var guard := 0
		while def.tier_for(pc.favour) < def.tier_thresholds.size() and guard < 500:
			ShowTracker.apply_tag(pc, liked)
			guard += 1
		_expect(def.tier_for(pc.favour) == def.tier_thresholds.size(), "%s reaches the top tier" % def.id)
	_expect(pc.boxes.size() >= boxes_before + 6, "each patron tier pays a box (have %d)" % pc.boxes.size())
	for tier in LootBox.Tier.size():
		pc.boxes.append(tier)
	while not pc.boxes.is_empty():
		var tier := pc.boxes[0]
		var contents := director.open_box(pc, tier)
		_expect(not contents.is_empty(), "box tier %d opens" % tier)
		if contents.is_empty():
			break
	_stealth(pc, director)
	await _ghouls(pc)


## Gravemark: the floor is on its own set, an enemy that spots you raises the alarm, alarmed enemies
## don't shout on, and the HUD counter (floor_alerts) sees it all.
func _stealth(pc: PlayerCharacter, director: RunDirector) -> void:
	var world := game.get("world") as Node2D
	var map := game.get("map") as ArenaMap
	var biome := game.get("biome") as BiomeDefinition
	_expect(biome != null and biome.id == &"ossuary_set", "Gravemark opens on the Ossuary Set (got %s)" % (biome.id if biome else &"none"))
	_expect(StealthRules.alarm_radius > 0.0 and StealthRules.unseen_bonus > 0.0, "Gravemark's stealth rules are live")
	var def := biome.enemies[&"grunt"] as EnemyDefinition
	pc.health.set_max(100000, true)
	var here := pc.global_position
	var mate_spot := here + Vector2(-30, 0)
	for i in 16:
		var spot := here + Vector2.from_angle(TAU * i / 16.0) * 40.0
		if map.has_line_of_sight(spot + EnemyBase.EYE_HEIGHT, here + EnemyBase.EYE_HEIGHT, 0.0, EnemyBase.SIGHT_MASK):
			mate_spot = spot
			break
	var spotter := EnemyFactory.create(def, world, map, here)
	var mate := EnemyFactory.create(def, world, map, mate_spot)
	var far := EnemyFactory.create(def, world, map, here + Vector2(StealthRules.alarm_radius + 60.0, 0))
	for e: EnemyBase in [spotter, mate, far]:
		world.add_child(e)
	var alerts := director.floor_alerts
	spotter.alert()
	spotter.raise_alarm()
	_expect(spotter.target != null, "the spotter has a contestant to shout about")
	_expect(mate.is_aware(), "the alarm wakes a neighbour in sight")
	_expect(not far.is_aware(), "the alarm has a radius and doesn't chain")
	_expect(director.floor_alerts >= alerts + 2, "detections are counted for the Critics' Choice")
	for e: EnemyBase in [spotter, mate, far]:
		e.queue_free()


func _ghouls(pc: PlayerCharacter) -> void:
	var world := game.get("world") as Node2D
	var map := game.get("map") as ArenaMap
	var rep_def := load("res://data/enemies/hr_rep.tres") as EnemyDefinition
	var spot := pc.global_position + Vector2(40, 0)
	var rep := EnemyFactory.create(rep_def, world, map, spot) as Generator
	world.add_child(rep)
	var raised := [0]
	var ghouls: Array = []
	var count := func(g: Node, _t: StringName) -> void:
		raised[0] += 1
		ghouls.append(g)
	EventBus.ghoul_raised.connect(count)
	for i in Generator.MAX_GHOULS + 2:
		var corpse := Corpse.new()
		corpse.enemy_id = &"grunt"
		corpse.damage_type = [&"fire", &"physical"][i % 2]
		corpse.position = spot + Vector2.from_angle(TAU * i / 6.0) * 24.0
		SkillZone.ground_layer(world).add_child(corpse)
	rep.alert()
	# Keep the contestant standing so the ghouls stay alive and the cap check has a full list to prune.
	# Once the rep is at its cap, one ghoul is fired (dead, then freed): the prune must drop it and
	# the rep rehires a replacement (M4 crash: pruning a list holding a dead / freed ghoul).
	var fired := false
	for frame in 60 * 50:
		pc.health.set_max(100000, true)
		await get_tree().physics_frame
		if not fired and raised[0] >= Generator.MAX_GHOULS:
			fired = true
			var victim := ghouls[0] as EnemyBase
			victim.health.set_current(0)
			await get_tree().physics_frame
			victim.queue_free()
		if raised[0] > Generator.MAX_GHOULS:
			break
	EventBus.ghoul_raised.disconnect(count)
	_expect(fired, "the HR rep raises ghouls up to its cap (raised %d)" % raised[0])
	_expect(raised[0] > Generator.MAX_GHOULS, "a fired ghoul is pruned and replaced (raised %d)" % raised[0])


# --- title ---

func _title() -> void:
	var title := get_tree().current_scene as TitleScreen
	var guard := 0
	while title == null and guard < 120:
		await _frames(1)
		title = get_tree().current_scene as TitleScreen
		guard += 1
	_expect(title != null, "the title screen loads")
	if title == null:
		return
	for i in 4:
		title._cycle_org(1)
		title._cycle_race(1)
		await _frames(1)
	var cancel_capture := func() -> void:
		var controls := title.get("_options_panel") as ControlsPanel
		if controls and controls.is_capturing():
			controls.cancel_capture()
	await _press_all(title, "title", cancel_capture)
	var options := title.get("_options") as Control
	_expect(options != null, "Options opens from the title")
	if options:
		for tab: String in (title.get("_options_tabs") as Dictionary).keys():
			title._show_options_tab(tab)
			await _frames(2)
			await _press_all(options, "title options " + tab, cancel_capture)
		title._close_options()
		await _frames(2)
	var new_season := title.get("_new_button") as Button
	new_season.pressed.emit()
	_presses += 1
	if new_season.text.ends_with("sure?"):
		new_season.pressed.emit()
		_presses += 1
	# Scene change: wait for the game with a contestant on floor 1.
	guard = 0
	game = null
	while guard < 600:
		await _frames(1)
		guard += 1
		var scene := get_tree().current_scene
		if scene and scene.get("director") != null and PlayerRegistry.count() > 0:
			game = scene
			break
	_expect(game != null, "New Season starts a floor")
	if game == null:
		return
	await _frames(30)
	var pc := _player()
	var director := game.get("director") as RunDirector
	_expect(not pc.build.has_class(), "new contestants start unclassed")
	director._open_casting_call(pc)
	await _frames(2)
	var picker := get_tree().get_first_node_in_group("card_pickers") as CardPicker
	_expect(picker != null and picker.cards.size() == GameContent.selectable_classes().size(), "the Casting Call offers every class")
	if picker:
		picker._choose(0)
		await _frames(2)
	_expect(pc.build.has_class(), "the Casting Call pick sets a class")
	_expect(get_tree().get_first_node_in_group("card_pickers") == null, "the Casting Call closes after the pick")
	get_tree().paused = false


# --- helpers ---

func _player() -> PlayerCharacter:
	return PlayerRegistry.get_players()[0] as PlayerCharacter if PlayerRegistry.count() > 0 else null


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_fail(what)


func _fail(what: String) -> void:
	_failures.append(what)
	push_error("[scenario] %s: FAILED %s" % [scenario, what])
