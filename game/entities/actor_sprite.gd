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
	offset = Vector2(SpriteMeta.FRAME) * 0.5 - Vector2(SpriteMeta.ORIGIN)
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	material = mat
	_apply()


func has_anim(p_anim: StringName) -> bool:
	return meta.anims.has(String(p_anim))


## Faces a direction: the view from its vertical part, the mirror from its horizontal part (kept
## when the direction is nearly vertical, so walking straight up or down doesn't flicker).
func set_facing(dir: Vector2) -> void:
	if dir.length_squared() < 0.0001:
		return
	view = 1 if dir.y < -BACK_THRESHOLD else 0
	if absf(dir.x) > 0.05:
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
	frame = _frame_number()


func _frame_number() -> int:
	var info: Dictionary = meta.anims[String(anim)]
	var row := view * int(meta.view_rows) + int(info.row)
	return row * int(meta.columns) + frame_index
