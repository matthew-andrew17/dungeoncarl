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
##   dev     Options > Game: Dev tools on, Reset career (in memory), the launcher -> a season on floor 3
##           with class, level, gold and god mode -> every Dev Tools pause button -> Go to floor 4
##   lot     The Lot (M5): every booth's rows, buying an unlock / perk / drill / loadout, Stage Door ->
##           a season with the outfit applied -> a won season pays Residuals -> Retire -> back in The
##           Lot with the retiree standing there

## Buttons whose text contains one of these are never pressed (they leave the scene or quit).
const SKIP := ["Quit", "Exit", "New Season", "Continue", "Resume", "Leave", "Title", "The Lot", "Reset career",
	"Really wipe", "Launch season", "Go to floor"]
const MAX_PRESSES_PER_MENU := 160

## The title and lot scenarios start from main once, on the root; main reloads after New Season and
## must not restart them.
static var title_started := false
## show: the run the death screen's restart replaced. The runner is main's child and dies with the
## reload, so the next scene's runner checks the fresh run instead of replaying the scenario.
static var restart_from: RunState = null

var scenario := ""
var game: Node
var _failures: PackedStringArray = []
var _presses := 0
## Set when this runner hands off to the next scene's (the death restart); it neither passes nor quits.
var _handed_off := false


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
	# ...nor the career profile (automated runs already get an in-memory one; keep it, it may be a demo).
	if Profile.active == null or Profile.active.persist:
		Profile.active = Profile.automated()
	FieldNotes.active = Profile.active.notes
	_run.call_deferred()


func _run() -> void:
	await _frames(30)
	var note := ""
	if restart_from != null:
		await _after_restart()
		note = " (after restart)"
	else:
		await _scenario()
	if _handed_off:
		return
	if _failures.is_empty():
		print("[scenario] %s result=pass presses=%d%s" % [scenario, _presses, note])
		get_tree().quit(0)
	else:
		print("[scenario] %s result=fail%s" % [scenario, note])
		get_tree().quit(1)


func _scenario() -> void:
	match scenario:
		"menus":
			await _menus()
		"show":
			await _show()
		"title":
			await _title()
		"lot":
			await _lot()
		"dev":
			await _dev()
		_:
			_fail("unknown scenario '%s'" % scenario)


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
		var sizes := {}
		var panel := shop.get_child(1) as Control
		for tab: String in ShopMenu.tabs():
			shop.show_tab(tab)
			await _frames(2)
			sizes[panel.size] = tab
			await _press_all(shop.get("_body") as Node, "shop " + tab)
		_expect(sizes.size() == 1, "the Concierge window keeps one size on every tab (%s)" % [sizes])
		# Buying keeps focus on the row you bought from (a second bundle is one more press).
		shop.show_tab("services")
		await _frames(2)
		var rows := (shop.get("_rows") as Node).get_children().filter(func(n: Node) -> bool: return n is Button)
		if rows.size() > 2:
			var row_index := (rows[2] as Button).get_index()
			(rows[2] as Button).grab_focus()
			(rows[2] as Button).pressed.emit()
			await _frames(3)
			var focus := get_viewport().gui_get_focus_owner()
			_expect(focus != null and focus.get_index() == row_index, "after a purchase focus stays on that row")
		# Selling selects the next item in the bag, so you can keep going.
		shop.show_tab("sell")
		await _frames(2)
		var inv := (shop.get("_body") as Node).find_children("*", "InventoryPanel", true, false)
		if not inv.is_empty() and pc.build.bag.size() >= 2:
			var dolls := (inv[0] as Node).find_children("*", "PaperDoll", true, false)
			var boxes := _buttons(inv[0]).filter(func(b: Button) -> bool: return b.has_meta(&"sel") and b.get_meta(&"sel").kind == "equip")
			_expect(dolls.size() == 1 and boxes.size() == Item.SLOTS.size(), "the paper doll has a box per slot")
			for box: Button in boxes:
				_expect(box.get_parent() == dolls[0] and box.find_children("*", "ItemIcon", false, false).size() == 1, "slot boxes sit on the doll with a picture")
			var cells := _buttons(inv[0]).filter(func(b: Button) -> bool: return b.has_meta(&"sel") and b.get_meta(&"sel").kind == "bag")
			(cells[0] as Button).grab_focus()
			(cells[0] as Button).pressed.emit()
			await _frames(2)
			var sells := _buttons(inv[0]).filter(func(b: Button) -> bool: return b.text.begins_with("Sell"))
			var before := pc.build.bag.size()
			if not sells.is_empty():
				(sells[0] as Button).pressed.emit()
				await _frames(3)
				var focus := get_viewport().gui_get_focus_owner()
				_expect(pc.build.bag.size() == before - 1, "Sell sells")
				_expect(focus != null and focus.has_meta(&"sel") and focus.get_meta(&"sel").kind == "bag", "after a sale focus moves to the next bag item")
				# The shop body scrolls to follow focus with no visible bar: if the Sell panel overflows it, the
				# d-pad makes the doll and bag jump up and down (Steam Deck playtest).
				var sell_inv: Control = null
				for c in panel.find_children("*", "VBoxContainer", true, false):
					if c is InventoryPanel:
						sell_inv = c
				var body_scroll: ScrollContainer = null
				var up: Node = sell_inv.get_parent() if sell_inv else null
				while up and body_scroll == null:
					body_scroll = up as ScrollContainer
					up = up.get_parent()
				_expect(body_scroll != null and sell_inv.get_combined_minimum_size().y <= body_scroll.size.y,
					"the Sell panel fits the shop body (%s in %s)" % [sell_inv.get_combined_minimum_size().y if sell_inv else -1.0, body_scroll.size.y if body_scroll else -1.0])
				for btn in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_UP]:
					_pad_press(btn)
					await _frames(3)
					_expect(body_scroll == null or body_scroll.scroll_vertical == 0, "the d-pad doesn't scroll the Sell panel (pressed %d)" % btn)
				# Moving the mouse off an item onto its description swaps in the empty-state text; that
				# mustn't widen the window (playtest 2026-12-10).
				if sell_inv:
					var cell_btn: Button = null
					for c in sell_inv.find_children("*", "Button", true, false):
						if c.has_meta(&"sel") and c.get_meta(&"sel").kind == "bag":
							cell_btn = c
					if cell_btn:
						cell_btn.mouse_entered.emit()
						await _frames(2)
						var wide := sell_inv.get_combined_minimum_size().x
						cell_btn.mouse_exited.emit()
						sell_inv.set("_selected", {})
						sell_inv.call("_show_detail")
						await _frames(2)
						_expect(sell_inv.get_combined_minimum_size().x <= wide + 0.5,
							"the Sell panel keeps its width off an item (%.0f -> %.0f)" % [wide, sell_inv.get_combined_minimum_size().x])
		else:
			_expect(false, "the Sell tab has an inventory with at least two bag items (bag %d)" % pc.build.bag.size())
		# A box press either opens the next box or skips the running reveal: keep pressing the real
		# Open buttons until the pile is gone (the original crash: the row freed itself mid-press).
		shop.show_tab("boxes")
		await _frames(2)
		var guard_boxes := 0
		while not pc.boxes.is_empty() and guard_boxes < 200:
			var open := _buttons(shop.get("_body") as Node).filter(func(b: Button) -> bool: return b.text.begins_with("Open:"))
			if open.is_empty():
				break
			var reveal := shop.get("_reveal") as LootBoxReveal
			if reveal and not reveal.is_done():
				_expect(not reveal.can_skip(), "the press that opens a box can't skip its ceremony at once")
				reveal.skip()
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
			if page == "inventory":
				await _left_to_sidebar(pause)
			if page == "show":
				var texts := (pause.get("_page_box") as Node).find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
				_expect(texts.has("Express Delivery") and texts.has("THE SETS"), "the Show page lists Velocorp's quest and its sets")
				hud.open_pause_page("show_quests")
				await _frames(2)
				var quest_texts := (pause.get("_page_box") as Node).find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
				_expect(quest_texts.has("STORY ITEMS"), "the Show page's Quests tab lists the story items")
				hud.open_pause_page("show_cast")
				await _frames(2)
				var cast_box := pause.get("_page_box") as Node
				var cast_texts := cast_box.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
				_expect(cast_texts.has("THE CAST") and cast_texts.has("CHAD"), "the Show page's Cast tab lists the cast")
				_expect(cast_box.find_children("*", "CastPortrait", true, false).size() == StoryBook.for_run(RunState.current).cast.size(),
					"every cast member on the Cast tab has a portrait")
				_expect(pause.step_tab(1) and pause.get("_show_tab") == "overview", "RB wraps the Show page back to Overview")
				await _frames(2)
			if page == "guide" or page == "notebook":
				var tabs: Array = PauseMenu.GUIDE_TABS if page == "guide" else PauseMenu.NOTEBOOK_TABS
				for tab: Array in tabs:
					hud.open_pause_page("%s_%s" % [page, tab[0]])
					await _frames(2)
					var title := (pause.get("_page_head") as Node).find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
					_expect(title.has(">   " + str(tab[1])), "the %s header names the %s tab" % [page, tab[1]])
					await _press_all(pause.get("_page_head") as Node, "pause %s %s tabs" % [page, tab[0]])
					await _press_all(pause.get("_page_box") as Node, "pause %s %s" % [page, tab[0]])
			if page == "guide" or page == "notebook":
				# LB / RB: the last tab steps right onto the first (wraps) and back.
				var tabs: Array = PauseMenu.GUIDE_TABS if page == "guide" else PauseMenu.NOTEBOOK_TABS
				hud.open_pause_page("%s_%s" % [page, tabs[-1][0]])
				await _frames(2)
				_expect(pause.step_tab(1) and pause.get("_%s_tab" % page) == tabs[0][0], "RB wraps the %s to its first tab" % page)
				await _frames(2)
				_expect(pause.step_tab(-1) and pause.get("_%s_tab" % page) == tabs[-1][0], "LB steps the %s back" % page)
				await _frames(2)
			await _press_all(pause.get("_page_box") as Node, "pause " + page)
			if pause.is_capturing():
				(pause.get("_controls") as ControlsPanel).cancel_capture()
		pause.resume()
		await _frames(2)
	while pc.build.picks == 0:
		pc.gain_xp(50)
	# Steam Deck playtest: War Cry shows on the panel with its time left, like a status.
	var cry := GameContent.skill(&"war_cry")
	if cry != null:
		pc.apply_buff(cry, cry.params)
		var fx: Array[Dictionary] = pc.timed_effects()
		_expect(not fx.is_empty() and str(fx[0].name) == "WAR CRY" and float(fx[0].time) > 5.0,
			"War Cry is listed as a timed effect with its time left")
	pc.apply_status({"burn_dps": 0.1, "burn_time": 2.0})
	_expect(pc.timed_effects().any(func(e: Dictionary) -> bool: return e.name == "BURN"), "burning shows on the player too")
	# Steam Deck playtest: P1 is an ANY-device player, so a pad in use must give pad prompts.
	pc.build.rerolls_left = 1
	var was_pad: bool = pc.input.get("_using_gamepad")
	pc.input.set("_using_gamepad", true)
	EventBus.level_up_requested.emit(pc)
	await _frames(2)
	var first := get_tree().get_first_node_in_group("card_pickers") as CardPicker
	if first != null:
		_expect(str(first._extra_labels().get("reroll", "")).begins_with("[Y]"), "on a pad the reroll prompt names Y")
		_expect((first.get("_hint_label") as Label).text.contains("[A]"), "on a pad the picker hint names pad buttons")
	pc.input.set("_using_gamepad", was_pad)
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
	await _orientation()


## Contestant Orientation (off in automated runs): switched on, a fresh career's tip shows on the card
## once, is remembered, and the Rulebook lists it.
func _orientation() -> void:
	TipTracker.enabled = true
	TipTracker.persist = true  # the scenario's career is in memory anyway
	Settings.override("tips", true)
	Profile.active.reset_tips()
	EventBus.tip_moment.emit("casting_call")
	await _frames(2)
	var card := get_tree().get_first_node_in_group("tip_cards") as TipCard
	_expect(card != null and str(card.showing().get("id", "")) == "casting_call", "a new career's Casting Call tip shows on the card")
	_expect(Profile.active.tips_seen.has("casting_call"), "the profile remembers the tip")
	EventBus.tip_moment.emit("casting_call")
	await _frames(2)
	_expect(card != null and card.queued() == 0, "a tip already seen doesn't show again")
	var hud := get_tree().get_first_node_in_group("hud") as Hud
	hud.open_pause_page("notebook_rules")
	await _frames(2)
	var pause := hud.get("_pause_menu") as PauseMenu
	var texts := (pause.get("_page_box") as Node).find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	_expect(texts.has("Rule 3.3: The Casting Call"), "the Rulebook lists the tip once seen")
	pause.resume()
	TipTracker.enabled = false
	TipTracker.persist = false
	await _frames(2)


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


## Left from a control low on a page goes up to the open page's sidebar entry, not the sidebar row
## level with it.
func _left_to_sidebar(pause: PauseMenu) -> void:
	var side := pause.get("_side") as Control
	var own := (pause.get("_buttons") as Dictionary)[pause.get("_page")] as Button
	var low: Control = null
	var controls := (pause.get("_page_box") as Node).find_children("*", "Control", true, false)
	controls.reverse()
	for c: Control in controls:
		if c.focus_mode == Control.FOCUS_ALL and c.is_visible_in_tree():
			var left := c.find_valid_focus_neighbor(SIDE_LEFT)
			if left and side.is_ancestor_of(left) and left != own:
				low = c
				break
	_expect(low != null, "a control low on the page sits level with another sidebar row")
	if low == null:
		return
	low.grab_focus()
	await _frames(1)
	var ev := InputEventAction.new()
	ev.action = &"ui_left"
	ev.pressed = true
	Input.parse_input_event(ev)
	await _frames(2)
	var release := InputEventAction.new()
	release.action = &"ui_left"
	Input.parse_input_event(release)
	await _frames(1)
	_expect(get_viewport().gui_get_focus_owner() == own, "left out of the page lands on its own sidebar entry (got %s)" % get_viewport().gui_get_focus_owner())


# --- show ---

func _show() -> void:
	var pc := _player()
	var director := game.get("director") as RunDirector
	if pc == null or director == null:
		_fail("no player or director")
		return
	await _story(pc, director)
	var boxes_before := pc.boxes.size()
	while not pc.hype.is_full():
		pc.add_hype(&"boss_kill")
	# Floor 1 is the pilot: a full meter holds, but no finisher until floor 2.
	_expect(director.run.depth == 1 and pc.finisher_locked(), "finishers are locked on a season's first floor")
	_expect(not pc.try_finisher() and pc.hype.is_full(), "a locked finisher keeps the full meter")
	director.run.depth = HypeMeter.FINISHER_FLOOR
	_expect(not pc.finisher_locked(), "finishers air from floor %d" % HypeMeter.FINISHER_FLOOR)
	_expect(not pc.try_finisher() and pc.hype.is_full(), "without a sponsor contract there is no finisher, and the meter stays full")
	_expect(game.find_children("*", "Finisher", true, false).is_empty(), "nothing plays without a sponsor")
	var first: PatronDefinition = GameContent.patron_list()[0]
	_expect(director.sign_patron(pc, first.id) == "", "signing %s" % first.id)
	var tries := 0
	while first.tier_for(pc.favour) < first.finisher_tier and tries < 500:
		ShowTracker.apply_tag(pc, first.likes.keys()[0])
		tries += 1
	# Playtest 2026-12-08: the finisher stuns what's near and the contestant can't be hurt during it.
	var bystander: EnemyBase = null
	for node in get_tree().get_nodes_in_group("enemies"):
		var e := node as EnemyBase
		if e and e.is_alive() and e.definition.behavior != &"boss":
			bystander = e
			break
	if bystander:
		bystander.global_position = pc.global_position + Vector2(40, 0)
	_expect(pc.try_finisher(), "the finisher fires at full hype under a contract")
	if bystander:
		_expect(bystander.is_slowed() and not bystander.is_stunned()
			and bystander.status_time(&"slow") >= first.finisher_stun - 0.01,
			"the finisher slows (not freezes) an enemy within reach")
	_expect(not pc.hype.is_full() or first.finisher_refund > 0.0, "the finisher spends the hype")
	var moves := game.find_children("*", "Finisher", true, false)
	_expect(moves.size() == 1 and (moves[0] as Finisher).kind == first.finisher_kind, "%s's own finisher plays" % first.id)
	await _frames(2)
	_expect(pc.health.shielded, "the contestant is shielded while performing")
	# A one-line bot holds "right" for a few frames.
	var walker := GDScript.new()
	walker.source_code = "extends BotBrain\nfunc think(_me: Node2D, _delta: float, out: Dictionary) -> void:\n\tout.move = Vector2.RIGHT\n"
	walker.reload()
	var was_source := pc.input.source
	var was_bot := pc.input.bot
	pc.input.source = PlayerInput.Source.BOT
	pc.input.bot = walker.new()
	var start := pc.global_position
	await _frames(12)
	pc.input.source = was_source
	pc.input.bot = was_bot
	_expect(pc._finisher_lock > 0.0 and pc.global_position.distance_to(start) > 4.0,
		"the contestant can move while performing")
	for i in 600:
		if pc._finisher_lock <= 0.0:
			break
		await _frames(1)
	_expect(pc.health.shielded and not game.find_children("*", "Finisher", true, false).is_empty(),
		"still shielded after the lock, while the move plays")
	for kind: StringName in Finisher.KINDS:
		var spec := DamageSpec.new(30.0, 100.0)
		var counts: Array[int] = []
		for tier in Finisher.MAX_TIER + 1:
			var plan := Finisher.new().setup(kind, Vector2.ZERO, 120.0, spec, [Vector2(30, 0)] as Array[Vector2], 1, tier)
			var total := 0.0
			for h: Dictionary in plan.hits():
				total += float(h.mult)
				_expect(float(h.t) < Finisher.duration_of(kind) and Vector2(h.pos).length() <= 120.0, "%s tier %d hits land in time and reach" % [kind, tier])
			_expect(total >= 0.9, "%s tier %d deals about a full finisher (%.2f)" % [kind, tier, total])
			counts.append(plan.hits().size())
			plan.free()
		if kind in [&"flambe", &"viral"]:
			_expect(counts[Finisher.MAX_TIER] > counts[0], "%s grows with the sponsorship tier %s" % [kind, counts])
	# Hit-stop runs on the wall clock, and uncapped headless frames can outrun it: wait on the
	# finisher itself (up to ten seconds of frames) rather than a fixed frame count.
	for i in 600:
		await _frames(1)
		if i >= 90 and game.find_children("*", "Finisher", true, false).is_empty() and not pc.health.shielded:
			break
	_expect(game.find_children("*", "Finisher", true, false).is_empty() and not pc.health.shielded, "the finisher ends and the shield drops")
	_expect(is_equal_approx(GameFeel.slow_motion, 1.0), "the finisher's slow-motion intro ends")
	for def: PatronDefinition in GameContent.patron_list():
		_expect(pc.patron == def.id or director.sign_patron(pc, def.id) == "", "signing %s" % def.id)
		var liked: StringName = def.likes.keys()[0]
		var guard := 0
		while def.tier_for(pc.favour) < def.tier_thresholds.size() and guard < 500:
			ShowTracker.apply_tag(pc, liked)
			guard += 1
		_expect(def.tier_for(pc.favour) == def.tier_thresholds.size(), "%s reaches the top tier" % def.id)
		_expect(pc.finisher_contract() == def, "%s's finisher contract is live" % def.id)
	# With a live contract the last sponsor's own finisher plays, billed by them, in their damage type.
	var wait := 0
	while pc.finisher_window > 0.0 and wait < 60:
		await _frames(10)
		wait += 1
	while not pc.hype.is_full():
		pc.add_hype(&"boss_kill")
	var contract := pc.finisher_contract()
	_expect(pc.try_finisher(), "the contracted finisher fires")
	var signed_moves := game.find_children("*", "Finisher", true, false)
	_expect(signed_moves.size() == 1 and (signed_moves[0] as Finisher).kind == contract.finisher_kind
		and (signed_moves[0] as Finisher).billing == contract.finisher_billing, "the sponsor's own finisher plays under contract")
	if contract.finisher_refund > 0.0:
		_expect(pc.hype.value >= HypeMeter.MAX * contract.finisher_refund - 0.01, "the contract hands back hype")
	await _frames(90)
	_expect(pc.boxes.size() >= boxes_before + 6, "each patron tier pays a box (have %d)" % pc.boxes.size())
	for tier in LootBox.Tier.size():
		pc.boxes.append(tier)
	while not pc.boxes.is_empty():
		var tier := pc.boxes[0]
		var contents := director.open_box(pc, tier)
		_expect(not contents.is_empty(), "box tier %d opens" % tier)
		if contents.is_empty():
			break
	await _story_npc()
	await _stealth(pc, director)
	await _ghouls(pc)
	await _attack_styles(pc)
	await _death_restart(director)


## Steam Deck playtest: the death screen restarts the run on the same show (pad Y, R or its button).
func _death_restart(director: RunDirector) -> void:
	var old_run := director.run
	var org := old_run.org_id
	director.end_run(false)
	await _frames(5)
	var summary := get_tree().get_first_node_in_group("run_summary") as RunSummary
	_expect(summary != null and not summary.victory, "dying opens the summary")
	if summary == null:
		return
	_expect(summary.find_child("Action_restart", true, false) is Button, "the death screen has a RESTART RUN button")
	var wait := 0
	while summary._age < 0.7 and wait < 600:
		await _frames(1)
		wait += 1
	if not _failures.is_empty():
		return
	restart_from = old_run
	_handed_off = true
	_pad_press(JOY_BUTTON_Y)


func _after_restart() -> void:
	var fresh := RunState.current
	var old := restart_from
	restart_from = null
	_expect(fresh != null and fresh != old and fresh.depth == 1 and fresh.org_id == old.org_id, "pad Y on the death screen starts a new season on the same show")
	_expect(not get_tree().paused and _player() != null and get_tree().get_first_node_in_group("run_summary") == null, "the restarted run is live")


## The season storyline: the floor has its story prop; picking it up pays hype, files the chapter in the
## Notebook, remembers it in the checkpoint and puts the show-runner's beat on air.
func _story(pc: PlayerCharacter, director: RunDirector) -> void:
	var story_book := StoryBook.for_run(director.run)
	var premiere := SeasonPremiere.new().setup(director.org, story_book)
	game.add_child(premiere)
	await _frames(45)
	_expect(get_tree().paused, "the season premiere pauses the show")
	premiere.close()
	await _frames(2)
	_expect(not get_tree().paused and not is_instance_valid(premiere), "rolling camera closes the premiere and unpauses")
	var props := get_tree().get_nodes_in_group("story_props")
	_expect(props.size() == 1, "the floor has one story prop (got %d)" % props.size())
	if props.is_empty():
		return
	var prop := props[0] as StoryProp
	var depth := prop.depth
	var story := StoryBook.for_run(director.run)
	var beats: Array[String] = []
	var on_beat := func(text: String, _title: String, _s: float) -> void: beats.append(text)
	EventBus.story_line.connect(on_beat)
	var hype_before := pc.hype.value
	var boxes_before := pc.boxes.size()
	var home := pc.global_position
	pc.global_position = prop.global_position
	await _frames(10)
	pc.global_position = home
	_expect(not is_instance_valid(prop) or prop.is_queued_for_deletion() or prop.modulate.a < 1.0, "walking over the story prop picks it up")
	_expect(pc.hype.value > hype_before, "the story prop pays hype")
	_expect(FieldNotes.active == null or FieldNotes.active.discoveries.has(story.entry_id(depth)), "the chapter is filed in the Notebook")
	_expect((director.run.checkpoint.broken as Array).has(FloorBuilder.STORY_KEY), "the checkpoint remembers the prop is taken")
	_expect(director.run.story_found.has(depth), "the run logs the story item for the Quests tab")
	_expect(director.org.story_box < 0 or pc.boxes.size() == boxes_before + 1, "the story lead pays a loot box")
	_expect(not get_tree().get_nodes_in_group("story_documents").is_empty(), "the story item's document is held up on screen")
	var tips := get_tree().get_first_node_in_group("tip_cards") as TipCard
	if tips:
		tips.show_tip({"id": "scenario_story_tip", "event": "first_kill", "voice": "system", "title": "Rule 0", "text": "Read the document."})
		await _frames(3)
		_expect(not tips.on_screen() and str(tips.showing().get("id", "")) == "scenario_story_tip",
			"a rules update waits, hidden, while the story document is up")
	await _frames(90)
	EventBus.story_line.disconnect(on_beat)
	_expect(beats.has(story.found_beat(depth)), "the show-runner reacts on air (got %s)" % [beats])
	# With a person playing, the beat stops the action as a dialogue box instead.
	EventBus.story_dialogue.emit(story.floor_dialogue(depth), "Episode", story.objective(depth))
	await _frames(2)
	var box := get_tree().get_first_node_in_group("story_dialogue") as StoryDialogue
	_expect(box != null and get_tree().paused, "a story dialogue pops up and pauses the action")
	if box == null:
		return
	_expect(box.lines.size() == story.floor_dialogue(depth).size() and not box.current_speaker().is_empty(),
		"the dialogue box shows who is speaking")
	_expect(not box.find_children("*", "CastPortrait", true, false).is_empty(), "the speaker's portrait pops up")
	EventBus.story_dialogue.emit(story.found_dialogue(depth), "", "")
	await _frames(30)
	_expect(get_tree().get_nodes_in_group("story_dialogue").size() == 1, "a second beat queues on the open box")
	var total := box.lines.size()
	box.advance()
	await _frames(1)
	_expect(not box.is_typing() and box.index == 0, "the first press finishes typing the line")
	var held := false
	var item_title := str(story.found_item(depth).get("title", ""))
	for i in total * 2 + 2:
		await _frames(15)
		if is_instance_valid(box) and not box.is_queued_for_deletion():
			held = held or (item_title != "" and box.item_title() == item_title)
			box.advance()
	await _frames(3)
	_expect(item_title == "" or held, "the found item is held up inside the dialogue while it's discussed")
	_expect(not is_instance_valid(box) and not get_tree().paused, "after the last line the dialogue closes and play resumes")



## Hollowmere floor 1: the intern stands near the start; Interact reads his lines over his head in an
## automated run, and plays them in the dialogue box with a person watching.
func _story_npc() -> void:
	var npcs := get_tree().get_nodes_in_group("story_npcs")
	_expect(npcs.size() == 1, "Hollowmere floor 1 has one story character (got %d)" % npcs.size())
	if npcs.is_empty():
		return
	var npc := npcs[0] as StoryNpc
	_expect(npc.label == "The Intern", "the story character is the intern (got %s)" % npc.label)
	var was := StoryDialogue.enabled
	StoryDialogue.enabled = false
	npc.talk()
	await _frames(2)
	_expect(npc.talked and npc._prompt.text.contains(str(npc.lines[0].text)), "unwatched, his first line goes over his head")
	StoryDialogue.enabled = true
	npc.talk()
	await _frames(2)
	var box := get_tree().get_first_node_in_group("story_dialogue") as StoryDialogue
	_expect(box != null and box.lines.size() == npc.lines.size() and box.current_speaker().get("name", "") == "The Intern",
		"watched, talking to him opens the dialogue box with the Intern speaking")
	if box:
		box.close()
	StoryDialogue.enabled = was
	await _frames(2)

## Gravemark: the floor is on its own set, an enemy that spots you raises the alarm, alarmed enemies
## don't shout on; ambush hits count toward the Critics' Choice and unalerted residents toward Clean Exit.
func _stealth(pc: PlayerCharacter, director: RunDirector) -> void:
	var world := game.get("world") as Node2D
	var map := game.get("map") as ArenaMap
	var biome := game.get("biome") as BiomeDefinition
	_expect(biome != null and biome.id == &"hollowmere_manor", "Gravemark opens in Hollowmere Manor (got %s)" % (biome.id if biome else &"none"))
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
	# Throw Rock: the clack sends a resident to look, without it noticing anyone.
	var rock_spot := here + Vector2(24, 0)
	var curious := EnemyFactory.create(def, world, map, mate_spot)
	world.add_child(curious)
	_expect(LobbedProjectile.lure_enemies(get_tree(), rock_spot, 120.0) >= 1, "a thrown rock lures someone")
	_expect(curious.target == null and curious.get("_last_seen") == rock_spot, "the lured resident searches the spot, unalerted")
	curious.queue_free()
	await _frames(1)
	var spotter := EnemyFactory.create(def, world, map, here)
	var mate := EnemyFactory.create(def, world, map, mate_spot)
	var far := EnemyFactory.create(def, world, map, here + Vector2(StealthRules.alarm_radius + 60.0, 0))
	for e: EnemyBase in [spotter, mate, far]:
		world.add_child(e)
	var alerts := director.floor_alerts
	spotter.alert()
	spotter.raise_alarm()
	_expect(spotter.target != null, "the spotter has a contestant to shout about")
	# Inside AMBUSH_GRACE of the "!" the enemy still reads unaware, so the wake-up blow ambushes.
	_expect(not mate.is_aware(), "a neighbour fresh from the alarm reads unaware: hits inside AMBUSH_GRACE ambush")
	_expect(not far.is_aware(), "the alarm has a radius and doesn't chain")
	_expect(director.floor_alerts >= alerts + 2, "detections are counted")
	var unalerted := director.unalerted_enemies()
	_expect(far in unalerted and not (spotter in unalerted) and not (mate in unalerted), "Clean Exit counts only residents that never noticed anyone")
	_expect(director.clean_exit_xp() > 0, "and pays XP for leaving them be")
	var ambushes := director.floor_ambushes
	var hit := DamageResult.new()
	hit.is_ambush = true
	EventBus.damage_dealt.emit(far, hit, pc)
	_expect(director.floor_ambushes == ambushes + 1, "ambush hits are counted for the Critics' Choice")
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
		if is_instance_valid(rep):
			rep.health.set_max(100000, true)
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


## Fourth M4 playtest: every mob's attack style and every boss move runs live (telegraph, attack,
## recover) and the styles that aim down a lane or at an area tell the bots where.
func _attack_styles(pc: PlayerCharacter) -> void:
	var world := game.get("world") as Node2D
	var map := game.get("map") as ArenaMap
	for file in DirAccess.get_files_at("res://data/enemies"):
		var def := load("res://data/enemies/" + file) as EnemyDefinition
		# Ghouls (the rehired) only exist as somebody's hires; their lunge is the grunt's.
		if def == null or not def.behavior in [&"grunt", &"spitter", &"boss"] or def.family == &"rehired":
			continue
		var spot := Vector2.ZERO
		for gap: float in ([24.0] if def.behavior == &"grunt" else [70.0, 50.0, 36.0]):
			for i in 16:
				var c := pc.global_position + Vector2.from_angle(TAU * i / 16.0) * gap
				if spot == Vector2.ZERO and map.layout.is_walkable(map.world_to_cell(c)) and map.has_line_of_sight(c, pc.global_position, 0.0):
					spot = c
		if spot == Vector2.ZERO:
			_fail("no room to test %s" % def.id)
			continue
		# Leftovers from earlier steps crowd the player and body-block melee styles.
		for other in get_tree().get_nodes_in_group("enemies"):
			other.queue_free()
		await get_tree().physics_frame
		var enemy := EnemyFactory.create(def, world, map, spot)
		enemy.always_aggro = true
		world.add_child(enemy)
		enemy.alert()
		var moves: Array = [null]
		if enemy is Boss:
			moves = def.boss_moves.map(func(m: StringName) -> int: return Boss.MOVE_IDS.find_key(m))
			moves.append(Boss.Move.SWIPE)
		for move: Variant in moves:
			if enemy is Boss:
				var boss := enemy as Boss
				boss.set("_move", move)
				boss.set("_charge_dir", (pc.global_position - boss.global_position).normalized())
				boss.call("_set_ai", EnemyBase.AI.TELEGRAPH)
			var attacked := false
			var zone := false
			for frame in 60 * 6:
				pc.health.set_max(100000, true)
				await get_tree().physics_frame
				if not is_instance_valid(enemy):
					break
				if enemy.ai == EnemyBase.AI.TELEGRAPH and not enemy.danger_zone().is_empty():
					zone = true
				if enemy.ai == EnemyBase.AI.ATTACK:
					attacked = true
				if attacked and enemy.ai == EnemyBase.AI.RECOVER:
					break
			var label := "%s %s" % [def.id, Boss.MOVE_IDS[move] if move != null else def.style()]
			var state := "gone" if not is_instance_valid(enemy) else "ai=%s hp=%d dist=%.0f" % [EnemyBase.AI.find_key(enemy.ai), enemy.health.current, enemy.global_position.distance_to(pc.global_position)]
			_expect(attacked, "%s attacks (%s)" % [label, state])
			if move != null or def.style() != &"lob" and def.style() != &"puddle":
				_expect(zone, "%s marks its danger zone for the bots" % label)
		if is_instance_valid(enemy):
			enemy.queue_free()
		await get_tree().physics_frame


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
	# Playtest 2026-12-10: hovering a row (which focuses it) hid its text, cyan on the cyan focus box.
	for b: Button in title.get("_buttons"):
		var box := b.get_theme_stylebox("hover") as StyleBoxFlat
		var ink := b.get_theme_color("font_hover_color")
		_expect(box == null or absf(box.bg_color.get_luminance() - ink.get_luminance()) > 0.3 or box.bg_color.a < 0.5,
			"hovered title row '%s' stays readable" % b.text)
	for i in 4:
		title._cycle_org(1)
		title._cycle_race(1)
		await _frames(1)
	# Airing: a won season opens its reruns; the career defaults to the hardest, and the picker steps back.
	var series_before: Dictionary = Profile.active.series.duplicate(true)
	Profile.active.series["velocorp"] = {"played": 1, "victories": 1, "best_floor": 5}
	RunState.chosen_org = &"velocorp"
	title._refresh_org()
	var airing := title.get("_season_button") as Button
	_expect(airing.text.contains("Season 1  Rerun 1"), "a won season defaults to Rerun 1 (%s)" % airing.text)
	_expect(TitleScreen.chosen_airing(&"velocorp") == [1, 1], "the next season airs Rerun 1")
	title._cycle_season(1)
	_expect(not airing.text.contains("Rerun") and RunState.chosen_rerun == 0, "the Airing picker steps to the first airing")
	Profile.active.series = series_before
	title._refresh_org()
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
	var pc := _player()
	_expect(not pc.build.has_class(), "new contestants start unclassed")
	var picker: CardPicker = null
	for i in 240:
		picker = get_tree().get_first_node_in_group("card_pickers") as CardPicker
		if picker != null:
			break
		await _frames(1)
	_expect(picker != null, "the Casting Call opens by itself on floor 1")
	_expect(picker != null and picker.cards.size() == GameContent.selectable_classes().size(), "the Casting Call offers every class")
	if picker:
		picker._choose(0)
		await _frames(2)
	_expect(pc.build.has_class(), "the Casting Call pick sets a class")
	_expect(get_tree().get_first_node_in_group("card_pickers") == null, "the Casting Call closes after the pick")
	get_tree().paused = false


# --- dev ---

func _dev() -> void:
	var title := await _wait_title(0)
	if title == null:
		return
	Settings.set_value("dev_tools", false)
	title._options_tab = "game"
	title._open_options()
	await _frames(2)
	var panel := (title.get("_options_pages") as Dictionary).get("game") as GameOptionsPanel
	_expect(panel != null, "Options has a Game tab")
	if panel == null:
		return
	_press_text(panel, "Off")
	await _frames(2)
	_expect(DevTools.enabled(), "the Dev tools toggle turns them on")
	_expect(_find_button(panel, "Launch season") != null, "Dev tools show the season launcher")
	var show_prev := (panel.get("_buttons") as Dictionary).get("org-1") as Button
	var show_next := (panel.get("_buttons") as Dictionary).get("org1") as Button
	_expect(show_prev != null and show_next != null
		and show_prev.get_node_or_null(show_prev.focus_neighbor_right) == show_next
		and show_next.get_node_or_null(show_next.focus_neighbor_left) == show_prev,
		"right / left on the Show row move between its < and > (not to the row below)")
	Profile.active.residuals = 500
	var title_id := title.get_instance_id()
	_press_text(panel, "Reset career")
	await _frames(2)
	_expect(Profile.active.residuals == 500, "one press only arms the career reset")
	_press_text(panel, "Really wipe")
	await _frames(2)
	_expect(Profile.active.residuals == 0 and not Profile.active.grandfathered, "the second press resets the career")
	title = await _wait_title(title_id)
	if title == null:
		return
	_expect(title._options and title._options.visible and title._options_tab == "game", "the title comes back on Options > Game")
	panel = (title.get("_options_pages") as Dictionary).get("game") as GameOptionsPanel
	var klass: ClassDefinition = GameContent.selectable_classes()[0]
	GameOptionsPanel.cfg = {"org": "gravemark", "race": "goblin", "class": String(klass.id), "depth": 3, "level": 6,
		"gold": 777, "items": 2, "ranks": 2, "ammo": 5, "bailouts": 2, "god": true}
	await _frames(1)
	panel._build()
	_press_text(panel, "Launch season")
	var guard := 0
	game = null
	while guard < 600:
		await _frames(1)
		guard += 1
		var scene := get_tree().current_scene
		if scene and scene.get("director") != null and PlayerRegistry.count() > 0:
			game = scene
			break
	_expect(game != null, "Launch season starts a floor")
	if game == null:
		return
	await _frames(10)
	var pc := _player()
	var run := RunState.current
	_expect(run.depth == 3 and run.org_id == &"gravemark", "the launch starts Gravemark floor 3 (got %s floor %d)" % [run.org_id, run.depth])
	_expect(pc.build.klass == klass.id, "the launch sets the class")
	_expect(pc.experience.level == 6 and pc.build.picks > 0, "the launch reaches level 6 with picks banked (level %d)" % pc.experience.level)
	_expect(pc.gold >= 777 and pc.bailouts >= 2, "the launch adds gold and bailouts")
	_expect(DevTools.launch.is_empty(), "the launch is used up once the party spawns")
	var hit := DamageResult.new()
	hit.amount = 50
	_expect(DevTools.god_mode and not pc.health.apply_damage(hit), "god mode: the contestant ignores damage")
	var hud := get_tree().get_first_node_in_group("hud") as Hud
	var pause := hud.get("_pause_menu") as PauseMenu
	hud.open_pause_page("dev")
	await _frames(2)
	var gold := pc.gold
	await _press_all(pause.get("_page_box") as Node, "pause dev")
	_expect(pc.experience.level >= 7 and pc.gold >= gold + 500, "+1 level and +$500 work")
	var go := _find_button(pause.get("_page_box") as Node, "Go to floor")
	_expect(go != null, "the Dev Tools page has Go to floor")
	if go:
		var level := pc.experience.level
		go.pressed.emit()
		guard = 0
		while guard < 600:
			await _frames(1)
			guard += 1
			var scene := get_tree().current_scene
			if scene != game and scene and scene.get("director") != null and PlayerRegistry.count() > 0:
				break
		await _frames(10)
		_expect(RunState.current.depth == 4, "Go to floor jumps to floor 4 (on %d)" % RunState.current.depth)
		_expect(_player() != null and _player().experience.level == level, "the jump keeps the contestant")
	DevTools.god_mode = false
	Settings.set_value("dev_tools", false)
	get_tree().paused = false


## The current title screen once it's loaded (and isn't the old one, when the title rebuilds itself).
func _wait_title(old_id: int) -> TitleScreen:
	var guard := 0
	while guard < 120:
		var title := get_tree().current_scene as TitleScreen
		if title and title.get_instance_id() != old_id and title.is_node_ready():
			await _frames(2)
			return title
		await _frames(1)
		guard += 1
	_fail("the title screen loads")
	return null


func _find_button(root: Node, text: String) -> Button:
	for node in root.find_children("*", "Button", true, false):
		var b := node as Button
		if b.text.contains(text) and b.is_visible_in_tree() and not b.is_queued_for_deletion():
			return b
	return null


func _press_text(root: Node, text: String) -> void:
	var b := _find_button(root, text)
	_expect(b != null, "a '%s' button" % text)
	if b:
		_presses += 1
		b.pressed.emit()


# --- lot ---

func _lot() -> void:
	var hub := get_tree().get_first_node_in_group("lot_hub") as LotHub
	_expect(hub != null, "--lot builds The Lot")
	if hub == null:
		return
	_expect(game.get("director") == null and RunState.current == null, "The Lot has no run")
	var p := Profile.active
	p.grandfathered = false
	p.residuals = 2000
	p.series["velocorp"] = {"played": 3, "victories": 0, "best_floor": 4}
	_expect(not p.is_available(&"race", &"goblin"), "goblins start locked on a fresh career")
	# Retirees open their class's Guild Hall (in the dungeon) and look for work in The Lot.
	for klass: StringName in [&"fighter", &"hunter", &"pyromancer"]:
		var build := CharacterBuild.new()
		build.set_class(klass)
		build.take(LootRoller.make_basic(GameContent.item_bases().values()[0], 3))
		p.retire({"build": build.to_dict()}, GameContent.org(&"velocorp"), 0, "Test %s" % klass, 7)
	_expect(p.guild_tier(&"fighter") == 2 and p.guild_tier(&"hunter") == 2 and p.facility_tier(&"merch_store") == 0 \
		and p.looking_for_work().size() == 3, "retirees open their Guild Halls and start out looking for work")
	# Unstaffed, Accounts Payable is a temp desk: species and classes only.
	var temp_desk := hub.open_booth("accounts")
	await _frames(3)
	_expect(temp_desk != null and temp_desk.press_row("Signing Bonus") and not p.has_perk(&"signing_bonus"),
		"the temp desk won't sell perks")
	if temp_desk:
		temp_desk.close()
		await _frames(2)
	# Staffing: each Help Wanted sign hires a retiree, which opens the facility at their stars.
	for hire: Array in [["help_accounts", "Hire Test pyromancer"], ["help_merch", "Hire Test hunter"], ["help_craft", "Hire Test fighter"]]:
		var help := hub.open_booth(hire[0])
		await _frames(3)
		_expect(help != null and help.press_row(hire[1]), "the %s sign hires a retiree" % hire[0])
		await _frames(2)
		if help:
			help.close()
			await _frames(2)
	_expect(p.facility_tier(&"merch_store") == 2 and p.facility_tier(&"craft_services") == 2 and p.facility_tier(&"accounts_payable") == 2 \
		and p.looking_for_work().is_empty(), "hired retirees open Accounts Payable, the Merch Store and Craft Services at their stars")
	# The hires walk over to their posts (round the walls) and stay there.
	var walkers: Array = []
	for node in get_tree().get_nodes_in_group("lot_retirees"):
		walkers.append(node)
	_expect(walkers.size() == 3 and walkers.all(func(r: LotRetiree) -> bool: return r.is_commuting() or r.post != &""), "hired retirees set off for their posts")
	var walk_guard := 0
	while walk_guard < 1500 and walkers.any(func(r: LotRetiree) -> bool: return r.is_commuting()):
		await _frames(1)
		walk_guard += 1
	for r: LotRetiree in walkers:
		var k := p.retirees_at(r.post).find(r.data)
		var post_at := hub.map.cell_to_world(LotLayout.staff_cell(r.post, k))
		_expect(r.post != &"" and r.global_position.distance_to(post_at) < 12.0, "%s reached the %s" % [r.data.get("name", "?"), r.post])
	# The Tavern (CAMPAIGN.md C0): closed until a barman is hired, then one dish a season.
	var bar_build := CharacterBuild.new()
	bar_build.set_class(&"fighter")
	p.retire({"build": bar_build.to_dict()}, GameContent.org(&"velocorp"), 0, "Test barman", 6)
	hub._refresh_banner()
	var closed_bar := hub.open_booth("tavern")
	await _frames(3)
	_expect(closed_bar != null and closed_bar.row_texts().size() > 0 and p.facility_tier(&"tavern") == 0,
		"the Tavern without a barman opens its Help Wanted sign")
	if closed_bar:
		closed_bar.close()
		await _frames(2)
	var bar_help := hub.open_booth("help_tavern")
	await _frames(3)
	_expect(bar_help != null and bar_help.press_row("Hire Test barman") and p.facility_tier(&"tavern") == 2, "the Tavern's sign hires a barman")
	if bar_help:
		bar_help.close()
		await _frames(2)
	var bar := hub.open_booth("tavern")
	await _frames(3)
	_expect(bar != null and bar.press_row("Staff Meal") and p.tavern_order == "staff_meal", "the Tavern serves the dish of the season")
	if bar:
		await _frames(2)
		var before_order := p.residuals
		bar.press_row("The House Red")
		await _frames(2)
		_expect(p.tavern_order == "staff_meal" and p.residuals == before_order, "one Tavern dish per season")
		bar.close()
		await _frames(2)
	_expect(hub.open_booth("training") == null, "The Lot has no Training Guild booth any more")
	_expect(p.next_step() != "", "The Lot suggests a next step")
	for booth: String in ["tour", "accounts", "fame", "merch", "craft", "prop", "network", "stage"]:
		var menu := hub.open_booth(booth)
		await _frames(3)
		_expect(menu != null and menu.row_texts().size() > 0, "the %s booth lists rows" % booth)
		if menu == null:
			continue
		match booth:
			"accounts":
				_expect(menu.press_row("Species: Goblin") and p.is_available(&"race", &"goblin"), "Accounts Payable sells the goblin unlock")
				await _frames(2)
				menu.press_row("Signing Bonus")
				await _frames(2)
				_expect(p.has_perk(&"signing_bonus"), "Accounts Payable sells the signing bonus")
				_expect(p.available_classes().size() == 1, "a fresh career only casts Fighters")
				menu.press_row("Class: Hunter")
				await _frames(2)
				_expect(p.is_available(&"class", &"hunter"), "Accounts Payable sells the Hunter")
			"craft":
				menu.press_row("Health Potion")
				await _frames(2)
				_expect(int(p.loadout.get("potion", 0)) == 1, "Craft Services sells starting potions")
			"merch":
				menu.press_row("Replica")
				await _frames(2)
				_expect(not p.preorder.is_empty(), "the Merch Store takes a pre-order")
			"network":
				menu.press_row("Open")
				await _frames(2)
				_expect(not p.has_key(MetaRules.NETWORK_OPENED), "the Network Door stays shut without every key")
			"stage":
				# Left / right cycle the Species row (goblins were bought above, so there are two).
				var row := Array(menu.row_texts()).find_custom(func(t: String) -> bool: return t.begins_with("Species"))
				var before := RunState.chosen_race
				_expect(row >= 0 and menu.step_row(row, 1), "the Stage Door's Species row steps right")
				await _frames(2)
				_expect(RunState.chosen_race != before, "stepping the Species row changes the species")
				menu.step_row(row, -1)
				await _frames(2)
				_expect(RunState.chosen_race == before, "stepping back left restores it")
				var body_row := Array(menu.row_texts()).find_custom(func(t: String) -> bool: return t.begins_with("Body"))
				var body_before := RunState.chosen_body
				_expect(body_row >= 0 and menu.step_row(body_row, 1), "the Stage Door's Body row steps")
				await _frames(2)
				_expect(RunState.chosen_body != body_before, "stepping the Body row changes the body type")
				menu.step_row(body_row, -1)
				await _frames(2)
				# Season and Rerun are separate rows: with a win on the show, Rerun steps on its own.
				var series_before: Dictionary = p.series.duplicate(true)
				p.series[String(RunState.chosen_org)] = {"played": 1, "victories": 1, "best_floor": 5}
				var was := TitleScreen.chosen_airing(RunState.chosen_org)
				var rerun_row := Array(menu.row_texts()).find_custom(func(t: String) -> bool: return t.begins_with("Rerun"))
				_expect(rerun_row >= 0 and menu.step_row(rerun_row, 1), "the Stage Door's Rerun row steps")
				await _frames(2)
				var now := TitleScreen.chosen_airing(RunState.chosen_org)
				_expect(now[0] == was[0] and now[1] != was[1], "the Rerun row changes only the rerun (%s -> %s)" % [was, now])
				var season_row := Array(menu.row_texts()).find_custom(func(t: String) -> bool: return t.begins_with("Season"))
				_expect(season_row >= 0, "the Stage Door has a Season row")
				menu.step_row(season_row, 1)
				await _frames(2)
				_expect(TitleScreen.chosen_airing(RunState.chosen_org)[1] == now[1], "the Season row leaves the rerun alone")
				p.series = series_before
				RunState.chosen_season = -1
				RunState.chosen_rerun = -1
		if booth != "stage":
			menu.close()
			await _frames(2)
	var stage := get_tree().get_first_node_in_group("fullscreen_menu") as LotMenu
	var spent := 2000 - p.residuals
	_expect(stage != null and stage.press_row("Start the season"), "the Stage Door starts a season")
	game = null
	var guard := 0
	while guard < 600:
		await _frames(1)
		guard += 1
		var scene := get_tree().current_scene
		if scene and scene.get("director") != null and PlayerRegistry.count() > 0:
			game = scene
			break
	_expect(game != null, "the season loads from The Lot")
	if game == null:
		return
	await _frames(20)
	var pc := _player()
	_expect(pc.gold >= MetaRules.SIGNING_BONUS_GOLD, "the signing bonus is paid")
	# A Guild Hall (normally generated from the Casting Call floor on): the Hunter retiree opened the
	# Hunters' hall at tier 2, so a Hunter can buy two ranks this floor and no more.
	var rect := Rect2i((game.get("map") as ArenaMap).world_to_cell(pc.global_position) - Vector2i(2, 2), Vector2i(5, 5))
	var hall := GuildHall.new()
	hall.setup(rect, game.get("map") as ArenaMap)
	(game.get("world") as Node).add_child(hall)
	var coach := GuildCoach.new().setup_coach(pc.global_position)
	(game.get("world") as Node).add_child(coach)
	hall.coach = coach
	_expect(GreenRoom.is_safe(get_tree(), pc.global_position), "a Guild Hall is a safe room")
	pc.build.set_class(&"hunter")
	pc.refresh_build()
	pc.gold = 1000
	var guild_menu: LotMenu = hall.open_for(pc)
	await _frames(3)
	_expect(guild_menu.row_texts().size() >= 2, "the Hunters' coach lists skills to rank up")
	var volley := pc.build.rank(&"volley")
	_expect(guild_menu.press_row("Volley"), "the coach sells a rank of Volley")
	await _frames(2)
	_expect(pc.build.rank(&"volley") == volley + 1 and pc.gold == 1000 - MetaRules.guild_rank_cost(volley), "a rank costs gold")
	guild_menu.press_row("Volley")
	await _frames(2)
	var spent_gold := pc.gold
	guild_menu.press_row("Volley")
	await _frames(2)
	_expect(hall.bought(pc) == 2 and pc.gold == spent_gold, "tier 2 caps it at two ranks a floor")
	guild_menu.close()
	await _frames(2)
	hall.queue_free()
	coach.queue_free()
	_expect(pc.build.bag.size() + pc.build.equipment.size() >= 2, "the pre-order arrives")
	_expect(p.preorder.is_empty() and p.loadout.is_empty(), "the pre-order and kit are used up")
	var before := p.residuals
	var director := game.get("director") as RunDirector
	director.end_run(true)
	await _frames(5)
	_expect(p.residuals > before and p.seasons == 1, "a won season pays Residuals (spent %d, now %d)" % [spent, p.residuals])
	_expect(p.has_key(&"velocorp_lanyard"), "winning Velocorp grants the lanyard")
	var summary: RunSummary = null
	for child in game.get_children():
		if child is RunSummary:
			summary = child
	_expect(summary != null and summary.can_retire(), "the summary offers Retire after a win")
	if summary == null:
		return
	_expect(summary.retiree_name_text() != "", "a win opens the retirement paperwork by itself")
	# Steam Deck playtest: on a pad the paperwork focuses SIGN (a focused name field opened the Deck's
	# on-screen keyboard and the pad could no longer sign), and A / X still work.
	var was_pad := Keybinds.last_input_pad
	Keybinds.last_input_pad = true
	summary.start_retire()
	var wait := 0
	while summary._age < 0.7 and wait < 600:
		await _frames(1)
		wait += 1
	var focus := get_viewport().gui_get_focus_owner()
	_expect(focus is Button and not summary._name_field.is_editing(), "on a pad the paperwork focuses SIGN, not the name field")
	var suggested: String = summary.retiree_name_text()
	_pad_press(JOY_BUTTON_X)
	await _frames(2)
	var rolled: String = summary.retiree_name_text()
	_expect(rolled != suggested, "pad X rolls a new stage name")
	summary._roll_button.grab_focus()
	_pad_press(JOY_BUTTON_A)
	await _frames(2)
	_expect(summary.retired.is_empty() and summary.retiree_name_text() != rolled,
		"pad A on ROLL NAME rolls a name instead of signing")
	rolled = summary.retiree_name_text()
	summary._sign_button.grab_focus()
	_pad_press(JOY_BUTTON_A)
	await _frames(2)
	var retiree: Dictionary = summary.retired
	Keybinds.last_input_pad = was_pad
	_expect(not retiree.is_empty() and p.retirees.size() == 5, "Retire adds an NPC")
	_expect(rolled != "", "the naming dialog suggests a stage name")
	_expect(not summary.can_retire(), "a contestant retires once")
	game.go_to_lot()
	hub = null
	guard = 0
	while guard < 600 and hub == null:
		await _frames(1)
		guard += 1
		hub = get_tree().get_first_node_in_group("lot_hub") as LotHub
	_expect(hub != null, "the summary goes back to The Lot")
	await _frames(10)
	_expect(get_tree().get_nodes_in_group("lot_retirees").size() == 5, "every retiree stands in The Lot")
	_expect(get_tree().get_nodes_in_group("lot_kiosks").size() >= 10, "the buildings are up (tour, stage, accounts, fame, two facilities and their Help Wanted signs, the prop plot, the Network Door)")
	_expect(get_tree().get_nodes_in_group("lot_props").size() >= 20, "the deck is furnished")
	_expect(get_tree().get_nodes_in_group("lot_signposts").size() == LotLayout.DISTRICTS.size(), "every district has a signpost")
	var lot_map := get_tree().get_first_node_in_group("minimap") as Minimap
	_expect(lot_map != null and lot_map.markers.size() >= 10, "The Lot's minimap marks every building")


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


## A real gamepad button press and release through the viewport (GUI focus sees it like a pad would).
func _pad_press(button: JoyButton) -> void:
	for down in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = button
		ev.pressed = down
		get_viewport().push_input(ev)
