class_name SkillTrap
extends Node2D
## A contestant's trap (Bear Trap): arms after a moment, then the first enemy to step in takes its
## damage and is rooted (the spec's status). Silent; expires after `lifetime`. A sprung trap stays shut
## on its victim for the whole root, and an OwnedMarker shows it to its owner through the fog.

const ARM_TIME := 0.4
const SNAP_SHOW := 0.5

var radius: float = 12.0
var lifetime: float = 30.0
var spec: DamageSpec
var color: Color = Color(0.7, 0.7, 0.7)
var _t: float = 0.0
var _sprung_at: float = -1.0
var _hitbox: Hitbox


func setup(p_position: Vector2, p_radius: float, p_lifetime: float, p_spec: DamageSpec, p_color: Color) -> SkillTrap:
	position = p_position
	radius = p_radius
	lifetime = p_lifetime
	spec = p_spec
	color = p_color
	return self


func _ready() -> void:
	add_to_group("player_traps")
	add_child(OwnedMarker.new().setup(radius * 0.6, color))
	_hitbox = Hitbox.new()
	_hitbox.name = "Hitbox"
	add_child(_hitbox)
	_hitbox.setup(Faction.PLAYER, radius)
	_hitbox.position = Vector2(0, -4)
	_hitbox.occluder_mask = 0
	_hitbox.hit_landed.connect(_on_sprung)


func is_sprung() -> bool:
	return _sprung_at >= 0.0


## How long a sprung trap stays shut: the root it applied (at least a brief snap).
func hold_time() -> float:
	var root := float(spec.status.get("root_time", 0.0)) if spec else 0.0
	return maxf(SNAP_SHOW, root)


func _physics_process(delta: float) -> void:
	_t += delta
	if is_sprung():
		if _t - _sprung_at >= hold_time():
			queue_free()
	elif _t >= lifetime:
		queue_free()
	elif _t >= ARM_TIME and not _hitbox.active:
		_hitbox.activate(spec)
	queue_redraw()


func _on_sprung(_hurtbox: Hurtbox, _result: DamageResult) -> void:
	if is_sprung():
		return
	_sprung_at = _t
	# Deferred: the hitbox is still iterating its overlaps this frame.
	_hitbox.set_deferred("active", false)


func _draw() -> void:
	var armed := _t >= ARM_TIME
	var alpha := 1.0 if armed else 0.5
	if is_sprung():
		# Fade out over the last moment of the hold.
		alpha = clampf((hold_time() - (_t - _sprung_at)) / 0.3, 0.0, 1.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.55))
	FastDraw.ring(self, Vector2.ZERO, radius, Color(color, 0.35 * alpha), 1.0)
	draw_set_transform(Vector2.ZERO)
	var gap := 1.0 if is_sprung() else 4.0
	for side: float in [-1.0, 1.0]:
		var y := side * gap
		draw_line(Vector2(-6, y), Vector2(6, y), Color(color, alpha), 1.0)
		for k in 4:
			var x := -4.5 + k * 3.0
			draw_line(Vector2(x, y), Vector2(x + 1.0, y - side * 2.0), Color(color.lightened(0.3), alpha), 1.0)
	FastDraw.disc(self, Vector2.ZERO, 1.5, Color(0.5, 0.35, 0.2, alpha))
