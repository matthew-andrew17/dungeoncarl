class_name FloorDebugTools
extends Node
## Generation debug keys (admin tools; see the pause screen):
##   F5 new random seed   Shift+F5 rebuild the same seed   F6 generation visualizer
##   F7 type a seed       F8 skip to the next floor

var game: Node
var map: ArenaMap
var plan: FloorPlan
var _visualizer: GenerationVisualizer
var _prompt_layer: CanvasLayer
var _prompt: LineEdit


func setup(p_game: Node, p_map: ArenaMap, p_plan: FloorPlan) -> void:
	game = p_game
	map = p_map
	plan = p_plan


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_visualizer = GenerationVisualizer.new()
	_visualizer.setup(map, plan)
	_visualizer.visible = DebugFlags.show_generation
	add_child(_visualizer)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_F5:
			var floor_seed := plan.floor_seed if key.shift_pressed else randi() % 1000000
			game.load_floor(floor_seed, plan.depth, false)
		KEY_F6:
			DebugFlags.show_generation = not DebugFlags.show_generation
			_visualizer.visible = DebugFlags.show_generation
		KEY_F7:
			_open_prompt()
		KEY_F8:
			game.load_floor(plan.floor_seed, plan.depth + 1)


func _open_prompt() -> void:
	if _prompt_layer:
		return
	get_tree().paused = true
	_prompt_layer = CanvasLayer.new()
	_prompt_layer.layer = 30
	_prompt_layer.add_to_group("modal_prompt")
	add_child(_prompt_layer)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	box.offset_top = 40
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt_layer.add_child(box)
	var label := Label.new()
	label.text = "Seed (depth %d). Enter: build   Esc: cancel" % plan.depth
	label.add_theme_font_size_override("font_size", 9)
	box.add_child(label)
	_prompt = LineEdit.new()
	_prompt.custom_minimum_size = Vector2(160, 0)
	_prompt.text = str(plan.floor_seed)
	_prompt.add_theme_font_size_override("font_size", 10)
	_prompt.text_submitted.connect(_on_seed_submitted)
	_prompt.gui_input.connect(_on_prompt_input)
	box.add_child(_prompt)
	_prompt.grab_focus()
	_prompt.select_all()


func _on_prompt_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and key.keycode == KEY_ESCAPE:
		_prompt.accept_event()
		_close_prompt()


func _on_seed_submitted(text: String) -> void:
	var floor_seed := int(text) if text.strip_edges().is_valid_int() else hash(text.strip_edges()) % 1000000
	_close_prompt()
	game.load_floor(absi(floor_seed), plan.depth, false)


func _close_prompt() -> void:
	get_tree().paused = false
	_prompt_layer.queue_free()
	_prompt_layer = null
	_prompt = null
