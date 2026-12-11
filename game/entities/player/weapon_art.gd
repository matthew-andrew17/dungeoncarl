class_name WeaponArt
extends RefCounted
## The weapons as drawn in a contestant's hand, on any canvas item (placeholder art drawn in code until
## M6). PlayerCharacter draws them in the world; ItemIcon and the PaperDoll draw the very same shapes,
## scaled up, so an item's icon looks like the thing your contestant is holding (playtest 2026-12-07).
## Melee and staff looks are drawn along +x from the grip at the origin; bows stand upright around the
## grip with the string behind (negative x).

const BOW_LOOKS: Array[String] = ["bow", "compound_bow", "crossbow"]
## How far each held look reaches from the grip, in pixels (fitting an icon; the smear uses it too).
const LENGTHS := {"chair": 14.0, "hammer": 16.0, "sledgehammer": 22.0, "tire_iron": 17.0, "sword": 19.0,
	"katana": 23.5, "staff": 19.5, "selfie_stick": 18.0, "fists": 9.0}


## A held (non-bow) look in the current transform. kick (0..1) flares a staff's orb or flashes the
## selfie stick; jab pushes the fist out; glow colours the staff orb / phone flash.
static func draw_held(ci: CanvasItem, look: String, kick: float = 0.0, glow: Color = Color(0.6, 0.8, 1.0), jab: float = 0.0) -> void:
	match look:
		"sword":
			ci.draw_rect(Rect2(4, -1, 3, 3), Color("8d6e63"))
			ci.draw_rect(Rect2(7, -3, 1, 7), Color("bdbdbd"))
			ci.draw_rect(Rect2(8, -1, 11, 2), Color("e0e0e0"))
			ci.draw_line(Vector2(8, -1), Vector2(18, -1), Color("fafafa"), 1.0)
		"katana":
			# Longer and thinner than the longsword: a wrapped grip, a small square guard, a curved edge.
			ci.draw_rect(Rect2(3, -1, 5, 2), Color("3b2a2a"))
			ci.draw_line(Vector2(4, -1), Vector2(4, 1), Color("b71c1c"), 1.0)
			ci.draw_line(Vector2(6, -1), Vector2(6, 1), Color("b71c1c"), 1.0)
			ci.draw_rect(Rect2(8, -2, 1, 4), Color("d4af37"))
			ci.draw_polyline(PackedVector2Array([Vector2(9, 0), Vector2(15, 0), Vector2(20, -1), Vector2(23, -2.5)]),
				Color("eceff1"), 1.5)
			ci.draw_line(Vector2(10, 0.8), Vector2(19, 0), Color("90a4ae"), 1.0)
		"staff", "selfie_stick":
			_draw_staff(ci, look, kick, glow)
		"hammer":
			ci.draw_line(Vector2(2, 0), Vector2(13, 0), Color("8d6e63"), 2.0)
			ci.draw_rect(Rect2(12, -4, 4, 8), Color("9e9e9e"))
			ci.draw_rect(Rect2(12, -4, 4, 8), Color("616161"), false, 1.0)
			ci.draw_line(Vector2(12, 4), Vector2(10, 6), Color("616161"), 1.0)
		"sledgehammer":
			# A long handle and a head twice the claw hammer's: it swings wider (SWING_ARCS).
			ci.draw_line(Vector2(1, 0), Vector2(18, 0), Color("a1887f"), 2.0)
			ci.draw_line(Vector2(2, 0), Vector2(5, 0), Color("4e342e"), 2.0)
			ci.draw_rect(Rect2(16, -5, 6, 10), Color("8a8f94"))
			ci.draw_rect(Rect2(16, -5, 6, 10), Color("4f5357"), false, 1.0)
			ci.draw_line(Vector2(17, -4), Vector2(17, 4), Color("c5cacf"), 1.0)
		"tire_iron":
			# An L-shaped lug wrench: a dark bar, the bend, and the socket on the end.
			var steel := Color("5f6368")
			ci.draw_line(Vector2(2, 0), Vector2(14, 0), steel, 2.0)
			ci.draw_line(Vector2(3, -0.5), Vector2(13, -0.5), Color("9aa0a6"), 1.0)
			ci.draw_line(Vector2(14, 0), Vector2(16, -4), steel, 2.0)
			ci.draw_rect(Rect2(14.5, -7, 3, 3), Color("3c4043"))
			ci.draw_rect(Rect2(2, -1, 2, 2), Color("3c4043"))
		"fists":
			# Bare knuckles: a fist that jabs out on the active frames.
			FastDraw.disc(ci, Vector2(5 + jab, 0), 2.5, Color("e0b48c"))
			FastDraw.ring(ci, Vector2(5 + jab, 0), 2.5, Color("8d6e63"), 1.0)
		_:
			# The folding chair: the unclassed contestant's gimmick weapon (seat, back and legs).
			ci.draw_line(Vector2(3, 0), Vector2(6, 0), Color("5f6368"), 1.0)
			ci.draw_rect(Rect2(5, -3, 9, 6), Color("9aa0a6"))
			ci.draw_rect(Rect2(5, -3, 9, 6), Color("5f6368"), false, 1.0)
			ci.draw_line(Vector2(6, -1), Vector2(13, -1), Color("c4c8cc"), 1.0)
			ci.draw_line(Vector2(7, 3), Vector2(12, 5), Color("5f6368"), 1.0)


## A staff (or the selfie stick) with its tip: a cast flares the orb; the selfie stick's phone flashes.
static func _draw_staff(ci: CanvasItem, look: String, kick: float, glow: Color) -> void:
	if look == "selfie_stick":
		ci.draw_line(Vector2(2, 0), Vector2(16, 0), Color("b0b6bb"), 1.0)
		ci.draw_line(Vector2(2, 0), Vector2(6, 0), Color("37474f"), 2.0)
		ci.draw_rect(Rect2(16, -3, 2, 6), Color("263238"))
		ci.draw_rect(Rect2(16.5, -2.5, 1, 5), Color("4fc3f7"))
		if kick > 0.0:
			FastDraw.disc(ci, Vector2(18, 0), 2.0 + 5.0 * kick, Color(1, 1, 1, 0.8 * kick))
			FastDraw.disc(ci, Vector2(18, 0), 1.5 + 2.0 * kick, Color(glow, 0.9 * kick))
		return
	ci.draw_line(Vector2(2, 0), Vector2(16, 0), Color("8d6e63"), 2.0)
	ci.draw_line(Vector2(15, -2), Vector2(15, 2), Color("bcaaa4"), 1.0)
	if kick > 0.0:
		FastDraw.disc(ci, Vector2(17, 0), 2.5 + 4.0 * kick, Color(glow, 0.35 * kick))
	FastDraw.disc(ci, Vector2(17, 0), 2.5 + 1.0 * kick, glow)
	FastDraw.disc(ci, Vector2(17, 0), 1.2 + 0.6 * kick, glow.lightened(0.6))


## A bow (hobby bow or compound bow) around the grip at xf: limbs, riser, cams and the string pulled
## back by pull. c (0..1) is the draw charge: limbs bend and cams roll. Returns the nock point (local).
static func draw_bow(ci: CanvasItem, look: String, xf: Transform2D, c: float, drawing: bool, pull: float) -> Vector2:
	ci.draw_set_transform_matrix(xf)
	var wood := Color("a1887f") if look == "bow" else Color("455a64")
	var span := lerpf(1.25, 1.0, c)
	var bend := lerpf(7.0, 6.0, c)
	var top := Vector2(6, 0) + Vector2.from_angle(-span) * bend
	var bottom := Vector2(6, 0) + Vector2.from_angle(span) * bend
	if look == "compound_bow":
		# A compound bow at rest is a long, flat shape, not a curve: a thick machined riser bowed toward
		# the target with a dark grip, short split limbs swept BACK from it to big eccentric cams at each
		# tip, the string AND two cables running cam to cam, a stabiliser rod out front with a weight, a
		# sight and a cable guard. The limbs flex in (the cams roll) as it draws.
		var flex := 2.0 * c
		var t2 := Vector2(4.0 + flex, -10.5 + flex * 0.5)
		var b2 := Vector2(4.0 + flex, 10.5 - flex * 0.5)
		# Bright machined metal and orange limbs, so the bow reads against dark floors (in the dark it was
		# only its white string: "a straight line", playtest 2026-12-07).
		var metal := Color("b0bec5")
		var dark := Color("1c2529")
		# Riser: deflexed toward the target (+x), wide at the grip.
		var riser := PackedVector2Array([Vector2(7.5, -7.5), Vector2(10.5, -3.5), Vector2(11.5, 0), Vector2(10.5, 3.5),
			Vector2(7.5, 7.5), Vector2(6.0, 7.0), Vector2(8.5, 3.0), Vector2(9.0, 0), Vector2(8.5, -3.0), Vector2(6.0, -7.0)])
		ci.draw_colored_polygon(riser, metal)
		ci.draw_polyline(riser + PackedVector2Array([riser[0]]), dark, 1.0)
		ci.draw_rect(Rect2(8.5, -2.0, 2.5, 4.0), Color("1c1c1c"))
		# Split limbs, swept back from the riser ends to the cams (two thin lines each).
		for sgn: float in [-1.0, 1.0]:
			var root := Vector2(6.8, 7.2 * sgn)
			var tip := b2 if sgn > 0.0 else t2
			ci.draw_line(root, tip, Color("bf360c"), 2.5)
			ci.draw_line(root + Vector2(0.7, 0), tip + Vector2(0.7, 0), Color("ff8a50"), 1.0)
		# Stabiliser with its weight, a sight bracket with a glowing pin, and the cable guard.
		ci.draw_line(Vector2(11.5, 1.0), Vector2(19.0, 1.0), dark, 1.5)
		ci.draw_rect(Rect2(18.5, -0.5, 2.5, 3.0), Color("eceff1"))
		ci.draw_line(Vector2(10.5, -4.0), Vector2(14.0, -4.5), dark, 1.0)
		ci.draw_rect(Rect2(13.5, -5.5, 2.0, 2.0), Color("ffca28"))
		ci.draw_line(Vector2(7.0, 4.5), Vector2(2.5, 4.5), Color("37474f"), 1.0)
		# Cables, crossing between the cams in front of the string.
		var cable := Color(0.55, 0.6, 0.65, 0.75)
		ci.draw_line(t2 + Vector2(1.5, 1.0), b2 + Vector2(0.5, -1.5), cable, 1.0)
		ci.draw_line(t2 + Vector2(0.5, 1.5), b2 + Vector2(1.5, -1.0), cable, 1.0)
		# The cams: big eccentric wheels at the limb tips, turning as it draws.
		for tip: Vector2 in [t2, b2]:
			var sgn := -1.0 if tip.y < 0.0 else 1.0
			ci.draw_set_transform_matrix(xf * Transform2D(0.6 * sgn + c * 2.0, Vector2(1.0, 0.75), 0.0, tip))
			FastDraw.disc(ci, Vector2.ZERO, 2.6, Color("eceff1"))
			FastDraw.ring(ci, Vector2.ZERO, 2.6, dark, 1.0)
			FastDraw.disc(ci, Vector2(0.8, -0.4), 0.9, dark)
			ci.draw_set_transform_matrix(xf)
		top = t2
		bottom = b2
	else:
		ci.draw_arc(Vector2(6, 0), bend, -span, span, 10, wood, 1.5)
		ci.draw_rect(Rect2(11, -1, 2, 2), wood.darkened(0.4))
	var nock := Vector2(top.x - pull, 0)
	var string := Color(1, 1, 1, 0.85)
	if look == "compound_bow" and not drawing:
		# At rest the string is a thin line from cam to cam behind the cables, not the bow's outline.
		string = Color(0.85, 0.85, 0.8, 0.4)
	ci.draw_line(top, nock, string, 1.0)
	ci.draw_line(nock, bottom, string, 1.0)
	return nock


## The crossbow around the grip at xf: a stock, a prod across it and the string cranked back by back.
## Returns the nock point (local).
static func draw_crossbow(ci: CanvasItem, xf: Transform2D, back: float) -> Vector2:
	ci.draw_set_transform_matrix(xf)
	var wood := Color("6d4c41")
	ci.draw_line(Vector2(1, 1), Vector2(15, 0), wood, 2.5)
	ci.draw_rect(Rect2(1, 0, 3, 3), wood.darkened(0.3))
	ci.draw_arc(Vector2(10, 0), 6.0, -1.15, 1.15, 8, Color("90a4ae"), 1.5)
	var top := Vector2(10, 0) + Vector2.from_angle(-1.15) * 6.0
	var bottom := Vector2(10, 0) + Vector2.from_angle(1.15) * 6.0
	var nock := Vector2(top.x - back, 0)
	ci.draw_line(top, nock, Color(1, 1, 1, 0.85), 1.0)
	ci.draw_line(nock, bottom, Color(1, 1, 1, 0.85), 1.0)
	return nock


## Draws a weapon look to fit rect (an item icon, the paper doll): the same shapes as in the hand,
## scaled up. Melee looks lie on the diagonal, grip bottom left; bows stand upright, tilted a little.
static func draw_icon(ci: CanvasItem, look: String, rect: Rect2) -> void:
	var side := minf(rect.size.x, rect.size.y)
	var center := rect.get_center()
	if BOW_LOOKS.has(look):
		var height := 24.0 if look == "compound_bow" else (14.0 if look == "crossbow" else 13.5)
		var s := side * 0.86 / height
		if look == "crossbow":
			# Lying on the diagonal like a melee weapon, stock bottom left.
			var a := -PI * 0.25
			var xf := Transform2D(a, Vector2(s, s), 0.0, center - Vector2.from_angle(a) * 9.0 * s)
			draw_crossbow(ci, xf, 6.0)
			ci.draw_set_transform_matrix(xf)
			ci.draw_line(Vector2(4, 0), Vector2(15, 0), Color("d7ccc8"), 1.0)
		else:
			var xf := Transform2D(-0.35, Vector2(s, s), 0.0, center - Vector2(8.0, 0).rotated(-0.35) * s)
			draw_bow(ci, look, xf, 0.0, false, 0.0)
		ci.draw_set_transform(Vector2.ZERO)
		return
	var length := float(LENGTHS.get(look, 16.0))
	var s := side * 1.25 / length
	var a := -PI * 0.25
	var dir := Vector2.from_angle(a)
	# Grip at the bottom left, head toward the top right, centred on the icon.
	ci.draw_set_transform(center - dir * (length * 0.5 + 1.0) * s, a, Vector2(s, s))
	draw_held(ci, look)
	ci.draw_set_transform(Vector2.ZERO)
