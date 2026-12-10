class_name TitleBackdrop
extends Control
## The title screen's key art ("Prime Time", art/title_art.py): the lit Sewers set, a contestant with a
## raised sword under one work lamp, and interns closing in around them. The set and the hero are baked
## stills; the interns hold one pose from their own sheets (a frozen tableau: the playtest found the looping
## wind-ups frantic) at the light level baked for their spot. Only the lamp flickers now and then and dust
## drifts slowly through its cone. Purely decorative: no input, no
## gameplay state, so it may read the wall clock.

const CONE_COLOR := Color(1.0, 0.84, 0.5)
const CONE_ALPHA := 0.1
const CONE_HALF_TOP := 12.0
const CONE_HALF_BOTTOM := 130.0
const CONE_BOTTOM := TitleArtMeta.PANEL_TOP
const MOTES := 18

var _time := 0.0
var _flicker := 1.0
var _actors: Node2D
var _interns: Array[ActorSprite] = []
var _motes: Array[Vector3] = []
var _front: Control


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back := TextureRect.new()
	back.texture = load(TitleArtMeta.BACKDROP)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(back)
	_actors = Node2D.new()
	_actors.y_sort_enabled = true
	add_child(_actors)
	var phase := 0.0
	for row: Dictionary in TitleArtMeta.INTERNS:
		var s := ActorSprite.create(row["sheet"])
		if s == null:
			continue
		var holder := Node2D.new()
		holder.position = row["feet"]
		holder.scale = Vector2.ONE * TitleArtMeta.INTERN_SCALE
		_actors.add_child(holder)
		holder.add_child(s)
		s.flip_h = row["mirrored"]
		s.play(row["anim"])
		s.advance(phase)
		phase += 0.37
		var lit: float = row["light"]
		s.modulate = Color(lit, lit, lit * 1.05)
		_interns.append(s)
	var hero := Sprite2D.new()
	hero.texture = load(TitleArtMeta.HERO)
	hero.centered = false
	hero.offset = Vector2(-TitleArtMeta.HERO_SIZE.x / 2.0, -TitleArtMeta.HERO_SIZE.y)
	hero.position = TitleArtMeta.HERO_FEET
	hero.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_actors.add_child(hero)
	# A front layer for the lamp cone, the fixture and the dust, drawn over the actors.
	var front := Control.new()
	_front = front
	front.set_anchors_preset(Control.PRESET_FULL_RECT)
	front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	front.draw.connect(_draw_front.bind(front))
	add_child(front)
	var seed_rng := RandomNumberGenerator.new()
	seed_rng.seed = 7
	for i in MOTES:
		_motes.append(Vector3(seed_rng.randf(), seed_rng.randf(), seed_rng.randf_range(0.4, 1.0)))


func _process(delta: float) -> void:
	_time += delta
	# A steady lamp with a short stutter every few seconds.
	var cycle := fmod(_time, 5.3)
	_flicker = 1.0
	if cycle > 4.6:
		_flicker = 0.35 if int(cycle * 20.0) % 3 == 0 else 0.85
	_front.queue_redraw()


func _draw_front(canvas: Control) -> void:
	var lamp := TitleArtMeta.LAMP
	var cone := PackedVector2Array([lamp + Vector2(-CONE_HALF_TOP, 8), lamp + Vector2(CONE_HALF_TOP, 8),
		Vector2(lamp.x + CONE_HALF_BOTTOM, CONE_BOTTOM), Vector2(lamp.x - CONE_HALF_BOTTOM, CONE_BOTTOM)])
	canvas.draw_colored_polygon(cone, Color(CONE_COLOR, CONE_ALPHA * _flicker))
	var inner := PackedVector2Array([lamp + Vector2(-6, 8), lamp + Vector2(6, 8),
		Vector2(lamp.x + CONE_HALF_BOTTOM * 0.55, CONE_BOTTOM), Vector2(lamp.x - CONE_HALF_BOTTOM * 0.55, CONE_BOTTOM)])
	canvas.draw_colored_polygon(inner, Color(CONE_COLOR, CONE_ALPHA * 0.6 * _flicker))
	# the fixture: a housing and the lit tube
	canvas.draw_rect(Rect2(lamp.x - 18, 0, 36, 6), Color8(40, 40, 46))
	canvas.draw_rect(Rect2(lamp.x - 12, 6, 24, 3), Color8(255, 236, 170).lerp(Color8(120, 110, 90), 1.0 - _flicker))
	# dust in the beam: drifts down slowly, only drawn inside the cone
	for m in _motes:
		var t := fmod(m.y + _time * 0.02 * m.z, 1.0)
		var y := lerpf(12.0, CONE_BOTTOM - 6.0, t)
		var half := lerpf(CONE_HALF_TOP, CONE_HALF_BOTTOM, (y - 8.0) / (CONE_BOTTOM - 8.0))
		var x := lamp.x + (m.x * 2.0 - 1.0) * half * 0.8 + sin(_time * 0.7 + m.x * 9.0) * 3.0
		canvas.draw_rect(Rect2(floorf(x), floorf(y), 1, 1), Color(1.0, 0.93, 0.75, 0.55 * m.z * _flicker))
