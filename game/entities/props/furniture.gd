class_name Furniture
extends Node2D
## Safe-room furniture (FloorPlan.furniture): the Green Room's couch, craft services and costume rail,
## the Guild Hall's weapon rack, dummies and weights. A painted prop (SpriteMeta.PROPS) with its feet
## on the cell. Solid and blocks pathing like a crate, but there's nothing to break: union rules.
## Guild Hall pieces (gh_*) stand under dust sheets while the hall is closed to the cast (no living
## contestant's class guild is open, GuildHall.any_open) and are uncovered when it opens.

const SHEET_SHADER := preload("res://assets/shaders/dust_sheet.gdshader")
## How often a Guild Hall piece re-checks whether the hall is open.
const RECHECK := 1.0

var kind: StringName
var cell: Vector2i
var map: ArenaMap
## Mirrored, so a piece against a left-hand wall faces into the room.
var flip := false
## Guild Hall furniture, and whether it is under its dust sheet now.
var guild := false
var covered := false
var _piece: Node2D
var _check := 0.0


func setup(p_kind: StringName, p_cell: Vector2i, p_map: ArenaMap, p_flip: bool = false) -> Furniture:
	kind = p_kind
	cell = p_cell
	map = p_map
	flip = p_flip
	position = map.cell_to_world(cell)
	name = "furniture_%s_%d_%d" % [kind, cell.x, cell.y]
	guild = String(kind).begins_with("gh_")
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
	# The piece itself is a child so the dust sheet shader doesn't touch the shadow.
	_piece = Node2D.new()
	_piece.name = "Piece"
	var mat := ShaderMaterial.new()
	mat.shader = SHEET_SHADER
	_piece.material = mat
	_piece.draw.connect(_draw_piece)
	add_child(_piece)
	if guild:
		_set_covered(not GuildHall.any_open())
	else:
		set_process(false)


func _process(delta: float) -> void:
	_check -= delta
	if _check <= 0.0:
		_check = RECHECK
		_set_covered(not GuildHall.any_open())


func _set_covered(value: bool) -> void:
	if covered != value:
		_piece.queue_redraw()
	covered = value
	(_piece.material as ShaderMaterial).set_shader_parameter("covered", covered)


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	FastDraw.disc(self, Vector2.ZERO, 10.0, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO)


func _draw_piece() -> void:
	if covered:
		# The sheet's hem pooled on the floor around the piece (the shader paints it sheet-coloured).
		_piece.draw_set_transform(Vector2(0, -1), 0.0, Vector2(1.0, 0.45))
		FastDraw.disc(_piece, Vector2.ZERO, 11.0, Color(0.55, 0.55, 0.55))
		_piece.draw_set_transform(Vector2.ZERO)
	_piece.draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1.0 if flip else 1.0, 1.0))
	if SpriteMeta.PROPS.has(kind):
		PropSprite.draw(_piece, kind, Vector2.ZERO)
	_piece.draw_set_transform(Vector2.ZERO)
