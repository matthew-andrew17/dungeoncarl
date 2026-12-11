class_name Pickup
extends Node2D
## Gold coin, health orb, XP orb or an item. Pops out, magnetizes toward the nearest player, collected on
## contact. Items don't magnetize or expire, and stay put if the contestant's bag is full.
## (Co-op: loot becomes per-player instanced in M7; gold stays shared.)

const GOLD := &"gold"
const HEALTH := &"health"
## XP is shared: every living contestant nearby gets the full amount (PlayerCharacter.collect_pickup).
const XP := &"xp"
const ITEM := &"item"
## A bundle of special ammo (AmmoDefinition id in ammo_id, rounds in amount).
const AMMO := &"ammo"
const BAG_FULL_RETRY := 2.0
const MAGNET_RADIUS := 40.0
const XP_MAGNET_RADIUS := 80.0
const COLLECT_RADIUS := 8.0
const PICKUP_DELAY := 0.35
const LIFETIME := 30.0
const XP_LIFETIME := 90.0
const GRAVITY := 300.0
## Gold drops split into at most this many stacks (one node per coin was a frame-time sink).
const GOLD_MAX_STACKS := 4
const GOLD_PER_STACK := 4

var kind: StringName = GOLD
var amount: int = 1
var item: Item
var ammo_id: StringName = &""
var _retry := 0.0
var _velocity := Vector2.ZERO
var _age := 0.0
var _z := 0.0
var _vz := 0.0


func setup(p_kind: StringName, p_amount: int, p_position: Vector2, rng: RandomNumberGenerator) -> Pickup:
	kind = p_kind
	amount = p_amount
	position = p_position
	_velocity = Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(25.0, 50.0)
	_vz = rng.randf_range(60.0, 90.0)
	return self


## Spawns `total` gold as a few stacks (deferred, safe from physics callbacks).
static func spawn_gold(world: Node, total: int, pos: Vector2, rng: RandomNumberGenerator) -> void:
	if total <= 0 or world == null:
		return
	var stacks := clampi(ceili(total / float(GOLD_PER_STACK)), 1, GOLD_MAX_STACKS)
	for i in stacks:
		var share := total / stacks + (1 if i < total % stacks else 0)
		world.add_child.call_deferred(Pickup.new().setup(GOLD, share, pos, rng))


func setup_item(p_item: Item, p_position: Vector2, rng: RandomNumberGenerator) -> Pickup:
	setup(ITEM, 1, p_position, rng)
	item = p_item
	add_to_group("item_pickups")
	return self


func setup_ammo(id: StringName, rounds: int, p_position: Vector2, rng: RandomNumberGenerator) -> Pickup:
	setup(AMMO, rounds, p_position, rng)
	ammo_id = id
	return self


func _physics_process(delta: float) -> void:
	_age += delta
	var lifetime := _lifetime()
	if _age >= lifetime:
		queue_free()
		return
	_vz -= GRAVITY * delta
	_z += _vz * delta
	if _z <= 0.0:
		_z = 0.0
		_vz = -_vz * 0.35 if absf(_vz) > 25.0 else 0.0
	_velocity = _velocity.move_toward(Vector2.ZERO, 120.0 * delta)

	var magnetized := false
	_retry = maxf(0.0, _retry - delta)
	if kind == ITEM:
		_process_item()
	elif _age >= PICKUP_DELAY:
		var player := PlayerRegistry.get_nearest(global_position) as PlayerCharacter
		if player:
			var to_player := player.global_position - global_position
			var dist := to_player.length()
			if dist <= COLLECT_RADIUS:
				if kind == AMMO:
					player.collect_ammo(ammo_id, amount)
				else:
					player.collect_pickup(kind, amount)
				queue_free()
				return
			var magnet := XP_MAGNET_RADIUS if kind == XP else MAGNET_RADIUS
			if dist <= magnet:
				_velocity = to_player.normalized() * lerpf(200.0, 90.0, dist / magnet)
				magnetized = true
	if not magnetized and _velocity != Vector2.ZERO and _blocked(position + _velocity * delta):
		_velocity = Vector2.ZERO
	position += _velocity * delta
	queue_redraw()


## True if the pop-out would carry the pickup into a wall (loot inside a wall or column can't be reached).
func _blocked(next: Vector2) -> bool:
	var map := get_tree().get_first_node_in_group("arena_map") as ArenaMap
	if map == null or map.layout == null:
		return false
	return map.layout.is_walkable(map.world_to_cell(position)) and not map.layout.is_walkable(map.world_to_cell(next))


func _lifetime() -> float:
	if kind == ITEM:
		return INF
	return XP_LIFETIME if kind == XP else LIFETIME


func _process_item() -> void:
	if _age < PICKUP_DELAY or _retry > 0.0:
		return
	var player := PlayerRegistry.get_nearest(global_position) as PlayerCharacter
	if player == null or player.global_position.distance_to(global_position) > COLLECT_RADIUS + 4.0:
		return
	if player.take_item(item) == "full":
		_retry = BAG_FULL_RETRY
		if player.world:
			player.world.add_child(FloatingText.new().setup(global_position + Vector2(0, -16), "BAG FULL",
				Color(1.0, 0.5, 0.4), 8, 0.8))
		return
	queue_free()


func _draw() -> void:
	var lifetime := _lifetime()
	if _age > lifetime - 5.0 and int(_age * 8.0) % 2 == 0:
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	FastDraw.disc(self, Vector2.ZERO, 3.0, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO)
	var center := Vector2(0, -3.0 - _z)
	if kind == ITEM:
		_draw_item(center)
	elif kind == GOLD:
		_draw_gold(center)
	elif kind == AMMO:
		_draw_ammo(center)
	elif kind == XP:
		var s := 2.0 + minf(2.0, amount * 0.4)
		var gem := PackedVector2Array([center + Vector2(0, -s), center + Vector2(s * 0.7, 0), center + Vector2(0, s), center + Vector2(-s * 0.7, 0)])
		draw_colored_polygon(gem, Color(0.35, 0.95, 0.75))
		FastDraw.disc(self, center + Vector2(-0.6, -0.8), 0.7, Color(0.9, 1.0, 0.95))
	else:
		FastDraw.disc(self, center, 3.5, Color(0.9, 0.15, 0.2))
		draw_rect(Rect2(center + Vector2(-0.5, -2.0), Vector2(1, 4)), Color.WHITE)
		draw_rect(Rect2(center + Vector2(-2.0, -0.5), Vector2(4, 1)), Color.WHITE)


## Three crossed arrows tinted by the ammo type.
func _draw_ammo(center: Vector2) -> void:
	var def := GameContent.ammo_def(ammo_id)
	var col := def.color if def else Color.WHITE
	for i in 3:
		var x := (i - 1) * 2.0
		draw_line(center + Vector2(x - 1.5, 3), center + Vector2(x + 1.5, -3), Color(0.75, 0.6, 0.4), 1.0)
		draw_rect(Rect2(center + Vector2(x + 1.0, -4.5), Vector2(1.5, 1.5)), col)
	draw_line(center + Vector2(-3.5, 1), center + Vector2(3.5, 1), col.darkened(0.3), 1.0)


## One coin, or a small pile that grows with the stack.
func _draw_gold(center: Vector2) -> void:
	var coins := clampi(ceili(amount / 2.0), 1, 4)
	const OFFSETS: Array[Vector2] = [Vector2.ZERO, Vector2(-2.5, 1.0), Vector2(2.5, 1.0), Vector2(0, -2.0)]
	for i in coins:
		var c := center + OFFSETS[i]
		FastDraw.disc(self, c, 2.5, Color("f2c94c"))
		FastDraw.ring(self, c, 2.5, Color("b8892a"), 0.5)
		FastDraw.disc(self, c + Vector2(-0.8, -0.8), 0.8, Color("fff3b0"))


## A rarity-coloured loot bag; Rare and better get a light beam so they're spotted across a room.
func _draw_item(center: Vector2) -> void:
	var col := item.color()
	if item.rarity >= Item.Rarity.RARE:
		var pulse := 0.25 + 0.15 * sin(_age * 4.0)
		draw_rect(Rect2(center + Vector2(-1.5, -40), Vector2(3, 40)), Color(col, pulse))
	draw_rect(Rect2(center + Vector2(-3, -3), Vector2(6, 6)), col.darkened(0.3))
	draw_rect(Rect2(center + Vector2(-3, -3), Vector2(6, 6)), col, false, 1.0)
	draw_rect(Rect2(center + Vector2(-1, -5), Vector2(2, 2)), col.lightened(0.4))