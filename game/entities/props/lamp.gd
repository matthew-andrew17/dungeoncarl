class_name Lamp
extends Node2D
## A studio work light on a dark floor (LightMap lamp): a soft flickering pool on the floor (decals),
## and a stand with a hot bulb (make_stand) on the y-sorted world layer, so it draws over floor traps.
## A biome can swap the work light for a prop with candles (BiomeDefinition.lamp_style): a candelabra
## or a cluster of candles, whose flames flicker and glow.

var _time := 0.0
var _radius := 40.0
var _stand: Node2D
## "work_light" or a SpriteMeta.PROPS sprite.
var style: StringName = &"work_light"


func setup(pos: Vector2, radius_px: float, p_style: StringName = &"work_light") -> Lamp:
	position = pos
	style = p_style if SpriteMeta.PROPS.has(p_style) else &"work_light"
	_radius = radius_px
	_time = fmod(pos.x * 0.37 + pos.y * 0.11, TAU)
	name = "Lamp"
	return self


func make_stand(at: Vector2 = position) -> Node2D:
	_stand = Node2D.new()
	_stand.name = "LampStand"
	_stand.position = at
	_stand.draw.connect(_draw_stand)
	return _stand


func _exit_tree() -> void:
	if is_instance_valid(_stand):
		_stand.queue_free()


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()
	if is_instance_valid(_stand):
		_stand.queue_redraw()


func _flicker() -> float:
	return 0.9 + 0.1 * sin(_time * 7.0) * sin(_time * 3.1)


func _draw() -> void:
	var flicker := _flicker()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	for i in 4:
		var t := float(i) / 4.0
		FastDraw.disc(self, Vector2.ZERO, _radius * (1.0 - t * 0.7) * flicker, Color(1.0, 0.8, 0.45, 0.025 + t * 0.02))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if not is_instance_valid(_stand):
		_paint_stand(self, flicker)


func _draw_stand() -> void:
	_paint_stand(_stand, _flicker())


func _paint_stand(c: CanvasItem, flicker: float) -> void:
	if style != &"work_light":
		PropSprite.draw(c, style, Vector2.ZERO)
		for i in PropSprite.flames(style).size():
			var tip: Vector2 = Vector2(PropSprite.flames(style)[i]) + Vector2(1, 1)
			var f := 0.85 + 0.15 * sin(_time * (9.0 + i * 1.7) + i)
			FastDraw.disc(c, tip, 3.5 * f, Color(1.0, 0.7, 0.3, 0.22 * f))
			FastDraw.disc(c, tip, 1.5, Color(1.0, 0.95, 0.7, 0.6 * f))
		return
	c.draw_line(Vector2(0, 0), Vector2(0, -16), Color(0.25, 0.22, 0.2), 2.0)
	c.draw_line(Vector2(-4, 0), Vector2(4, 0), Color(0.25, 0.22, 0.2), 2.0)
	FastDraw.disc(c, Vector2(0, -18), 3.0, Color(1.0, 0.9, 0.6, flicker))
	FastDraw.disc(c, Vector2(0, -18), 6.0, Color(1.0, 0.75, 0.35, 0.25 * flicker))
