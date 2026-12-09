class_name DebugOverlay
extends CanvasLayer
## F3 overlay: FPS, seed, wave, enemy count, per-player state. Hitboxes are drawn by the boxes.

var spawner: WaveSpawner
var plan: FloorPlan
var _label: Label


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 8)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 3)
	_label.position = Vector2(4, 44)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)


func _process(_delta: float) -> void:
	_label.visible = DebugFlags.show_overlay
	if not _label.visible:
		return
	var lines := PackedStringArray()
	lines.append("FPS %d   rng %d   time_scale %.2f" % [Engine.get_frames_per_second(), Rng.get_seed(), Engine.time_scale])
	if spawner:
		lines.append("wave %d/%d   enemies %d" % [spawner.wave_index + 1, spawner.total_waves(), get_tree().get_nodes_in_group("enemies").size()])
	if plan:
		var aware := 0
		for node in get_tree().get_nodes_in_group("enemies"):
			if (node as EnemyBase).is_hunting():
				aware += 1
		lines.append("floor %s d%d seed %d  %dx%d  rooms %d  enemies %d (%d aware)  budget %d/%d  gen attempts %d" % [
			plan.biome_id, plan.depth, plan.floor_seed, plan.width, plan.height, plan.rooms.size(),
			get_tree().get_nodes_in_group("enemies").size(), aware, plan.budget_spent, plan.budget, plan.attempts])
	for p in PlayerRegistry.get_players():
		var pc := p as PlayerCharacter
		if pc:
			lines.append("P%d %s hp %d/%d pos (%d,%d) src %s" % [pc.player_index + 1,
				PlayerCharacter.State.keys()[pc.state], pc.health.current, pc.health.max_health,
				pc.global_position.x, pc.global_position.y, PlayerInput.Source.keys()[pc.input.source]])
	var fog := get_tree().get_first_node_in_group("fog_of_war") as FogOfWar
	if fog:
		lines.append("fog %s   vision %d px   (F4 mode, PgUp/PgDn radius)" % [VisionGrid.Mode.keys()[fog.grid.mode], int(fog.vision_radius)])
	lines.append("F3 overlay   F2 add bot player   gamepad START joins   Esc pause (all controls)   R restart")
	if plan:
		lines.append("F5 new seed (Shift: same seed)   F6 generation view   F7 type seed   F8 next floor   Tab map")
	_label.text = "\n".join(lines)
