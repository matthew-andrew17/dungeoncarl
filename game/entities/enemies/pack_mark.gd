class_name PackMark
extends Node2D
## Pack markers drawn over an enemy: a crown on a pack leader, a gold ring at the feet of pack mates
## inside its aura, and a sweat drop while fleeing. Hidden in the fog like its enemy.

var _enemy: EnemyBase
var _time := 0.0


func _init() -> void:
	name = "PackMark"


func _ready() -> void:
	_enemy = get_parent() as EnemyBase
	z_index = 1


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	if _enemy == null or not _enemy.is_alive():
		return
	var top := -_enemy.body_radius * 2.0 - 12.0
	if _enemy.is_leader:
		var gold := Color(1.0, 0.82, 0.25)
		var c := Vector2(0, top)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-5, 2), c + Vector2(-5, -3), c + Vector2(-2.5, 0),
			c + Vector2(0, -4), c + Vector2(2.5, 0), c + Vector2(5, -3), c + Vector2(5, 2)]), gold)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
		var pulse := 0.5 + 0.5 * sin(_time * 3.0)
		FastDraw.ring(self, Vector2.ZERO, EnemyBase.AURA_RADIUS * 2.0, Color(gold, 0.06 + 0.05 * pulse), 1.0)
		draw_set_transform(Vector2.ZERO)
	elif _enemy.aura_active:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
		FastDraw.ring(self, Vector2.ZERO, _enemy.body_radius + 3.0, Color(1.0, 0.82, 0.25, 0.7), 1.0)
		draw_set_transform(Vector2.ZERO)
	if _enemy.is_fleeing():
		var d := Vector2(_enemy.body_radius + 3.0, top + 4.0 + fmod(_time * 10.0, 4.0))
		FastDraw.disc(self, d, 1.6, Color(0.6, 0.85, 1.0))
		draw_colored_polygon(PackedVector2Array([d + Vector2(-1.5, 0), d + Vector2(0, -3.5), d + Vector2(1.5, 0)]), Color(0.6, 0.85, 1.0))
