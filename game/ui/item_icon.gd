class_name ItemIcon
extends Control
## A small picture of an item, drawn in code (placeholder art until item sprites exist): the shape
## comes from the slot (weapons: the base's own look, PlayerCharacter.WEAPON_LOOKS, drawn with the same
## WeaponArt shapes as in the contestant's hand, scaled up; playtest 2026-12-07), the fill from the item base's colour and the rim from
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
			if look != "":
				# The very shapes the contestant holds (WeaponArt), scaled up to the icon.
				WeaponArt.draw_icon(ci, look, rect.grow(-maxf(1.0, u * 0.4)))
			else:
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
