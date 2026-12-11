class_name CastPortrait
extends Control
## A cast member's little portrait (the premiere's STARRING cards and the pause menu's Cast tab): the
## member's "sprite" (an ActorSprite sheet, shown at rest) or a code-drawn bust named by "look"
## (StoryBook.PORTRAIT_LOOKS). Busts are drawn on a 48x56 canvas and scaled to the control. The
## "contestant" look is the player's own sprite, dressed like them (species, colours, gear), when a
## contestant is on the floor; otherwise a drawn stand-in.

const CANVAS := Vector2(48, 56)
const PLATE := Color(0.09, 0.1, 0.14)

var member: Dictionary = {}
var accent := Color(0.8, 0.8, 0.9)
var _tex: Texture2D
var _has_actor := false


## Builds a portrait for a cast entry ({name, role, line, sprite or look}).
static func create(p_member: Dictionary, p_size: Vector2, p_accent: Color) -> CastPortrait:
	var p := CastPortrait.new()
	p.member = p_member
	p.accent = p_accent
	p.custom_minimum_size = p_size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sprite := str(p_member.get("sprite", ""))
	if sprite != "":
		p._tex = ActorSprite.still(StringName(sprite))
	elif p.look() == "contestant":
		p._dress_as_player()
	return p


## The first contestant's own sprite and look, standing in the portrait, feet on the plate's floor.
func _dress_as_player() -> void:
	var players := PlayerRegistry.get_players()
	var pc := players[0] as PlayerCharacter if not players.is_empty() else null
	if pc == null:
		return
	var actor := ActorSprite.create(&"contestant")
	if actor == null:
		return
	clip_contents = true
	var look_now := pc.look()
	actor.set_look(look_now)
	actor.set_facing(Vector2.DOWN)
	actor.play(&"idle")
	var k := (custom_minimum_size.y - 6.0) / 28.0
	actor.scale = Vector2(look_now.width, look_now.height) * k
	actor.position = Vector2(custom_minimum_size.x * 0.5, custom_minimum_size.y - 3.0)
	add_child(actor)
	_has_actor = true


func look() -> String:
	return str(member.get("look", ""))


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, PLATE)
	# A spotlight behind whoever it is.
	var glow := accent
	glow.a = 0.16
	draw_circle(size * Vector2(0.5, 0.42), size.x * 0.42, glow)
	if _tex:
		var t := Vector2(_tex.get_size())
		var s := minf((size.x - 6) / t.x, (size.y - 4) / t.y)
		s = maxf(1.0, floorf(s)) if s >= 1.0 else s
		var dst := Rect2((size - t * s) * Vector2(0.5, 1.0) - Vector2(0, 2), t * s)
		draw_texture_rect(_tex, dst, false)
	elif not _has_actor:
		var k := minf(size.x / CANVAS.x, size.y / CANVAS.y)
		draw_set_transform((size - CANVAS * k) * 0.5, 0.0, Vector2(k, k))
		match look():
			"corporate_bro": _draw_corporate_bro()
			"system_ai": _draw_system_ai()
			"auteur": _draw_auteur()
			"missing_poster": _draw_missing_poster()
			"intern": _draw_intern()
			_: _draw_contestant()
		draw_set_transform(Vector2.ZERO)
	var edge := accent
	edge.a = 0.6
	draw_rect(r, edge, false, 1.0)


func _poly(points: Array, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points), color)


func _shoulders(color: Color) -> void:
	_poly([Vector2(4, 56), Vector2(7, 44), Vector2(15, 39), Vector2(33, 39), Vector2(41, 44), Vector2(44, 56)], color)


## Chad: tan, a blond swoop, aviators, a smirk, a fleece quarter-zip vest over a popped collar and a
## Bluetooth earpiece. Corporate bro.
func _draw_corporate_bro() -> void:
	var skin := Color(0.93, 0.68, 0.48)
	_poly([Vector2(3, 56), Vector2(6, 45), Vector2(15, 39), Vector2(33, 39), Vector2(42, 45), Vector2(45, 56)], Color(0.62, 0.78, 0.95))
	# Vest: navy fleece over the shirt, open at the chest, with a little V logo.
	_poly([Vector2(3, 56), Vector2(6, 45), Vector2(15, 39), Vector2(20, 41), Vector2(22, 56)], Color(0.13, 0.17, 0.32))
	_poly([Vector2(45, 56), Vector2(42, 45), Vector2(33, 39), Vector2(28, 41), Vector2(26, 56)], Color(0.13, 0.17, 0.32))
	draw_line(Vector2(22, 46), Vector2(22, 56), Color(0.75, 0.75, 0.8), 1.0)
	draw_line(Vector2(33, 47), Vector2(35, 50), Color(1.0, 0.78, 0.3), 1.0)
	draw_line(Vector2(35, 50), Vector2(37, 47), Color(1.0, 0.78, 0.3), 1.0)
	draw_rect(Rect2(20, 34, 8, 7), skin.darkened(0.08))
	# Popped collar.
	_poly([Vector2(16, 40), Vector2(19, 33), Vector2(23, 41)], Color(0.96, 0.97, 1.0))
	_poly([Vector2(32, 40), Vector2(29, 33), Vector2(25, 41)], Color(0.96, 0.97, 1.0))
	# Head and jaw.
	_poly([Vector2(14, 18), Vector2(34, 18), Vector2(34, 28), Vector2(30, 34), Vector2(18, 34), Vector2(14, 28)], skin)
	draw_rect(Rect2(12, 22, 3, 5), skin.darkened(0.1))
	draw_rect(Rect2(33, 22, 3, 5), skin.darkened(0.1))
	draw_rect(Rect2(34, 23, 3, 4), Color(0.25, 0.27, 0.3))
	# The swoop: gelled blond, swept up and over to one side.
	_poly([Vector2(13, 21), Vector2(13, 13), Vector2(18, 8), Vector2(28, 6), Vector2(38, 8), Vector2(36, 12), Vector2(30, 13),
		Vector2(35, 18), Vector2(26, 15), Vector2(18, 17), Vector2(15, 21)], Color(0.96, 0.82, 0.42))
	draw_line(Vector2(18, 11), Vector2(30, 8), Color(1.0, 0.94, 0.7), 1.0)
	# Aviators.
	_poly([Vector2(15, 21), Vector2(23, 21), Vector2(22, 26), Vector2(17, 26)], Color(0.1, 0.1, 0.14))
	_poly([Vector2(25, 21), Vector2(33, 21), Vector2(31, 26), Vector2(26, 26)], Color(0.1, 0.1, 0.14))
	draw_line(Vector2(23, 21.5), Vector2(25, 21.5), Color(0.95, 0.78, 0.35), 1.0)
	draw_line(Vector2(17, 22), Vector2(19, 22), Color(0.6, 0.7, 0.9), 1.0)
	draw_line(Vector2(27, 22), Vector2(29, 22), Color(0.6, 0.7, 0.9), 1.0)
	# Smirk: a one-sided grin with too many teeth.
	_poly([Vector2(20, 29), Vector2(30, 28), Vector2(28, 31), Vector2(21, 30)], Color(0.98, 0.98, 0.95))
	draw_line(Vector2(19, 29), Vector2(31, 27), Color(0.55, 0.3, 0.25), 1.0)


## The System AI: a beige terminal with a cyan face on a green-black screen.
func _draw_system_ai() -> void:
	draw_rect(Rect2(14, 44, 20, 4), Color(0.55, 0.52, 0.45))
	draw_rect(Rect2(8, 48, 32, 6), Color(0.7, 0.67, 0.58))
	draw_rect(Rect2(6, 8, 36, 36), Color(0.78, 0.75, 0.66))
	draw_rect(Rect2(6, 8, 36, 36), Color(0.45, 0.43, 0.38), false, 1.0)
	draw_rect(Rect2(10, 12, 28, 24), Color(0.02, 0.07, 0.07))
	var cyan := Term.CYAN
	for y in range(13, 36, 2):
		draw_line(Vector2(10, y), Vector2(38, y), Color(cyan, 0.08), 1.0)
	draw_rect(Rect2(15, 18, 6, 3), cyan)
	draw_rect(Rect2(27, 18, 6, 3), cyan)
	draw_line(Vector2(16, 29), Vector2(32, 29), cyan, 1.0)
	draw_rect(Rect2(34, 39, 3, 2), Color(0.3, 1.0, 0.45))


## Viktor Gravemark: pale, black beret and turtleneck, round dark glasses, goatee, a long red scarf.
func _draw_auteur() -> void:
	var skin := Color(0.9, 0.82, 0.74)
	_shoulders(Color(0.08, 0.08, 0.1))
	_poly([Vector2(17, 36), Vector2(31, 36), Vector2(32, 42), Vector2(16, 42)], Color(0.62, 0.08, 0.1))
	_poly([Vector2(27, 40), Vector2(33, 40), Vector2(31, 56), Vector2(26, 56)], Color(0.62, 0.08, 0.1))
	_poly([Vector2(15, 17), Vector2(33, 17), Vector2(33, 28), Vector2(28, 35), Vector2(20, 35), Vector2(15, 28)], skin)
	draw_circle(Vector2(19.5, 23), 3.2, Color(0.05, 0.05, 0.07))
	draw_circle(Vector2(28.5, 23), 3.2, Color(0.05, 0.05, 0.07))
	draw_line(Vector2(22.5, 23), Vector2(25.5, 23), Color(0.05, 0.05, 0.07), 1.0)
	_poly([Vector2(21, 31), Vector2(27, 31), Vector2(25, 36), Vector2(23, 36)], Color(0.2, 0.17, 0.15))
	draw_line(Vector2(21, 29), Vector2(27, 29), Color(0.45, 0.3, 0.3), 1.0)
	# The beret, worn at a festival angle.
	_poly([Vector2(11, 17), Vector2(14, 11), Vector2(22, 8), Vector2(32, 9), Vector2(37, 13), Vector2(34, 17)], Color(0.1, 0.1, 0.13))
	draw_line(Vector2(24, 8), Vector2(25, 5), Color(0.1, 0.1, 0.13), 2.0)


## Edmund: nobody has a photo, so a MISSING poster with a silhouette and a question mark.
func _draw_missing_poster() -> void:
	draw_rect(Rect2(5, 3, 38, 50), Color(0.86, 0.8, 0.66))
	draw_rect(Rect2(5, 3, 38, 50), Color(0.5, 0.42, 0.3), false, 1.0)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(5, 12), "MISSING", HORIZONTAL_ALIGNMENT_CENTER, 38, 8, Color(0.45, 0.08, 0.08))
	draw_rect(Rect2(10, 15, 28, 28), Color(0.7, 0.64, 0.52))
	_poly([Vector2(12, 43), Vector2(15, 36), Vector2(20, 34), Vector2(28, 34), Vector2(33, 36), Vector2(36, 43)], Color(0.25, 0.22, 0.2))
	draw_circle(Vector2(24, 27), 6.5, Color(0.25, 0.22, 0.2))
	draw_string(font, Vector2(10, 31), "?", HORIZONTAL_ALIGNMENT_CENTER, 28, 10, Color(0.9, 0.85, 0.7))
	draw_string(font, Vector2(5, 51), "20 YRS", HORIZONTAL_ALIGNMENT_CENTER, 38, 6, Color(0.3, 0.25, 0.2))
	draw_circle(Vector2(24, 4), 1.5, Color(0.75, 0.2, 0.2))


## The Intern: young and tired, dark hair falling over his eyes, a shabby black waistcoat over a
## once-white shirt, and a brass winding key on a string round his neck.
func _draw_intern() -> void:
	var skin := Color(0.89, 0.72, 0.59)
	_shoulders(Color(0.9, 0.88, 0.82))
	_poly([Vector2(4, 56), Vector2(7, 44), Vector2(15, 39), Vector2(20, 41), Vector2(21, 56)], Color(0.17, 0.15, 0.19))
	_poly([Vector2(44, 56), Vector2(41, 44), Vector2(33, 39), Vector2(28, 41), Vector2(27, 56)], Color(0.17, 0.15, 0.19))
	draw_rect(Rect2(22, 48, 1, 1), Color(0.75, 0.62, 0.3))
	draw_rect(Rect2(22, 52, 1, 1), Color(0.75, 0.62, 0.3))
	draw_rect(Rect2(20, 34, 8, 6), skin.darkened(0.1))
	_poly([Vector2(15, 17), Vector2(33, 17), Vector2(33, 28), Vector2(29, 34), Vector2(19, 34), Vector2(15, 28)], skin)
	# Hair: overgrown, a fringe over one eye.
	_poly([Vector2(13, 24), Vector2(13, 14), Vector2(19, 9), Vector2(29, 9), Vector2(35, 14), Vector2(35, 22), Vector2(32, 17),
		Vector2(28, 25), Vector2(25, 18), Vector2(17, 18), Vector2(15, 24)], Color(0.18, 0.14, 0.12))
	draw_rect(Rect2(18, 23, 3, 2), Color(0.12, 0.1, 0.1))
	draw_line(Vector2(17, 26), Vector2(21, 26), skin.darkened(0.18), 1.0)
	draw_line(Vector2(21, 30), Vector2(26, 30), Color(0.5, 0.32, 0.28), 1.0)
	# The key on its string.
	draw_line(Vector2(19, 40), Vector2(24, 47), Color(0.35, 0.3, 0.25), 1.0)
	draw_line(Vector2(29, 40), Vector2(24, 47), Color(0.35, 0.3, 0.25), 1.0)
	draw_circle(Vector2(24, 48.5), 2.0, Color(0.85, 0.66, 0.25))
	draw_rect(Rect2(23.5, 50, 1, 5), Color(0.85, 0.66, 0.25))
	draw_rect(Rect2(24.5, 53, 2, 1), Color(0.85, 0.66, 0.25))


## You: a buzz cut, an orange contestant jumpsuit and a number on a lanyard.
func _draw_contestant() -> void:
	var skin := Color(0.85, 0.64, 0.5)
	_shoulders(Color(0.95, 0.5, 0.15))
	draw_rect(Rect2(20, 34, 8, 6), skin.darkened(0.1))
	_poly([Vector2(15, 16), Vector2(33, 16), Vector2(33, 28), Vector2(29, 34), Vector2(19, 34), Vector2(15, 28)], skin)
	_poly([Vector2(14, 20), Vector2(15, 13), Vector2(24, 10), Vector2(33, 13), Vector2(34, 20), Vector2(32, 16), Vector2(16, 16)], Color(0.3, 0.22, 0.16))
	draw_rect(Rect2(18, 22, 3, 2), Color(0.15, 0.12, 0.1))
	draw_rect(Rect2(27, 22, 3, 2), Color(0.15, 0.12, 0.1))
	draw_line(Vector2(21, 30), Vector2(27, 30), Color(0.5, 0.3, 0.25), 1.0)
	draw_line(Vector2(19, 39), Vector2(24, 46), Color(0.2, 0.35, 0.8), 1.0)
	draw_line(Vector2(29, 39), Vector2(24, 46), Color(0.2, 0.35, 0.8), 1.0)
	draw_rect(Rect2(19, 46, 10, 8), Color(0.95, 0.95, 0.9))
	draw_string(ThemeDB.fallback_font, Vector2(19, 53), "#?", HORIZONTAL_ALIGNMENT_CENTER, 10, 6, Color(0.1, 0.1, 0.1))
