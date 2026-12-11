class_name Ally
extends CharacterBody2D
## A contestant's summoned companion (v0: the Hunter's Trash Panda). Leashed to its owner: it bites
## the nearest enemy it can see within HUNT_RADIUS of the owner, otherwise trots at heel. Untargeted
## and unkillable for now; it simply clocks off when its contract (duration) runs out. Hits are
## credited to the owner (XP, hype, patron tags).

const HUNT_RADIUS := 170.0
const LEASH := 240.0
const HEEL := 26.0
const BITE_RANGE := 14.0
const BITE_ACTIVE := 0.12

var owner_ref: PlayerCharacter
var speed := 110.0
var bite_damage := 8.0
var bite_radius := 10.0
var interval := 0.8
var life := 15.0
var color := Color(0.6, 0.6, 0.65)
var facing := Vector2.RIGHT
var _bite_cd := 0.0
var _bite_left := 0.0
var _hitbox: Hitbox
var _target: EnemyBase
var _bob := 0.0


func setup(p_owner: PlayerCharacter, at: Vector2, p: Dictionary, damage: float, p_color: Color) -> Ally:
	owner_ref = p_owner
	position = at
	speed = float(p.speed)
	bite_radius = float(p.bite_radius)
	interval = float(p.interval)
	life = float(p.duration)
	bite_damage = damage
	color = p_color
	return self


func owner_player() -> PlayerCharacter:
	return owner_ref if is_instance_valid(owner_ref) else null


func _ready() -> void:
	add_to_group("allies")
	collision_layer = 0
	collision_mask = Layers.WORLD | Layers.PITS | Layers.PROPS
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 4.0
	shape.shape = circle
	add_child(shape)
	_hitbox = Hitbox.new()
	_hitbox.setup(Faction.PLAYER, bite_radius)
	_hitbox.origin_node = self
	add_child(_hitbox)
	_poof.call_deferred()


func _physics_process(delta: float) -> void:
	life -= delta
	_bob += delta
	var lord := owner_player()
	if life <= 0.0 or lord == null or not lord.is_alive():
		_poof()
		queue_free()
		return
	_bite_cd -= delta
	if _bite_left > 0.0:
		_bite_left -= delta
		if _bite_left <= 0.0:
			_hitbox.deactivate()
	if global_position.distance_to(lord.global_position) > LEASH:
		global_position = lord.global_position + Vector2(-10, 6)
		_poof()
	_target = _pick_target(lord)
	var goal := lord.global_position + Vector2(-14, 8)
	var stop := HEEL
	if _target:
		goal = _target.global_position
		stop = BITE_RANGE * 0.6
	var to_goal := goal - global_position
	if to_goal.length() > stop:
		facing = to_goal.normalized()
		velocity = facing * speed
		move_and_slide()
	else:
		velocity = Vector2.ZERO
	_hitbox.position = facing * 6.0
	if _target and _bite_cd <= 0.0 \
			and global_position.distance_to(_target.global_position) <= BITE_RANGE + _target.definition.body_radius:
		_bite()
	queue_redraw()


func _pick_target(lord: PlayerCharacter) -> EnemyBase:
	if is_instance_valid(_target) and _target.is_alive() \
			and _target.global_position.distance_to(lord.global_position) <= HUNT_RADIUS:
		return _target
	var best: EnemyBase = null
	var best_d := HUNT_RADIUS
	for node in get_tree().get_nodes_in_group("enemies"):
		var e := node as EnemyBase
		if e == null or not e.is_alive() or e.fog_visibility < 0.5:
			continue
		var d := e.global_position.distance_to(lord.global_position)
		if d < best_d and _can_see(e.global_position):
			best = e
			best_d = d
	return best


func _can_see(point: Vector2) -> bool:
	var query := PhysicsRayQueryParameters2D.create(global_position, point, Layers.WORLD)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func _bite() -> void:
	_bite_cd = interval
	_bite_left = BITE_ACTIVE
	var spec := DamageSpec.new(bite_damage, 40.0)
	spec.source = owner_player()
	spec.hitstop = 0.02
	_hitbox.activate(spec)


func _poof() -> void:
	var world := get_parent()
	if world and is_inside_tree():
		world.add_child(Puff.new().setup(global_position, Color(0.75, 0.75, 0.8)))


func _draw() -> void:
	var moving := velocity.length() > 1.0
	var hop := absf(sin(_bob * 14.0)) * (1.5 if moving else 0.0)
	var flip := -1.0 if facing.x < 0.0 else 1.0
	var fade := clampf(life / 1.5, 0.3, 1.0)
	FastDraw.disc(self, Vector2(0, 1), 4.0, Color(0, 0, 0, 0.25 * fade))
	draw_set_transform(Vector2(0, -hop), 0.0, Vector2(flip, 1.0))
	# Ringed tail, body, masked face: an employee of the month.
	for i in 3:
		var ring := Color(0.25, 0.25, 0.28, fade) if i % 2 == 0 else Color(color, fade)
		FastDraw.disc(self, Vector2(-6 - i * 2, -3 - i), 1.6, ring)
	draw_rect(Rect2(Vector2(-4, -5), Vector2(8, 5)), Color(color, fade))
	FastDraw.disc(self, Vector2(4, -6), 3.0, Color(color, fade))
	draw_rect(Rect2(Vector2(2.5, -7), Vector2(4, 1.6)), Color(0.12, 0.12, 0.14, fade))
	FastDraw.disc(self, Vector2(6.5, -5.5), 0.8, Color(0.1, 0.1, 0.1, fade))
	if _bite_left > 0.0:
		draw_arc(Vector2(7, -4), 4.0, -0.9, 0.9, 6, Color(1, 1, 1, 0.8), 1.0)
	draw_set_transform(Vector2.ZERO)
