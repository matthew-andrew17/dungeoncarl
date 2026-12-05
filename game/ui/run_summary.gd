class_name RunSummary
extends CanvasLayer
## End-of-run screen. The notice and the stats are the System AI's (it administers the game); the
## stamp is the show-runners' (the season's org: "CANCELLED" on death, "RENEWED" on victory), the
## first small show-runner component (GAME_DESIGN §6 "Voices"). M5: the Residuals the season paid,
## Fame and any new key, and after a win the option to retire player 1 into an NPC for The Lot.
## Enter / A: The Lot. Esc / B: title screen. R / Y (after a win): retire (then R / Y re-rolls the
## stage name, Enter / A confirms, Esc / B cancels).

const WIDTH := 380.0
const SYSTEM_COLOR := Color(0.85, 0.9, 1.0)
const SHOWRUNNER_COLOR := Color(1.0, 0.55, 0.85)

var run: RunState
var org: OrgDefinition
var victory := false
var cause := ""
var level := 1
## Profile.record_season's result ({} when nothing was booked).
var payout: Dictionary = {}
var _age := 0.0
var _retire_label: Label
var _hint: Label
## "" -> "naming" (picking a stage name) -> "done".
var _retire_state := ""
var _name_seed := 0
var retired: Dictionary = {}


func setup(p_run: RunState, p_org: OrgDefinition, p_victory: bool, p_cause: String, p_level: int, p_payout: Dictionary = {}) -> RunSummary:
	run = p_run
	org = p_org
	victory = p_victory
	cause = p_cause
	level = p_level
	payout = p_payout
	_name_seed = p_run.run_seed if p_run else 0
	return self


func can_retire() -> bool:
	return victory and Profile.active != null and _retire_state != "done" and run != null and not run.players.is_empty()


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("modal_prompt")
	get_tree().paused = true
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.05, 0.09, 0.95)
	style.border_color = Color(0.4, 1.0, 0.6) if victory else Color(0.9, 0.25, 0.25)
	style.set_border_width_all(1)
	style.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)

	box.add_child(_label("NOTICE OF UNEXPECTED SURVIVAL" if victory else "NOTICE OF CONTESTANT TERMINATION", 14,
		Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER))
	box.add_child(_wrapped(_notice(), 9, SYSTEM_COLOR))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 16)
	box.add_child(grid)
	var book := ProgressTracker.run_book
	var rows := [
		["Floors cleared", "%d / %d" % [int(run.stats.floors), run.season_floors]], ["Level", str(level)],
		["Kills", str(run.stats.kills)], ["Gold collected", str(run.stats.gold)],
		["Damage taken", str(run.stats.damage_taken)], ["Bailouts used", str(run.stats.bailouts_used)],
		["Potions drunk", str(run.stats.potions_used)], ["Achievements", str(book.unlocked.size())],
		["Finishers", str(run.stats.get("finishers", 0))], ["Loot boxes opened", str(run.stats.get("boxes_opened", 0))],
	]
	for row: Array in rows:
		grid.add_child(_label(row[0], 8, Color(0.7, 0.72, 0.8)))
		grid.add_child(_label(row[1], 9, Color.WHITE))
	box.add_child(_wrapped(_sign_off(), 8, Color(0.7, 0.72, 0.8)))
	box.add_child(_wrapped("%s: \"%s\"" % [org.showrunner_name, org.renewed_line if victory else org.cancelled_line], 9, SHOWRUNNER_COLOR))
	if not payout.is_empty():
		box.add_child(_wrapped(_payout_text(), 9, Color(1.0, 0.85, 0.3)))
	_retire_label = _wrapped("", 9, Color(1.0, 0.9, 0.6))
	box.add_child(_retire_label)
	_hint = _label("", 8, Color(1.0, 0.85, 0.3), HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(_hint)
	_refresh_retire()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH

	var stamp := _label("RENEWED" if victory else "CANCELLED", 30, Color(0.35, 1.0, 0.5) if victory else Color(1.0, 0.2, 0.2))
	stamp.add_theme_color_override("font_outline_color", Color.BLACK)
	stamp.add_theme_constant_override("outline_size", 6)
	stamp.rotation = -0.22
	stamp.position = Vector2(400, 40)
	stamp.pivot_offset = Vector2(80, 20)
	stamp.scale = Vector2(1.6, 1.6)
	stamp.modulate.a = 0.0
	add_child(stamp)
	var tween := stamp.create_tween()
	tween.tween_interval(0.4)
	tween.tween_property(stamp, "modulate:a", 0.9, 0.05)
	tween.parallel().tween_property(stamp, "scale", Vector2.ONE, 0.12)


func _notice() -> String:
	var time := StrikeClock.format(run.elapsed)
	if victory:
		return "Contestant completed all %d floors in %s. This was not in the projections. An audit has been scheduled, and so, regrettably, has your next season." % [run.season_floors, time]
	var by := cause if cause != "" else "causes best described as 'you'"
	return "Contestant terminated on floor %d of %d by %s after %s. Remains have been recycled into floor tiles. Sponsor Bailouts: exhausted." % [run.depth, run.season_floors, by, time]


func _payout_text() -> String:
	var p := Profile.active
	var text := "RESIDUALS: R%d paid (x%.2f %s rate). Balance R%d." % [int(payout.residuals), org.residuals_mult,
		org.display_name.get_slice(" ", 0), p.residuals if p else 0]
	var before := int(payout.get("fame_before", 0))
	var after := int(payout.get("fame_after", 0))
	text += "  Fame %d%s: %s." % [after, " (+%d)" % (after - before) if after > before else "", MetaRules.fame_title(after)]
	if str(payout.get("key_name", "")) != "":
		text += "\nNEW KEY: %s. The Network Door in The Lot has noticed." % payout.key_name
	for def: UnlockDefinition in payout.get("earned", []):
		text += "\nEARNED: %s. Nobody sold it to you, which annoys Accounts Payable." % def.display_name
	return text


func _hint_text() -> String:
	return "[Enter / A] The Lot     %s[Esc / B] Title screen" % ("[R / Y] Retire     " if can_retire() else "")


func _stage_name() -> String:
	var build: Dictionary = run.player(0).get("build", {})
	return MetaRules.retiree_name(StringName(str(build.get("race", GameContent.DEFAULT_RACE))), _name_seed)


func _refresh_retire() -> void:
	if _retire_label == null:
		return
	_hint.text = _hint_text()
	match _retire_state:
		"naming":
			var record := run.player(0)
			var build := CharacterBuild.from_dict(record.get("build", {}))
			var facility: StringName = build.class_def().retire_facility if build.class_def() else &"merch_store"
			_retire_label.text = "RETIRE as \"%s\"? %d star%s, joins the %s in The Lot.\n[Enter / A] Sign   [R / Y] Another name   [Esc / B] Not yet" % [
				_stage_name(), MetaRules.retirement_stars(org, int(run.stats.bailouts_used)),
				"" if MetaRules.retirement_stars(org, int(run.stats.bailouts_used)) == 1 else "s", MetaRules.facility_name(facility)]
		"done":
			_retire_label.text = "%s has retired to the %s. Their residuals are a rounding error; yours just went up." % [
				retired.get("name", "?"), MetaRules.facility_name(StringName(str(retired.get("facility", ""))))]
		_:
			_retire_label.text = "Retire player 1 and they become an NPC in The Lot, opening a facility for every future contestant." if can_retire() else ""


func start_retire() -> void:
	if can_retire():
		_retire_state = "naming"
		_refresh_retire()


func reroll_name() -> void:
	_name_seed += 1
	_refresh_retire()


func confirm_retire() -> Dictionary:
	if _retire_state != "naming":
		return {}
	retired = Profile.active.retire(run.player(0), org, int(run.stats.bailouts_used), _stage_name(), level)
	Profile.active.save()
	_retire_state = "done"
	_refresh_retire()
	return retired


func _sign_off() -> String:
	if victory:
		return "Your gold, levels and potions do not carry over. Nothing does. That's the format."
	return "Your gold, levels and potions have been confiscated. Please collect your dignity at the exit; it wasn't found."


func _process(delta: float) -> void:
	_age += delta


func _unhandled_input(event: InputEvent) -> void:
	if _age < 0.6:
		return
	var key := event as InputEventKey
	var pad := event as InputEventJoypadButton
	var action := ""
	if key and key.pressed and not key.echo:
		match key.keycode:
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: action = "lot"
			KEY_ESCAPE: action = "title"
			KEY_R: action = "retire"
	elif pad and pad.pressed:
		match pad.button_index:
			JOY_BUTTON_A, JOY_BUTTON_START: action = "lot"
			JOY_BUTTON_B: action = "title"
			JOY_BUTTON_Y: action = "retire"
	if action == "":
		return
	get_viewport().set_input_as_handled()
	if _retire_state == "naming":
		match action:
			"lot": confirm_retire()
			"retire": reroll_name()
			"title":
				_retire_state = ""
				_refresh_retire()
		return
	if action == "retire":
		start_retire()
		return
	var scene := get_tree().current_scene
	if action == "lot" and scene.has_method("go_to_lot"):
		scene.go_to_lot()
	elif scene.has_method("quit_to_title"):
		scene.quit_to_title()


func _label(text: String, font_size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = align
	label.add_theme_font_size_override("font_size", UiUtil.font_size(font_size))
	label.add_theme_color_override("font_color", color)
	return label


func _wrapped(text: String, font_size: int, color: Color) -> Label:
	var label := _label(text, font_size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(WIDTH, 0)
	return label
