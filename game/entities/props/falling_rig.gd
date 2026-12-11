class_name FallingRig
extends Node2D
## Strike-timer overtime hazard: the crew is striking the set, so lighting rigs drop near the
## contestants. A shadow telegraphs the impact (bots dodge it via the "hazards" group), then it hits
## players only. Lives on the floor-decal layer; the falling rig itself draws above actors.

const TELEGRAPH_TIME := 1.1
const LINGER := 0.35
const RADIUS := 20.0
const DAMAGE := 12.0
const KNOCKBACK := 90.0
const DROP_HEIGHT := 120.0

var damage: float = DAMAGE
var _t := 0.0
var _hitbox: Hitbox
var _hit := false


func setup(p_position: Vector2, p_damage: float = DAMAGE) -> FallingRig:
	position = p_position
	damage = p_damage
	return self


func _ready() -> void:
	add_to_group("hazards")
	_hitbox = Hitbox.new()
	_hitbox.occluder_mask = 0
	add_child(_hitbox)
	_hitbox.setup(Faction.ENEMY, RADIUS)


func is_telegraphing() -> bool:
	return _t < TELEGRAPH_TIME


func telegraph_progress() -> float:
	return clampf(_t / TELEGRAPH_TIME, 0.0, 1.0)


func danger_zone() -> Dictionary:
	return {"position": global_position, "radius": RADIUS}


func _physics_process(delta: float) -> void:
	_t += delta
	if not _hit and _t >= TELEGRAPH_TIME:
		_hit = true
		var spec := DamageSpec.new(damage, KNOCKBACK)
		spec.hitstop = 0.03
		spec.shake = 2.0
		_hitbox.activate(spec)
	elif _hit and _t >= TELEGRAPH_TIME + 0.1:
		_hitbox.deactivate()
	if _t >= TELEGRAPH_TIME + LINGER:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var k := telegraph_progress()
	if not _hit:
		FastDraw.disc(self, Vector2.ZERO, RADIUS * (0.3 + 0.7 * k), Color(0, 0, 0, 0.25 + 0.25 * k))
		FastDraw.ring(self, Vector2.ZERO, RADIUS, Color(1.0, 0.8, 0.2, 0.8), 1.0)
		var y := -DROP_HEIGHT * (1.0 - k * k)
		draw_set_transform(Vector2(0, y))
		draw_rect(Rect2(-9, -4, 18, 4), Color("2a2a30"))
		for x: float in [-6.0, 0.0, 6.0]:
			FastDraw.disc(self, Vector2(x, 1), 2.0, Color(1.0, 0.95, 0.7))
		draw_line(Vector2(0, -4), Vector2(0, -60), Color(0.2, 0.2, 0.22), 1.0)
		draw_set_transform(Vector2.ZERO)
	else:
		var fade := 1.0 - (_t - TELEGRAPH_TIME) / LINGER
		draw_rect(Rect2(-10, -5, 20, 5), Color(0.16, 0.16, 0.18, fade))
		for i in 6:
			var a := TAU * i / 6.0
			draw_line(Vector2.from_angle(a) * 6.0, Vector2.from_angle(a) * (10.0 + 10.0 * (1.0 - fade)), Color(1.0, 0.9, 0.5, fade), 1.0)
