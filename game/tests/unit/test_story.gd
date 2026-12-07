extends TestCase
## Season storylines (StoryBook, data/stories) and the floor's story prop cell.


func test_every_story_file_is_valid() -> void:
	var books := StoryBook.all()
	assert_true(books.size() >= 2, "a story per show")
	for book in books:
		var org := GameContent.org(book.org)
		assert_eq(org.id, book.org, "story %s names a real org" % book.org)
		var errors := book.validate(org.season_floors)
		assert_true(errors.is_empty(), "%s" % errors)


func test_every_org_has_a_story() -> void:
	for org: OrgDefinition in GameContent.org_list():
		assert_false(StoryBook.load_for(org.id).is_empty(), "%s has a storyline" % org.id)


func test_intro_lines_recap_the_last_cliffhanger() -> void:
	var book := StoryBook.load_for(&"velocorp")
	assert_eq(book.intro_lines(1).size(), 1, "the first episode has nothing to recap")
	var second := book.intro_lines(2)
	assert_eq(second.size(), 2)
	assert_true(second[0].begins_with("Previously on %s:" % book.title))
	assert_true(second[0].ends_with(str(book.chapter(1).cliffhanger)))
	assert_eq(second[1], str(book.chapter(2).intro))
	assert_true(book.intro_lines(99).is_empty(), "no chapter past the season")
	assert_eq(book.entry_id(3), "story_velocorp_3")
	assert_true(StoryBook.load_for(&"no_such_show").is_empty())


func test_validator_catches_broken_stories() -> void:
	var book := StoryBook.from_dict({"org": "x", "title": "T", "finale": "F", "chapters": [
		{"title": "a", "intro": "i", "found": "f", "cliffhanger": "c", "prop": {"kind": "memo", "title": "m", "text": "t"}},
		{"title": "b", "intro": "i", "found": "f", "prop": {"kind": "napkin", "title": "m", "text": "t"}},
		{"title": "c", "intro": "i", "found": "f", "cliffhanger": "dangling", "prop": {"kind": "memo", "title": "m", "text": "t"}}]})
	var errors := " ".join(book.validate(4))
	assert_true(errors.contains("3 chapters for a 4-floor season"), errors)
	assert_true(errors.contains("chapter 2: missing cliffhanger"), errors)
	assert_true(errors.contains("prop kind"), errors)
	assert_true(errors.contains("chapter 3: the last chapter ends in the finale"), errors)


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
