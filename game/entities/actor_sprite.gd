class_name ActorSprite
extends Sprite2D
## An actor's animated sprite sheet (art/make_slice.py → SpriteMeta), drawn with its feet on the
## parent's origin. Two drawn views, "front" (facing the camera) and "back", both facing right; left
## facings mirror them. The palette-swap shader recolours skin, outfit and accent, and does the hit
## flash and status tints. The owning actor picks the animation each physics frame.

const SHADER := preload("res://assets/shaders/actor_sprite.gdshader")
const VIEWS: Array[String] = ["front", "back"]
## Facing this far up (y < -BACK_THRESHOLD) shows the back view.
const BACK_THRESHOLD := 0.2

var sheet: StringName = &""
var meta: Dictionary = {}
var anim: StringName = &"idle"
## 0 front, 1 back.
var view: int = 0
var frame_index: int = 0
var _time: float = 0.0
## A contestant's species and gear (set_look); null draws the sheet as authored.
var look: ContestantLook = null

## Sprite pixels that locate the head and torso in each frame (rig_landmarks): the authored hair and
## jacket/tee colours of art/make_slice.py.
const HAIR_KEYS: Array[Color] = [Color8(122, 74, 42), Color8(78, 46, 26)]
const TORSO_KEYS: Array[Color] = [Color8(121, 212, 217), Color8(63, 193, 201), Color8(39, 120, 125),
	Color8(217, 212, 199), Color8(170, 164, 150)]
static var _landmarks := {}


## A sprite for a SpriteMeta sheet, or null when there is no such sheet.
static func create(p_sheet: StringName) -> ActorSprite:
	if not SpriteMeta.SHEETS.has(p_sheet):
		return null
	var s := ActorSprite.new()
	s.setup(p_sheet)
	return s


func setup(p_sheet: StringName) -> void:
	sheet = p_sheet
	meta = SpriteMeta.SHEETS[p_sheet]
	name = "Sprite"
	texture = load(str(meta.path))
	hframes = int(meta.columns)
	vframes = int(meta.rows)
	centered = true
	offset = frame_size() * 0.5 - Vector2(meta.get("origin", SpriteMeta.ORIGIN))
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	material = mat
	_apply()


## One frame's size: enemy sheets (art/enemy_art.py) are painted at their own size, the rest at SpriteMeta.FRAME.
func frame_size() -> Vector2:
	return Vector2(meta.get("frame", SpriteMeta.FRAME))


## The body radius the sheet is painted for: an actor of that radius draws it at scale 1.
func painted_radius() -> float:
	return float(meta.get("radius", 6.0))


func has_anim(p_anim: StringName) -> bool:
	return meta.anims.has(String(p_anim))


## Faces a direction: the view from its vertical part, the mirror from its horizontal part (kept
## when the direction is nearly vertical, so walking straight up or down doesn't flicker).
func set_facing(dir: Vector2) -> void:
	if dir.length_squared() < 0.0001:
		return
	view = 1 if dir.y < -BACK_THRESHOLD else 0
	if absf(dir.x) > 0.05:
		if flip_h != (dir.x < 0.0) and look:
			queue_redraw()
		flip_h = dir.x < 0.0


## Plays an animation from its current time (restart: from the start).
func play(p_anim: StringName, restart: bool = false) -> void:
	if not has_anim(p_anim):
		return
	if p_anim != anim or restart:
		anim = p_anim
		_time = 0.0
	_apply()


func advance(delta: float, speed: float = 1.0) -> void:
	_time += delta * speed
	_apply()


## Shows an animation at a fraction (0..1) of its frames: for animations timed by game state
## (attack phases, death) instead of a clock.
func show_progress(p_anim: StringName, t: float) -> void:
	if not has_anim(p_anim):
		return
	anim = p_anim
	var info: Dictionary = meta.anims[String(p_anim)]
	var count := int(info.count)
	frame_index = clampi(int(clampf(t, 0.0, 1.0) * count), 0, count - 1)
	_time = float(frame_index) / float(info.fps)
	frame = _frame_number()
	if look:
		queue_redraw()


## Frame within an animation after time seconds (loops wrap, one-shots hold the last frame).
static func frame_at(info: Dictionary, time: float) -> int:
	var count := int(info.count)
	var i := int(floorf(maxf(0.0, time) * float(info.fps)))
	return i % count if bool(info.loop) else mini(i, count - 1)


func is_finished() -> bool:
	var info: Dictionary = meta.anims.get(String(anim), {})
	return not info.is_empty() and not bool(info.loop) and frame_index >= int(info.count) - 1


## The front hand on the current frame, relative to the feet and mirrored with the sprite.
func hand_anchor() -> Vector2:
	var hands: Array = meta.hands[VIEWS[view]].get(String(anim), [])
	if hands.is_empty():
		return Vector2(4, -10)
	var h: Vector2i = hands[mini(frame_index, hands.size() - 1)]
	return Vector2(-h.x if flip_h else h.x, h.y) * scale


func set_swap(p_skin: Color, p_outfit: Color, p_accent: Color) -> void:
	var mat := material as ShaderMaterial
	mat.set_shader_parameter("swap", true)
	mat.set_shader_parameter("skin", Vector3(p_skin.r, p_skin.g, p_skin.b))
	mat.set_shader_parameter("outfit", Vector3(p_outfit.r, p_outfit.g, p_outfit.b))
	mat.set_shader_parameter("accent", Vector3(p_accent.r, p_accent.g, p_accent.b))


## Dresses a contestant: palette swap for skin, jacket, collar, hair (or hat), tee (or body armour)
## and sneakers (or feet gear), plus the drawn extras (ears, beard, brims, vests, gloves, pendant).
## Scale (look.width / look.height) stays the owner's, since it also crouches and squashes.
func set_look(p_look: ContestantLook) -> void:
	look = p_look
	if look == null:
		(material as ShaderMaterial).set_shader_parameter("gear", false)
		queue_redraw()
		return
	set_swap(look.skin, look.outfit, look.accent)
	var mat := material as ShaderMaterial
	mat.set_shader_parameter("gear", true)
	var hair := look.hair_paint()
	mat.set_shader_parameter("hair", Vector3(hair.r, hair.g, hair.b))
	mat.set_shader_parameter("shirt", Vector3(look.shirt.r, look.shirt.g, look.shirt.b))
	mat.set_shader_parameter("shoes", Vector3(look.shoes.r, look.shoes.g, look.shoes.b))
	queue_redraw()


## Per frame number: {"hair": Rect2i, "torso": Rect2i} in frame pixels (empty rects when absent),
## found once per sheet from the authored colours.
static func rig_landmarks(p_sheet: StringName) -> Array:
	if _landmarks.has(p_sheet):
		return _landmarks[p_sheet]
	var out: Array = []
	var info: Dictionary = SpriteMeta.SHEETS.get(p_sheet, {})
	var tex := load(str(info.get("path", ""))) as Texture2D if not info.is_empty() else null
	if tex:
		var img := tex.get_image()
		if img.is_compressed():
			img.decompress()
		var columns := int(info.columns)
		for n in columns * int(info.rows):
			var origin := Vector2i(n % columns, n / columns) * SpriteMeta.FRAME
			var hair := Rect2i()
			var torso := Rect2i()
			for y in SpriteMeta.FRAME.y:
				for x in SpriteMeta.FRAME.x:
					var c := img.get_pixelv(origin + Vector2i(x, y))
					if c.a < 0.5:
						continue
					if _matches(c, HAIR_KEYS):
						hair = Rect2i(x, y, 1, 1) if hair.size == Vector2i.ZERO else hair.merge(Rect2i(x, y, 1, 1))
					elif _matches(c, TORSO_KEYS):
						torso = Rect2i(x, y, 1, 1) if torso.size == Vector2i.ZERO else torso.merge(Rect2i(x, y, 1, 1))
			out.append({"hair": hair, "torso": torso})
	_landmarks[p_sheet] = out
	return out


static func _matches(c: Color, keys: Array[Color]) -> bool:
	for k in keys:
		if absf(c.r - k.r) < 0.01 and absf(c.g - k.g) < 0.01 and absf(c.b - k.b) < 0.01:
			return true
	return false


## The look's drawn extras, over the sheet (Sprite2D draws its texture first). Shapes are laid out in
## frame pixels facing right and mirrored with the sprite.
func _draw() -> void:
	if look == null:
		return
	var marks: Array = rig_landmarks(sheet)
	if frame >= marks.size():
		return
	var hair: Rect2i = marks[frame].hair
	var torso: Rect2i = marks[frame].torso
	var front := view == 0
	if hair.size != Vector2i.ZERO:
		_draw_head(hair, front)
	if torso.size != Vector2i.ZERO:
		_draw_body(torso, front)
	var hands: Array = meta.hands[VIEWS[view]].get(String(anim), [])
	if not hands.is_empty() and (look.hands.a > 0.0 or look.ring.a > 0.0):
		var h: Vector2i = hands[mini(frame_index, hands.size() - 1)] + SpriteMeta.ORIGIN
		if look.hands.a > 0.0:
			var big := 1 if look.hands_shape == &"mitts" else 0
			_px(Rect2i(h.x - 2 - big, h.y - 1 - big, 3 + big * 2, 3 + big), look.hands)
			_px(Rect2i(h.x - 2 - big, h.y + 1, 3 + big * 2, 1), look.hands.darkened(0.35))
		elif look.ring.a > 0.0:
			_px(Rect2i(h.x - 1, h.y, 1, 1), look.ring.lightened(0.3))


func _draw_head(hair: Rect2i, front: bool) -> void:
	var x := hair.position.x
	var y := hair.position.y
	var w := hair.size.x
	if look.ears == &"pointed":
		var skin := look.skin
		for side in [-1, 1]:
			var ex := x - 1 if side < 0 else x + w
			_px(Rect2i(ex, y + 4, 1, 2), skin)
			_px(Rect2i(ex + side, y + 3, 1, 2), skin * 0.82)
			_px(Rect2i(ex + side * 2, y + 2, 1, 1), skin * 0.82)
	if look.beard and front:
		var beard := look.hair
		_px(Rect2i(x + 3, y + 7, 6, 2), beard)
		_px(Rect2i(x + 4, y + 9, 4, 1), beard * 0.75)
		_px(Rect2i(x + 5, y + 10, 2, 1), beard * 0.6)
	if look.head.a <= 0.0:
		return
	var cx := x + w / 2
	match look.head_shape:
		&"brim":
			_px(Rect2i(x - 1, y + 3, w + 3, 1), look.head.darkened(0.3))
			_px(Rect2i(cx - 1, y - 1, 3, 1), look.head)
		&"cone":
			for i in 4:
				_px(Rect2i(cx - 2 + (i + 1) / 2, y - 1 - i, 5 - (i + 1) / 2 * 2, 1), look.head.lightened(0.15 * float(i % 2)))
		&"dome":
			_px(Rect2i(cx - 1, y, 2, 4), Color(1, 1, 1, 0.85))
			_px(Rect2i(x, y + 3, w, 1), look.head.darkened(0.4))


func _draw_body(torso: Rect2i, front: bool) -> void:
	var x := torso.position.x
	var y := torso.position.y
	var w := torso.size.x
	var h := torso.size.y
	if look.body.a > 0.0:
		match look.body_shape:
			&"stripes":
				_px(Rect2i(x + 1, y + 1, 2, h - 2), look.body)
				_px(Rect2i(x + w - 3, y + 1, 2, h - 2), look.body)
				_px(Rect2i(x + 1, y + 4, w - 2, 1), Color(0.92, 0.92, 0.88))
			&"box":
				_px(Rect2i(x, y + 1, w, h - 1), look.body)
				_px(Rect2i(x, y + 1, w, 1), look.body.darkened(0.35))
				_px(Rect2i(x + w / 2, y + 2, 1, h - 2), look.body.darkened(0.2))
			&"sparkle":
				for i in 4:
					var px := x + 1 + (i * 3 + frame_index * 2) % maxi(1, w - 2)
					var py := y + 1 + (i * 5 + frame_index) % maxi(1, h - 2)
					_px(Rect2i(px, py, 1, 1), look.body.lightened(0.5))
			_:
				# Plain armour: shoulder plates in its colour.
				_px(Rect2i(x, y + 1, 2, 2), look.body)
				_px(Rect2i(x + w - 2, y + 1, 2, 2), look.body)
	if look.amulet.a > 0.0 and front:
		var cx := x + w / 2
		_px(Rect2i(cx - 2, y + 1, 1, 1), look.amulet.darkened(0.4))
		_px(Rect2i(cx + 1, y + 1, 1, 1), look.amulet.darkened(0.4))
		_px(Rect2i(cx - 1, y + 2, 2, 2), look.amulet)


## Fills a rect given in frame pixels (facing right), mirrored when the sprite is.
func _px(r: Rect2i, color: Color) -> void:
	if r.size.x <= 0 or r.size.y <= 0:
		return
	var x := r.position.x - SpriteMeta.ORIGIN.x
	if flip_h:
		x = SpriteMeta.ORIGIN.x - r.position.x - r.size.x
	draw_rect(Rect2(x, r.position.y - SpriteMeta.ORIGIN.y, r.size.x, r.size.y), color)


func set_flash(amount: float) -> void:
	(material as ShaderMaterial).set_shader_parameter("flash", amount)


func set_tint(color: Color, amount: float) -> void:
	(material as ShaderMaterial).set_shader_parameter("tint", Vector4(color.r, color.g, color.b, amount))


## An actor's status look (Actor._body_color's rules, as a tint): burning, rooted, slowed.
func show_status(actor: Actor) -> void:
	if actor.is_burning():
		set_tint(Color(1.0, 0.45, 0.1), 0.35 + 0.15 * sin(Time.get_ticks_msec() / 60.0))
	elif actor.is_rooted():
		set_tint(Color(0.6, 0.6, 0.65), 0.45)
	elif actor.is_slowed():
		set_tint(Color(0.5, 0.7, 1.0), 0.35)
	else:
		set_tint(Color.WHITE, 0.0)


func _apply() -> void:
	var info: Dictionary = meta.anims.get(String(anim), {})
	if info.is_empty():
		return
	frame_index = frame_at(info, _time)
	var n := _frame_number()
	if n != frame and look:
		queue_redraw()
	frame = n


func _frame_number() -> int:
	var info: Dictionary = meta.anims[String(anim)]
	var row := view * int(meta.view_rows) + int(info.row)
	return row * int(meta.columns) + frame_index
