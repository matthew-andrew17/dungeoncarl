class_name OcclusionSilhouette
extends Node2D
## Draws an outline of its parent actor above the walls whenever a wall block hides the actor, so
## nobody (player or enemy) can vanish behind tall walls. A telegraphing enemy's silhouette flashes
## and shows its danger zone, because the floor marker is hidden by the wall too.
## Placeholder for a proper sprite-outline shader once real art lands (M6).

## Above the Y-sorted world (z 0) and below the fog overlay (z 5).
const Z := 4
const RECHECK_FRAMES := 3

var actor: Actor
var color: Color = Color.WHITE
var height: float = 16.0
var half_width: float = 6.0
var occluded := false
var _map: ArenaMap
var _checked_at := Vector2.INF
var _stagger := 0


func setup(p_actor: Actor, p_color: Color, p_height: float, p_half_width: float) -> OcclusionSilhouette:
	actor = p_actor
	color = p_color
	height = p_height
	half_width = p_half_width
	return self


func _ready() -> void:
	name = "Silhouette"
	z_as_relative = false
	z_index = Z
	_map = get_tree().get_first_node_in_group("arena_map") as ArenaMap
	_stagger = get_instance_id() % RECHECK_FRAMES


func _physics_process(_delta: float) -> void:
	var was := occluded
	# The wall test samples many cells, so it only reruns when the actor moved, staggered across
	# frames; an actor hidden by fog (modulate.a 0) has no outline to show.
	if actor == null or actor.modulate.a <= 0.01:
		occluded = false
		_checked_at = Vector2.INF
	elif (Engine.get_physics_frames() + _stagger) % RECHECK_FRAMES == 0 \
			and actor.global_position.distance_squared_to(_checked_at) > 0.25:
		_checked_at = actor.global_position
		occluded = _compute_occluded()
	if occluded or was:
		queue_redraw()


func _compute_occluded() -> bool:
	if _map == null or actor == null or not actor.is_alive():
		return false
	var feet := actor.global_position
	var samples: Array[Vector2] = [
		feet + Vector2(0, -height + 2.0),
		feet + Vector2(0, -height * 0.5),
		feet + Vector2(-half_width + 1.0, -3.0),
		feet + Vector2(half_width - 1.0, -3.0),
	]
	for p in samples:
		if _map.is_point_behind_wall(p, feet.y):
			return true
	return false


func _draw() -> void:
	if not occluded:
		return
	var c := color
	var enemy := actor as EnemyBase
	if enemy and enemy.is_telegraphing():
		c = Color(1.0, 0.2, 0.15) if int(Time.get_ticks_msec() / 80.0) % 2 == 0 else Color.WHITE
		var zone := enemy.danger_zone()
		if not zone.is_empty():
			var center: Vector2 = zone.position - actor.global_position
			draw_arc(center, float(zone.radius), 0.0, TAU, 24, Color(1.0, 0.2, 0.15, 0.8), 1.0)
	var r := half_width
	var bottom := -r * 0.5
	# Wide, short actors would cross the two caps over; keep the outline a simple capsule.
	var top := minf(-height + r, bottom - 1.0)
	var points := PackedVector2Array()
	for i in 11:
		points.append(Vector2(0, top) + Vector2.from_angle(PI + PI * i / 10.0) * r)
	for i in 11:
		points.append(Vector2(0, bottom) + Vector2.from_angle(PI * i / 10.0) * r)
	draw_colored_polygon(points, Color(c, 0.18))
	points.append(points[0])
	draw_polyline(points, Color(c, 0.9), 1.0)
