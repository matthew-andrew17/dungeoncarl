class_name PaperDoll
extends Control
## The inventory's figure: the contestant as they look right now (species, colours and worn gear, see
## ContestantLook), standing in a spotlight, with a box for each equipment slot placed by the body
## part it covers (head and body on the left, hands and feet below them; amulet, ring and weapon on
## the right) and a thin line from each box to that part. The figure holds its weapon, drawn by
## WeaponArt at its rest pose, like in play. The boxes are buttons the InventoryPanel
## makes and wires; this control only places them and draws the figure.

const DOLL_SIZE := Vector2(150, 134)
const BOX := Vector2(24, 24)
const SCALE := 3.0
const FEET := Vector2(75, 126)
const LINE := Color(0.5, 0.96, 1.0, 0.35)
## Box positions (top-left) by slot.
const BOXES := {
	&"head": Vector2(2, 4), &"body": Vector2(2, 38), &"hands": Vector2(2, 72), &"feet": Vector2(2, 106),
	&"amulet": Vector2(124, 4), &"ring": Vector2(124, 54), &"weapon": Vector2(124, 88),
}
## The body part each slot points at, in sprite pixels from the feet (front view, facing right).
const PARTS := {
	&"head": Vector2(-1, -23), &"body": Vector2(-3, -14), &"hands": Vector2(-6, -8), &"feet": Vector2(-2, -1),
	&"amulet": Vector2(1, -16), &"ring": Vector2(6, -8), &"weapon": Vector2(7, -9),
}

var look: ContestantLook
## The held weapon's look (PlayerCharacter.weapon_look); "" holds nothing.
var weapon := ""
var _sprite: ActorSprite
var _weapon: Node2D
var _boxes := {}


func setup(p_look: ContestantLook, p_weapon: String = "") -> PaperDoll:
	look = p_look
	weapon = p_weapon
	custom_minimum_size = DOLL_SIZE
	mouse_filter = Control.MOUSE_FILTER_PASS
	return self


func _ready() -> void:
	_sprite = ActorSprite.create(&"contestant")
	if _sprite:
		_sprite.position = FEET
		_sprite.set_facing(Vector2(1, 0.5))
		_sprite.play(&"idle")
		if look:
			_sprite.set_look(look)
			_sprite.scale = Vector2(look.width, look.height) * SCALE
		else:
			_sprite.scale = Vector2.ONE * SCALE
		add_child(_sprite)
		_weapon = Node2D.new()
		_weapon.position = FEET
		_weapon.draw.connect(_draw_weapon)
		add_child(_weapon)


func _process(delta: float) -> void:
	if _sprite and is_visible_in_tree():
		_sprite.advance(delta)
		if _weapon:
			_weapon.queue_redraw()


## The weapon at the rest pose PlayerCharacter uses facing right: blades and hammers hang down
## forward, staffs stand up like a walking stick; bows are held upright at the side.
func _draw_weapon() -> void:
	if weapon == "" or _sprite == null:
		return
	var s := _sprite.scale.x
	var hand := _sprite.hand_anchor()
	if WeaponArt.BOW_LOOKS.has(weapon):
		# Held at the side, limbs upright, so its whole shape shows (in play it tips toward the floor).
		var a := 0.15
		var xf := Transform2D(a, Vector2(s, s), 0.0, hand - Vector2.from_angle(a) * 4.0 * s)
		if weapon == "crossbow":
			WeaponArt.draw_crossbow(_weapon, xf, 0.0)
		else:
			WeaponArt.draw_bow(_weapon, weapon, xf, 0.0, false, 0.0)
		_weapon.draw_set_transform(Vector2.ZERO)
		return
	var angle := -PI * 0.5 + 0.25 if PlayerCharacter.STAFF_LOOKS.has(weapon) else PI * 0.5 - 0.9
	_weapon.draw_set_transform(hand - Vector2.from_angle(angle) * 4.0 * s, angle, Vector2(s, s))
	WeaponArt.draw_held(_weapon, weapon)
	_weapon.draw_set_transform(Vector2.ZERO)


func add_box(slot: StringName, box: Control) -> void:
	box.position = BOXES.get(slot, Vector2.ZERO)
	box.size = BOX
	_boxes[slot] = box
	add_child(box)
	queue_redraw()


## Where a slot's line ends on the figure (scaled like the sprite, so short species point lower).
func part_point(slot: StringName) -> Vector2:
	var s := Vector2(look.width, look.height) * SCALE if look else Vector2.ONE * SCALE
	return FEET + PARTS.get(slot, Vector2.ZERO) * s


func _draw() -> void:
	# The spotlight: a soft pool on the floor and a faint cone.
	draw_colored_polygon(PackedVector2Array([FEET + Vector2(-10, -110), FEET + Vector2(10, -110),
		FEET + Vector2(34, 2), FEET + Vector2(-34, 2)]), Color(0.5, 0.96, 1.0, 0.05))
	for i in 3:
		var r := 30.0 - i * 8.0
		_ellipse(FEET, Vector2(r, r * 0.32), Color(0.5, 0.96, 1.0, 0.05 + i * 0.04))
	_ellipse(FEET + Vector2(0, 1), Vector2(14, 4), Color(0, 0, 0, 0.35))
	for slot: StringName in _boxes:
		var box := _boxes[slot] as Control
		var left := box.position.x < FEET.x
		var from := box.position + Vector2(BOX.x if left else 0.0, BOX.y * 0.5)
		var to := part_point(slot)
		var elbow := Vector2(lerpf(from.x, to.x, 0.35), from.y)
		draw_polyline(PackedVector2Array([from, elbow, to]), LINE, 1.0)
		draw_circle(to, 1.5, LINE)


func _ellipse(center: Vector2, radius: Vector2, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 20:
		var a := TAU * float(i) / 20.0
		points.append(center + Vector2(cos(a) * radius.x, sin(a) * radius.y))
	draw_colored_polygon(points, color)
