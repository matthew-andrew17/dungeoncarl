class_name Furniture
extends Node2D
## Safe-room furniture (FloorPlan.furniture): the Green Room's couch, craft services and costume rail,
## the Guild Hall's weapon rack, dummies and weights. A painted prop (SpriteMeta.PROPS) with its feet
## on the cell. Solid and blocks pathing like a crate, but there's nothing to break: union rules.

var kind: StringName
var cell: Vector2i
var map: ArenaMap
## Mirrored, so a piece against a left-hand wall faces into the room.
var flip := false


func setup(p_kind: StringName, p_cell: Vector2i, p_map: ArenaMap, p_flip: bool = false) -> Furniture:
	kind = p_kind
	cell = p_cell
	map = p_map
	flip = p_flip
	position = map.cell_to_world(cell)
	name = "furniture_%s_%d_%d" % [kind, cell.x, cell.y]
	return self


func _ready() -> void:
	add_to_group("furniture")
	var body := StaticBody2D.new()
	body.collision_layer = Layers.PROPS
	body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 7.0
	shape.shape = circle
	body.add_child(shape)
	add_child(body)
	map.set_cell_blocked(cell, true)


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 10.0, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1.0 if flip else 1.0, 1.0))
	if SpriteMeta.PROPS.has(kind):
		PropSprite.draw(self, kind, Vector2.ZERO)
	draw_set_transform(Vector2.ZERO)
