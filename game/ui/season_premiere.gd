class_name SeasonPremiere
extends CanvasLayer
## The season premiere splash (Broadcast Moments): shown once when a season starts, before the first
## floor plays. The show-runner's billboard for the season: the show, "Season N: <story title>", the
## blurb and the cast (StoryBook.cast), with the show's tagline on the ticker. Pauses the game; Enter /
## Space / A / a click rolls camera (after a short beat, so a held button doesn't skip it).

const MIN_AGE := 0.6
const CARD_WIDTH := 116.0
## Everything stays inside this width (the 640 px screen less a safe margin; the cast cards narrow to
## fit a big cast: the Steam Deck playtest found the page spilling off the edges).
const PAGE_WIDTH := 596.0
const CARD_GAP := 6
## The cast portrait on each card (CastPortrait).
const PORTRAIT := Vector2(36, 42)

var org: OrgDefinition
var story: StoryBook
var _age := 0.0
var _closing := false
var _card_width := CARD_WIDTH


func setup(p_org: OrgDefinition, p_story: StoryBook) -> SeasonPremiere:
	org = p_org
	story = p_story
	return self


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("modal_prompt")
	add_to_group("season_premiere")
	get_tree().paused = true
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.01, 0.04, 0.86)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(e: InputEvent) -> void:
		var mb := e as InputEventMouseButton
		if mb and mb.pressed:
			close())
	add_child(dim)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 5)
	page.position = Vector2((640.0 - PAGE_WIDTH) * 0.5, 12)
	page.custom_minimum_size.x = PAGE_WIDTH
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(page)

	var top := HBoxContainer.new()
	page.add_child(top)
	top.add_child(Broadcast.live_bug("SEASON PREMIERE"))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	top.add_child(Broadcast.label(org.showrunner_name.to_upper() + " PRESENTS", 12, Color(1, 1, 1, 0.45), &"head"))

	var chyron := Broadcast.chyron(org.display_name.to_upper(), "SEASON %d%s" % [story.written, "  (RERUN %d)" % story.rerun if story.is_rerun() else ""], org.accent, 26)
	page.add_child(chyron)
	page.add_child(Broadcast.label(story.title.to_upper(), 26, Color.WHITE, &"head"))
	page.add_child(Broadcast.wrapped(story.blurb, 9, Color(0.86, 0.9, 1.0), PAGE_WIDTH))
	if story.premise != "":
		page.add_child(Broadcast.wrapped(story.premise, 7, Color(0.72, 0.77, 0.9), PAGE_WIDTH))
	page.add_child(_route_row())
	if story.is_rerun():
		page.add_child(Broadcast.wrapped("Encore presentation #%d. Same story; the monsters have been told to try harder. XP and Residuals x%.2f." % [
			story.rerun, story.reward_mult()], 7, Broadcast.ORANGE, PAGE_WIDTH))
	page.add_child(Broadcast.label("STARRING", 12, org.accent, &"head"))
	var cast_row := HBoxContainer.new()
	cast_row.add_theme_constant_override("separation", CARD_GAP)
	page.add_child(cast_row)
	_card_width = cast_card_width(story.cast.size())
	for c: Dictionary in story.cast:
		cast_row.add_child(_cast_card(c))

	var hint := Broadcast.label("%s  ROLL CAMERA" % _accept_label(), 9, Broadcast.ORANGE, &"bold", HORIZONTAL_ALIGNMENT_RIGHT)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top = -40
	hint.offset_bottom = -24
	hint.offset_right = -14
	root.add_child(hint)
	var bar := Broadcast.ticker("TONIGHT", org.tagline, org.accent)
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -20
	root.add_child(bar)

	chyron.modulate.a = 0.0
	var tween := chyron.create_tween()
	tween.tween_property(chyron, "modulate:a", 1.0, 0.25)


static func cast_card_width(count: int) -> float:
	var n := maxi(1, count)
	return minf(CARD_WIDTH, floorf((PAGE_WIDTH - (n - 1) * CARD_GAP) / n))


func _cast_card(c: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	var style := Broadcast.box(Color(0.03, 0.05, 0.13, 0.92), Vector4(6, 3, 6, 5))
	style.border_color = org.accent
	style.border_width_top = 2
	card.add_theme_stylebox_override("panel", style)
	card.custom_minimum_size.x = _card_width
	card.size_flags_vertical = Control.SIZE_FILL
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	card.add_child(col)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	col.add_child(row)
	row.add_child(CastPortrait.create(c, PORTRAIT, org.accent))
	var name_col := VBoxContainer.new()
	name_col.add_theme_constant_override("separation", 0)
	name_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_col)
	name_col.add_child(Broadcast.wrapped(str(c.get("name", "")).to_upper(), 11, Color.WHITE, _card_width - 16 - PORTRAIT.x, &"head"))
	name_col.add_child(Broadcast.wrapped(str(c.get("role", "")).to_upper(), 6, org.accent, _card_width - 16 - PORTRAIT.x, &"bold"))
	col.add_child(Broadcast.wrapped(str(c.get("line", "")), 6, Color(0.82, 0.86, 0.96), _card_width - 12))
	return card


## THE ROUTE: the season's levels in order ("FLOORS 1-3 THE SEWERS > FLOORS 4-5 THE CUBICLE FARM").
func _route_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(Broadcast.label("THE ROUTE", 9, org.accent, &"head"))
	var legs := story.route(org)
	for i in legs.size():
		var leg := legs[i]
		var floors := "FLOOR %d" % leg.from if leg.from == leg.to else "FLOORS %d-%d" % [leg.from, leg.to]
		row.add_child(Broadcast.label(floors, 7, Color(0.72, 0.77, 0.9), &"bold"))
		var name := (leg.biome as BiomeDefinition).display_name.to_upper() + ("  (FINALE)" if i == legs.size() - 1 else "")
		row.add_child(Broadcast.label(name, 9, Color.WHITE, &"head"))
		if i < legs.size() - 1:
			row.add_child(Broadcast.label(">", 9, org.accent, &"head"))
	return row


static func _accept_label() -> String:
	return "[A] / [Enter]"


func _process(delta: float) -> void:
	_age += delta


func _unhandled_input(event: InputEvent) -> void:
	if _age < MIN_AGE:
		return
	var key := event as InputEventKey
	var pad := event as InputEventJoypadButton
	var go := false
	if key and key.pressed and not key.echo:
		go = key.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE]
	elif pad and pad.pressed:
		go = pad.button_index in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_START]
	if go:
		get_viewport().set_input_as_handled()
		close()


## Rolls camera: unpauses and goes away (once).
func close() -> void:
	if _closing or _age < MIN_AGE:
		return
	_closing = true
	remove_from_group("modal_prompt")
	if get_tree().get_nodes_in_group("modal_prompt").is_empty():
		get_tree().paused = false
	EventBus.premiere_closed.emit()
	queue_free()
