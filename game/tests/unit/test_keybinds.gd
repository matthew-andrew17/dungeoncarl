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


func test_pad_bindings_rebind_and_steal_within_the_pad_table() -> void:
	_fresh()
	var x := "pad:%d" % JOY_BUTTON_X
	assert_true(Keybinds.pad_bindings(&"attack").has(x))
	assert_true(Keybinds.set_binding(&"dodge", 1, x))
	assert_eq(Keybinds.pad_bindings(&"dodge")[1], x)
	assert_false(Keybinds.pad_bindings(&"attack").has(x), "one button never triggers two actions")
	assert_eq(Keybinds.bindings(&"attack"), Keybinds.defaults(&"attack"), "keyboard slots untouched")
	assert_false(Keybinds.set_binding(&"dodge", 0, "pad:%d" % JOY_BUTTON_START), "START is reserved for pause / join")


func test_pad_events_match_buttons_and_triggers() -> void:
	_fresh()
	var b := InputEventJoypadButton.new()
	b.button_index = JOY_BUTTON_BACK
	b.pressed = true
	assert_true(Keybinds.matches(&"character", b))
	assert_false(Keybinds.matches(&"attack", b))
	var trigger := InputEventJoypadMotion.new()
	trigger.axis = JOY_AXIS_TRIGGER_RIGHT
	trigger.axis_value = 0.9
	assert_eq(Keybinds.pad_code_for_event(trigger), "axis:%d" % JOY_AXIS_TRIGGER_RIGHT)
	assert_eq(Keybinds.code_label("axis:%d" % JOY_AXIS_TRIGGER_RIGHT), "RT")
	trigger.axis_value = 0.2
	assert_eq(Keybinds.pad_code_for_event(trigger), "", "a light touch isn't a bind")


func test_quick_action_legend_names_the_same_actions_on_both_devices() -> void:
	Keybinds.path = ""
	Keybinds.reset_defaults()
	var ids := Keybinds.dpad_action_ids()
	var names := Keybinds.dpad_actions()
	assert_eq(ids.size(), 4)
	assert_eq(ids[0], &"potion", "d-pad up drinks")
	for i in 4:
		assert_eq(ids[i] == &"", names[i] == "", "a named direction has an action")
		if ids[i] != &"":
			assert_true(Keybinds.prompt_label(ids[i], false) != "unbound", "%s has a key too" % ids[i])
