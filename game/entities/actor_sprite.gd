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
## Glove shapes are mirrored about this frame x while drawing the back hand (0: not mirrored).
var _mirror_x := 0
## The last flash and tint sent to the shader: actors set them every physics frame, and a shader
## parameter write costs far more than the comparison.
var _flash_sent := -1.0
var _tint_sent := Vector4(-1, -1, -1, -1)

## Sprite pixels that locate the head and torso in each frame (rig_landmarks): the authored hair and
## jacket/tee colours of art/make_slice.py.
const HAIR_KEYS: Array[Color] = [Color8(122, 74, 42), Color8(78, 46, 26)]
const TORSO_KEYS: Array[Color] = [Color8(121, 212, 217), Color8(63, 193, 201), Color8(39, 120, 125),
	Color8(217, 212, 199), Color8(170, 164, 150)]
const FEET_KEYS: Array[Color] = [Color8(210, 58, 58), Color8(142, 34, 40)]
static var _landmarks := {}
static var _stills := {}


## A sprite for a SpriteMeta sheet, or null when there is no such sheet.
static func create(p_sheet: StringName) -> ActorSprite:
	if not SpriteMeta.SHEETS.has(p_sheet):
		return null
	var s := ActorSprite.new()
	s.setup(p_sheet)
	return s


## One still frame of a sheet (front view), trimmed to its painted pixels, for menus (the bestiary's
## pictures). Null when there is no such sheet or animation. Cached.
static func still(p_sheet: StringName, p_anim: StringName = &"idle", p_frame: int = 0) -> Texture2D:
	var key := "%s/%s/%d" % [p_sheet, p_anim, p_frame]
	if _stills.has(key):
		return _stills[key]
	var info: Dictionary = SpriteMeta.SHEETS.get(p_sheet, {})
	if info.is_empty() or not (info.anims as Dictionary).has(String(p_anim)):
		return null
	var sheet_tex := load(str(info.path)) as Texture2D
	if sheet_tex == null:
		return null
	var size := Vector2i(info.get("frame", SpriteMeta.FRAME))
	var a: Dictionary = info.anims[String(p_anim)]
	var cell := Rect2i(Vector2i(mini(p_frame, int(a.count) - 1) * size.x, int(a.row) * size.y), size)
	var used := sheet_tex.get_image().get_region(cell).get_used_rect()
	var tex := AtlasTexture.new()
	tex.atlas = sheet_tex
	tex.region = Rect2(cell.position + used.position, used.size) if used.size != Vector2i.ZERO else Rect2(cell)
	_stills[key] = tex
	return tex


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
	_flash_sent = -1.0
	_tint_sent = Vector4(-1, -1, -1, -1)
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
	# Contestant rigs share anchors, so a look can swap the body without the owner noticing.
	if look and String(sheet).begins_with("contestant") and look.sheet() != sheet \
			and SpriteMeta.SHEETS.has(look.sheet()):
		var keep := frame
		setup(look.sheet())
		frame = keep
	if look == null:
		(material as ShaderMaterial).set_shader_parameter("gear", false)
		queue_redraw()
		return
	set_swap(look.skin, look.jacket, look.accent)
	var mat := material as ShaderMaterial
	mat.set_shader_parameter("gear", true)
	var hair := look.hair_paint()
	mat.set_shader_parameter("hair", Vector3(hair.r, hair.g, hair.b))
	mat.set_shader_parameter("shirt", Vector3(look.shirt.r, look.shirt.g, look.shirt.b))
	mat.set_shader_parameter("shoes", Vector3(look.shoes.r, look.shoes.g, look.shoes.b))
	queue_redraw()


## Per frame number: {"hair": Rect2i, "torso": Rect2i, "feet": Rect2i} in frame pixels (empty rects
## when absent), found once per sheet from the authored colours.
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
			var feet := Rect2i()
			for y in SpriteMeta.FRAME.y:
				for x in SpriteMeta.FRAME.x:
					var c := img.get_pixelv(origin + Vector2i(x, y))
					if c.a < 0.5:
						continue
					var px := Rect2i(x, y, 1, 1)
					if _matches(c, HAIR_KEYS):
						hair = px if hair.size == Vector2i.ZERO else hair.merge(px)
					elif _matches(c, TORSO_KEYS):
						torso = px if torso.size == Vector2i.ZERO else torso.merge(px)
					elif _matches(c, FEET_KEYS):
						feet = px if feet.size == Vector2i.ZERO else feet.merge(px)
			out.append({"hair": hair, "torso": torso, "feet": feet})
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
	if look.shoes != ContestantLook.DEFAULT_SHOES:
		var boots := gear_feet()
		if boots.is_empty():
			# Frames without foot anchors (toppling over): one boot over the sneakers found.
			var feet: Rect2i = marks[frame].get("feet", Rect2i())
			if feet.size != Vector2i.ZERO:
				_draw_foot(Rect2i(feet.position.x, feet.position.y - 3, feet.size.x, 5), look.shoes)
		for i in boots.size():
			# The far foot first, a shade darker, so the near boot overlaps it.
			_draw_foot(boots[i], look.shoes.darkened(0.15) if i == 0 and boots.size() > 1 else look.shoes)
	var hands: Array = meta.hands[VIEWS[view]].get(String(anim), [])
	if not hands.is_empty() and (look.hands.a > 0.0 or look.ring.a > 0.0):
		var h: Vector2i = hands[mini(frame_index, hands.size() - 1)] + SpriteMeta.ORIGIN
		if look.hands.a > 0.0:
			var back := back_hand_anchor()
			if back != h:
				_draw_hand(back, look.hands.darkened(0.15), true)
			_draw_hand(h, look.hands)
		elif look.ring.a > 0.0:
			_px(Rect2i(h.x - 1, h.y, 1, 1), look.ring.lightened(0.3))


## The back hand on the current frame in frame pixels (sheets without one: the front hand).
func back_hand_anchor() -> Vector2i:
	var all: Dictionary = meta.get("back_hands", meta.hands)
	var hands: Array = all[VIEWS[view]].get(String(anim), [])
	if hands.is_empty():
		return Vector2i(-1000, -1000)
	return hands[mini(frame_index, hands.size() - 1)] + SpriteMeta.ORIGIN


## Each foot's boot area on the current frame in frame pixels (far foot first; the last two rows are
## the shoe). Empty for sheets or frames without foot anchors.
func gear_feet() -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	if not meta.has("feet"):
		return out
	var per_frame: Array = meta.feet[VIEWS[view]].get(String(anim), [])
	if per_frame.is_empty():
		return out
	for r: Rect2i in per_frame[mini(frame_index, per_frame.size() - 1)]:
		out.append(Rect2i(r.position + SpriteMeta.ORIGIN, r.size))
	return out


## A glove over the hand at h (the hand's pixels are h.x - 1..h.x). The back hand is mirrored, so cuffs
## and thumbs face the other way.
func _draw_hand(h: Vector2i, c: Color, mirror: bool = false) -> void:
	_mirror_x = 2 * h.x - 1 if mirror else 0
	var dark := c.darkened(0.4)
	match look.hands_shape:
		&"mitts":
			# Oven mitts: a puffy block with a quilted seam and a thumb.
			_gpx(Rect2i(h.x - 3, h.y - 3, 5, 5), dark)
			_gpx(Rect2i(h.x - 2, h.y - 2, 3, 3), c)
			_gpx(Rect2i(h.x + 2, h.y - 2, 1, 2), c)
			_gpx(Rect2i(h.x - 2, h.y, 3, 1), c.lightened(0.3))
		&"long":
			# Rubber gloves up the forearm, with a rolled cuff.
			_gpx(Rect2i(h.x - 2, h.y - 1, 4, 3), c)
			_gpx(Rect2i(h.x - 3, h.y - 4, 3, 3), c)
			_gpx(Rect2i(h.x - 3, h.y - 4, 3, 1), c.lightened(0.35))
			_gpx(Rect2i(h.x - 2, h.y + 1, 4, 1), dark)
		&"fingerless":
			_gpx(Rect2i(h.x - 2, h.y - 1, 4, 2), c)
			_gpx(Rect2i(h.x - 2, h.y + 1, 4, 1), look.skin)
			_gpx(Rect2i(h.x - 3, h.y - 2, 1, 2), c.lightened(0.25))
		_:
			_gpx(Rect2i(h.x - 2, h.y - 1, 4, 3), c)
			_gpx(Rect2i(h.x - 2, h.y + 1, 4, 1), dark)
			_gpx(Rect2i(h.x - 3, h.y - 2, 2, 1), c.lightened(0.3))
	if look.ring.a > 0.0 and not mirror:
		_gpx(Rect2i(h.x, h.y - 1, 1, 1), look.ring.lightened(0.3))
	_mirror_x = 0


## _px for glove shapes, mirrored about _mirror_x when it is set.
func _gpx(r: Rect2i, color: Color) -> void:
	if _mirror_x != 0:
		r.position.x = _mirror_x - r.position.x - r.size.x
	_px(r, color)


## Footwear over one foot. r is the foot's boot area: from where the leg starts (at most three rows
## up) down to the sole, the shoe being the last two rows; the boot shapes cover the whole sneaker
## and the shin above it, so nothing of the foot shows through while walking.
func _draw_foot(r: Rect2i, c: Color) -> void:
	var x := r.position.x
	var w := r.size.x
	var y := r.end.y - 2  # the shoe's upper row; y + 1 is the sole
	var top := r.position.y
	match look.feet_shape:
		&"boots":
			# Steel toes: work boots up the shin, a laced front and a bare steel cap at the toe.
			_px(Rect2i(x, top, w, y + 1 - top), c)
			_px(Rect2i(x, top, w, 1), c.darkened(0.35))
			_px(Rect2i(x, top + 1, 1, y - top), c.darkened(0.2))
			for ly in range(top + 1, y, 2):
				_px(Rect2i(x + w / 2 - 1, ly, 2, 1), Color(0.85, 0.8, 0.6))
			_px(Rect2i(x + w - 2, y, 3, 1), Color("b8c2c8"))
			_px(Rect2i(x, y + 1, w + 1, 1), c.darkened(0.55))
		&"clogs":
			# Foam clogs: chunky, rounded, with the holes.
			_px(Rect2i(x - 1, y - 1, w + 2, 3), c)
			_px(Rect2i(x - 1, y + 1, w + 2, 1), c.darkened(0.4))
			for i in 2:
				_px(Rect2i(x + 1 + i * 2, y - 1, 1, 1), c.darkened(0.45))
		&"socks":
			# Socks and sandals: white socks pulled high, dark straps over them.
			var sock := Color(0.94, 0.94, 0.9)
			_px(Rect2i(x, top, w, y + 1 - top), sock)
			_px(Rect2i(x, top, w, 1), Color(0.75, 0.3, 0.3))
			_px(Rect2i(x, top + 1, 1, y - top), sock.darkened(0.12))
			_px(Rect2i(x + 1, y, 1, 1), c.darkened(0.5))
			_px(Rect2i(x + w - 2, y, 1, 1), c.darkened(0.5))
			_px(Rect2i(x - 1, y + 1, w + 2, 1), c.darkened(0.3))
		_:
			_px(Rect2i(x, y - 1, w, 2), c)
			_px(Rect2i(x, y + 1, w, 1), c.darkened(0.45))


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
	var c := look.head
	var dark := c.darkened(0.4)
	match look.head_shape:
		&"brim":
			# Hard hat: a tall shell with a ridge, and a brim all round.
			_px(Rect2i(x + 1, y - 2, w - 2, 1), dark)
			_px(Rect2i(x, y - 1, w, 4), c)
			_px(Rect2i(x - 1, y, 1, 3), dark)
			_px(Rect2i(x + w, y, 1, 3), dark)
			_px(Rect2i(cx - 1, y - 1, 2, 4), c.lightened(0.3))
			_px(Rect2i(x - 2, y + 3, w + 5, 1), c.darkened(0.25))
			_px(Rect2i(x - 2, y + 4, w + 5, 1), dark)
		&"cone":
			# Tinfoil hat: a tall crinkled cone with glints.
			for i in 7:
				var half := maxi(0, (w + 1) / 2 - (i + 1) * (w + 1) / 14)
				_px(Rect2i(cx - half, y + 1 - i, half * 2 + 1, 1), c.lightened(0.2) if i % 2 == 0 else c.darkened(0.15))
			_px(Rect2i(x - 1, y + 2, w + 2, 1), c.darkened(0.3))
			_px(Rect2i(cx - 1, y - 2, 1, 1), Color.WHITE)
			_px(Rect2i(cx + 1, y - 4, 1, 1), Color.WHITE)
		&"dome":
			# Bike helmet: a pointed shell with vents and a chin strap.
			_px(Rect2i(x - 1, y - 2, w + 2, 5), c)
			_px(Rect2i(x - 2, y, 1, 3), dark)
			_px(Rect2i(x + w + 1, y + 1, 1, 2), c)
			_px(Rect2i(x - 1, y - 2, w + 2, 1), c.lightened(0.25))
			for i in 3:
				_px(Rect2i(x + 1 + i * 3, y - 1, 1, 2), c.darkened(0.6))
			_px(Rect2i(x - 1, y + 3, w + 2, 1), dark)
			if front:
				_px(Rect2i(x + w - 2, y + 4, 1, 4), Color(0.15, 0.15, 0.18))
		_:
			# Anything else: a cap with a peak out front.
			_px(Rect2i(x, y - 1, w, 4), c)
			_px(Rect2i(x + w - 1, y + 2, 4, 1), dark)
			_px(Rect2i(x + 1, y - 1, w - 2, 1), c.lightened(0.25))


func _draw_body(torso: Rect2i, front: bool) -> void:
	var x := torso.position.x
	var y := torso.position.y
	var w := torso.size.x
	var h := torso.size.y
	if look.body.a > 0.0:
		var c := look.body
		match look.body_shape:
			&"stripes":
				# Hi-vis vest (the jacket already took its yellow): two silver reflective bands.
				var silver := Color(0.9, 0.92, 0.95)
				_px(Rect2i(x + 1, y + 3, w - 2, 1), silver)
				_px(Rect2i(x + 1, y + h - 3, w - 2, 1), silver)
				_px(Rect2i(x + 1, y + 4, w - 2, 1), silver.darkened(0.3))
			&"box":
				# Cardboard armour: a box worn over everything, flaps open, taped down the middle.
				_px(Rect2i(x - 1, y, w + 2, h + 2), c.darkened(0.3))
				_px(Rect2i(x, y + 1, w, h), c)
				_px(Rect2i(x - 2, y - 1, 3, 2), c.lightened(0.15))
				_px(Rect2i(x + w - 1, y - 1, 3, 2), c.lightened(0.15))
				_px(Rect2i(x + w / 2 - 1, y + 1, 2, h), Color(0.75, 0.68, 0.45))
				if front:
					# A shipping label.
					_px(Rect2i(x + 1, y + 3, 4, 3), Color(0.93, 0.92, 0.86))
					_px(Rect2i(x + 2, y + 4, 2, 1), Color(0.3, 0.3, 0.35))
			&"sparkle":
				# Sequin jacket: a glitter that moves with the frames.
				for i in 8:
					var px := x + 1 + (i * 5 + frame_index * 3) % maxi(1, w - 2)
					var py := y + 1 + (i * 3 + frame_index * 2) % maxi(1, h - 2)
					_px(Rect2i(px, py, 1, 1), Color.WHITE if (i + frame_index) % 3 == 0 else c.lightened(0.55))
			_:
				# Plain armour: big shoulder plates and a belt.
				_px(Rect2i(x - 1, y, 4, 3), c.darkened(0.3))
				_px(Rect2i(x + w - 3, y, 4, 3), c.darkened(0.3))
				_px(Rect2i(x, y, 3, 1), c.lightened(0.3))
				_px(Rect2i(x + w - 3, y, 3, 1), c.lightened(0.3))
				_px(Rect2i(x + 1, y + h - 1, w - 2, 1), c.darkened(0.5))
	if look.amulet.a > 0.0 and front:
		var cx := x + w / 2
		var cord := look.amulet.darkened(0.45)
		_px(Rect2i(cx - 3, y, 1, 2), cord)
		_px(Rect2i(cx + 2, y, 1, 2), cord)
		_px(Rect2i(cx - 2, y + 2, 1, 1), cord)
		_px(Rect2i(cx + 1, y + 2, 1, 1), cord)
		_px(Rect2i(cx - 1, y + 3, 3, 3), look.amulet)
		_px(Rect2i(cx - 1, y + 3, 1, 1), look.amulet.lightened(0.5))


## Fills a rect given in frame pixels (facing right), mirrored when the sprite is.
func _px(r: Rect2i, color: Color) -> void:
	if r.size.x <= 0 or r.size.y <= 0:
		return
	var x := r.position.x - SpriteMeta.ORIGIN.x
	if flip_h:
		x = SpriteMeta.ORIGIN.x - r.position.x - r.size.x
	draw_rect(Rect2(x, r.position.y - SpriteMeta.ORIGIN.y, r.size.x, r.size.y), color)


func set_flash(amount: float) -> void:
	if amount == _flash_sent:
		return
	_flash_sent = amount
	(material as ShaderMaterial).set_shader_parameter("flash", amount)


func set_tint(color: Color, amount: float) -> void:
	var tint := Vector4(color.r, color.g, color.b, amount)
	if tint == _tint_sent:
		return
	_tint_sent = tint
	(material as ShaderMaterial).set_shader_parameter("tint", tint)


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
