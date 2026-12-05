extends TestCase

const TIERS := [
	{"id": "a", "counter": "kills", "at": 1, "title": "A", "text": "a"},
	{"id": "b", "counter": "kills", "at": 3, "title": "B", "text": "b"},
	{"id": "c", "counter": "crates", "at": 2, "title": "C", "text": "c"},
]
const TEMP_PATH := "user://test_field_notes.json"


func test_tiers_unlock_once_when_their_counter_crosses_the_threshold() -> void:
	var book := AchievementBook.new()
	assert_eq(_ids(book.add(&"kills", 1, TIERS)), ["a"])
	assert_eq(_ids(book.add(&"kills", 1, TIERS)), [], "between tiers nothing unlocks")
	assert_eq(_ids(book.add(&"crates", 5, TIERS)), ["c"], "only the matching counter is checked")
	assert_eq(_ids(book.add(&"kills", 10, TIERS)), ["b"], "a big jump still unlocks, once")
	assert_eq(_ids(book.add(&"kills", 10, TIERS)), [])
	assert_eq(book.count(&"kills"), 22)


func test_book_round_trips_through_a_dictionary() -> void:
	var book := AchievementBook.new()
	book.add(&"kills", 4, TIERS)
	book.unlock(&"combo_meal")
	var copy := AchievementBook.from_dict(JSON.parse_string(JSON.stringify(book.to_dict())))
	assert_eq(copy.count(&"kills"), 4)
	assert_true(copy.is_unlocked(&"b"))
	assert_true(copy.is_unlocked(&"combo_meal"))
	assert_false(copy.unlock(&"a"), "already unlocked after loading")


func test_achievement_data_is_valid() -> void:
	assert_eq(Achievements.validate(Achievements.RUN), PackedStringArray())
	assert_eq(Achievements.validate(Achievements.CAREER), PackedStringArray())
	var bad := [
		{"id": "x", "counter": "kills", "at": 5, "title": "X", "text": "x"},
		{"id": "x", "counter": "kills", "at": 2, "title": "", "text": "y"},
		{"id": "z", "counter": "vibes", "at": 1, "title": "Z", "text": "z"},
	]
	var text := " | ".join(Achievements.validate(bad))
	for expected: String in ["duplicate or missing id 'x'", "above the previous tier", "title and text are required", "unknown counter 'vibes'"]:
		assert_true(text.contains(expected), "expected '%s' in: %s" % [expected, text])


func test_field_notes_track_first_sightings_kills_and_discoveries() -> void:
	var notes := FieldNotes.new()
	assert_true(notes.record_seen(&"unpaid_intern", "Unpaid Intern"), "first sighting")
	assert_false(notes.record_seen(&"unpaid_intern", "Unpaid Intern"))
	notes.record_kill(&"sewer_spitter", "Sewer Spitter")
	assert_true(notes.has_seen(&"sewer_spitter"), "a kill counts as a sighting")
	assert_eq(notes.kills_of(&"sewer_spitter"), 1)
	assert_eq(notes.species_count(), 2)
	assert_true(notes.record_discovery("crate"))
	assert_false(notes.record_discovery("crate"))


func test_field_notes_save_and_load() -> void:
	var notes := FieldNotes.new()
	notes.path = TEMP_PATH
	notes.record_kill(&"unpaid_intern", "Unpaid Intern")
	notes.record_discovery("lockbox")
	assert_true(notes.record_skill(&"grenade"), "first time the skill is seen")
	assert_false(notes.record_skill(&"grenade"))
	notes.career.add(&"kills", 100, Achievements.CAREER)
	assert_true(notes.save())
	var loaded := FieldNotes.load_from(TEMP_PATH)
	assert_eq(loaded.kills_of(&"unpaid_intern"), 1)
	assert_true(loaded.discoveries.has("lockbox"))
	assert_true(loaded.has_skill(&"grenade"), "seen skills persist")
	assert_false(loaded.has_skill(&"war_cry"))
	assert_true(loaded.career.is_unlocked(&"repeat_offender"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP_PATH))


func test_field_notes_survive_a_corrupt_or_missing_file() -> void:
	var missing := FieldNotes.load_from("user://does_not_exist.json")
	assert_eq(missing.species_count(), 0)
	var file := FileAccess.open(TEMP_PATH, FileAccess.WRITE)
	file.store_string("{ not json")
	file.close()
	var corrupt := FieldNotes.load_from(TEMP_PATH)
	assert_eq(corrupt.species_count(), 0, "unreadable notes start fresh instead of crashing")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP_PATH))


func test_unpersisted_notes_never_write() -> void:
	var notes := FieldNotes.new()
	notes.path = TEMP_PATH
	notes.persist = false
	assert_false(notes.save())
	assert_false(FileAccess.file_exists(TEMP_PATH))


func _ids(defs: Array[Dictionary]) -> Array:
	return defs.map(func(d: Dictionary) -> String: return str(d.id))

func test_every_notebook_entry_sits_in_exactly_one_chapter() -> void:
	var seen := {}
	for chapter: Array in FieldNotes.CHAPTERS:
		for id: String in chapter[1]:
			assert_true(FieldNotes.NOTEBOOK.has(id), "chapter lists unknown entry %s" % id)
			assert_false(seen.has(id), "%s is in two chapters" % id)
			seen[id] = true
	assert_eq(seen.size(), FieldNotes.NOTEBOOK.size())
