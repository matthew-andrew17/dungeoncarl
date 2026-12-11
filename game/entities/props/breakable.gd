class_name Breakable
extends Node2D
## Smashable prop: a crate (sometimes coins, rarely an item), a vault loot chest (a pile of coins,
## a health orb and one or two items) or office furniture (desks, plants, water coolers, copiers:
## obstacles first, loot almost never).
## Blocks movement and pathfinding while intact, but is not cover, so attacks can reach it.
## Only players can damage it (its hurtbox is on the enemy side).

const CRATE := &"crate"
const CHEST := &"chest"
## Office furniture kinds and their health (open-plan floors).
const FURNITURE := {&"desk": 30, &"plant": 8, &"cooler": 12, &"copier": 45}
const FURNITURE_COIN_CHANCE := 0.2
const CRATE_ITEM_CHANCE := 0.04
const BREAK_NOISE := 120.0

var kind: StringName = CRATE
## A prop sprite (SpriteMeta.PROPS) drawn instead of the code-drawn look (BiomeDefinition.prop_skins).
var skin: StringName = &""
var cell: Vector2i
var map: ArenaMap
var world: Node2D
var health: HealthComponent
var _flash := 0.0
## Chests twinkle now and then (a glint on the lock) so they read across a dim room.
const GLINT_PERIOD := 2.2
const GLINT_TIME := 0.35
var _glint := 0.0


func setup(p_kind: StringName, p_cell: Vector2i, p_map: ArenaMap, p_world: Node2D, p_skin: StringName = &"") -> Breakable:
	kind = p_kind
	skin = p_skin if SpriteMeta.PROPS.has(p_skin) else &""
	cell = p_cell
	map = p_map
	world = p_world
	position = map.cell_to_world(cell)
	name = "%s_%d_%d" % [kind, cell.x, cell.y]
	return self


func _ready() -> void:
	add_to_group("breakables")
	health = HealthComponent.new()
	add_child(health)
	health.set_max(FURNITURE.get(kind, 60 if kind == CHEST else 18), true)
	health.damaged.connect(func(_r: DamageResult) -> void:
		_flash = 0.1
		queue_redraw())
	health.died.connect(_on_broken)

	var body := StaticBody2D.new()
	body.collision_layer = Layers.PROPS
	body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 7.0
	shape.shape = circle
	body.add_child(shape)
	add_child(body)

	var hurtbox := Hurtbox.new()
	add_child(hurtbox)
	hurtbox.setup(Faction.ENEMY, health, null, 9.0, Vector2(0, -5))
	map.set_cell_blocked(cell, true)


func _process(delta: float) -> void:
	if kind == CHEST:
		var was := _glint < GLINT_TIME
		_glint = fmod(_glint + delta, GLINT_PERIOD)
		if was or _glint < GLINT_TIME:
			queue_redraw()
	if _flash > 0.0:
		_flash -= delta
		if _flash <= 0.0:
			queue_redraw()


func _on_broken() -> void:
	map.set_cell_blocked(cell, false)
	var rng := Rng.stream(&"loot")
	if FURNITURE.has(kind):
		_break_furniture(rng)
		return
	var coins := rng.randi_range(10, 16) if kind == CHEST else (rng.randi_range(1, 3) if rng.randf() < 0.5 else 0)
	Pickup.spawn_gold(world, LootDropper.scaled_gold(coins), global_position, rng)
	if kind == CHEST:
		LootDropper.drop_items(world, global_position, rng, rng.randi_range(1, 2))
		LootDropper.maybe_drop_ammo(world, global_position, LootDropper.CHEST_AMMO_CHANCE)
	elif rng.randf() < CRATE_ITEM_CHANCE:
		LootDropper.drop_items(world, global_position, rng, 1)
	if kind == CHEST or rng.randf() < 0.1:
		world.add_child.call_deferred(Pickup.new().setup(Pickup.HEALTH, LootDropper.HEALTH_ORB_AMOUNT, global_position, rng))
	world.add_child.call_deferred(Puff.new().setup(global_position, Color("8a6a4a")))
	EventBus.prop_broken.emit(kind, global_position)
	var player := PlayerRegistry.get_nearest(global_position)
	if player:
		EventBus.noise_emitted.emit(global_position, BREAK_NOISE, player)
	queue_free()


func _break_furniture(rng: RandomNumberGenerator) -> void:
	if rng.randf() < FURNITURE_COIN_CHANCE:
		Pickup.spawn_gold(world, LootDropper.scaled_gold(rng.randi_range(1, 2)), global_position, rng)
	world.add_child.call_deferred(Puff.new().setup(global_position, Color("9a9a9a") if kind == &"copier" else Color("8a6a4a")))
	EventBus.prop_broken.emit(kind, global_position)
	var player := PlayerRegistry.get_nearest(global_position)
	if player:
		EventBus.noise_emitted.emit(global_position, BREAK_NOISE, player)
	queue_free()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	FastDraw.disc(self, Vector2.ZERO, 9.0, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO)
	var white := _flash > 0.0
	if skin != &"":
		PropSprite.draw(self, skin, Vector2.ZERO, Color(4, 4, 4) if white else Color.WHITE)
	elif FURNITURE.has(kind):
		_draw_furniture(white)
	elif kind == CHEST:
		_draw_box(Vector2(9, 4.5), 9.0, Color("c9a227"), Color("8a6d12"), Color("6b540c"), white)
		draw_rect(Rect2(-1.5, -9, 3, 4), Color.WHITE if white else Color("f4e4a1"))
		if _glint < GLINT_TIME:
			var k := sin(_glint / GLINT_TIME * PI)
			var c := Vector2(3.0, -13.0)
			var glow := Color(1.0, 0.97, 0.75, k)
			draw_line(c - Vector2(0, 5.0 * k), c + Vector2(0, 5.0 * k), glow, 1.0)
			draw_line(c - Vector2(4.0 * k, 0), c + Vector2(4.0 * k, 0), glow, 1.0)
			FastDraw.disc(self, c, 1.2 * k, glow)
	else:
		_draw_box(Vector2(7, 3.5), 9.0, Color("a07850"), Color("74543a"), Color("5c4230"), white)
		draw_line(Vector2(-7, -9), Vector2(0, -2), Color("4a3424"), 1.0)


## Small isometric box: top diamond plus two side faces.
func _draw_box(half: Vector2, h: float, top: Color, left: Color, right: Color, white: bool) -> void:
	if white:
		top = Color.WHITE
		left = Color.WHITE
		right = Color.WHITE
	var n := Vector2(0, -half.y - h)
	var e := Vector2(half.x, -h)
	var s := Vector2(0, half.y - h)
	var w := Vector2(-half.x, -h)
	draw_colored_polygon(PackedVector2Array([w, s, s + Vector2(0, h), w + Vector2(0, h)]), left)
	draw_colored_polygon(PackedVector2Array([s, e, e + Vector2(0, h), s + Vector2(0, h)]), right)
	draw_colored_polygon(PackedVector2Array([n, e, s, w]), top)


func _draw_furniture(white: bool) -> void:
	var w := func(c: Color) -> Color: return Color.WHITE if white else c
	match kind:
		&"desk":
			_draw_box(Vector2(10, 5), 6.0, Color("b8a68a"), Color("7a6a54"), Color("5e5040"), white)
			draw_rect(Rect2(-3, -16, 7, 5), w.call(Color("2a2e38")))
			draw_rect(Rect2(-2, -15, 5, 3), w.call(Color("6fb3d8")))
			draw_line(Vector2(0.5, -11), Vector2(0.5, -9), w.call(Color("2a2e38")), 1.0)
		&"plant":
			_draw_box(Vector2(4, 2), 5.0, Color("9a5a3a"), Color("74402a"), Color("5c3220"), white)
			for leaf: Vector2 in [Vector2(-3, -10), Vector2(3, -10), Vector2(0, -13), Vector2(-1, -8), Vector2(2, -7)]:
				FastDraw.disc(self, leaf, 3.0, w.call(Color("3f8a3a")))
		&"cooler":
			_draw_box(Vector2(4, 2), 9.0, Color("e8e8e8"), Color("b8b8b8"), Color("9a9a9a"), white)
			FastDraw.disc(self, Vector2(0, -14), 4.0, w.call(Color(0.55, 0.78, 0.95, 0.9)))
			draw_rect(Rect2(-1, -7, 2, 1), w.call(Color("3a6aa0")))
		&"copier":
			_draw_box(Vector2(8, 4), 11.0, Color("d0d0c8"), Color("9a9a92"), Color("7a7a72"), white)
			draw_rect(Rect2(-5, -14, 6, 2), w.call(Color("5fd068")))
