class_name UiUtil
## Small shared UI helpers.


## Empties a container safely: children are detached now (so layouts and get_children() see the
## change at once) and freed at the end of the frame. Freeing them immediately crashes when the
## clear was triggered by one of those children (a button rebuilding its own list from its
## pressed signal).
static func clear(node: Node) -> void:
	if node == null:
		return
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


## Focuses a control at the end of the frame, if it's still on screen by then (a list rebuilt in the
## same frame detaches the old buttons; grabbing focus on a detached control is an engine error).
static func focus_later(control: Control) -> void:
	(func() -> void:
		if is_instance_valid(control) and control.is_inside_tree() and control.is_visible_in_tree():
			control.grab_focus()).call_deferred()


## A menu font size scaled by the player's text size setting.
static func font_size(base: int) -> int:
	return maxi(4, roundi(base * Settings.text_scale()))


## Text that fits max_width: tries font sizes from size down to min_size, then trims with "..".
## Returns {text, size}.
static func fit_text(font: Font, text: String, max_width: float, size: int, min_size: int) -> Dictionary:
	for s in range(size, min_size - 1, -1):
		if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x <= max_width:
			return {"text": text, "size": s}
	var cut := text
	while cut.length() > 1 and font.get_string_size(cut + "..", HORIZONTAL_ALIGNMENT_LEFT, -1, min_size).x > max_width:
		cut = cut.substr(0, cut.length() - 1)
	return {"text": cut.strip_edges() + "..", "size": min_size}
