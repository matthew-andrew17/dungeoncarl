extends TestCase
## Contestant Orientation: the tip data, picking unseen tips, control tokens and the profile's memory.

const TEMP_PATH := "user://test_orientation_profile.json"


func test_tip_data_is_valid() -> void:
	var tips := Orientation.load_tips(Orientation.DEFAULT_PATH)
	assert_true(tips.size() >= 30, "the Rulebook has the run and meta tips")
	assert_eq(Orientation.validate(tips, Keybinds.actions()), PackedStringArray())


func test_every_chapter_and_core_moment_has_a_tip() -> void:
	var tips := Orientation.load_tips(Orientation.DEFAULT_PATH)
	for chapter: String in Orientation.CHAPTERS:
		assert_true(tips.any(func(t: Dictionary) -> bool: return t.chapter == chapter), "chapter %s has tips" % chapter)
	for event: String in ["first_floor", "enemy_seen", "level_up", "casting_call", "green_room", "season_over", "lot", "title"]:
		assert_false(Orientation.unseen_for(event, {}, tips).is_empty(), "%s shows a tip" % event)


func test_validator_catches_bad_tips() -> void:
	var bad: Array[Dictionary] = [
		{"id": "a", "event": "first_floor", "voice": "system", "chapter": "Basics", "title": "A", "text": "Press {jump}."},
		{"id": "a", "event": "nope", "voice": "narrator", "chapter": "Lore", "title": "", "text": "x"},
	]
	var text := " | ".join(Orientation.validate(bad, Keybinds.actions()))
	for needle in ["unknown control {jump}", "duplicate id", "unknown event", "voice", "chapter", "title and a text"]:
		assert_true(text.contains(needle), "reports: %s" % needle)


func test_unseen_tips_skip_the_ones_already_shown() -> void:
	var tips: Array[Dictionary] = [
		{"id": "one", "event": "lot"}, {"id": "two", "event": "lot"}, {"id": "three", "event": "title"},
	]
	assert_eq(Orientation.unseen_for("lot", {}, tips).map(func(t: Dictionary) -> String: return t.id), ["one", "two"])
	assert_eq(Orientation.unseen_for("lot", {"one": true}, tips).map(func(t: Dictionary) -> String: return t.id), ["two"])
	assert_true(Orientation.unseen_for("boss", {}, tips).is_empty())


func test_controls_are_filled_in() -> void:
	assert_eq(Orientation.tokens("Press {dodge}, then {attack}."), PackedStringArray(["dodge", "attack"]))
	var out := Orientation.format("Press {dodge} or {dodge}. {move}!", func(t: String) -> String: return "<%s>" % t.to_upper())
	assert_eq(out, "Press <DODGE> or <DODGE>. <MOVE>!")
	assert_eq(Orientation.format("No controls here.", func(_t: String) -> String: return "?"), "No controls here.")


func test_profile_remembers_tips_across_saves() -> void:
	var p := Profile.new()
	p.path = TEMP_PATH
	assert_true(p.see_tip("basics"))
	assert_false(p.see_tip("basics"), "a tip is shown once")
	assert_true(p.save())
	var loaded := Profile.load_from(TEMP_PATH, "")
	assert_true(loaded.tips_seen.has("basics"), "seen tips survive a reload")
	loaded.reset_tips()
	assert_true(loaded.see_tip("basics"), "after a reset the tip shows again")
	DirAccess.remove_absolute(TEMP_PATH)
	var old := Profile.from_dict({"version": 1, "residuals": 5})
	assert_true(old.tips_seen.is_empty(), "profiles from before Orientation start with every tip unseen")
