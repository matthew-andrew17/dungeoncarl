extends TestCase
## Season storylines (StoryBook, data/stories) and the floor's story prop cell.


func test_every_story_file_is_valid() -> void:
	var books := StoryBook.all()
	assert_true(books.size() >= 2, "a story per show")
	for book in books:
		var org := GameContent.org(book.org)
		assert_eq(org.id, book.org, "story %s names a real org" % book.org)
		var errors := book.validate(org.season_floors, org)
		assert_true(errors.is_empty(), "%s" % errors)


func test_every_org_has_a_story() -> void:
	for org: OrgDefinition in GameContent.org_list():
		assert_false(StoryBook.load_for(org.id).is_empty(), "%s has a storyline" % org.id)


func test_one_story_beat_per_floor() -> void:
	var book := StoryBook.load_for(&"velocorp")
	var beat := book.floor_beat(2)
	assert_true(beat.begins_with(str(book.chapter(2).intro)), "the floor's beat is its intro")
	assert_true(beat.ends_with("GOAL: " + book.objective(2)), "and its goal")
	assert_false(beat.contains("Previously on"), "no recap: the plot moves once per floor")
	assert_true(book.found_beat(1).begins_with(str(book.chapter(1).found)))
	assert_true(book.found_beat(1).contains("NEXT: "), "finding the prop teases the next floor")
	assert_false(book.found_beat(book.chapters.size()).contains("NEXT: "), "the last floor has no tease")
	assert_eq(book.floor_beat(99), "", "no chapter past the season")
	assert_eq(book.entry_id(3), "story_velocorp_3")
	assert_true(StoryBook.load_for(&"no_such_show").is_empty())


func test_seasons_are_numbered_in_order() -> void:
	for org: OrgDefinition in GameContent.org_list():
		var count := StoryBook.season_count(org.id)
		assert_true(count >= 1, "%s has a season" % org.id)
		for n in range(1, count + 1):
			assert_eq(StoryBook.load_for(org.id, n).written, n, "%s season %d is numbered %d" % [org.id, n, n])


func test_reruns_keep_the_season_number_and_get_harder() -> void:
	var first := StoryBook.load_for(&"velocorp", 1)
	var rerun := StoryBook.load_for(&"velocorp", 1, 2)
	assert_false(first.is_rerun())
	assert_eq(first.season_label(), "Season 1: %s" % first.title)
	assert_eq(rerun.written, 1)
	assert_eq(rerun.rerun, 2)
	assert_eq(rerun.title, first.title)
	assert_eq(rerun.season_label(), "Season 1: %s (Rerun 2)" % first.title, "a rerun keeps its season number")
	assert_eq(rerun.level_bonus(), first.level_bonus() + 2 * StoryBook.RERUN_LEVEL)
	assert_true(rerun.health_mult() > first.health_mult() and rerun.damage_mult() > first.damage_mult())
	assert_almost(rerun.reward_mult(), 1.0 + 2 * StoryBook.RERUN_REWARD)
	assert_eq(rerun.entry_id(1), first.entry_id(1), "reruns file the same pages")
	# Past the last written season (how older saves counted reruns): the last one, rerun.
	var count := StoryBook.season_count(&"velocorp")
	var past := StoryBook.load_for(&"velocorp", count + 1)
	assert_eq(past.written, count)
	assert_eq(past.rerun, 1)
	assert_eq(StoryBook.load_for(&"velocorp", 1, 99).rerun, StoryBook.MAX_RERUN, "reruns top out")


func test_reruns_open_with_wins_and_pay_more() -> void:
	var p := Profile.new()
	var count := StoryBook.season_count(&"velocorp")
	assert_eq(p.rerun_cap(&"velocorp", 1), 0, "nothing to rerun before a win")
	assert_eq(p.default_rerun(&"velocorp"), 0)
	p.series["velocorp"] = {"played": 3, "victories": count, "best_floor": 5}
	assert_eq(p.story_season(&"velocorp"), count, "no further than the last written season")
	assert_eq(p.rerun_cap(&"velocorp", count), 1, "a win opens Rerun 1")
	assert_eq(p.default_rerun(&"velocorp"), 1, "once every season is won, the career airs the hardest rerun")
	p.series["velocorp"].victories = count + 30
	assert_eq(p.rerun_cap(&"velocorp", 1), StoryBook.MAX_RERUN)
	var velocorp := GameContent.org(&"velocorp")
	var plain := Profile.new().record_season(velocorp, 5, 60, 3, 9, true)
	var q := Profile.new()
	var encore := q.record_season(velocorp, 5, 60, 3, 9, true, 2)
	assert_true(int(encore.residuals) > int(plain.residuals), "a rerun pays more Residuals")
	assert_true(int(encore.fame_after) > int(plain.fame_after), "a won rerun adds Fame")
	assert_eq(int(q.series_stats(&"velocorp").best_rerun), 2)


func test_a_season_can_shoot_on_its_own_sets() -> void:
	var org := GameContent.org(&"velocorp")
	var plain := StoryBook.load_for(&"velocorp")
	for d in range(1, org.season_floors + 1):
		assert_eq(plain.biome_for(org, d), org.biome_for(d), "no biome list: the org's sets")
	var mix := StoryBook.from_dict({"season": 2, "biomes": ["cubicle_farm", "sewers"]}, &"velocorp")
	assert_eq(mix.biome_for(org, 1).id, &"cubicle_farm")
	assert_eq(mix.biome_for(org, org.season_floors).id, &"sewers")
	assert_eq(mix.biomes(org).size(), 2)
	assert_eq(mix.entry_id(3), "story_velocorp_s2_3", "later seasons get their own Notebook ids")
	assert_true(" ".join(StoryBook.from_dict({"season": 2, "biomes": ["nowhere"]}, &"x").validate()).contains("unknown biome nowhere"))


func test_the_next_season_follows_wins() -> void:
	var profile := Profile.new()
	assert_eq(profile.story_season(&"velocorp"), 1)
	profile.series["velocorp"] = {"played": 3, "victories": 1, "best_floor": 5}
	assert_eq(profile.story_season(&"velocorp"), mini(2, StoryBook.season_count(&"velocorp")))
	assert_eq(profile.story_season(&"gravemark"), 1, "each show keeps its own season")
	var run := RunState.create(5, GameContent.org(&"velocorp"), 2, 3)
	run.story_found.append(3)
	run.premiered = true
	var again := RunState.from_dict(run.to_dict())
	assert_eq(again.story_season, 2)
	assert_eq(again.story_rerun, 3)
	assert_eq(again.story_found, [3] as Array[int])
	assert_true(again.premiered)
	var old := run.to_dict()
	old.erase("story_season")
	old.erase("story_rerun")
	old.erase("story_found")
	old.erase("premiered")
	var legacy := RunState.from_dict(old)
	assert_eq(legacy.story_season, 1, "older saves play season 1")
	assert_eq(legacy.story_rerun, 0)
	assert_false(legacy.premiered)


func test_validator_catches_broken_stories() -> void:
	var book := StoryBook.from_dict({"org": "x", "title": "T", "finale": "F", "cast": [{"name": "n", "role": "r", "line": "l"},
		{"name": "m", "role": "r", "line": "l", "look": "mime"}, {"name": "o", "role": "r", "line": "l", "sprite": "nobody"}], "chapters": [
		{"title": "a", "intro": "i", "found": "f", "cliffhanger": "c", "prop": {"kind": "memo", "title": "m", "text": "t"}},
		{"title": "b", "intro": "i", "found": "f", "prop": {"kind": "napkin", "title": "m", "text": "t"}},
		{"title": "c", "intro": "i", "found": "f", "cliffhanger": "dangling", "prop": {"kind": "memo", "title": "m", "text": "t"}}]})
	var errors := " ".join(book.validate(4))
	assert_true(errors.contains("3 chapters for a 4-floor season"), errors)
	assert_true(errors.contains("chapter 2: missing cliffhanger"), errors)
	assert_true(errors.contains("prop kind"), errors)
	assert_true(errors.contains("chapter 3: the last chapter ends in the finale"), errors)
	assert_true(errors.contains("missing premise"), errors)
	assert_true(errors.contains("n needs a portrait"), errors)
	assert_true(errors.contains("m look must be one of"), errors)
	assert_true(errors.contains("o has an unknown sprite nobody"), errors)
	assert_true(errors.contains("chapter 1: missing objective"), errors)
	var wrong_set := StoryBook.load_for(&"velocorp")
	var floor_one := wrong_set.chapters[0].duplicate()
	floor_one["set"] = "cubicle_farm"
	wrong_set.chapters[0] = floor_one
	assert_true(" ".join(wrong_set.validate(5, GameContent.org(&"velocorp"))).contains("the story must follow the floors"),
		"a chapter set on the wrong floor is caught")


func test_story_cell_is_reachable_free_and_deterministic() -> void:
	for org: OrgDefinition in GameContent.org_list():
		for depth in range(1, org.season_floors + 1):
			var biome := org.biome_for(depth)
			for s in 12:
				var plan := FloorGenerator.new(biome, org).generate(depth, 100 + s)
				var where := "%s depth %d seed %d" % [org.id, depth, 100 + s]
				assert_true(plan.story_cell.x >= 0, "%s: has a story cell" % where)
				assert_true(plan.layout().is_walkable(plan.story_cell), "%s: on the floor" % where)
				assert_true(plan.story_cell != plan.start_cell and plan.story_cell != plan.stairs_cell, where)
				for p in plan.props:
					assert_true(p.cell != plan.story_cell, "%s: not under a prop" % where)
				var room := plan.room_at(plan.story_cell)
				assert_true(room >= 0 and not plan.rooms[room].get("hidden", false), "%s: in a visible room" % where)
				assert_true(room != plan.green_room and room != plan.guild_room, "%s: not in a safe room" % where)
				assert_eq(FloorGenerator.new(biome, org).generate(depth, 100 + s).story_cell, plan.story_cell, where)


func test_exits_follow_the_sets_elevation() -> void:
	# Velocorp climbs out of the sewers into the office; Gravemark goes down from the manor into the ossuary.
	var velocorp := GameContent.org(&"velocorp")
	var gravemark := GameContent.org(&"gravemark")
	for org: OrgDefinition in [velocorp, gravemark]:
		var story := StoryBook.load_for(org.id)
		for depth in range(1, org.season_floors + 1):
			var here := story.biome_for(org, depth).elevation
			var up := story.exit_goes_up(org, depth)
			if depth < org.season_floors:
				var next := story.biome_for(org, depth + 1).elevation
				if next != here:
					assert_eq(up, next > here, "%s floor %d heads toward the next set" % [org.id, depth])
	assert_true(StoryBook.load_for(&"velocorp").exit_goes_up(velocorp, 1), "the sewers' exits climb toward the office")
	assert_false(StoryBook.load_for(&"gravemark").exit_goes_up(gravemark, 1), "the manor's exits go down to the ossuary")


func test_route_lists_the_levels_in_order() -> void:
	var org := GameContent.org(&"velocorp")
	var legs := StoryBook.load_for(&"velocorp").route(org)
	assert_eq(legs.size(), 2)
	assert_eq(legs[0].from, 1)
	assert_eq((legs[0].biome as BiomeDefinition).id, &"sewers", "Velocorp opens in the Sewers")
	assert_eq(legs[-1].to, org.season_floors)
	assert_eq(int(legs[1].from), int(legs[0].to) + 1, "legs are contiguous")


func test_every_set_ends_with_its_boss_and_has_one_guild_hall() -> void:
	# Playtest 2026-12-07: the first set's boss never appeared, and a Guild Hall on every floor was too many.
	for org: OrgDefinition in GameContent.org_list():
		var book := StoryBook.load_for(org.id)
		var bosses: Array[StringName] = []
		var guilds := {}
		for d in range(1, org.season_floors + 1):
			var here := book.biome_for(org, d)
			if book.is_boss_floor(org, d):
				bosses.append(here.boss.id)
				assert_false(book.has_guild(org, d), "%s floor %d: no Guild Hall on a boss floor" % [org.id, d])
			if book.has_guild(org, d):
				assert_true(d >= org.casting_call_floor, "%s floor %d: Guild Halls start at the Casting Call" % [org.id, d])
				assert_false(guilds.has(here.id), "%s: one Guild Hall per set (%s)" % [org.id, here.id])
				guilds[here.id] = d
		assert_true(book.is_boss_floor(org, org.season_floors), "%s: the finale has a boss" % org.id)
		for b: BiomeDefinition in org.biomes:
			assert_true(bosses.has(b.boss.id), "%s: %s's boss (%s) appears" % [org.id, b.id, b.boss.id])
		assert_eq(guilds.size(), org.biomes.size(), "%s: a Guild Hall in every set %s" % [org.id, guilds])
