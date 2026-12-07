extends TestCase
## Run loop v0: run state save/resume, the strike timer, the Green Room shop and org data.

const TEMP_PATH := "user://test_run_save.json"
const VELOCORP := "res://data/orgs/velocorp.tres"


func _org() -> OrgDefinition:
	return load(VELOCORP)


func test_org_data_is_valid() -> void:
	assert_eq(_org().validate(), PackedStringArray())


func test_org_ramp_grows_with_depth() -> void:
	var org := _org()
	assert_almost(org.enemy_health_scale(1), org.enemy_health_mult)
	assert_true(org.enemy_health_scale(5) > org.enemy_health_scale(4), "health ramps")
	assert_true(org.enemy_damage_scale(5) > org.enemy_damage_scale(1), "damage ramps")
	assert_true(org.strike_time(5) > org.strike_time(1), "deeper floors get more time")
	# The post-tutorial step: a level-2 pack is tougher on floor 2 than the same pack on floor 1.
	assert_almost(org.enemy_health_scale(2, 1) * (1.0 + org.post_tutorial_health), org.enemy_health_scale(2, 2))
	assert_almost(org.enemy_damage_scale(2, 1) * (1.0 + org.post_tutorial_damage), org.enemy_damage_scale(2))


func test_org_validator_reports_problems() -> void:
	var org := OrgDefinition.new()
	org.season_floors = 0
	org.loot_mult = 0.0
	org.floor_size_mult = 0.5
	org.base_timer = 30.0
	org.health_per_depth = -0.1
	org.casting_call_floor = 0
	var text := " | ".join(org.validate())
	for expected: String in ["id and display_name", "cancelled_line", "season_floors", "loot_mult",
			"too small", "not generous", "can't go down", "casting_call_floor"]:
		assert_true(text.contains(expected), "expected '%s' in: %s" % [expected, text])


func test_run_state_round_trips_through_save() -> void:
	var run := RunState.create(1234, _org())
	run.depth = 3
	run.elapsed = 412.5
	run.add_stat("kills", 57)
	var p := run.player(1)
	p.gold = 88
	p.xp = 140
	p.potions = 2
	run.checkpoint.spawn = "green_room"
	run.checkpoint.dead = ["0:1", "boss"]
	run.checkpoint.fog = RunState.pack_bytes(PackedByteArray([0, 1, 1, 2, 0, 1]))
	run.checkpoint.timer_left = 99.5
	var book := AchievementBook.new()
	book.add(&"kills", 57, Achievements.RUN)
	run.achievements = book.to_dict()
	assert_true(run.save(TEMP_PATH))
	var loaded := RunState.load_from(TEMP_PATH)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP_PATH))
	assert_true(loaded != null)
	assert_eq([loaded.run_seed, loaded.depth, loaded.org_id, loaded.season_floors], [1234, 3, &"velocorp", 5])
	assert_almost(loaded.elapsed, 412.5)
	assert_eq(loaded.stats.kills, 57)
	assert_eq(loaded.players.size(), 2, "player records up to the highest index exist")
	assert_eq([loaded.players[1].gold, loaded.players[1].xp, loaded.players[1].potions], [88, 140, 2])
	assert_eq(loaded.players[0].bailouts, _org().bailouts)
	assert_eq(loaded.checkpoint.spawn, "green_room")
	assert_eq(loaded.checkpoint.dead, ["0:1", "boss"])
	assert_eq(RunState.unpack_bytes(loaded.checkpoint.fog), PackedByteArray([0, 1, 1, 2, 0, 1]))
	assert_true(AchievementBook.from_dict(loaded.achievements).count(&"kills") == 57)


func test_begin_floor_resets_the_checkpoint() -> void:
	var run := RunState.create(1, _org())
	run.checkpoint.dead = ["1:0"]
	run.begin_floor(run.season_floors)
	assert_eq(run.checkpoint.dead, [])
	assert_eq(run.checkpoint.spawn, "start")
	assert_true(run.is_final_floor())


func test_bad_saves_are_ignored() -> void:
	assert_true(RunState.load_from("user://does_not_exist.json") == null)
	var file := FileAccess.open(TEMP_PATH, FileAccess.WRITE)
	file.store_string("{ not json")
	file.close()
	assert_true(RunState.load_from(TEMP_PATH) == null, "corrupt file")
	assert_true(RunState.from_dict({"version": RunState.VERSION + 1, "seed": 1, "checkpoint": {}}) == null, "other version")
	RunState.delete_save(TEMP_PATH)
	assert_false(RunState.has_save(TEMP_PATH))


func test_unpersisted_runs_never_write() -> void:
	var run := RunState.create(1, _org())
	run.persist = false
	assert_false(run.save(TEMP_PATH))
	assert_false(FileAccess.file_exists(TEMP_PATH))


func test_strike_clock_warns_once_and_expires() -> void:
	var clock := StrikeClock.new(130.0)
	var crossed: Array[int] = []
	for i in 140:
		crossed.append_array(clock.tick(1.0))
	assert_eq(crossed, [120, 60, 30, 10, 0] as Array[int])
	assert_true(clock.is_overtime())
	assert_eq(clock.tick(1.0), [] as Array[int], "no repeats in overtime")
	clock.extend(60.0)
	assert_false(clock.is_overtime(), "an extension ends overtime")
	assert_eq(clock.tick(1.0), [] as Array[int])


func test_strike_clock_resumes_without_replaying_warnings() -> void:
	var clock := StrikeClock.new(400.0, 45.0)
	assert_eq(clock.tick(20.0), [30] as Array[int])
	assert_eq(StrikeClock.format(65.2), "1:06")
	assert_eq(StrikeClock.format(-3.0), "0:00")


func test_shop_prices_scale_with_depth_and_org() -> void:
	assert_eq(ShopCatalog.validate(), PackedStringArray())
	var potion := ShopCatalog.find("potion")
	assert_false(potion.is_empty())
	assert_true(ShopCatalog.price(potion, 5) > ShopCatalog.price(potion, 1), "deeper is pricier")
	assert_eq(ShopCatalog.price(potion, 1, 2.0), ShopCatalog.price(potion, 1) * 2)
	assert_true(ShopCatalog.find("time_machine").is_empty())
	for id: String in ["reroll", "banish"]:
		assert_true(int(ShopCatalog.find(id).get("max", 0)) > 0, "the Concierge sells level-up %ss, a few at a time" % id)
