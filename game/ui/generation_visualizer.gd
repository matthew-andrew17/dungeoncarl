class_name GenerationVisualizer
extends Node2D
## World-space debug drawing of a FloorPlan (F6): room outlines coloured by role, corridor graph
## (critical path in yellow), pack anchors with their size, and room labels. Draws above the fog.

const ROLE_COLORS := {
	"start": Color(0.3, 0.8, 1.0),
	"stairs": Color(0.3, 1.0, 0.5),
	"vault": Color(1.0, 0.8, 0.2),
	"combat": Color(0.9, 0.4, 0.4),
}

var map: ArenaMap
var plan: FloorPlan


func setup(p_map: ArenaMap, p_plan: FloorPlan) -> void:
	map = p_map
	plan = p_plan


func _ready() -> void:
	z_index = 6


func _draw() -> void:
	if plan == null:
		return
	var font := ThemeDB.fallback_font
	var critical := {}
	for i in range(plan.critical_path.size() - 1):
		var a := plan.critical_path[i]
		var b := plan.critical_path[i + 1]
		critical[Vector2i(mini(a, b), maxi(a, b))] = true
	for e in plan.edges:
		var on_path := critical.has(e)
		draw_line(map.cell_to_world(plan.rooms[e.x].center), map.cell_to_world(plan.rooms[e.y].center),
			Color(1.0, 0.9, 0.2, 0.9) if on_path else Color(1, 1, 1, 0.35), 2.0 if on_path else 1.0)
	for i in plan.rooms.size():
		var room: Dictionary = plan.rooms[i]
		var r: Rect2i = room.rect
		var col: Color = ROLE_COLORS.get(room.role, Color.WHITE)
		var top := map.cell_to_world(r.position) + Vector2(0, -8)
		var right := map.cell_to_world(Vector2i(r.end.x - 1, r.position.y)) + Vector2(16, 0)
		var bottom := map.cell_to_world(r.end - Vector2i.ONE) + Vector2(0, 8)
		var left := map.cell_to_world(Vector2i(r.position.x, r.end.y - 1)) + Vector2(-16, 0)
		draw_polyline(PackedVector2Array([top, right, bottom, left, top]), col, 1.0)
		var label := "%d %s\n%s" % [i, room.role, room.prefab]
		draw_multiline_string(font, map.cell_to_world(room.center) + Vector2(-30, -4), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, -1, col)
	for pack in plan.packs:
		var p := map.cell_to_world(pack.anchor)
		draw_arc(p, 10.0, 0.0, TAU, 16, Color(1, 0.3, 0.3), 1.0)
		draw_string(font, p + Vector2(8, -8), "pack %d x%d" % [pack.id, (pack.enemies as Array).size()], HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color(1, 0.5, 0.5))
	draw_string(font, map.cell_to_world(plan.start_cell) + Vector2(-8, -20), "START", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, ROLE_COLORS.start)
