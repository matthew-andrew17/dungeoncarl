class_name SecretWall
extends Node2D
## A cracked wall ('%' cells) hiding a secret room. It looks like any other wall apart from some
## hairline cracks; smash it (melee or grenade) and it crumbles for good. Only players can hurt it.

const HEALTH := 30
const BREAK_NOISE := 160.0
const CRACK := Color(0.16, 0.12, 0.1, 0.75)

var cells: Array[Vector2i] = []
var map: ArenaMap
var world: Node2D
var health: HealthComponent
var _body: StaticBody2D
var _flash := 0.0


func setup(p_cells: Array, p_map: ArenaMap, p_world: Node2D) -> SecretWall:
	map = p_map
	world = p_world
	for c: Vector2i in p_cells:
		cells.append(c)
	var front := cells[0]
	for c in cells:
		if map.cell_to_world(c).y > map.cell_to_world(front).y:
			front = c
	# Half a pixel below the frontmost cell so it sorts just after those wall tiles and draws over them.
	position = map.cell_to_world(front) + Vector2(0, 0.5)
	name = "SecretWall_%d_%d" % [cells[0].x, cells[0].y]
	return self


## Stable id for run checkpoints (same format as breakable props).
func key() -> String:
	return FloorBuilder.prop_key(cells[0])


func _ready() -> void:
	add_to_group("secret_walls")
	health = HealthComponent.new()
	add_child(health)
	health.set_max(HEALTH, true)
	health.damaged.connect(func(_r: DamageResult) -> void:
		_flash = 0.1
		queue_redraw())
	health.died.connect(_on_broken)
	_body = StaticBody2D.new()
	_body.collision_layer = Layers.WORLD
	_body.collision_mask = 0
	var hx := ArenaTiles.TILE_SIZE.x * 0.5
	var hy := ArenaTiles.TILE_SIZE.y * 0.5
	for c in cells:
		var p := map.cell_to_world(c) - position
		var poly := CollisionPolygon2D.new()
		poly.polygon = PackedVector2Array([p + Vector2(0, -hy), p + Vector2(hx, 0), p + Vector2(0, hy), p + Vector2(-hx, 0)])
		_body.add_child(poly)
		var hurtbox := Hurtbox.new()
		add_child(hurtbox)
		hurtbox.setup(Faction.ENEMY, health, null, 12.0, p + Vector2(0, -6))
	add_child(_body)


func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash -= delta
		if _flash <= 0.0:
			queue_redraw()


## The hitbox cover check ignores this wall's own body (otherwise it shields itself).
func cover_exclusions() -> Array[RID]:
	return [_body.get_rid()]


## Smashed: open the cells for good (also used when resuming a checkpoint where it was already broken).
func open_cells(with_effects: bool) -> void:
	var fog := get_tree().get_first_node_in_group("fog_of_war") as FogOfWar
	var minimap := get_tree().get_first_node_in_group("minimap") as Minimap
	for c in cells:
		map.open_cell(c)
		if fog:
			fog.clear_wall(c)
		if minimap:
			minimap.refresh_cell(c)
		if with_effects:
			world.add_child.call_deferred(Puff.new().setup(map.cell_to_world(c), Color("8a7a6a")))
	if fog:
		fog.unseal_near(cells)
	_body.collision_layer = 0


func _on_broken() -> void:
	open_cells(true)
	EventBus.secret_found.emit(key(), global_position)
	var player := PlayerRegistry.get_nearest(global_position)
	if player:
		EventBus.noise_emitted.emit(global_position, BREAK_NOISE, player)
	queue_free()


func _draw() -> void:
	var hx := ArenaTiles.TILE_SIZE.x * 0.5
	var hy := ArenaTiles.TILE_SIZE.y * 0.5
	var col := Color(1, 1, 1, 0.9) if _flash > 0.0 else CRACK
	for c in cells:
		# A biome with its own cracked-wall art shows the damage itself; the drawn cracks only flash on a hit.
		if _flash <= 0.0 and map.wall_tile_source(c) != ArenaTiles.WALL and not map.layout.is_front_edge(c):
			continue
		var p := map.cell_to_world(c) - position
		var h := float(map.wall_art_height(c))
		# A crack across the top cap too: from a room above (north of) the wall the faces point away
		# from the camera's side of you, and on a low front-edge wall they're only a few pixels tall.
		var top := p + Vector2(0, -h)
		var cap := PackedVector2Array([top + Vector2(-hx * 0.55, -hy * 0.1), top + Vector2(-hx * 0.2, hy * 0.2),
			top + Vector2(hx * 0.05, -hy * 0.25), top + Vector2(hx * 0.3, hy * 0.15), top + Vector2(hx * 0.55, -hy * 0.05)])
		draw_polyline(cap, col, 1.0)
		draw_line(cap[2], cap[2] + Vector2(1, -hy * 0.35), col, 1.0)
		# Hairline cracks on the two camera-facing faces (bottom-left and bottom-right).
		var s := p + Vector2(0, hy)
		var w := p + Vector2(-hx, 0)
		var e := p + Vector2(hx, 0)
		var left := PackedVector2Array([w.lerp(s, 0.3) + Vector2(0, -h * 0.85), w.lerp(s, 0.45) + Vector2(0, -h * 0.55),
			w.lerp(s, 0.35) + Vector2(0, -h * 0.35), w.lerp(s, 0.55) + Vector2(0, -h * 0.1)])
		var right := PackedVector2Array([s.lerp(e, 0.6) + Vector2(0, -h * 0.9), s.lerp(e, 0.45) + Vector2(0, -h * 0.6),
			s.lerp(e, 0.62) + Vector2(0, -h * 0.4), s.lerp(e, 0.5) + Vector2(0, -h * 0.15)])
		draw_polyline(left, col, 1.0)
		draw_polyline(right, col, 1.0)
		draw_line(left[1], left[1] + Vector2(-3, -1), col, 1.0)
		draw_line(right[2], right[2] + Vector2(3, 1), col, 1.0)
