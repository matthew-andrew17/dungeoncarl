class_name RunDirector
extends Node
## Runs the season's rules on a floor (M2 run loop): strike timer and overtime, floor-clear and
## achievement XP bonuses, autosaves (floor start, first Green Room visit), the Green Room shop,
## run stats and the per-floor benchmark log, and the end of the run (victory or everyone out of
## Sponsor Bailouts). The scene (main.gd) builds the floor; this node only applies rules to it.

const ACHIEVEMENT_XP := 3
## Finding a hidden room is worth a little XP on top of the loot.
const SECRET_XP := 10
const RUN_OVER_DELAY := 2.0
## Overtime: a rig drops near every living contestant this often (seconds), ramping up.
const OVERTIME_INTERVAL := Vector2(2.2, 0.9)
const OVERTIME_RAMP := 60.0
const OVERTIME_SPREAD := 40.0
const GREEN_SPAWN_OFFSETS: Array[Vector2] = [Vector2(0, 14), Vector2(16, 8), Vector2(-16, 8), Vector2(0, 24)]
const STRIKE_LINES := {
	120: "Strike timer: two minutes. The crew is eyeing the set with intent.",
	60: "One minute until the crew strikes the set. I won't be stopping them.",
	30: "Thirty seconds. Locate the stairs or locate religion.",
	10: "Ten seconds. Hard hats are for employees only.",
	0: "Strike timer expired. The crew is dismantling the set around you. With you in it.",
}
const CLEAR_LINES := [
	"Floor cleared. Bonus XP disbursed. The stairs remain wherever you didn't look.",
	"Every hostile on this floor is deceased. HR has questions.",
]

## main.gd: provides next_floor() and on_run_ended(victory).
var game: Node
var run: RunState
var org: OrgDefinition
var plan: FloorPlan
var map: ArenaMap
var world: Node2D
var effects_root: Node2D
var fog: FogOfWar
var clock: StrikeClock
var boss: Boss
var green_room: GreenRoom
var ended := false
var _overtime := 0.0
var _rig_timer := 0.0
var _run_over_timer := 0.0
var _floor_time := 0.0
var _floor_damage := 0
var _floor_kills := 0
## Enemies that noticed a contestant this floor (shown with the Gravemark quest rows).
var floor_alerts := 0
## Ambush hits landed by contestants this floor (StealthRules.critics_ambushes).
var floor_ambushes := 0
var _last_hit_by := {}
var _casting_done := false
var _casting_opened := false
## This floor's gear stock (rolled on first visit; bought items leave the shelf).
var _stock: Array[Item] = []
var _stock_rolled := false
## Seconds into a floor before the Casting Call opens (let the floor title land first).
const CASTING_DELAY := 0.0


func setup(p_game: Node, p_run: RunState, p_org: OrgDefinition, p_plan: FloorPlan, p_map: ArenaMap, p_world: Node2D,
		p_effects: Node2D, p_fog: FogOfWar, built: Dictionary) -> void:
	game = p_game
	run = p_run
	org = p_org
	plan = p_plan
	map = p_map
	world = p_world
	effects_root = p_effects
	fog = p_fog
	boss = built.get("boss") as Boss
	green_room = built.get("green_room") as GreenRoom
	var terminal := built.get("terminal") as ShopTerminal
	if terminal:
		terminal.open_shop = open_shop
	var guild := built.get("guild") as GuildHall
	if guild:
		if not run.checkpoint.get("guild", null) is Dictionary:
			run.checkpoint["guild"] = {}
		guild.ledger = run.checkpoint["guild"]
	var left := float(run.checkpoint.get("timer_left", -1.0))
	clock = StrikeClock.new(org.strike_time(plan.depth), left)


func _ready() -> void:
	name = "RunDirector"
	add_to_group("run_director")
	EventBus.entity_died.connect(_on_entity_died)
	EventBus.damage_dealt.connect(_on_damage_dealt)
	EventBus.player_died.connect(func(_p: Node) -> void: run.add_stat("deaths"))
	EventBus.bailout_used.connect(func(_p: Node) -> void: run.add_stat("bailouts_used"))
	EventBus.potion_used.connect(func(_p: Node) -> void: run.add_stat("potions_used"))
	EventBus.finisher_used.connect(func(_p: Node, _k: int) -> void: run.add_stat("finishers"))
	EventBus.item_found.connect(func(_p: Node, _item: Item, result: String) -> void:
		if result != "full":
			run.add_stat("items_found"))
	EventBus.pickup_collected.connect(func(_p: Node, kind: StringName, amount: int) -> void:
		if kind == Pickup.GOLD:
			run.add_stat("gold", amount))
	EventBus.prop_broken.connect(func(_kind: StringName, pos: Vector2) -> void:
		(run.checkpoint.broken as Array).append(FloorBuilder.prop_key(map.world_to_cell(pos))))
	EventBus.secret_found.connect(func(key: String, _pos: Vector2) -> void:
		(run.checkpoint.broken as Array).append(key)
		run.add_stat("secrets")
		_grant_party_xp(SECRET_XP))
	EventBus.story_found.connect(func(_p: Node, _org: StringName, depth: int) -> void:
		(run.checkpoint.broken as Array).append(FloorBuilder.STORY_KEY)
		if not run.story_found.has(depth):
			run.story_found.append(depth)
			if org.story_box >= 0:
				for p in PlayerRegistry.get_players():
					ShowTracker.award_box(p as PlayerCharacter, org.story_box, "the story lead")
		run.add_stat("story_props"))
	EventBus.stairs_used.connect(_on_stairs_used)
	EventBus.enemy_alerted.connect(func(_e: Node, _t: Node) -> void: floor_alerts += 1)
	EventBus.green_room_entered.connect(_on_green_room_entered)
	EventBus.achievement_unlocked.connect(func(title: String, _d: String) -> void:
		_grant_party_xp(ACHIEVEMENT_XP)
		if not Achievements.earns_box(title):
			return
		for p in PlayerRegistry.get_players():
			ShowTracker.award_box(p as PlayerCharacter, LootBox.Tier.BRONZE, title))
	if run.checkpoint.spawn == "start":
		_save("stairs")


func _physics_process(delta: float) -> void:
	if ended:
		return
	run.elapsed += delta
	_floor_time += delta
	for w in clock.tick(delta):
		EventBus.strike_warning.emit(w)
		EventBus.announcer_line.emit(STRIKE_LINES.get(w, ""))
	if clock.is_overtime():
		_tick_overtime(delta)
	if not bool(run.checkpoint.get("cleared", false)) and _floor_time > 0.5 and get_tree().get_nodes_in_group("enemies").is_empty():
		_on_floor_cleared()
	if not _casting_done and _floor_time > CASTING_DELAY:
		_casting_call()
	_check_run_over(delta)


# --- Casting Call ---

## From the org's casting floor on, unclassed contestants pick a class (one picker at a time; bots
## pick their preferred class instantly). Saves once everyone has one.
func _casting_call() -> void:
	if plan.depth < org.casting_call_floor:
		_casting_done = true
		return
	if get_tree().get_first_node_in_group("modal_prompt") != null:
		return
	var picked := false
	for p in PlayerRegistry.get_players():
		var pc := p as PlayerCharacter
		if pc.build.has_class():
			continue
		if pc.input.source == PlayerInput.Source.BOT:
			var want := pc.input.bot.preferred_class if pc.input.bot else &""
			pick_class(pc, want if want != &"" else (GameContent.selectable_classes()[0] as ClassDefinition).id)
			picked = true
			continue
		_open_casting_call(pc)
		return
	_casting_done = true
	if picked or _casting_opened:
		_save("casting_call")


func _open_casting_call(pc: PlayerCharacter) -> void:
	_casting_opened = true
	# Only classes the career has unlocked (Fighter always; the rest from Accounts Payable or challenges).
	var classes := Profile.active.available_classes() if Profile.active else GameContent.selectable_classes()
	var cards: Array = []
	for c: ClassDefinition in classes:
		var start := GameContent.skill(c.starting_skill)
		var basic := GameContent.skill(c.starting_attack(GameContent.item_bases()))
		var dodge := GameContent.skill(c.dodge_skill)
		if FieldNotes.active:
			for s: SkillDefinition in [start, basic, dodge]:
				if s:
					FieldNotes.active.record_skill(s.id)
		cards.append({"title": c.display_name.to_upper(), "color": c.accent, "icon": String(c.id),
			"text": "%s\n\nAttack: %s\nSkill: %s\nDodge: %s\nMain: %s" % [c.role_text, basic.display_name, start.display_name,
				dodge.display_name if dodge else "Dodge Roll",
				ModifierText.LABELS.get(c.main_attribute(), String(c.main_attribute()))]})
	var choose := func(i: int) -> bool:
		pick_class(pc, (classes[i] as ClassDefinition).id)
		return true
	var subtitle := "CASTING CALL, P%d. Pick a class. This is permanent, like most decisions made down here. Your folding chair will be recycled." % (pc.player_index + 1)
	game.add_child(CardPicker.new().setup(pc, "CASTING CALL", subtitle, cards, choose, false))
	EventBus.tip_moment.emit("casting_call")


func pick_class(pc: PlayerCharacter, id: StringName) -> bool:
	if not pc.build.set_class(id):
		return false
	pc.refresh_build()
	EventBus.announcer_line.emit("Contestant %d is now a %s. Paperwork filed. Refunds denied." % [
		pc.player_index + 1, pc.build.class_def().display_name])
	return true


# --- Strike timer ---

func is_overtime() -> bool:
	return clock.is_overtime()


func _tick_overtime(delta: float) -> void:
	_overtime += delta
	_rig_timer -= delta
	if _rig_timer > 0.0:
		return
	_rig_timer = lerpf(OVERTIME_INTERVAL.x, OVERTIME_INTERVAL.y, clampf(_overtime / OVERTIME_RAMP, 0.0, 1.0))
	var rng := Rng.stream(&"hazards")
	var damage := FallingRig.DAMAGE * org.enemy_damage_scale(plan.depth)
	for p in PlayerRegistry.get_alive_players():
		var pc := p as PlayerCharacter
		if pc == null or pc.safe:
			continue
		var spot := pc.global_position + pc.velocity * 0.4 + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, OVERTIME_SPREAD)
		if map.layout.is_walkable(map.world_to_cell(spot)):
			effects_root.add_child(FallingRig.new().setup(spot, damage))


# --- XP and floor flow ---

func _grant_party_xp(amount: int) -> void:
	for p in PlayerRegistry.get_alive_players():
		(p as PlayerCharacter).gain_xp(amount)


func floor_clear_xp() -> int:
	return roundi((10 + 4 * plan.depth) * org.xp_mult * StoryBook.for_run(run).reward_mult())


func _on_floor_cleared() -> void:
	run.checkpoint.cleared = true
	_grant_party_xp(floor_clear_xp())
	EventBus.floor_cleared.emit(plan.depth)
	EventBus.announcer_line.emit(CLEAR_LINES[Rng.stream(&"announcer").randi() % CLEAR_LINES.size()])


func _on_entity_died(entity: Node, _killer: Node) -> void:
	var enemy := entity as EnemyBase
	if enemy == null:
		return
	run.add_stat("kills")
	_floor_kills += 1
	if enemy.spawn_key != "":
		(run.checkpoint.dead as Array).append(enemy.spawn_key)
	if enemy is Boss:
		run.add_stat("bosses")
		EventBus.announcer_line.emit("%s has been let go. Effective immediately. The exit is unsealed." % enemy.definition.display_name)


func _on_damage_dealt(target: Node, result: DamageResult, source: Node) -> void:
	if result.is_ambush and source is PlayerCharacter and target is EnemyBase:
		floor_ambushes += 1
	if not (target is PlayerCharacter):
		return
	run.add_stat("damage_taken", result.amount)
	_floor_damage += result.amount
	_last_hit_by[target] = _describe(source)


## Living enemies that never noticed anyone this floor (bosses and ghouls don't count).
func unalerted_enemies() -> Array[EnemyBase]:
	var out: Array[EnemyBase] = []
	for node in get_tree().get_nodes_in_group("enemies"):
		var e := node as EnemyBase
		if e and e.is_alive() and not e.ever_alerted and not e.is_ghoul and e.definition and e.definition.behavior != &"boss":
			out.append(e)
	return out


## Clean Exit XP the party would get for taking the stairs now (StealthRules.clean_exit_xp).
func clean_exit_xp() -> int:
	if StealthRules.clean_exit_xp <= 0.0:
		return 0
	var left: Array = []
	for e in unalerted_enemies():
		left.append([e.definition.xp_value, e.level_gap])
	return StealthRules.clean_exit_reward(left)


func _describe(source: Node) -> String:
	if source is EnemyBase:
		return (source as EnemyBase).definition.display_name
	return "the set (a falling rig or a Liability Waiver Plate)"


func max_level() -> int:
	var best := 1
	for p in PlayerRegistry.get_players():
		best = maxi(best, (p as PlayerCharacter).experience.level)
	return best


func _on_stairs_used(used_depth: int) -> void:
	if ended:
		return
	run.add_stat("floors")
	var entry := {"depth": used_depth, "time": snappedf(_floor_time, 0.1), "damage_taken": _floor_damage,
		"kills": _floor_kills, "level": max_level(), "alerts": floor_alerts, "ambushes": floor_ambushes}
	if StealthRules.earns_critics_choice(floor_ambushes) and not run.is_final_floor():
		for p in PlayerRegistry.get_alive_players():
			ShowTracker.award_box(p as PlayerCharacter, LootBox.Tier.SILVER, "Critics' Choice (%d ambushes)" % floor_ambushes)
		run.add_stat("critics_boxes")
		EventBus.announcer_line.emit("Critics' Choice: %d ambushes on one floor. The reviews call it 'patient, sinister, unwatchable'. Patience has been rewarded with a box." % floor_ambushes)
	var clean := clean_exit_xp()
	if clean > 0:
		_grant_party_xp(clean)
		run.add_stat("clean_exit_xp", clean)
		EventBus.announcer_line.emit("Clean Exit: you left %d residents none the wiser. Their unspent menace has been converted to %d XP." % [unalerted_enemies().size(), clean])
	if ShowObjectives.earns_express(clock.left, clock.duration) and not run.is_final_floor():
		for p in PlayerRegistry.get_alive_players():
			ShowTracker.award_box(p as PlayerCharacter, LootBox.Tier.BRONZE, "Express Delivery (%s to spare)" % StrikeClock.format(clock.left))
		run.add_stat("express_boxes")
		EventBus.announcer_line.emit("Express Delivery: floor done with %s on the clock. Chad loves pace. Pace has been rewarded with a box." % StrikeClock.format(clock.left))
	run.floor_log.append(entry)
	print("[bench] depth=%d time=%.1fs damage_taken=%d kills=%d level=%d potions_used=%d gold_earned=%d" % [used_depth,
		_floor_time, _floor_damage, _floor_kills, entry.level, int(run.stats.potions_used), int(run.stats.get("gold", 0))])
	write_players()
	if run.is_final_floor():
		end_run(true)
	else:
		game.next_floor()


# --- Saves ---

func write_players() -> void:
	for p in PlayerRegistry.get_players():
		var pc := p as PlayerCharacter
		var record := run.player(pc.player_index)
		pc.save_record(record)
		record.source = int(pc.input.source)
		record.device = pc.input.device
	run.achievements = ProgressTracker.run_book.to_dict()


func _save(reason: String) -> void:
	write_players()
	run.checkpoint.timer_left = clock.left
	if fog:
		run.checkpoint.fog = RunState.pack_bytes(fog.grid.explored_mask())
	if run.save():
		EventBus.run_saved.emit(reason)


func _on_green_room_entered(_player: Node) -> void:
	if green_room == null:
		return
	for p in PlayerRegistry.get_players():
		var pc := p as PlayerCharacter
		pc.spawn_position = green_spawn_point(map, plan, pc.player_index)
	if run.checkpoint.spawn == "green_room":
		return
	run.checkpoint.spawn = "green_room"
	_save("green_room")
	EventBus.announcer_line.emit("Checkpoint filed. Respawns now process here. If you die, at least the paperwork survives.")


## Where contestant `index` appears when respawning or resuming at the Green Room.
static func green_spawn_point(p_map: ArenaMap, p_plan: FloorPlan, index: int) -> Vector2:
	return p_map.cell_to_world(p_plan.terminal_cell) + GREEN_SPAWN_OFFSETS[index % GREEN_SPAWN_OFFSETS.size()]


# --- Shop ---

func open_shop(player: PlayerCharacter) -> void:
	if ended or get_tree().get_first_node_in_group("modal_prompt") != null:
		return
	game.add_child(ShopMenu.new().setup(player, self))


## The floor's gear, rolled from the run seed so a reload restocks the same shelf.
func shop_stock() -> Array[Item]:
	if not _stock_rolled:
		_stock_rolled = true
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([run.run_seed if run else 0, plan.depth, "shop"])
		var families: Array = []
		var klasses: Array = []
		for p in PlayerRegistry.get_players():
			for f in (p as PlayerCharacter).build.class_def().weapon_families:
				if not families.has(f):
					families.append(f)
			var k: StringName = (p as PlayerCharacter).build.klass
			if not klasses.has(k):
				klasses.append(k)
		_stock = ShopCatalog.roll_stock(rng, plan.depth, GameContent.item_bases().values(),
			GameContent.affixes().values(), families, klasses)
	return _stock


func _price_mult(player: PlayerCharacter) -> float:
	var perk := Profile.active.price_mult() if Profile.active else 1.0
	return org.shop_price_mult * perk * (Attributes.price_multiplier(player.stats) if player else 1.0)


func gear_price(item: Item, player: PlayerCharacter = null) -> int:
	return ShopCatalog.gear_price(item, _price_mult(player))


func license_price(player: PlayerCharacter = null) -> int:
	return ShopCatalog.license_price(plan.depth, _price_mult(player))


## Generic skills the contestant could license here (not yet known).
func licenses_for(player: PlayerCharacter) -> Array[SkillDefinition]:
	var out: Array[SkillDefinition] = []
	for id in GameContent.generic_skills():
		if not player.build.knows(id):
			out.append(GameContent.skill(id))
	return out


func buy_gear(player: PlayerCharacter, item: Item) -> String:
	if not shop_stock().has(item):
		return "Sold out. Someone with more money got there first."
	var cost := gear_price(item, player)
	if player.gold < cost:
		return "Insufficient funds. Have you considered being richer?"
	var result := player.take_item(item)
	if result == "full":
		return "Your bag is full. Sell something first; I'll even pay you. Some."
	player.gold -= cost
	_stock.erase(item)
	run.add_stat("items_bought")
	return ""


func buy_license(player: PlayerCharacter, skill: StringName) -> String:
	if player.build.knows(skill):
		return "You already hold that license. I don't do refunds or duplicates."
	var cost := license_price(player)
	if player.gold < cost:
		return "Insufficient funds. Have you considered being richer?"
	if not player.build.learn(skill):
		return "License denied. The paperwork says no."
	player.gold -= cost
	player.refresh_build()
	run.add_stat("items_bought")
	return ""


func ammo_price(def: AmmoDefinition, player: PlayerCharacter = null) -> int:
	return ShopCatalog.price({"base": def.price, "per_depth": def.per_depth}, plan.depth, _price_mult(player))


## One bundle of special ammo; it goes in the quiver and is loaded if nothing else is.
func buy_ammo(player: PlayerCharacter, id: StringName) -> String:
	var def := GameContent.ammo_def(id)
	if def == null:
		return "Never heard of it. And I've heard of everything."
	if not player.uses_ammo():
		return "Your basic attack doesn't fire arrows. Buying a quiver won't change that."
	var cost := ammo_price(def, player)
	if player.gold < cost:
		return "Insufficient funds. Have you considered being richer?"
	player.gold -= cost
	player.build.add_ammo(id, def.bundle)
	if FieldNotes.active:
		FieldNotes.active.record_item(id)
	run.add_stat("items_bought")
	EventBus.build_changed.emit(player)
	return ""


# --- Loot boxes and sponsors (M4) ---

## Gold paid instead of a special ammo bundle to a contestant whose weapon doesn't use ammo.
const AMMO_BUNDLE_GOLD := 15


## Opens one of the contestant's banked boxes of this tier and hands out what's inside: gold (org
## loot multiplier), potions up to the carry limits (extras become gold), ammo bundles (gold if the
## weapon fires none), items into the bag (dropped at their feet if it's full). Returns the contents
## with "ammo_lines" and "notes" filled in, or {} if there's no such box.
func open_box(player: PlayerCharacter, tier: int) -> Dictionary:
	var at := player.boxes.find(tier)
	if at < 0:
		return {}
	player.boxes.remove_at(at)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run.run_seed if run else 0, plan.depth, "box", run.stats.get("boxes_opened", 0) if run else 0, tier])
	var families: Array = []
	for f in player.build.class_def().weapon_families:
		families.append(f)
	var contents := LootBox.open(tier, rng, plan.depth, GameContent.item_bases().values(),
		GameContent.affixes().values(), families, org.rarity_bonus, [player.build.klass])
	contents.gold = roundi(int(contents.gold) * org.loot_mult)
	var notes: Array[String] = []
	var potion_max := int(ShopCatalog.find("potion").max)
	var mana_max := int(ShopCatalog.find("mana_potion").max)
	var spare := maxi(0, player.potions + int(contents.potions) - potion_max) + maxi(0, player.mana_potions + int(contents.mana_potions) - mana_max)
	player.potions = mini(potion_max, player.potions + int(contents.potions))
	player.mana_potions = mini(mana_max, player.mana_potions + int(contents.mana_potions))
	if spare > 0:
		contents.gold += spare * 10
		notes.append("%d potion%s over the limit, refunded as $%d" % [spare, "" if spare == 1 else "s", spare * 10])
	var ammo_lines: Array[String] = []
	var ammo_defs := GameContent.ammo_list()
	for i in int(contents.ammo):
		if player.uses_ammo() and not ammo_defs.is_empty():
			var def: AmmoDefinition = ammo_defs[rng.randi() % ammo_defs.size()]
			player.collect_ammo(def.id, def.bundle)
			ammo_lines.append("%d %s" % [def.bundle, def.display_name])
		else:
			contents.gold += AMMO_BUNDLE_GOLD
			ammo_lines.append("ammo you can't use, refunded as $%d" % AMMO_BUNDLE_GOLD)
	contents.ammo_lines = ammo_lines
	for item: Item in contents.items:
		if player.take_item(item) == "full":
			world.add_child(Pickup.new().setup_item(item, player.global_position + Vector2(rng.randf_range(-16, 16), 12), rng))
			notes.append("%s didn't fit in your bag; it's on the floor" % item.name)
	player.gold += int(contents.gold)
	contents.notes = notes
	run.add_stat("boxes_opened")
	run.add_stat("gold", int(contents.gold))
	EventBus.loot_box_opened.emit(player, tier, contents)
	EventBus.build_changed.emit(player)
	return contents


## Signs a patron at the Green Room terminal; "" on success, else why not.
func sign_patron(player: PlayerCharacter, id: StringName) -> String:
	if player.patron == id:
		return "You're already signed with them. They've noticed. They're watching."
	if not ShowTracker.sign_patron(player, id):
		return "That sponsor doesn't exist. Or has been cancelled. Same thing."
	run.add_stat("patrons_signed")
	return ""


## Charisma (and Goblin haggling) shave the price for the buyer.
func price(item: Dictionary, player: PlayerCharacter = null) -> int:
	return ShopCatalog.price(item, plan.depth, _price_mult(player))


## Returns "" on success, else the reason (in the System AI's voice).
func buy(player: PlayerCharacter, id: String) -> String:
	var item := ShopCatalog.find(id)
	if item.is_empty():
		return "Out of stock. Permanently."
	var cost := price(item, player)
	if player.gold < cost:
		return "Insufficient funds. Have you considered being richer?"
	match id:
		"potion":
			if player.potions >= int(item.max):
				return "Potion limit reached (%d). Drink one first; that's how potions work." % int(item.max)
			player.potions += 1
		"mana_potion":
			if player.mana_potions >= int(item.max):
				return "Mana potion limit reached (%d). You can only hold so much blue." % int(item.max)
			player.mana_potions += 1
		"patch_up":
			if player.health.current >= player.health.max_health:
				return "You're already at full health. I checked. Twice."
			player.health.heal(player.health.max_health)
		"extension":
			var was_overtime := clock.is_overtime()
			clock.extend(ShopCatalog.EXTENSION_SECONDS)
			_overtime = 0.0
			if was_overtime:
				EventBus.announcer_line.emit("Overtime approved. The crew has put down its tools, mostly.")
		"insurance":
			if player.bailouts < 0:
				return "You already have unlimited bailouts. This is the tutorial arena, apparently."
			if player.bailouts >= int(item.max):
				return "Coverage limit reached. Even we have standards."
			player.bailouts += 1
		"reroll":
			if player.build.rerolls_left >= int(item.max):
				return "Reroll limit reached (%d). Use one; the focus group is standing by." % int(item.max)
			player.build.rerolls_left += 1
		"banish":
			if player.build.banishes_left >= int(item.max):
				return "Banish limit reached (%d). Legal can only process so much spite." % int(item.max)
			player.build.banishes_left += 1
	player.gold -= cost
	run.add_stat("items_bought")
	if id == "reroll" or id == "banish":
		EventBus.build_changed.emit(player)
	EventBus.item_bought.emit(player, id)
	return ""


# --- End of run ---

func _check_run_over(delta: float) -> void:
	var players := PlayerRegistry.get_players()
	if players.is_empty() or not PlayerRegistry.get_alive_players().is_empty():
		_run_over_timer = 0.0
		return
	for p in players:
		if (p as PlayerCharacter).can_respawn():
			_run_over_timer = 0.0
			return
	_run_over_timer += delta
	if _run_over_timer >= RUN_OVER_DELAY:
		end_run(false)


func end_run(victory: bool) -> void:
	if ended:
		return
	ended = true
	write_players()
	run.outcome = "victory" if victory else "dead"
	var cause := ""
	if not victory and not _last_hit_by.is_empty():
		cause = String(_last_hit_by.values()[_last_hit_by.size() - 1])
	if run.persist:
		RunState.delete_save()
	var payout := {}
	if Profile.active:
		var floors := run.season_floors if victory else int(run.stats.floors)
		payout = Profile.active.record_season(org, floors, int(run.stats.kills), ProgressTracker.run_book.unlocked.size(),
			max_level(), victory, run.story_rerun)
		Profile.active.save()
	EventBus.run_ended.emit(victory)
	var summary := RunSummary.new().setup(run, org, victory, cause, max_level(), payout)
	game.add_child(summary)
	game.on_run_ended(victory)
