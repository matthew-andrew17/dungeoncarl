class_name ItemIcon
extends Control
## A small picture of an item, drawn in code (placeholder art until item sprites exist): the shape
## comes from the slot (weapons: the base's own look, PlayerCharacter.WEAPON_LOOKS, so a katana and a
## longsword, or a hobby bow and a compound bow, look different; playtest 2026-12-07), the fill from the item base's colour and the rim from
## its rarity. With no item it draws the slot's outline, dimmed: an empty box on the paper doll.

const DIM := Color(0.35, 0.35, 0.42)
const WOOD := Color("8d6e63")
const STEEL := Color("cfd2d6")

var item: Item = null
var slot: StringName = &"weapon"


func setup(p_item: Item, p_slot: StringName = &"") -> ItemIcon:
	item = p_item
	slot = p_item.slot if p_item else p_slot
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()
	return self


func _draw() -> void:
	paint(self, Rect2(Vector2.ZERO, size), item, slot)


## Draws an item (or an empty slot) into rect on any canvas item.
static func paint(ci: CanvasItem, rect: Rect2, p_item: Item, p_slot: StringName) -> void:
	var u := minf(rect.size.x, rect.size.y) / 12.0
	var o := rect.position + (rect.size - Vector2(12, 12) * u) * 0.5
	var fill := DIM
	var rim := DIM.darkened(0.3)
	var family: StringName = &""
	var look := ""
	if p_item:
		look = str(PlayerCharacter.WEAPON_LOOKS.get(p_item.base, ""))
		var base := GameContent.item_bases().get(p_item.base) as ItemBaseDefinition
		fill = base.color if base else p_item.color()
		rim = p_item.color()
		family = p_item.family
	var p := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * u
	var w := maxf(1.0, u)
	match p_slot:
		&"weapon":
			if not _weapon_look(ci, p, u, w, look, fill, rim):
				_weapon(ci, p, w, family if p_item else &"sword", fill, rim, p_item != null)
		&"head":
			var dome := PackedVector2Array()
			for i in 9:
				var a := PI + PI * float(i) / 8.0
				dome.append(p.call(6.0 + cos(a) * 4.5, 7.5 + sin(a) * 4.5))
			ci.draw_colored_polygon(dome, fill)
			ci.draw_polyline(dome, rim, w)
			ci.draw_line(p.call(0.5, 8.0), p.call(11.5, 8.0), rim, w * 1.5)
		&"body":
			var shirt := PackedVector2Array([p.call(3.5, 1.5), p.call(8.5, 1.5), p.call(11.5, 4.5), p.call(9.5, 6),
				p.call(9, 5), p.call(9, 11), p.call(3, 11), p.call(3, 5), p.call(2.5, 6), p.call(0.5, 4.5)])
			ci.draw_colored_polygon(shirt, fill)
			shirt.append(shirt[0])
			ci.draw_polyline(shirt, rim, w)
			ci.draw_line(p.call(5, 1.5), p.call(6, 3.5), rim, w)
			ci.draw_line(p.call(7, 1.5), p.call(6, 3.5), rim, w)
		&"hands":
			ci.draw_rect(Rect2(p.call(3, 5), Vector2(6, 6) * u), fill)
			for i in 4:
				ci.draw_rect(Rect2(p.call(3.0 + i * 1.5, 1.5 + absf(1.5 - i) * 0.6), Vector2(1.2, 4) * u), fill)
			ci.draw_rect(Rect2(p.call(9, 5), Vector2(2, 3.5) * u), fill.darkened(0.15))
			ci.draw_rect(Rect2(p.call(3, 5), Vector2(6, 6) * u), rim, false, w)
			ci.draw_line(p.call(3, 9.5), p.call(9, 9.5), rim, w)
		&"feet":
			var boot := PackedVector2Array([p.call(3, 1.5), p.call(7, 1.5), p.call(7, 7), p.call(11, 8.5),
				p.call(11, 11), p.call(2, 11), p.call(2, 7)])
			ci.draw_colored_polygon(boot, fill)
			boot.append(boot[0])
			ci.draw_polyline(boot, rim, w)
			ci.draw_line(p.call(2, 10), p.call(11, 10), rim, w)
		&"ring":
			ci.draw_arc(p.call(6, 7), 3.5 * u, 0.0, TAU, 16, fill, w * 1.6)
			ci.draw_circle(p.call(6, 3), 1.8 * u, rim if p_item else DIM)
			ci.draw_circle(p.call(5.5, 2.5), 0.6 * u, Color(1, 1, 1, 0.7 if p_item else 0.2))
		&"amulet":
			ci.draw_polyline(PackedVector2Array([p.call(2, 1), p.call(6, 6.5), p.call(10, 1)]), fill.darkened(0.25), w)
			ci.draw_circle(p.call(6, 8.5), 2.6 * u, fill)
			ci.draw_arc(p.call(6, 8.5), 2.6 * u, 0.0, TAU, 14, rim, w)


static func _weapon(ci: CanvasItem, p: Callable, w: float, family: StringName, fill: Color, rim: Color, real: bool) -> void:
	var wood := WOOD if real else DIM
	var steel := STEEL.lerp(fill, 0.35) if real else DIM
	match family:
		&"blunt":
			ci.draw_line(p.call(2, 11), p.call(8, 4), wood, w * 1.6)
			var head := PackedVector2Array([p.call(5.5, 1.5), p.call(10.5, 6.5), p.call(9, 8), p.call(4, 3)])
			ci.draw_colored_polygon(head, steel)
			head.append(head[0])
			ci.draw_polyline(head, rim, w)
		&"staff":
			ci.draw_line(p.call(2, 11), p.call(9, 4), wood, w * 1.5)
			ci.draw_circle(p.call(9.5, 3), 2.2 * p.call(1, 0).distance_to(p.call(0, 0)), fill)
			ci.draw_arc(p.call(9.5, 3), 2.2 * p.call(1, 0).distance_to(p.call(0, 0)), 0.0, TAU, 12, rim, w)
		&"bow":
			ci.draw_line(p.call(2, 1), p.call(11, 10), Color(1, 1, 1, 0.75) if real else DIM, maxf(1.0, w * 0.6))
			ci.draw_polyline(PackedVector2Array([p.call(2, 1), p.call(2.5, 5), p.call(4.5, 8.5), p.call(7.5, 10.5), p.call(11, 10)]), fill if real else DIM, w * 1.6)
			ci.draw_line(p.call(3, 9), p.call(9, 3), steel, w)
			ci.draw_line(p.call(9, 3), p.call(7.5, 3), steel, w)
			ci.draw_line(p.call(9, 3), p.call(9, 4.5), steel, w)
		_:
			# Swords and anything bladed.
			ci.draw_line(p.call(4.5, 7.5), p.call(10.5, 1.5), steel, w * 1.8)
			ci.draw_line(p.call(4.5, 7.5), p.call(10.5, 1.5), rim, maxf(1.0, w * 0.5))
			ci.draw_line(p.call(2.5, 5.5), p.call(6.5, 9.5), Color("bdbdbd") if real else DIM, w * 1.2)
			ci.draw_line(p.call(1.5, 10.5), p.call(4, 8), wood, w * 1.5)


## One drawing per weapon look; false for a look without one (then the family's drawing is used).
static func _weapon_look(ci: CanvasItem, p: Callable, u: float, w: float, look: String, fill: Color, rim: Color) -> bool:
	var steel := STEEL.lerp(fill, 0.35)
	var dark := Color("37474f")
	match look:
		"chair":
			# A folding chair: seat, back and crossed legs.
			ci.draw_rect(Rect2(p.call(3, 1.5), Vector2(6, 4.5) * u), steel)
			ci.draw_rect(Rect2(p.call(3, 1.5), Vector2(6, 4.5) * u), rim, false, w)
			ci.draw_line(p.call(2, 7), p.call(10, 7), steel.darkened(0.2), w * 1.4)
			ci.draw_line(p.call(3, 7), p.call(9, 11), dark, w)
			ci.draw_line(p.call(9, 7), p.call(3, 11), dark, w)
		"hammer":
			# Claw hammer: a short handle, a block head with a split claw.
			ci.draw_line(p.call(2.5, 11), p.call(7.5, 4.5), WOOD, w * 1.5)
			var head := PackedVector2Array([p.call(4, 3), p.call(8, 1), p.call(10, 4), p.call(6, 6)])
			ci.draw_colored_polygon(head, steel)
			head.append(head[0])
			ci.draw_polyline(head, rim, w)
			ci.draw_line(p.call(8.5, 1.5), p.call(11, 0.5), steel, w)
			ci.draw_line(p.call(9.5, 3), p.call(11.5, 2.5), steel, w)
		"sledgehammer":
			# A long haft and a big double-faced block.
			ci.draw_line(p.call(1.5, 11.5), p.call(8, 5), WOOD, w * 1.6)
			var block := PackedVector2Array([p.call(5, 3.5), p.call(9, 0.5), p.call(11.5, 4), p.call(8, 7)])
			ci.draw_colored_polygon(block, steel.darkened(0.15))
			block.append(block[0])
			ci.draw_polyline(block, rim, w * 1.2)
		"tire_iron":
			# An L-shaped wrench: socket at the bend, flat pry end.
			ci.draw_line(p.call(2, 10), p.call(9.5, 2.5), steel, w * 1.4)
			ci.draw_line(p.call(9.5, 2.5), p.call(11.5, 5), steel, w * 1.4)
			ci.draw_circle(p.call(2, 10), 1.3 * u, dark)
			ci.draw_line(p.call(2, 10), p.call(9.5, 2.5), rim, maxf(1.0, w * 0.4))
		"sword":
			# A broad, rusty longsword with a wide crossguard.
			ci.draw_line(p.call(4, 8), p.call(10.5, 1.5), steel, w * 2.2)
			ci.draw_line(p.call(6, 6), p.call(9, 3), Color("a1887f"), w)
			ci.draw_line(p.call(4, 8), p.call(10.5, 1.5), rim, maxf(1.0, w * 0.4))
			ci.draw_line(p.call(2, 5.5), p.call(6.5, 10), Color("bdbdbd"), w * 1.4)
			ci.draw_line(p.call(1.5, 10.5), p.call(4, 8), WOOD, w * 1.5)
		"katana":
			# A long, thin, slightly curved blade, a round guard and a wrapped grip.
			var blade := PackedVector2Array([p.call(4, 8), p.call(7, 5.5), p.call(9.5, 2.5), p.call(11.5, 0.5)])
			ci.draw_polyline(blade, steel.lightened(0.2), w * 1.2)
			ci.draw_polyline(blade, rim, maxf(1.0, w * 0.4))
			ci.draw_circle(p.call(4, 8), 1.4 * u, Color("ffca28"))
			ci.draw_line(p.call(0.5, 11.5), p.call(3.5, 8.5), Color("212121"), w * 1.5)
			for i in 3:
				ci.draw_rect(Rect2(p.call(1.0 + i, 10.5 - i), Vector2(0.8, 0.8) * u), Color("eeeeee"))
		"staff":
			# A mop: a long handle and a shaggy grey head (the orb glows in the family colour).
			ci.draw_line(p.call(1.5, 11), p.call(8.5, 3.5), WOOD, w * 1.4)
			for i in 5:
				var a := -0.9 + i * 0.45
				ci.draw_line(p.call(8.5, 3.5), p.call(8.5, 3.5) + Vector2.from_angle(-PI * 0.25 + a) * 3.5 * u, Color("b0bec5"), w)
			ci.draw_circle(p.call(8.5, 3.5), 1.2 * u, fill)
		"selfie_stick":
			# A telescoping pole with a phone clamped on the end, screen lit.
			ci.draw_line(p.call(2, 11), p.call(8, 5), Color("b0b6bb"), w)
			ci.draw_line(p.call(2, 11), p.call(4, 9), dark, w * 1.8)
			var phone := PackedVector2Array([p.call(7, 3), p.call(9.5, 0.5), p.call(12, 3), p.call(9.5, 5.5)])
			ci.draw_colored_polygon(phone, Color("263238"))
			ci.draw_colored_polygon(PackedVector2Array([p.call(8, 3), p.call(9.5, 1.5), p.call(11, 3), p.call(9.5, 4.5)]), Color("4fc3f7"))
		"bow":
			# A plain wooden recurve: a curved limb and a string.
			_weapon(ci, p, w, &"bow", fill, rim, true)
		"compound_bow":
			# Riser, swept limbs, cams at the tips, cables and a stabiliser.
			var riser := PackedVector2Array([p.call(3, 3), p.call(5.5, 5), p.call(7, 7.5), p.call(9, 9)])
			ci.draw_polyline(riser, Color("546e7a"), w * 1.8)
			ci.draw_line(p.call(3, 3), p.call(1, 1), Color("455a64"), w * 1.2)
			ci.draw_line(p.call(9, 9), p.call(11, 11), Color("455a64"), w * 1.2)
			ci.draw_circle(p.call(1, 1), 1.1 * u, Color("cfd8dc"))
			ci.draw_circle(p.call(11, 11), 1.1 * u, Color("cfd8dc"))
			ci.draw_line(p.call(1, 1), p.call(11, 11), Color(1, 1, 1, 0.5), maxf(1.0, w * 0.5))
			ci.draw_line(p.call(6.2, 6.3), p.call(10, 2.5), dark, w)
			ci.draw_rect(Rect2(p.call(9.5, 2), Vector2(1.5, 1.5) * u), Color("90a4ae"))
			ci.draw_line(p.call(5, 6.5), p.call(6.5, 5), rim, w)
		"crossbow":
			# A stock with a prod across the front and a bolt in the groove.
			ci.draw_line(p.call(2, 10), p.call(9, 3), Color("6d4c41"), w * 1.8)
			ci.draw_line(p.call(5, 1.5), p.call(11.5, 8), Color("90a4ae"), w * 1.3)
			ci.draw_line(p.call(5, 1.5), p.call(6, 7), Color(1, 1, 1, 0.6), maxf(1.0, w * 0.5))
			ci.draw_line(p.call(6, 7), p.call(11.5, 8), Color(1, 1, 1, 0.6), maxf(1.0, w * 0.5))
			ci.draw_line(p.call(6, 7), p.call(10.5, 2.5), steel, w)
			ci.draw_rect(Rect2(p.call(2, 9), Vector2(2, 2) * u), rim)
		_:
			return false
	return true
