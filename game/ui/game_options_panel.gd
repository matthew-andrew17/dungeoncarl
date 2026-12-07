class_name GameOptionsPanel
extends SettingsPanel
## Options > Game (title screen): reset the career to zero, reset every setting and binding, and the
## Dev tools switch. With Dev tools on, the season launcher: pick show, species, class, floor, level,
## gold, items, skill ranks, ammo, bailouts and god mode, then jump straight in (or into The Lot).

## The title screen starts the season / goes to The Lot (it owns the scene change).
signal launch_requested(cfg: Dictionary)
signal lot_requested
## The career was wiped (the title screen rebuilds itself: no Continue, fresh Lot).
signal career_reset

## The launcher's picks, kept for the session so a second launch starts from the last one.
static var cfg := {"org": "velocorp", "race": "human", "class": "", "depth": 1, "level": 1, "gold": 0,
	"items": 0, "ranks": 0, "ammo": 0, "bailouts": 0, "god": false}

var _confirm_reset := false


func _ready() -> void:
	section = "game"
	super()


func _build() -> void:
	UiUtil.clear(self)
	_buttons.clear()
	add_child(_text("CAREER", 9, GOLD))
	var p := Profile.active
	if p:
		add_child(_wrapped("Residuals R%d, %d seasons, %d retirees, %d unlocks bought." % [p.residuals, p.seasons,
			p.retirees.size(), p.unlocks.size()], 7, TEXT))
	var reset := _button("Really wipe everything? Press again" if _confirm_reset else "Reset career to zero", 8)
	reset.add_theme_color_override("font_color", Color(1.0, 0.5, 0.4) if _confirm_reset else TEXT)
	reset.pressed.connect(_on_reset_career)
	_buttons["career"] = reset
	add_child(reset)
	add_child(_wrapped("Deletes your profile (Residuals, unlocks, retirees, Wall of Fame, field notes and quests seen) and the saved season. Settings and key bindings stay. Everything starts locked again, like a new install.", 7, DIM))
	var settings := _button("Reset all settings and controls", 8)
	settings.pressed.connect(func() -> void:
		Settings.reset_to_defaults()
		Keybinds.reset_defaults()
		status.emit("Sound, video, controls and Dev tools back to defaults.")
		_rebuild("settings"))
	_buttons["settings"] = settings
	add_child(settings)

	add_child(_text("DEV TOOLS", 9, GOLD))
	_toggle("dev_tools", "Dev tools")
	if not DevTools.enabled():
		add_child(_wrapped("Turns on the season launcher below and a Dev Tools page in the pause menu (god mode, levels, gold, items, kill all, reveal map, jump to any floor).", 7, DIM))
	else:
		_launcher()
	_link_rows()
	if _refocus != "" and _buttons.has(_refocus):
		UiUtil.focus_later(_buttons[_refocus] as Button)
	_refocus = ""


func _on_reset_career() -> void:
	if not _confirm_reset:
		_confirm_reset = true
		status.emit("This deletes the whole career. Press again to confirm.")
		_rebuild("career")
		return
	_confirm_reset = false
	Profile.reset_career()
	status.emit("Career reset. Welcome, new contestant. We've never met. Legally.")
	career_reset.emit()
	_rebuild("career")


func _launcher() -> void:
	var org := GameContent.org(StringName(str(cfg.org)))
	cfg.depth = clampi(int(cfg.depth), 1, org.season_floors)
	var orgs: Array[String] = []
	var org_names := {}
	for o: OrgDefinition in GameContent.org_list():
		orgs.append(String(o.id))
		org_names[String(o.id)] = o.display_name.get_slice(" ", 0)
	_pick("org", "Show", orgs, org_names)
	var races: Array[String] = []
	var race_names := {}
	for r: RaceDefinition in GameContent.race_list():
		races.append(String(r.id))
		race_names[String(r.id)] = r.display_name
	_pick("race", "Species", races, race_names)
	var classes: Array[String] = [""]
	var class_names := {"": "None (Casting Call)"}
	for c: ClassDefinition in GameContent.selectable_classes():
		classes.append(String(c.id))
		class_names[String(c.id)] = c.display_name
	_pick("class", "Class", classes, class_names)
	_number("depth", "Start on floor", [1], 1, org.season_floors, "%d of " + str(org.season_floors))
	_number("level", "Level", [1, 5], 1, PlayerCharacter.LEVEL_CURVE.max_level, "%d")
	_number("gold", "Gold", [100, 1000], 0, 99999, "$%d")
	_number("items", "Random items", [1], 0, 20, "%d")
	_number("ranks", "Class skills at rank", [1], 0, 5, "%d")
	_number("ammo", "Special ammo each", [5], 0, 99, "%d")
	_number("bailouts", "Bailouts", [1], 0, 9, "%d")
	var god := _row("God mode")
	var on := bool(cfg.god)
	var b := _button("On" if on else "Off", 8)
	b.custom_minimum_size = Vector2(60, 0)
	b.add_theme_color_override("font_color", GOLD if on else DIM)
	b.pressed.connect(func() -> void:
		cfg.god = not on
		_rebuild("god"))
	_buttons["god"] = b
	god.add_child(b)
	var go := HBoxContainer.new()
	go.add_theme_constant_override("separation", 6)
	add_child(go)
	var launch := _button("Launch season", 9)
	launch.add_theme_color_override("font_color", GOLD)
	launch.pressed.connect(func() -> void: launch_requested.emit(cfg.duplicate()))
	_buttons["launch"] = launch
	go.add_child(launch)
	var lot := _button("The Lot (+R500)", 9)
	lot.pressed.connect(func() -> void:
		Profile.active.residuals += 500
		Profile.active.residuals_total += 500
		Profile.active.save()
		lot_requested.emit())
	go.add_child(lot)
	add_child(_wrapped("Locked shows and species are allowed here. Level-ups bank their picks (spend them with the level-up key). Dev seasons count toward the career like any other; reset the career to start clean.", 7, DIM))


func _pick(key: String, label: String, options: Array[String], names: Dictionary) -> void:
	var row := _row(label)
	var current := str(cfg[key])
	for dir: int in [-1, 1]:
		var b := _button("<" if dir < 0 else ">", 8)
		b.custom_minimum_size = Vector2(20, 0)
		b.pressed.connect(func() -> void:
			cfg[key] = options[posmod(options.find(current) + dir, options.size())]
			_rebuild(key + str(dir)))
		_buttons[key + str(dir)] = b
		row.add_child(b)
		if dir < 0:
			var shown := _text(str(names.get(current, current)), 8, GOLD)
			shown.custom_minimum_size = Vector2(120, 0)
			shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			row.add_child(shown)


## "-" / "+" per step size (outermost = biggest step) around the value.
func _number(key: String, label: String, steps: Array, lo: int, hi: int, fmt: String) -> void:
	var row := _row(label)
	var value := int(cfg[key])
	var order: Array = steps.duplicate()
	order.reverse()
	for step: int in order:
		row.add_child(_step_button(key, -step, lo, hi))
	var shown := _text(fmt % value, 8, GOLD)
	shown.custom_minimum_size = Vector2(60, 0)
	shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(shown)
	for step: int in steps:
		row.add_child(_step_button(key, step, lo, hi))


func _step_button(key: String, step: int, lo: int, hi: int) -> Button:
	var text := ("-" if step < 0 else "+") + ("" if absi(step) == 1 and key != "gold" else str(absi(step)))
	var b := _button(text, 8)
	b.custom_minimum_size = Vector2(24, 0)
	b.pressed.connect(func() -> void:
		cfg[key] = clampi(int(cfg[key]) + step, lo, hi)
		_rebuild(key + str(step)))
	_buttons[key + str(step)] = b
	return b
