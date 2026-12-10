class_name Hud
extends CanvasLayer
## Player panels, wave banner, announcer/achievement toasts, death/victory text, pause.
## Pause/restart live here because UI owns menu input (and it must run while paused).

const TOAST_TIME := 7.0
## Notices on screen at once; the rest wait in a short queue (MAX_QUEUED) instead of scrolling past unread.
const MAX_TOASTS := 2
const MAX_QUEUED := 4
const BOSS_BAR_WIDTH := 300.0
## The show-runner's ON AIR chyron: a small TV lower-third at the bottom centre, clear of the play
## area, the corner panels, the toasts (bottom left) and the minimap (bottom right).
const ON_AIR_TIME := 3.5
const ON_AIR_WIDTH := 190.0
const ON_AIR_ALPHA := 0.85
## Toasts wrap at this width so they never run under the chyron.
const TOAST_WIDTH := 150.0

var _root: Control
var _panels: Dictionary = {}
var _wave_label: Label
var _center_label: Label
var _sub_label: Label
var _toasts: VBoxContainer
var _toast_queue: Array[Array] = []
var _pause_menu: PauseMenu
## Dims the game behind the pause menu; the panels, toasts, banner and minimap hide meanwhile.
var _backdrop: ColorRect
var target_frame: TargetFrame
var _cleared := false
var _floor_title := ""
## Enemy types shown in the bestiary page (set by main before adding the HUD).
var roster: Array[EnemyDefinition] = []
## The Lot (set by main): no player panels or target frame; LotHub draws its own HUD.
var lot_mode := false
var _boss_bar: Control
var _on_air: PanelContainer
var _on_air_text: Label
var _on_air_tween: Tween
var _on_air_dot: Label
var _on_air_blink: Tween
## The storyline's name in the ON AIR header while a story beat is on (empty otherwise).
var _on_air_story: Label
## Seconds a story beat still holds the banner; ordinary barks that arrive meanwhile are dropped.
var _story_left := 0.0
var _story: StoryBook


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("hud")
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# Between the top player panels (P1 left, P2 right): floor title, then the floor's numbers.
	_wave_label = _make_label(10, HORIZONTAL_ALIGNMENT_CENTER)
	_wave_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_wave_label.offset_left = PlayerPanel.PANEL_SIZE.x + 8.0
	_wave_label.offset_right = -(PlayerPanel.PANEL_SIZE.x + 8.0)
	_wave_label.offset_top = 3
	_wave_label.add_theme_constant_override("line_spacing", -3)
	_center_label = _make_label(28, HORIZONTAL_ALIGNMENT_CENTER)
	_center_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_sub_label = _make_label(10, HORIZONTAL_ALIGNMENT_CENTER)
	_sub_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_sub_label.offset_top = 22

	_toasts = VBoxContainer.new()
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toasts.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_toasts.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_toasts.offset_left = 6
	_toasts.offset_bottom = -6
	_toasts.add_theme_constant_override("separation", 2)
	_toasts.custom_minimum_size = Vector2(TOAST_WIDTH, 0)
	_root.add_child(_toasts)
	_backdrop = ColorRect.new()
	_backdrop.color = Color(0.02, 0.015, 0.035, 0.85)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.visible = false
	_root.add_child(_backdrop)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_menu = PauseMenu.new()
	_pause_menu.roster = roster
	_pause_menu.visible = false
	_root.add_child(_pause_menu)
	_pause_menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_pause_menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_pause_menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	target_frame = TargetFrame.new()
	_root.add_child(target_frame)
	target_frame.position = Vector2(320 - TargetFrame.SIZE.x * 0.5, 27)
	_boss_bar = Control.new()
	_boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_bar.position = Vector2(320 - BOSS_BAR_WIDTH * 0.5, 54)
	_boss_bar.size = Vector2(BOSS_BAR_WIDTH, 24)
	_boss_bar.draw.connect(_draw_boss_bar)
	_root.add_child(_boss_bar)

	_build_on_air()

	PlayerRegistry.player_registered.connect(_add_panel)
	PlayerRegistry.player_unregistered.connect(_remove_panel)
	for p in PlayerRegistry.get_players():
		_add_panel(p)
	EventBus.wave_started.connect(func(i: int, total: int) -> void: _wave_label.text = "WAVE %d/%d" % [i, total])
	EventBus.wave_cleared.connect(func(i: int, total: int) -> void:
		if i < total:
			_wave_label.text = "WAVE %d/%d CLEARED" % [i, total])
	EventBus.arena_cleared.connect(_on_arena_cleared)
	EventBus.floor_started.connect(func(depth: int, biome_name: String, _seed: int) -> void:
		var run := RunState.current
		_floor_title = "%s - FLOOR %d" % [biome_name.to_upper(), depth] + ("/%d" % run.season_floors if run else ""))
	EventBus.achievement_unlocked.connect(func(title: String, desc: String) -> void:
		show_toast("ACHIEVEMENT: %s" % title, desc, Color(1.0, 0.85, 0.3)))
	EventBus.announcer_line.connect(func(text: String) -> void: show_toast("", text, Color(0.8, 0.9, 1.0)))
	EventBus.announcer_aside.connect(func(text: String) -> void: show_toast("", text, Color(0.8, 0.9, 1.0), true))
	EventBus.showrunner_line.connect(show_on_air)
	EventBus.story_line.connect(show_story_beat)
	EventBus.story_found.connect(_on_story_found)
	EventBus.patron_line.connect(func(who: String, text: String, color: Color) -> void:
		show_toast("SPONSOR: %s" % who, text, color))
	EventBus.run_saved.connect(func(_reason: String) -> void: show_toast("RUN SAVED", "Quit any time; you'll resume from this checkpoint.", Color(0.5, 1.0, 0.65)))
	EventBus.level_up_requested.connect(func(p: Node) -> void: open_level_up(p as PlayerCharacter))
	EventBus.player_leveled.connect(func(p: Node, _level: int) -> void:
		var pc := p as PlayerCharacter
		if pc and pc.input.source != PlayerInput.Source.BOT and pc.build.picks == 1:
			show_toast("LEVEL UP", "Press %s: one upgrade and %d attribute points. They keep; I'm patient. Unlike the audience." % \
				[Keybinds.short_label(&"level_up"), CharacterBuild.STAT_POINTS_PER_LEVEL], Color(0.55, 1.0, 0.75)))
	EventBus.item_found.connect(func(p: Node, item: Item, result: String) -> void:
		var pc := p as PlayerCharacter
		if pc == null or pc.input.source == PlayerInput.Source.BOT or result == "full":
			return
		var where := "Equipped." if result == "equipped" else "In your bag. %s: Inventory, to compare and wear it." % \
			Keybinds.short_label(&"character")
		show_toast("%s: %s" % [item.rarity_name().to_upper(), item.name], where, item.color(), item.rarity == Item.Rarity.COMMON))


## The level-up picker for one contestant (a no-op with nothing banked or with a modal up). Diablo 2
## style: each level is one card pick (skill / rank / perk), then attribute points spent one at a time
## on the five attribute cards.
func open_level_up(player: PlayerCharacter) -> void:
	if player == null or not player.build.has_level_up() or get_tree().get_first_node_in_group("modal_prompt") != null:
		return
	var b := player.build
	var cards := func() -> Array:
		var out: Array = []
		if b.picks > 0:
			for card: Dictionary in player.open_offer():
				var shown := LevelUpOffers.describe(b, card)
				shown["group"] = LevelUpOffers.ROW_TITLES[LevelUpOffers.row_of(card)]
				out.append(shown)
				if FieldNotes.active and str(card.get("type", "")) in ["skill", "rank"]:
					FieldNotes.active.record_skill(StringName(str(card.id)))
		elif b.stat_points > 0:
			for attr: StringName in Attributes.ALL:
				out.append(_attribute_card(player, attr))
		return out
	var choose := func(i: int) -> bool:
		if b.picks > 0:
			return player.choose_offer(i)
		return i < Attributes.ALL.size() and player.spend_stat_point(Attributes.ALL[i])
	var subtitle := func() -> String:
		if b.picks > 0:
			return "P%d, pick one (%d banked). I curated these personally, which should worry you." % [
				player.player_index + 1, b.picks]
		return "P%d, spend your attribute points: %d left. Choose wisely. Or don't; I get paid either way." % [
			player.player_index + 1, b.stat_points]
	var picker := CardPicker.new().setup(player, "LEVEL UP", subtitle.call(), cards.call(), choose, true, cards)
	picker.subtitle_fn = subtitle
	picker.slow_time = true
	# Card picks (not attribute points) can be rerolled or have a card banished, a few times a season.
	picker.on_reroll = player.reroll_offer
	picker.on_banish = player.banish_offer
	picker.extras_fn = func() -> Dictionary:
		if b.picks <= 0:
			return {}
		var pad := picker.uses_pad()
		return {"reroll": "[%s] Reroll all (%d left)" % ["Y" if pad else "R", b.rerolls_left] if b.rerolls_left > 0 else "",
			"banish": "[X] Banish this card (%d left)" % b.banishes_left if b.banishes_left > 0 else ""}
	add_child(picker)


func _attribute_card(player: PlayerCharacter, attr: StringName) -> Dictionary:
	var now := roundi(player.stats.get_value(attr))
	var label: String = ModifierText.LABELS.get(attr, String(attr))
	var main := attr == player.build.class_def().main_attribute()
	return {"title": "+1 %s" % label, "color": Color(1.0, 0.85, 0.45) if main else Color(0.75, 0.85, 1.0),
		"text": "%d -> %d%s\n%s" % [now, now + 1, "  (class main)" if main else "", Attributes.BLURBS.get(attr, "")]}


## The ON AIR chyron, a broadcast lower third (docs/ART_DIRECTION.md, style B): a red LIVE tab
## with a blinking dot, the org's show-runner in its accent colour, the line, and an accent rule.
func _build_on_air() -> void:
	var org := GameContent.org(RunState.current.org_id if RunState.current else &"")
	_on_air = PanelContainer.new()
	_on_air.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.02, 0.06, 0.72)
	style.border_color = org.accent
	style.border_width_bottom = 1
	style.content_margin_left = 0
	style.content_margin_right = 4
	style.content_margin_top = 0
	style.content_margin_bottom = 2
	_on_air.add_theme_stylebox_override("panel", style)
	_on_air.custom_minimum_size.x = ON_AIR_WIDTH
	_on_air.modulate.a = 0.0
	_root.add_child(_on_air)
	_on_air.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE)
	_on_air.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_on_air.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_on_air.offset_bottom = -4
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	_on_air.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 3)
	box.add_child(head)
	var tab := PanelContainer.new()
	var tab_style := StyleBoxFlat.new()
	tab_style.bg_color = Color(0.82, 0.1, 0.12)
	tab_style.content_margin_left = 2
	tab_style.content_margin_right = 3
	tab.add_theme_stylebox_override("panel", tab_style)
	head.add_child(tab)
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 1)
	tab.add_child(tab_row)
	_on_air_dot = _make_label(5, HORIZONTAL_ALIGNMENT_LEFT)
	_root.remove_child(_on_air_dot)
	_on_air_dot.text = "\u25cf"
	tab_row.add_child(_on_air_dot)
	var live := _make_label(5, HORIZONTAL_ALIGNMENT_LEFT)
	_root.remove_child(live)
	live.text = "LIVE"
	tab_row.add_child(live)
	var name_label := _make_label(5, HORIZONTAL_ALIGNMENT_LEFT)
	_root.remove_child(name_label)
	name_label.text = org.showrunner_name.to_upper()
	name_label.add_theme_color_override("font_color", org.accent)
	name_label.add_theme_constant_override("outline_size", 2)
	head.add_child(name_label)
	_on_air_story = _make_label(5, HORIZONTAL_ALIGNMENT_LEFT)
	_root.remove_child(_on_air_story)
	_on_air_story.add_theme_color_override("font_color", StoryProp.GLOW)
	_on_air_story.add_theme_constant_override("outline_size", 2)
	head.add_child(_on_air_story)
	_on_air_text = _make_label(7, HORIZONTAL_ALIGNMENT_LEFT)
	_root.remove_child(_on_air_text)
	_on_air_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_on_air_text.add_theme_constant_override("outline_size", 2)
	_on_air_text.add_theme_constant_override("line_spacing", -3)
	_on_air_text.custom_minimum_size.x = ON_AIR_WIDTH - 10
	var text_margin := MarginContainer.new()
	text_margin.add_theme_constant_override("margin_left", 4)
	text_margin.add_child(_on_air_text)
	box.add_child(text_margin)


func show_on_air(text: String, hold: float = ON_AIR_TIME, story_title: String = "") -> void:
	if story_title == "" and _story_left > 0.0:
		return
	_on_air_story.text = "- %s" % story_title.to_upper() if story_title != "" else ""
	_on_air_text.text = "\"%s\"" % text
	if _on_air_tween:
		_on_air_tween.kill()
	_on_air.modulate.a = ON_AIR_ALPHA
	if _on_air_blink == null or not _on_air_blink.is_valid():
		_on_air_blink = _on_air_dot.create_tween().set_loops()
		_on_air_blink.tween_property(_on_air_dot, "modulate:a", 0.15, 0.4)
		_on_air_blink.tween_property(_on_air_dot, "modulate:a", 1.0, 0.4)
	_on_air_tween = _on_air.create_tween()
	_on_air_tween.tween_interval(hold)
	_on_air_tween.tween_property(_on_air, "modulate:a", 0.0, 0.6)


## A storyline beat (StoryBook): on the ON AIR banner, tagged with the story's name, held for `seconds`.
func show_story_beat(text: String, story_title: String, seconds: float) -> void:
	_story_left = seconds
	show_on_air(text, seconds, story_title)


## The story item's document, held up beside the action (StoryDocument); it's filed under The Show > Quests.
func _on_story_found(_p: Node, org_id: StringName, depth: int) -> void:
	if _story == null or _story.org != org_id:
		_story = StoryBook.for_run(RunState.current) if RunState.current else StoryBook.load_for(org_id)
	if not _story.has_chapter(depth):
		return
	if StoryDialogue.enabled:
		return  # the dialogue box holds the document up beside the lines about it
	var chapter := _story.chapter(depth)
	var prop: Dictionary = chapter.get("prop", {})
	for old in get_tree().get_nodes_in_group("story_documents"):
		old.queue_free()
	var doc := StoryDocument.new().setup(str(prop.get("kind", "memo")), str(prop.get("title", "")), str(prop.get("text", "")),
		str(chapter.get("title", "")))
	# Right of centre, clear of the player panel and the ON AIR banner.
	doc.position = Vector2(640.0 - StoryDocument.WIDTH - 16.0, 70.0)
	_root.add_child(doc)


## A small boxed notice in the bottom-left stack: a coloured title strip and the body text, or just a
## quoted System AI line when there is no title. At most MAX_TOASTS show at once; later ones queue and
## duplicates are skipped. A low-priority (aside) notice is dropped instead of queued when the stack is busy.
func show_toast(title: String, body: String, color: Color, aside: bool = false) -> void:
	for queued: Array in _toast_queue:
		if queued[0] == title and queued[1] == body:
			return
	for card: Node in _toasts.get_children():
		if card.get_meta("key", "") == title + "|" + body:
			return
	if _live_toasts() >= MAX_TOASTS:
		if aside or _toast_queue.size() >= MAX_QUEUED:
			return
		_toast_queue.append([title, body, color])
		return
	_show_card(title, body, color)


func _live_toasts() -> int:
	var n := 0
	for card: Node in _toasts.get_children():
		if not card.is_queued_for_deletion():
			n += 1
	return n


func _next_toast() -> void:
	if not _toast_queue.is_empty() and _live_toasts() < MAX_TOASTS:
		var next: Array = _toast_queue.pop_front()
		_show_card(next[0], next[1], next[2])


func _show_card(title: String, body: String, color: Color) -> void:
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.04, 0.08, 0.72)
	style.border_color = Color(color, 0.85)
	style.border_width_left = 2
	style.shadow_color = Color(0, 0, 0, 0.35)
	style.shadow_size = 2
	style.set_corner_radius_all(2)
	style.content_margin_left = 5
	style.content_margin_right = 4
	style.content_margin_top = 2
	style.content_margin_bottom = 3
	card.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	card.add_child(box)
	if title != "":
		box.add_child(_toast_label(title, 6, color))
	box.add_child(_toast_label(body if title != "" else "\"%s\"" % body, 6, Color(0.88, 0.88, 0.92) if title != "" else color))
	card.set_meta("key", title + "|" + body)
	_toasts.add_child(card)
	card.modulate.a = 0.0
	var tween := card.create_tween()
	tween.tween_property(card, "modulate:a", 1.0, 0.15)
	tween.tween_interval(TOAST_TIME)
	tween.tween_property(card, "modulate:a", 0.0, 0.5)
	tween.tween_callback(func() -> void:
		_toasts.remove_child(card)
		card.queue_free()
		_next_toast())


func _toast_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", UiUtil.font_size(font_size))
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("outline_size", 2)
	label.add_theme_constant_override("line_spacing", -3)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = TOAST_WIDTH - 9
	return label


func _process(delta: float) -> void:
	_story_left = maxf(0.0, _story_left - delta)
	var director := get_tree().get_first_node_in_group("run_director") as RunDirector
	if _floor_title != "":
		var text := "%s\nENEMIES %d" % [_floor_title, get_tree().get_nodes_in_group("enemies").size()]
		if director:
			if director.is_overtime():
				text += "   OVERTIME"
			else:
				text += "   STRIKE %s" % StrikeClock.format(director.clock.left)
			if StealthRules.critics_ambushes > 0 and not director.run.is_final_floor():
				text += "   AMBUSH %d/%d" % [mini(director.floor_ambushes, StealthRules.critics_ambushes), StealthRules.critics_ambushes]
			var urgent := director.is_overtime() or director.clock.left <= 60.0
			_wave_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.35) if urgent else Color.WHITE)
		if DevTools.god_mode:
			text += "   GOD MODE"
		_wave_label.text = text
	_boss_bar.queue_redraw()
	var modal := get_tree().get_first_node_in_group("modal_prompt") != null
	_pause_menu.visible = get_tree().paused and not modal
	target_frame.visible = not get_tree().paused and not lot_mode
	_set_hud_hidden(_pause_menu.visible or get_tree().get_first_node_in_group("fullscreen_menu") != null)
	if get_tree().paused:
		_set_center("", "")
	elif _cleared:
		_set_center("TRIAL COMPLETE", "R: restart. Or don't. I'm not your mother.")
	elif PlayerRegistry.count() > 0 and PlayerRegistry.get_alive_players().is_empty():
		_set_center("DECEASED", _respawn_hint())
	else:
		_set_center("", "")


func _set_hud_hidden(hidden: bool) -> void:
	if _backdrop.visible == hidden:
		return
	_backdrop.visible = hidden
	for node: CanvasItem in [_toasts, _wave_label, _boss_bar, _center_label, _sub_label, _on_air]:
		node.visible = not hidden
	for panel: PlayerPanel in _panels.values():
		panel.visible = not hidden
	var minimap := get_tree().get_first_node_in_group("minimap") as CanvasLayer
	if minimap:
		minimap.visible = not hidden


func _respawn_hint() -> String:
	var best := 0
	for p in PlayerRegistry.get_players():
		var pc := p as PlayerCharacter
		if pc.bailouts < 0:
			return "Press Attack to respawn. Try harder this time."
		best = maxi(best, pc.bailouts)
	if best > 0:
		return "Press Attack to cash in a Sponsor Bailout (%d left). Terms and conditions apply." % best
	return "Out of Sponsor Bailouts. Processing your termination paperwork..."


func _draw_boss_bar() -> void:
	var boss := get_tree().get_first_node_in_group("bosses") as Boss
	if boss == null or not boss.is_alive() or not boss.is_hunting():
		return
	var font := ThemeDB.fallback_font
	var w := BOSS_BAR_WIDTH
	var title := ("LV %d  " % boss.level if boss.level > 0 else "") + boss.definition.display_name.to_upper() + ("   PHASE 2: ALL-HANDS MEETING" if boss.phase == 2 else "")
	_boss_bar.draw_string_outline(font, Vector2(0, 8), title, HORIZONTAL_ALIGNMENT_CENTER, w, 9, 3, Color.BLACK)
	_boss_bar.draw_string(font, Vector2(0, 8), title, HORIZONTAL_ALIGNMENT_CENTER, w, 9, Color(1.0, 0.8, 0.75))
	var ratio := float(boss.health.current) / float(boss.health.max_health)
	_boss_bar.draw_rect(Rect2(0, 12, w, 8), Color(0.15, 0.03, 0.03, 0.85))
	_boss_bar.draw_rect(Rect2(0, 12, w * ratio, 8), Color(0.85, 0.15, 0.15) if boss.phase == 1 else Color(1.0, 0.4, 0.1))
	_boss_bar.draw_line(Vector2(w * Boss.PHASE_TWO_AT, 12), Vector2(w * Boss.PHASE_TWO_AT, 20), Color(1, 1, 1, 0.6), 1.0)
	_boss_bar.draw_rect(Rect2(0, 12, w, 8), Color(0, 0, 0), false, 1.0)


## Pauses onto a pause-menu page (dev screenshots; the I key uses the same path).
func open_pause_page(id: String) -> void:
	_pause_menu.open_page(id)
	get_tree().paused = true


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		_pad_input(event as InputEventJoypadButton)
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if get_tree().get_first_node_in_group("modal_prompt") != null:
		return
	if not get_tree().paused and Keybinds.matches(&"character", event) and not _pause_menu.is_capturing():
		_pause_menu.open_character()
		get_tree().paused = true
		return
	if not get_tree().paused and Keybinds.matches(&"guide", event) and not _pause_menu.is_capturing():
		open_pause_page("guide")
		return
	match key.keycode:
		KEY_ESCAPE:
			get_tree().paused = not get_tree().paused
		KEY_R:
			if _cleared and not get_tree().paused:
				var scene := get_tree().current_scene
				if scene.has_method("restart_run"):
					scene.restart_run()


## START pauses / resumes for a pad that already plays, and joins a new player from any other pad.
## The character and guide buttons open their pages.
func _pad_input(pad: InputEventJoypadButton) -> void:
	if not pad.pressed or get_tree().get_first_node_in_group("modal_prompt") != null or _pause_menu.is_capturing():
		return
	var scene := get_tree().current_scene
	if pad.button_index == JOY_BUTTON_START:
		get_viewport().set_input_as_handled()
		if get_tree().paused:
			_pause_menu.resume()
		elif scene.has_method("owns_device") and not scene.owns_device(pad.device):
			scene.join_gamepad(pad.device)
		else:
			get_tree().paused = true
		return
	if get_tree().paused:
		return
	if Keybinds.matches(&"character", pad):
		get_viewport().set_input_as_handled()
		_pause_menu.open_character()
		get_tree().paused = true
	elif Keybinds.matches(&"guide", pad):
		get_viewport().set_input_as_handled()
		open_pause_page("guide")


func _on_arena_cleared() -> void:
	_cleared = true
	_wave_label.text = "ALL WAVES CLEARED"


func _set_center(title: String, sub: String) -> void:
	_center_label.text = title
	_sub_label.text = sub


func _add_panel(player: Node2D) -> void:
	var pc := player as PlayerCharacter
	if pc == null or _panels.has(pc) or lot_mode:
		return
	var panel := PlayerPanel.new()
	panel.player = pc
	panel.visible = not _backdrop.visible
	_root.add_child(panel)
	_panels[pc] = panel
	_layout_panels()


func _remove_panel(player: Node2D) -> void:
	if _panels.has(player):
		(_panels[player] as Node).queue_free()
		_panels.erase(player)
		_layout_panels()


func _layout_panels() -> void:
	var view := Vector2(640, 360)
	for pc: PlayerCharacter in _panels:
		var panel: PlayerPanel = _panels[pc]
		var i := pc.player_index
		var x := 4.0 if i % 2 == 0 else view.x - PlayerPanel.PANEL_SIZE.x - 4.0
		panel.bottom_edge = -1.0 if i < 2 else view.y - 4.0
		panel.position = Vector2(x, 4.0 if i < 2 else view.y - PlayerPanel.PANEL_SIZE.y - 4.0)


func _make_label(font_size: int, align: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.horizontal_alignment = align
	label.add_theme_font_size_override("font_size", UiUtil.font_size(font_size))
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_root.add_child(label)
	return label
