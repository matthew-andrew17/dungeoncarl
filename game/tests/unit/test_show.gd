extends TestCase
## M4 "The Show": hype, barks, loot boxes, patrons, darkness, pack morale, ghouls and the second org.

const ORG_IDS: Array = [&"velocorp", &"gravemark"]


func test_hype_builds_streaks_decays_and_spends() -> void:
	var hype := HypeMeter.new()
	hype.add(&"kill")
	hype.add(&"kill")
	assert_almost(hype.value, 2.0 * HypeMeter.GAINS[&"kill"] + HypeMeter.STREAK_BONUS + HypeMeter.MULTI_BONUS, 0.001, "two kills at once: streak + multi-kill")
	assert_eq(hype.streak, 2)
	hype.tick(HypeMeter.MULTI_WINDOW + 0.1)
	var before := hype.value
	hype.add(&"kill")
	assert_almost(hype.value - before, HypeMeter.GAINS[&"kill"] + 2.0 * HypeMeter.STREAK_BONUS, 0.001, "a later streak kill isn't a multi-kill")
	hype.add_points(30.0)
	var peak := hype.value
	hype.tick(HypeMeter.GRACE * 0.5)
	assert_almost(hype.value, peak, 0.001)
	hype.tick(HypeMeter.GRACE + 2.0)
	assert_true(hype.value < peak, "decays after the grace period")
	assert_eq(hype.streak, 0)
	assert_false(hype.spend(), "can't spend a partial meter")
	hype.add_points(500.0)
	assert_true(hype.is_full())
	assert_eq(hype.tier(), HypeMeter.TIER_AT.size() - 1)
	hype.tick(30.0)
	assert_true(hype.is_full(), "a full meter waits for the finisher")
	assert_true(hype.spend())
	assert_almost(hype.value, HypeMeter.BASELINE)
	hype.tick(60.0)
	assert_true(hype.value >= HypeMeter.BASELINE, "never decays below the baseline")


func test_hype_tiers() -> void:
	assert_eq(HypeMeter.tier_of(0.0), 0)
	assert_eq(HypeMeter.tier_of(24.9), 0)
	assert_eq(HypeMeter.tier_of(25.0), 1)
	assert_eq(HypeMeter.tier_of(100.0), 4)


func test_shipped_barks_are_valid_for_every_org() -> void:
	assert_eq(BarkBook.validate_dir(BarkBook.DIR, ORG_IDS), PackedStringArray())
	for org_id: StringName in ORG_IDS:
		var book := BarkBook.load_for(org_id)
		assert_true(book.has_event("system", "death"), "%s: system death barks" % org_id)
		assert_true(book.has_event("showrunner", "floor"), "%s: show-runner floor barks" % org_id)


func test_barks_respect_spice_cooldown_and_placeholders() -> void:
	var book := BarkBook.new()
	book.add({"speaker": "system", "barks": [
		{"event": "box_awarded", "cooldown": 10.0, "spice": 0, "lines": ["Have a {box}."]},
		{"event": "box_awarded", "cooldown": 10.0, "spice": 2, "lines": ["Filthy {box}."]}]})
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 10:
		var mild := book.line("system", "box_awarded", 100.0 * i, rng, 0, -1, {"box": "Bronze box"})
		assert_eq(mild, "Have a Bronze box.", "only spice 0 lines at the mild setting")
	assert_eq(book.line("system", "box_awarded", 905.0, rng, 2), "", "still on cooldown")
	assert_eq(book.line("system", "nonsense", 0.0, rng, 2), "")


func test_bark_validator_reports_problems() -> void:
	var text := " | ".join(BarkBook.validate({"speaker": "intern", "barks": [{"event": "brunch", "spice": 5, "lines": []}]},
		"bad.json"))
	for expected: String in ["speaker 'intern'", "unknown event 'brunch'", "has no lines", "outside 0..2"]:
		assert_true(text.contains(expected), "expected '%s' in: %s" % [expected, text])


func test_loot_boxes_upgrade_with_hype_and_roll_their_table() -> void:
	assert_eq(LootBox.award_tier(LootBox.Tier.BRONZE, 0.0), LootBox.Tier.BRONZE)
	assert_eq(LootBox.award_tier(LootBox.Tier.BRONZE, 99.0), LootBox.Tier.SILVER)
	assert_eq(LootBox.award_tier(LootBox.Tier.LEGENDARY, 99.0), LootBox.Tier.LEGENDARY)
	var bases := GameContent.item_bases().values()
	var affixes := GameContent.affixes().values()
	var low_gold := 0
	var high_gold := 0
	var high_items := 0
	for s in 20:
		var rng := RandomNumberGenerator.new()
		rng.seed = s
		low_gold += int(LootBox.open(LootBox.Tier.BRONZE, rng, 2, bases, affixes).gold)
		var high := LootBox.open(LootBox.Tier.LEGENDARY, rng, 2, bases, affixes)
		high_gold += int(high.gold)
		high_items += (high.items as Array).size()
		for item: Item in high.items:
			assert_true(item.rarity >= Item.Rarity.RARE, "legendary boxes hold rare+ items")
	assert_true(high_gold > low_gold * 2, "better boxes pay more")
	assert_true(high_items >= 20, "legendary boxes always hold items")
	var a := RandomNumberGenerator.new()
	a.seed = 9
	var b := RandomNumberGenerator.new()
	b.seed = 9
	assert_eq(LootBox.describe(LootBox.open(2, a, 3, bases, affixes)), LootBox.describe(LootBox.open(2, b, 3, bases, affixes)),
		"same seed, same box")


func test_shipped_patrons_are_valid_and_tier_up() -> void:
	var patrons := GameContent.patron_list()
	assert_true(patrons.size() >= 2, "found patrons")
	for def: PatronDefinition in patrons:
		assert_eq(def.validate(), PackedStringArray(), String(def.id))
		assert_eq(def.tier_for(0), 0)
		assert_eq(def.tier_for(def.tier_thresholds[0]), 1)
		assert_eq(def.tier_for(99999), def.tier_thresholds.size())
		assert_eq(def.powers_at(2).size(), 2)
		var liked: StringName = def.likes.keys()[0]
		var hated: StringName = def.dislikes.keys()[0]
		assert_true(def.points_for(liked) > 0, "%s likes %s" % [def.id, liked])
		assert_true(def.points_for(hated) < 0, "%s hates %s" % [def.id, hated])
		assert_eq(def.points_for(&"nothing_happened"), 0)
		assert_true(def.finisher_tier >= 0 and def.finisher_tier <= def.tier_thresholds.size(), "%s contract tier" % def.id)
		assert_true(EnemyDefinition.DAMAGE_TYPE_NAMES.has(def.finisher_type()), "%s finisher type" % def.id)


func test_patron_validator_reports_problems() -> void:
	var def := PatronDefinition.new()
	def.likes = {&"tax_evasion": 3}
	def.tier_thresholds = PackedInt32Array([10, 5])
	def.tier_powers = PackedStringArray(["luck +9000"])
	def.finisher_stun = 9.0
	var text := " | ".join(def.validate())
	for expected: String in ["description are required", "unknown tag", "one like and one dislike", "one power",
			"must rise", "not valid ModifierText", "signed_line", "finisher contract needs", "finisher_stun"]:
		assert_true(text.contains(expected), "expected '%s' in: %s" % [expected, text])


func test_light_map_lamps_and_dark_vision() -> void:
	var lm := LightMap.new()
	lm.width = 30
	lm.height = 30
	lm.darkness = 0.8
	lm.add_lamp(Vector2i(5, 5), 4.0)
	lm.add_lamp(Vector2i(5, 5), 9.0)
	assert_eq(lm.lamps.size(), 1, "one lamp per cell")
	lm.bake()
	assert_almost(lm.light_at(Vector2i(5, 5)), 1.0)
	assert_almost(lm.light_at(Vector2i(25, 25)), 0.2, 0.001)
	assert_true(lm.light_at(Vector2i(7, 5)) > lm.light_at(Vector2i(8, 5)), "light falls off")
	assert_almost(lm.light_at(Vector2i(-1, 0)), 0.2, 0.001)
	assert_true(LightMap.vision_for(0.2, 200.0) < LightMap.vision_for(1.0, 200.0))
	assert_almost(LightMap.vision_for(1.0, 200.0), 200.0)
	assert_true(LightMap.notice_factor_for(0.0) < LightMap.notice_factor_for(1.0))


func test_fog_fades_settle_on_float32_alpha() -> void:
	# Regression (Gravemark stutter): fading cells never settled, so the fog re-uploaded forever.
	var alpha := PackedFloat32Array([1.0])
	for goal: float in [FogOfWar.EXPLORED_ALPHA, 0.27, 0.0]:
		var guard := 0
		while not FogOfWar.fade_done(alpha[0], goal) and guard < 1000:
			alpha[0] = move_toward(alpha[0], goal, 0.17)
			guard += 1
		assert_true(guard < 1000, "fade toward %.3f settles" % goal)


func test_dark_floors_light_their_key_rooms() -> void:
	var plan := FloorGenerator.new(load("res://data/biomes/sewers.tres")).generate(2, 77)
	var lm := LightMap.from_plan(plan, 0.75)
	assert_almost(lm.light_at(plan.start_cell), 1.0)
	assert_almost(lm.light_at(plan.stairs_cell), 1.0)
	var again := LightMap.from_plan(plan, 0.75)
	assert_eq(again.lamps, lm.lamps, "deterministic lamps")


func test_dark_floors_light_chests_and_cracked_walls() -> void:
	# Dec 8 playtest: Gravemark chests went unnoticed in the dark.
	var gen := FloorGenerator.new(load("res://data/biomes/hollowmere_manor.tres"))
	var secrets_seen := 0
	for s in 12:
		var plan := gen.generate(1, s)
		var lm := LightMap.from_plan(plan, 0.6)
		for c: Vector2i in plan.props_of(&"chest"):
			assert_almost(lm.light_at(c), 1.0, 0.001, "seed %d: the chest at %s is lit" % [s, c])
		var layout := plan.layout()
		for run: Array in plan.secrets:
			var front := LightMap.secret_approach(plan, layout, run)
			assert_true(front.x >= 0, "seed %d: a cracked wall has a near side" % s)
			assert_true(plan.room_at(front) < 0 or not plan.rooms[plan.room_at(front)].get("hidden", false),
				"seed %d: the candle stands outside the hidden room" % s)
			assert_almost(lm.light_at(front), 1.0, 0.001)
			secrets_seen += 1
	assert_true(secrets_seen > 0, "some manor floors hide their vault")


func test_pack_morale() -> void:
	assert_false(EnemyBase.morale_breaks(2, 1, true), "pairs never panic")
	assert_false(EnemyBase.morale_breaks(4, 3, true), "the leader alone going down doesn't break a pack")
	assert_true(EnemyBase.morale_breaks(4, 2, true), "half the pack gone with its leader breaks it")
	assert_false(EnemyBase.morale_breaks(4, 2, false), "half the pack gone holds while the leader stands")
	assert_false(EnemyBase.morale_breaks(5, 2, false), "60% losses hold")
	assert_true(EnemyBase.morale_breaks(4, 1, false), "losing 75% breaks it")
	assert_false(EnemyBase.morale_breaks(5, 3, false), "40% losses hold")
	assert_false(EnemyBase.morale_breaks(4, 0, true), "nobody left to run")


func test_pack_leaders_are_deterministic_and_the_priciest_member() -> void:
	var biome: BiomeDefinition = load("res://data/biomes/sewers.tres")
	var plan := FloorGenerator.new(biome).generate(4, 5)
	var pack := {"id": 0, "enemies": [{"kind": &"grunt"}, {"kind": &"hr_rep"}, {"kind": &"grunt"}]}
	assert_eq(FloorBuilder.pack_leader(plan, pack, biome, 1.0), 1)
	assert_eq(FloorBuilder.pack_leader(plan, pack, biome, 0.0), -1)
	assert_eq(FloorBuilder.pack_leader(plan, {"id": 1, "enemies": [{"kind": &"grunt"}]}, biome, 1.0), -1, "no solo leaders")
	assert_eq(FloorBuilder.pack_leader(plan, pack, biome, 0.5), FloorBuilder.pack_leader(plan, pack, biome, 0.5))


func test_ghouls_depend_on_how_their_corpse_died() -> void:
	assert_eq(Generator.ghoul_for(&"fire").id, &"crispy_rehire")
	assert_eq(Generator.ghoul_for(&"blast").id, &"crispy_rehire")
	assert_eq(Generator.ghoul_for(&"physical").id, &"rehired_intern")
	for def: EnemyDefinition in Generator.raised_defs():
		assert_true(Generator.is_ghoul_id(def.id))
		assert_eq([def.gold_max, def.item_drop_chance], [0, 0.0], "%s: ghouls aren't a loot farm" % def.id)
	assert_false(Generator.is_ghoul_id(&"grunt"))


func test_generator_prunes_freed_and_dead_ghouls() -> void:
	# Regression: pruning used to assign filter() (untyped) to Array[EnemyBase] and crash once a ghoul died.
	var rep := Generator.new()
	var live := EnemyBase.new()
	live._setup_actor({StatBlock.MAX_HEALTH: 10.0}, Faction.ENEMY, 6.0, Vector2.ZERO)
	var dead := EnemyBase.new()  # no health component -> not alive
	var gone := EnemyBase.new()
	rep._ghouls.append(live)
	rep._ghouls.append(dead)
	rep._ghouls.append(gone)
	gone.free()
	assert_eq(rep.live_ghouls(), 1)
	assert_eq(rep.live_ghouls(), 1, "pruning is idempotent")
	live.free()
	dead.free()
	assert_eq(rep.live_ghouls(), 0)
	rep.free()


func test_both_orgs_ship_and_differ() -> void:
	var orgs := GameContent.org_list()
	assert_eq(orgs.map(func(o: OrgDefinition) -> StringName: return o.id), ORG_IDS, "picker order")
	var velo := GameContent.org(&"velocorp")
	var grave := GameContent.org(&"gravemark")
	assert_eq(velo.darkness, 0.0)
	assert_true(grave.darkness > 0.0, "Gravemark floors are dark")
	assert_true(grave.showrunner_name != velo.showrunner_name)


func test_each_org_splits_its_season_across_its_own_biomes() -> void:
	var seen := {}
	for id: StringName in ORG_IDS:
		var org := GameContent.org(id)
		assert_true(org.biomes.size() >= 2, "%s has more than one set" % id)
		var order: Array = []
		for depth in range(1, org.season_floors + 1):
			var b := org.biome_for(depth)
			assert_eq(b.validate(), PackedStringArray(), "%s depth %d" % [id, depth])
			if order.is_empty() or order.back() != b.id:
				order.append(b.id)
		assert_eq(order, org.biomes.map(func(b: BiomeDefinition) -> StringName: return b.id), "%s visits each set once, in order" % id)
		assert_eq(org.biome_for(org.season_floors + 3), org.biomes.back(), "debug depths stay on the last set")
		for b: BiomeDefinition in org.biomes:
			assert_false(seen.has(b.id), "%s is not shared with another org" % b.id)
			seen[b.id] = true
			assert_true(org.enemy_roster().has(b.boss))
	var sewers: BiomeDefinition = GameContent.org(&"velocorp").biomes[0]
	var manor: BiomeDefinition = GameContent.org(&"gravemark").biomes[0]
	assert_eq(manor.id, &"hollowmere_manor", "Gravemark films the manor first, then its crypt")
	assert_true(sewers.floor_colors[0] != manor.floor_colors[0], "sets look different")
	var plan := FloorGenerator.new(GameContent.org(&"gravemark").biome_for(6), GameContent.org(&"gravemark")).generate(6, 9)
	assert_eq(plan.biome_id, &"ossuary_set")
	assert_eq(GameContent.org(&"gravemark").biomes.back().boss.id, &"lady_hollowmere", "Lady Hollowmere is still the finale")


func test_stealth_rules_reward_gravemark_patience() -> void:
	StealthRules.configure(GameContent.org(&"velocorp"))
	assert_almost(StealthRules.ambush(PlayerCharacter.AMBUSH_MULTIPLIER, true), PlayerCharacter.AMBUSH_MULTIPLIER)
	assert_almost(StealthRules.ambush(1.0, false), 1.0, 0.001, "Velocorp: no ranged ambushes")
	assert_almost(StealthRules.kill_reward_mult(true), 1.0)
	assert_false(StealthRules.earns_critics_choice(99), "Velocorp hands out no Critics' Choice")
	assert_eq(StealthRules.clean_exit_reward([[50, 0]]), 0, "nor Clean Exit XP")
	var grave := GameContent.org(&"gravemark")
	StealthRules.configure(grave)
	assert_true(StealthRules.ambush(PlayerCharacter.AMBUSH_MULTIPLIER, true) > PlayerCharacter.AMBUSH_MULTIPLIER)
	assert_true(StealthRules.ambush(1.0, false) > 1.0, "bows and spells ambush too")
	assert_true(StealthRules.kill_reward_mult(true) > 1.0)
	assert_almost(StealthRules.kill_reward_mult(false), 1.0)
	assert_true(StealthRules.earns_critics_choice(grave.critics_ambushes), "enough ambushes earn the box")
	assert_false(StealthRules.earns_critics_choice(grave.critics_ambushes - 1))
	var left := [[10, 0], [20, 0]]
	assert_eq(StealthRules.clean_exit_reward(left), roundi(30 * grave.clean_exit_xp * LootDropper.xp_mult), "Clean Exit pays a share of what was left behind")
	assert_eq(StealthRules.clean_exit_reward([]), 0)
	assert_true(StealthRules.alarm_radius > 0.0)
	StealthRules.reset()


func test_show_fields_round_trip_through_run_state() -> void:
	var run := RunState.create(77, GameContent.org(&"gravemark"))
	var p := run.player(0)
	p.boxes = [LootBox.Tier.GOLD, LootBox.Tier.BRONZE]
	p.hype = 42.5
	p.patron = "chef"
	p.favour = 17
	p.patron_best = 1
	var loaded := RunState.from_dict(JSON.parse_string(JSON.stringify(run.to_dict())))
	var q := loaded.player(0)
	assert_eq(loaded.org_id, &"gravemark")
	assert_eq([q.boxes, q.hype, q.patron, q.favour, q.patron_best], [[2, 0], 42.5, "chef", 17, 1])


func test_new_achievements_are_valid() -> void:
	assert_eq(Achievements.validate(Achievements.RUN), PackedStringArray())
	assert_eq(Achievements.validate(Achievements.CAREER), PackedStringArray())
	for id: String in ["viral", "brand_deal", "legendary_unboxing", "no_lights_no_problem"]:
		assert_true(Achievements.ONE_OFFS.has(id), id)
	assert_true(Achievements.earns_box("Gone Viral"), "one-offs pay a box")
	assert_true(Achievements.earns_box("Commuter (career)"), "career milestones pay a box")
	assert_false(Achievements.earns_box("First Blood"), "run tiers only give XP")



func test_show_objectives_list_each_shows_floor_quest() -> void:
	var velo := GameContent.org(&"velocorp")
	var grave := GameContent.org(&"gravemark")
	var run := RunState.create(1, velo)
	run.persist = false
	StealthRules.configure(velo)
	ShowObjectives.configure(velo)
	assert_true(ShowObjectives.earns_express(130.0, 300.0) and not ShowObjectives.earns_express(110.0, 300.0), "40% of the timer left")
	var by_title := func(rows: Array[Dictionary]) -> Dictionary:
		var out := {}
		for r in rows:
			out[r.title] = r
		return out
	var rows: Dictionary = by_title.call(ShowObjectives.rows(velo, run, 0, 200.0, 300.0))
	assert_true(rows.has("The Season") and rows.has("Express Delivery"), "Velocorp runs Express Delivery")
	assert_false(rows.has("Critics' Choice"), "and no Critics' Choice")
	assert_eq(rows["Express Delivery"].state, ShowObjectives.ON_TRACK)
	assert_eq((by_title.call(ShowObjectives.rows(velo, run, 0, 100.0, 300.0)) as Dictionary)["Express Delivery"].state, ShowObjectives.BLOWN)
	StealthRules.configure(grave)
	ShowObjectives.configure(grave)
	run = RunState.create(1, grave)
	run.persist = false
	rows = by_title.call(ShowObjectives.rows(grave, run, 2, 200.0, 300.0))
	assert_false(rows.has("Express Delivery"), "Gravemark doesn't care about pace")
	assert_eq(rows["Critics' Choice"].state, ShowObjectives.ON_TRACK)
	assert_true(rows.has("Unseen Kills") and rows.has("Alarms"), "Gravemark explains its stealth rules")
	assert_true(rows.has("Clean Exit"), "and pays for sneaking past")
	rows = by_title.call(ShowObjectives.rows(grave, run, grave.critics_ambushes, 200.0, 300.0, 40))
	assert_eq(rows["Critics' Choice"].state, ShowObjectives.DONE, "enough ambushes bank the box")
	assert_eq(rows["Clean Exit"].status, "+40 XP if you left now")
	run.depth = run.season_floors
	rows = by_title.call(ShowObjectives.rows(grave, run, 0, 200.0, 300.0))
	assert_eq(rows["Critics' Choice"].state, ShowObjectives.INFO, "no box on the finale")
	StealthRules.reset()
	ShowObjectives.configure(null)
