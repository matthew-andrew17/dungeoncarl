extends TestCase
## M5 meta progression: MetaRules numbers and the Profile (Residuals, Fame, unlocks, retirement,
## facilities, outfit, central thread, save / load / migration).

const TEMP_PATH := "user://test_profile.json"
const TEMP_LEGACY := "user://test_profile_legacy_notes.json"


func _cleanup() -> void:
	for path in [TEMP_PATH, TEMP_LEGACY]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _fresh() -> Profile:
	var p := Profile.new()
	p.persist = false
	return p


func _retiree(p: Profile, klass: StringName, org: StringName = &"velocorp", bailouts := 0) -> Dictionary:
	var build := CharacterBuild.new()
	if klass != &"":
		build.set_class(klass)
	var item := LootRoller.make_basic(GameContent.item_bases().values()[0], 4)
	item.rarity = Item.Rarity.EPIC
	item.mods = PackedStringArray(Array(item.mods) + ["might +5", "agility +5", "vitality +5"])
	build.take(item)
	return p.retire({"build": build.to_dict()}, GameContent.org(org), bailouts, "Test", 8)


func test_residuals_reward_progress_and_scale_with_the_show() -> void:
	assert_eq(MetaRules.residuals(0, 0, 0, 1, false), 1, "a floor-1 wipe still pays a little")
	assert_eq(MetaRules.residuals(3, 30, 2, 6, false), 18 + 5 + 6 + 6)
	assert_eq(MetaRules.residuals(5, 0, 0, 0, true), 60, "a win adds the bonus")
	assert_eq(MetaRules.residuals(5, 0, 0, 0, true, 1.5), 90)
	assert_eq(MetaRules.residuals(0, 0, 40, 0, false), 3 * MetaRules.RESIDUAL_ACHIEVEMENTS_CAP, "achievements pay up to a cap")


## Playtest: one season shouldn't buy everything. A strong first win (every floor, lots of kills,
## achievements and levels) pays well under half of what Accounts Payable sells.
func test_one_winning_season_cannot_buy_everything() -> void:
	var total := 0
	for def: UnlockDefinition in GameContent.unlock_list():
		if def.challenge == &"":
			total += def.cost
	for org: OrgDefinition in GameContent.org_list():
		var pay := MetaRules.residuals(org.season_floors, 400, 30, 15, true, org.residuals_mult)
		assert_true(pay * 2 < total, "%s win pays %d of %d" % [org.id, pay, total])


func test_fame_titles_climb_and_top_out() -> void:
	assert_eq(MetaRules.fame_title(0), "Background Extra")
	assert_eq(MetaRules.fame_title(12), "Fan Favourite")
	assert_eq(MetaRules.next_title_at(0), 5)
	assert_eq(MetaRules.next_title_at(1000), -1)


func test_record_season_pays_tracks_the_series_and_grants_the_key_on_a_win() -> void:
	var p := _fresh()
	var velocorp := GameContent.org(&"velocorp")
	var loss := p.record_season(velocorp, 2, 9, 0, 4, false)
	assert_eq(int(loss.residuals), MetaRules.residuals(2, 9, 0, 4, false, velocorp.residuals_mult))
	assert_eq(str(loss.key_name), "")
	var win := p.record_season(velocorp, 5, 60, 3, 9, true)
	assert_eq(str(win.key_name), velocorp.victory_key_name)
	assert_true(p.has_key(velocorp.victory_key))
	assert_eq(str(p.record_season(velocorp, 5, 0, 0, 9, true).key_name), "", "the key is only news once")
	var s := p.series_stats(&"velocorp")
	assert_eq([int(s.played), int(s.victories), int(s.best_floor)], [3, 2, 5])
	assert_eq(p.seasons, 3)
	assert_eq(p.residuals, p.residuals_total)
	assert_true(int(win.fame_after) > int(win.fame_before), "winning raises Fame")


func test_gated_content_needs_its_unlock_and_grandfathering_frees_species_and_shows() -> void:
	var p := _fresh()
	assert_eq(p.available_races(), [GameContent.DEFAULT_RACE] as Array[StringName])
	assert_false(p.is_available(&"org", &"gravemark"))
	var goblin := Profile.gate_for(&"race", &"goblin")
	assert_eq(p.unlock_blocker(goblin), "Needs R%d." % goblin.cost)
	p.residuals = goblin.cost
	assert_true(p.buy_unlock(goblin))
	assert_eq(p.residuals, 0)
	assert_true(p.is_available(&"race", &"goblin"))
	assert_false(p.buy_unlock(goblin), "can't buy twice")
	var gravemark := Profile.gate_for(&"org", &"gravemark")
	p.residuals = 1000
	assert_true(p.unlock_blocker(gravemark).begins_with("Needs %d Fame" % gravemark.fame), "Fame gates some unlocks")
	var old := _fresh()
	old.grandfathered = true
	assert_true(old.is_available(&"org", &"gravemark") and old.is_available(&"race", &"hill_dwarf"))
	assert_false(old.has_perk(&"signing_bonus"), "grandfathering never hands out perks")


func test_classes_start_with_the_fighter_and_unlock_by_residuals_or_challenge() -> void:
	var p := _fresh()
	assert_eq(p.available_classes().map(func(c: ClassDefinition) -> StringName: return c.id), [&"fighter"],
		"a fresh career only casts Fighters")
	var hunter := Profile.gate_for(&"class", &"hunter")
	assert_true(hunter != null and not hunter.is_earned(), "the Hunter is bought")
	p.residuals = hunter.cost
	assert_true(p.buy_unlock(hunter))
	assert_true(p.available_classes().any(func(c: ClassDefinition) -> bool: return c.id == &"hunter"))
	var old := _fresh()
	old.grandfathered = true
	assert_eq(old.available_classes().size(), GameContent.selectable_classes().size(), "grandfathered careers keep every class")
	# An advanced (earned) unlock: not for sale, and its challenge reads the career.
	var advanced := UnlockDefinition.new()
	advanced.id = &"test_advanced"
	advanced.display_name = "Class: Test"
	advanced.description = "Test."
	advanced.kind = &"class"
	advanced.target = &"fighter"
	advanced.challenge = &"win_season"
	assert_eq(advanced.validate(), PackedStringArray())
	p.residuals = 9999
	assert_true(p.unlock_blocker(advanced).begins_with("Earned, not sold"))
	assert_false(p.buy_unlock(advanced), "earned unlocks can't be bought")
	assert_false(p.challenge_met(&"win_season"))
	p.record_season(GameContent.org(&"velocorp"), 5, 0, 0, 9, true)
	assert_true(p.challenge_met(&"win_season"))
	assert_false(p.challenge_met(&"retire_two"))
	_retiree(p, &"fighter")
	_retiree(p, &"hunter")
	assert_true(p.challenge_met(&"retire_two"))
	advanced.challenge = &"nonsense"
	assert_eq(advanced.validate().size(), 1, "unknown challenges are caught")


func test_guild_halls_open_per_class_and_price_ranks_in_gold() -> void:
	var p := _fresh()
	assert_eq(p.guild_tier(&"hunter"), 0, "closed until a Hunter retires")
	_retiree(p, &"hunter", &"velocorp", 2)
	assert_eq(p.guild_tier(&"hunter"), 1)
	assert_eq(p.guild_tier(&"fighter"), 0, "each class has its own hall")
	_retiree(p, &"hunter", &"gravemark", 0)
	assert_eq(p.guild_tier(&"hunter"), MetaRules.MAX_TIER, "tiers cap")
	assert_eq(str(p.guild_coach(&"hunter").get("class", "")), "hunter")
	assert_eq(MetaRules.guild_rank_cost(1), MetaRules.GUILD_RANK_BASE + MetaRules.GUILD_RANK_STEP)
	assert_true(MetaRules.guild_rank_cost(3) > MetaRules.guild_rank_cost(1), "higher ranks cost more")
	var build := CharacterBuild.new()
	build.set_class(&"hunter")
	var offered := MetaRules.guild_skills(build)
	assert_true(offered.has(&"volley"), "the starting skill can be ranked")
	assert_true(offered.has(build.basic_attack()) and offered.has(build.dodge_skill()), "so can the weapon attack and the dodge")
	assert_false(offered.has(&"bear_trap"), "only known skills")
	while build.rank(&"volley") < GameContent.skill(&"volley").max_rank:
		build.rank_up(&"volley")
	assert_false(MetaRules.guild_skills(build).has(&"volley"), "maxed skills drop off")
	for klass: ClassDefinition in GameContent.selectable_classes():
		assert_true(klass.guild_name != "", "%s has a Guild Hall" % klass.id)


func test_retirees_staff_facilities_through_help_wanted() -> void:
	var gravemark := GameContent.org(&"gravemark")
	var velocorp := GameContent.org(&"velocorp")
	assert_eq(MetaRules.retirement_stars(velocorp, 1), 1)
	assert_eq(MetaRules.retirement_stars(velocorp, 0), 2, "no Bailouts used: +1")
	assert_eq(MetaRules.retirement_stars(gravemark, 0), 3, "a show that pays above base: +1")
	var p := _fresh()
	var r := _retiree(p, &"fighter", &"velocorp", 2)
	assert_eq(int(r.stars), 1)
	assert_false((r.item as Dictionary).is_empty(), "the signature item is kept")
	assert_eq(p.post_of(0), &"", "a new retiree is looking for work")
	assert_eq(p.looking_for_work(), [0])
	assert_eq(p.facility_tier(&"merch_store"), 0, "nobody hired: closed")
	p.seasons = 1
	assert_eq(p.next_step_booth(), "help_accounts_payable", "the Lot points at Accounts Payable's Help Wanted sign first")
	assert_true(p.hire_blocker(0, &"training_guild") != "", "Guild Halls aren't hiring: they open by class")
	assert_true(p.hire(0, &"merch_store"))
	assert_eq(p.facility_tier(&"merch_store"), 1, "the first hire opens it at their stars")
	assert_false(p.hire(0, &"merch_store"), "already works there")
	assert_true(p.hire_blocker(0, &"craft_services").contains("for life"), "hires are permanent: no moving")
	assert_false(p.hire(0, &"craft_services"))
	assert_eq([p.facility_tier(&"merch_store"), p.facility_tier(&"craft_services")], [1, 0], "they stay at their post")
	_retiree(p, &"hunter", &"gravemark", 0)
	_retiree(p, &"")
	_retiree(p, &"pyromancer")
	assert_true(p.hire(1, &"craft_services") and p.hire(2, &"craft_services") and p.hire(3, &"craft_services"))
	assert_eq(p.facility_tier(&"craft_services"), MetaRules.MAX_TIER, "tiers cap")
	_retiree(p, &"fighter")
	assert_true(p.hire_blocker(4, &"craft_services").begins_with("Fully staffed"))
	p.retirees[4]["facility"] = "training_guild"
	assert_eq(p.post_of(4), &"", "older saves' guild retirees are looking for work too")


func test_training_drills_are_capped_by_tier_and_priced_per_level() -> void:
	var p := _fresh()
	p.residuals = 1000
	assert_false(p.buy_drill(&"might"), "no guild, no drills")
	var coach := _retiree(p, &"fighter", &"velocorp", 1)
	coach["facility"] = "training_guild"
	assert_true(p.buy_drill(&"might"))
	assert_eq(p.residuals, 1000 - MetaRules.drill_cost(1))
	assert_false(p.buy_drill(&"might"), "tier 1 caps a drill at +1")
	assert_false(p.buy_starting_skill(GameContent.generic_skills()[0]), "starting skills need tier 2")
	var coach2 := _retiree(p, &"fighter", &"velocorp", 1)
	coach2["facility"] = "training_guild"
	assert_true(p.buy_drill(&"might"))
	assert_eq(p.drill_level(&"might"), 2)
	assert_true(p.buy_starting_skill(GameContent.generic_skills()[0]))
	assert_false(p.buy_drill(&"luck"), "only real attributes")


func test_replicas_are_capped_by_tier_and_trimmed() -> void:
	var item := LootRoller.make_basic(GameContent.item_bases().values()[0], 6)
	var implicits := item.mods.size()
	item.rarity = Item.Rarity.LEGENDARY
	item.mods = PackedStringArray(Array(item.mods) + ["might +1", "agility +1", "intellect +1", "vitality +1", "charisma +1"])
	var copy := MetaRules.replica(item, 1)
	assert_eq(copy.rarity, Item.Rarity.UNCOMMON)
	assert_eq(copy.mods.size(), implicits + 1, "extra affixes are trimmed to the capped rarity")
	assert_eq(copy.item_level, 1)
	assert_true(copy.name.begins_with("Replica "))
	assert_false(MetaRules.replica(copy, 3).name.begins_with("Replica Replica"))
	assert_eq(MetaRules.replica(item, 3).rarity, Item.Rarity.EPIC, "even a tier 3 store can't copy a Legendary")


func test_outfit_applies_drills_perks_and_uses_up_p1_orders() -> void:
	var p := _fresh()
	p.residuals = 5000
	var coach := _retiree(p, &"fighter")
	coach["facility"] = "training_guild"
	_retiree(p, &"hunter")
	p.unlocks = {"signing_bonus": true, "union_rep": true, "writers_room": true}
	assert_true(p.buy_drill(&"vitality"))
	assert_true(p.buy_starting_skill(GameContent.generic_skills()[0]))
	assert_false(p.buy_preorder(0), "the Merch Store needs staff")
	assert_false(p.buy_loadout(&"potion"), "so does Craft Services")
	_retiree(p, &"")
	assert_true(p.hire(1, &"merch_store") and p.hire(2, &"craft_services"))
	assert_true(p.buy_preorder(0))
	assert_false(p.buy_preorder(1), "one pre-order per season")
	assert_true(p.buy_loadout(&"potion"))
	assert_true(p.buy_loadout(&"flaming_arrows"))
	var second := CharacterBuild.new()
	var extras2 := p.outfit(second, false)
	assert_eq(int(second.trained.get(&"vitality", 0)), 1, "every contestant gets the drills")
	assert_true(second.knows(GameContent.generic_skills()[0]))
	assert_eq([int(extras2.gold), int(extras2.bailouts), (extras2.items as Array).size()], [MetaRules.SIGNING_BONUS_GOLD, 1, 0],
		"perks for all; orders only for player 1")
	assert_eq([second.rerolls_left, second.banishes_left], [MetaRules.WRITERS_ROOM_CHARGES, MetaRules.WRITERS_ROOM_CHARGES],
		"the Writers' Room starts every contestant with a reroll and a banish")
	var first := CharacterBuild.new()
	var extras := p.outfit(first, true)
	assert_eq((extras.items as Array).size(), 1)
	assert_eq(int(extras.potions), 1)
	assert_eq(int(first.ammo.get(&"flaming_arrows", 0)), 10)
	assert_true(p.preorder.is_empty() and p.loadout.is_empty(), "orders are used up")


func test_tavern_needs_a_barman_and_serves_one_dish_a_season() -> void:
	assert_eq(MetaRules.validate_tavern_menu(), PackedStringArray(), "Tavern menu problems")
	var p := _fresh()
	p.residuals = 1000
	assert_true(p.tavern_blocker(&"staff_meal").contains("barman"), "closed without a barman")
	_retiree(p, &"fighter")
	assert_true(p.hire(0, &"tavern"))
	assert_eq(p.facility_tier(&"tavern"), 2, "the barman's stars set the tier")
	assert_true(p.tavern_blocker(&"chefs_special") != "", "tier 3 dishes need more stars")
	assert_true(p.tavern_blocker(&"no_such_dish") != "")
	assert_true(p.buy_tavern(&"hair_of_the_dog"))
	assert_eq(p.residuals, 1000 - int(MetaRules.TAVERN_MENU[&"hair_of_the_dog"].cost))
	assert_false(p.buy_tavern(&"staff_meal"), "one dish per season")
	var other := CharacterBuild.new()
	assert_eq(int(p.outfit(other, false).bailouts), 0, "only player 1 eats it")
	assert_eq(p.tavern_order, "hair_of_the_dog", "and player 2's outfit doesn't use it up")
	var first := CharacterBuild.new()
	assert_eq(int(p.outfit(first, true).bailouts), 1, "Hair of the Dog is an extra Bailout")
	assert_eq(p.tavern_order, "", "the order is eaten")
	assert_true(p.buy_tavern(&"staff_meal"), "a new season, a new order")
	var eater := CharacterBuild.new()
	p.outfit(eater, true)
	assert_eq(eater.boons, PackedStringArray(["damage +5%"]), "the dish goes on the build for the season")
	var plain := StatBlock.new(BalanceSim.CHARACTER.to_stats())
	var fed := StatBlock.new(BalanceSim.CHARACTER.to_stats())
	CharacterBuild.new().apply_to(plain, 1)
	eater.apply_to(fed, 1)
	assert_true(fed.get_value(StatBlock.DAMAGE) > plain.get_value(StatBlock.DAMAGE), "the boon raises damage")
	var copy := CharacterBuild.from_dict(JSON.parse_string(JSON.stringify(eater.to_dict())))
	assert_eq(copy.boons, eater.boons, "boons survive the run save")


func test_network_door_needs_every_key_and_pays_once() -> void:
	var p := _fresh()
	assert_false(p.open_network())
	assert_false(p.prop_master_open())
	p.series["gravemark"] = {"played": 1, "victories": 0, "best_floor": MetaRules.PROP_MASTER_FLOOR}
	assert_true(p.prop_master_open())
	for key in MetaRules.NETWORK_KEYS:
		p.grant_key(key)
	var fame := p.fame()
	assert_true(p.open_network())
	assert_eq(p.residuals, MetaRules.NETWORK_REWARD)
	assert_eq(p.fame(), fame + MetaRules.NETWORK_FAME)
	assert_false(p.open_network(), "only once")


func test_profile_round_trips_through_a_file() -> void:
	_cleanup()
	var p := Profile.new()
	p.path = TEMP_PATH
	p.residuals = 77
	p.record_season(GameContent.org(&"gravemark"), 3, 12, 1, 5, false)
	p.unlocks["goblin"] = true
	p.training["might"] = 2
	p.starting_skill = String(GameContent.generic_skills()[0])
	p.loadout["potion"] = 2
	p.tavern_order = "the_regular"
	_retiree(p, &"hunter")
	p.notes.record_kill(&"unpaid_intern", "Unpaid Intern")
	assert_true(p.notes.save(), "saving the notes saves the profile they live in")
	var loaded := Profile.load_from(TEMP_PATH, "")
	assert_eq(loaded.residuals, p.residuals)
	assert_eq(loaded.series_stats(&"gravemark"), p.series_stats(&"gravemark"))
	assert_true(loaded.unlocks.has("goblin"))
	assert_eq(loaded.drill_level(&"might"), 2)
	assert_eq(loaded.starting_skill, p.starting_skill)
	assert_eq(int(loaded.loadout.potion), 2)
	assert_eq(loaded.tavern_order, "the_regular")
	assert_eq(loaded.retirees.size(), 1)
	assert_eq(loaded.notes.kills_of(&"unpaid_intern"), 1)
	assert_eq(loaded.fame(), p.fame())
	assert_eq(loaded.path, TEMP_PATH)
	_cleanup()


func test_legacy_field_notes_migrate_into_a_grandfathered_profile() -> void:
	_cleanup()
	var notes := FieldNotes.new()
	notes.path = TEMP_LEGACY
	notes.record_kill(&"unpaid_intern", "Unpaid Intern")
	assert_true(notes.save())
	var p := Profile.load_from(TEMP_PATH, TEMP_LEGACY)
	assert_true(p.grandfathered)
	assert_eq(p.notes.kills_of(&"unpaid_intern"), 1)
	assert_eq(p.path, TEMP_PATH, "it saves to the new file")
	var fresh := Profile.load_from(TEMP_PATH, "")
	assert_false(fresh.grandfathered, "a brand-new career is not grandfathered")
	var file := FileAccess.open(TEMP_PATH, FileAccess.WRITE)
	file.store_string("{ not json")
	file.close()
	assert_eq(Profile.load_from(TEMP_PATH, "").residuals, 0, "an unreadable profile starts fresh")
	_cleanup()


func test_unpersisted_profiles_never_write() -> void:
	_cleanup()
	var p := Profile.automated()
	p.path = TEMP_PATH
	assert_false(p.save())
	assert_false(p.notes.save())
	assert_false(FileAccess.file_exists(TEMP_PATH))


func test_retiree_names_are_stable_per_seed() -> void:
	assert_eq(MetaRules.retiree_name(&"goblin", 4), MetaRules.retiree_name(&"goblin", 4))
	assert_false(MetaRules.retiree_name(&"human", 1).is_empty())
	assert_false(MetaRules.bark(&"training_guild", 0) == MetaRules.bark(&"training_guild", 1))


func test_wipe_deletes_the_career_and_starts_a_fresh_locked_profile() -> void:
	var run_path := "user://test_profile_run_save.json"
	var old_active := Profile.active
	var old_notes := FieldNotes.active
	var old_run := RunState.current
	var rich := Profile.new()
	rich.path = TEMP_PATH
	rich.grandfathered = true
	rich.residuals = 900
	rich.save()
	for path: String in [TEMP_LEGACY, run_path]:
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string("{}")
		f.close()
	var fresh := Profile.wipe(TEMP_PATH, TEMP_LEGACY, run_path)
	assert_false(FileAccess.file_exists(TEMP_LEGACY), "pre-M5 notes deleted, so they can't re-migrate")
	assert_false(FileAccess.file_exists(run_path), "saved season deleted")
	assert_true(Profile.active == fresh and FieldNotes.active == fresh.notes, "the fresh profile is the active one")
	assert_true(RunState.current == null)
	var reloaded := Profile.load_from(TEMP_PATH, TEMP_LEGACY)
	assert_eq(reloaded.residuals, 0, "the saved profile is empty")
	assert_false(reloaded.grandfathered, "everything is locked again")
	Profile.active = old_active
	FieldNotes.active = old_notes
	RunState.current = old_run
	_cleanup()


func test_retirement_records_what_they_wore() -> void:
	var p := _fresh()
	var r := _retiree(p, &"fighter")
	var wear: Dictionary = r.get("wear", {})
	assert_eq(wear.get("weapon"), "rusty_longsword", "the class weapon")
	assert_eq(wear.size(), 2, "the weapon and the epic find")

func test_the_lot_suggests_a_next_step() -> void:
	var p := _fresh()
	assert_true(p.next_step().contains("Stage Door"), "first: film a season")
	p.seasons = 1
	p.residuals = 10
	assert_true(p.next_step().begins_with("Saving for"), "then: what the cheapest unlock costs")
	p.residuals = 5000
	assert_true(p.next_step().contains("You can afford"))
