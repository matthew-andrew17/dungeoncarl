extends TestCase


## Works on in-memory defaults (path cleared) so the player's saved bindings are never touched.
func _fresh() -> void:
	Keybinds.path = ""
	Keybinds.reset_defaults()


func test_rebinding_steals_the_input_from_other_actions() -> void:
	_fresh()
	var e := "key:%d" % KEY_E
	assert_true(Keybinds.bindings(&"interact").has(e))
	assert_true(Keybinds.set_binding(&"potion", 1, e))
	assert_eq(Keybinds.bindings(&"potion")[1], e)
	assert_false(Keybinds.bindings(&"interact").has(e), "one key never triggers two actions")


func test_reserved_keys_cannot_be_bound() -> void:
	_fresh()
	var before := Keybinds.bindings(&"dodge")
	assert_false(Keybinds.set_binding(&"dodge", 0, "key:%d" % KEY_ESCAPE))
	assert_eq(Keybinds.bindings(&"dodge"), before)


func test_events_map_to_codes_and_matches() -> void:
	_fresh()
	var key := InputEventKey.new()
	key.physical_keycode = KEY_TAB
	key.pressed = true
	assert_eq(Keybinds.code_for_event(key), "key:%d" % KEY_TAB)
	assert_true(Keybinds.matches(&"map", key))
	key.echo = true
	assert_false(Keybinds.matches(&"map", key), "echoes don't retrigger")
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_RIGHT
	mouse.pressed = true
	assert_true(Keybinds.matches(&"skill_1", mouse))
	assert_eq(Keybinds.code_label("mouse:%d" % MOUSE_BUTTON_RIGHT), "RMB")


func test_clearing_a_slot_and_reset() -> void:
	_fresh()
	Keybinds.set_binding(&"attack", 0, "")
	assert_eq(Keybinds.bindings(&"attack")[0], "")
	assert_eq(Keybinds.short_label(&"attack"), "J")
	Keybinds.reset_defaults()
	assert_eq(Keybinds.bindings(&"attack"), Keybinds.defaults(&"attack"))
