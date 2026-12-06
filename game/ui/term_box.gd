class_name TermBox
extends StyleBox
## The System Terminal panel: a dark fill, a thin cyan rule and two heavy corner brackets
## (top-left and bottom-right). Content margins come from StyleBox. See Term.

var bg := Color(0.012, 0.031, 0.047, 0.95)
var border := Color(0.5, 0.96, 1.0, 0.35)
var bracket := Color(0.5, 0.96, 1.0)
var border_width := 0.5
var bracket_width := 1.5
var bracket_length := 7.0


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	var rs := RenderingServer
	if bg.a > 0.0:
		rs.canvas_item_add_rect(to_canvas_item, rect, bg)
	var w := border_width
	if border.a > 0.0 and w > 0.0:
		rs.canvas_item_add_rect(to_canvas_item, Rect2(rect.position, Vector2(rect.size.x, w)), border)
		rs.canvas_item_add_rect(to_canvas_item, Rect2(rect.position + Vector2(0, rect.size.y - w), Vector2(rect.size.x, w)), border)
		rs.canvas_item_add_rect(to_canvas_item, Rect2(rect.position, Vector2(w, rect.size.y)), border)
		rs.canvas_item_add_rect(to_canvas_item, Rect2(rect.position + Vector2(rect.size.x - w, 0), Vector2(w, rect.size.y)), border)
	if bracket.a <= 0.0 or bracket_length <= 0.0:
		return
	var b := bracket_width
	var l := minf(bracket_length, minf(rect.size.x, rect.size.y) * 0.5)
	var tl := rect.position - Vector2(b, b) * 0.5
	rs.canvas_item_add_rect(to_canvas_item, Rect2(tl, Vector2(l, b)), bracket)
	rs.canvas_item_add_rect(to_canvas_item, Rect2(tl, Vector2(b, l)), bracket)
	var br := rect.end + Vector2(b, b) * 0.5
	rs.canvas_item_add_rect(to_canvas_item, Rect2(br - Vector2(l, b), Vector2(l, b)), bracket)
	rs.canvas_item_add_rect(to_canvas_item, Rect2(br - Vector2(b, l), Vector2(b, l)), bracket)
