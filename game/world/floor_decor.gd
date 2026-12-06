class_name FloorDecor
extends Node2D
## Painted floor decoration per biome (BiomeDefinition.floor_decor), drawn on the FloorDecals layer
## under everything else: Hollowmere's rugs, the Cubicle Farm's evacuation arrows (which, unusually
## for signage, point at the exit) and the Ossuary Set's gaffer-tape marks. Purely visual.
##
## Placement is pure (place) and hashed from the floor seed and room index, so it never shifts an
## RNG stream and the same seed gives the same decoration.

const KINDS: Array[StringName] = [&"", &"rug", &"evac_arrows", &"tape_marks"]
## Share of eligible rooms that get a rug / arrows.
const RUG_CHANCE := 0.75
const ARROW_CHANCE := 0.8
const ARROW_LENGTH := 3

const RUG := Color("6e1f2e")
const RUG_DARK := Color("4e1522")
const RUG_LIGHT := Color("8a2a3c")
const GOLD := Color("c9a24a")
const GOLD_DARK := Color("8f6f2c")
const ARROW := Color(0.25, 0.62, 0.36, 0.85)
const TAPES: Array[Color] = [Color("b9a7ff"), Color("ffb347")]

var items: Array[Dictionary] = []
var _origin := Vector2.ZERO


func setup(plan: FloorPlan, kind: StringName, map: ArenaMap) -> FloorDecor:
	name = "FloorDecor"
	items = place(plan, kind)
	_origin = map.cell_to_world(Vector2i.ZERO)
	return self


## The decoration for a floor: [{type: "rug", rect: Rect2i} | {type: "arrow", from: Vector2i,
## dir: Vector2i, length: int} | {type: "tape", cell: Vector2i, color: int}].
static func place(plan: FloorPlan, kind: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if kind == &"":
		return out
	for i in plan.rooms.size():
		var room: Dictionary = plan.rooms[i]
		if room.get("hidden", false) or i == plan.green_room or i == plan.guild_room:
			continue
		var rect: Rect2i = room.rect
		var roll := _roll(plan, i, 0)
		match kind:
			&"rug":
				if roll < RUG_CHANCE:
					var rug := _fit_rug(plan, rect)
					if rug.size != Vector2i.ZERO:
						out.append({"type": "rug", "rect": rug})
			&"evac_arrows":
				if roll < ARROW_CHANCE and not rect.has_point(plan.stairs_cell):
					var from: Vector2i = room.get("center", rect.get_center())
					var to := plan.stairs_cell - from
					var dir := Vector2i(signi(to.x), 0) if absi(to.x) >= absi(to.y) else Vector2i(0, signi(to.y))
					var cells: Array[Vector2i] = []
					for k in ARROW_LENGTH:
						cells.append(from + dir * k)
					if dir != Vector2i.ZERO and cells.all(func(c: Vector2i) -> bool: return _is_floor(plan, c)):
						out.append({"type": "arrow", "from": from, "dir": dir, "length": ARROW_LENGTH})
			&"tape_marks":
				for k in 1 + int(roll * 2.0):
					var cell := rect.position + Vector2i(
						int(_roll(plan, i, 1 + k) * rect.size.x), int(_roll(plan, i, 11 + k) * rect.size.y))
					if _is_floor(plan, cell):
						out.append({"type": "tape", "cell": cell, "color": int(_roll(plan, i, 21 + k) * TAPES.size())})
	return out


## A runner along the room's long axis: the middle third or so, one cell in from the walls.
static func _runner(rect: Rect2i) -> Rect2i:
	var inner := rect.grow(-1)
	if inner.size.x >= inner.size.y:
		var h := clampi(inner.size.y / 3 + 1, 2, 4)
		return Rect2i(inner.position.x, inner.position.y + (inner.size.y - h) / 2, inner.size.x, h)
	var w := clampi(inner.size.x / 3 + 1, 2, 4)
	return Rect2i(inner.position.x + (inner.size.x - w) / 2, inner.position.y, w, inner.size.y)


## The runner, or a narrower / shorter one that clears pillars; Rect2i() when none fits.
static func _fit_rug(plan: FloorPlan, rect: Rect2i) -> Rect2i:
	var rug := _runner(rect)
	var long_x := rug.size.x >= rug.size.y
	for narrow in 2:
		for trim in 4:
			var r := rug
			if long_x:
				r = r.grow_individual(-trim, 0, -trim, 0)
				if narrow and r.size.y > 2:
					r = r.grow_individual(0, -1, 0, 0) if r.size.y % 2 == 0 else r.grow_individual(0, -1, 0, -1)
			else:
				r = r.grow_individual(0, -trim, 0, -trim)
				if narrow and r.size.x > 2:
					r = r.grow_individual(-1, 0, 0, 0) if r.size.x % 2 == 0 else r.grow_individual(-1, 0, -1, 0)
			if r.size.x >= 2 and r.size.y >= 2 and maxi(r.size.x, r.size.y) >= 3 and _all_floor(plan, r):
				return r
	return Rect2i()


static func _all_floor(plan: FloorPlan, rect: Rect2i) -> bool:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			if not _is_floor(plan, Vector2i(x, y)):
				return false
	return true


static func _is_floor(plan: FloorPlan, cell: Vector2i) -> bool:
	if cell.y < 0 or cell.y >= plan.rows.size() or cell.x < 0 or cell.x >= plan.rows[cell.y].length():
		return false
	return plan.rows[cell.y][cell.x] in [ArenaLayout.FLOOR, ArenaLayout.SPAWN]


static func _roll(plan: FloorPlan, room: int, salt: int) -> float:
	return float(absi(hash("decor:%d:%d:%d" % [plan.floor_seed, room, salt])) % 10000) / 10000.0


## Grid point (cell edges at +-0.5) to local position.
func _p(gx: float, gy: float) -> Vector2:
	return _origin + Vector2((gx - gy) * ArenaTiles.TILE_SIZE.x * 0.5, (gx + gy) * ArenaTiles.TILE_SIZE.y * 0.5)


func _quad(x0: float, y0: float, x1: float, y1: float) -> PackedVector2Array:
	return PackedVector2Array([_p(x0, y0), _p(x1, y0), _p(x1, y1), _p(x0, y1)])


func _draw() -> void:
	for item in items:
		match item.type:
			"rug": _draw_rug(item.rect)
			"arrow": _draw_arrow(item.from, item.dir, item.length)
			"tape": _draw_tape(item.cell, TAPES[item.color])


func _draw_rug(r: Rect2i) -> void:
	var x0 := r.position.x - 0.45
	var y0 := r.position.y - 0.45
	var x1 := r.end.x - 0.55
	var y1 := r.end.y - 0.55
	draw_colored_polygon(_quad(x0, y0, x1, y1), GOLD_DARK)
	draw_colored_polygon(_quad(x0 + 0.08, y0 + 0.08, x1 - 0.08, y1 - 0.08), GOLD)
	draw_colored_polygon(_quad(x0 + 0.2, y0 + 0.2, x1 - 0.2, y1 - 0.2), RUG)
	# A lattice of darker diamonds with a lighter heart, one per cell.
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var c := _p(x, y)
			var d := PackedVector2Array([c + Vector2(0, -5), c + Vector2(10, 0), c + Vector2(0, 5), c + Vector2(-10, 0)])
			draw_colored_polygon(d, RUG_DARK)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -2), c + Vector2(4, 0), c + Vector2(0, 2), c + Vector2(-4, 0)]),
				RUG_LIGHT if (x + y) % 2 else GOLD_DARK)


func _draw_arrow(from: Vector2i, dir: Vector2i, length: int) -> void:
	var side := Vector2(-dir.y, dir.x) * 0.1
	var d := Vector2(dir)
	for k in length:
		var a := Vector2(from) + d * (k - 0.45)
		var b := Vector2(from) + d * (k + 0.3)
		if k == length - 1:
			b = Vector2(from) + d * (k + 0.05)
			var tip := Vector2(from) + d * (k + 0.6)
			var wide := side * 3.0
			draw_colored_polygon(PackedVector2Array([_p(a.x + side.x, a.y + side.y), _p(a.x - side.x, a.y - side.y),
				_p(b.x - wide.x, b.y - wide.y), _p(tip.x, tip.y), _p(b.x + wide.x, b.y + wide.y)]), ARROW)
		else:
			draw_colored_polygon(PackedVector2Array([_p(a.x + side.x, a.y + side.y), _p(b.x + side.x, b.y + side.y),
				_p(b.x - side.x, b.y - side.y), _p(a.x - side.x, a.y - side.y)]), ARROW)


func _draw_tape(cell: Vector2i, color: Color) -> void:
	var c := _p(cell.x, cell.y)
	draw_line(c + Vector2(-6, -3), c + Vector2(6, 3), color, 2.0)
	draw_line(c, c + Vector2(5, -2.5), color, 2.0)
