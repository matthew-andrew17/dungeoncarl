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


## Group for text boxes the right stick scrolls (an item's details): stick_scroll prefers them.
const STICK_SCROLL_GROUP := &"stick_scroll"
const STICK_SCROLL_SPEED := 420.0


## Right stick (any pad) scrolls text: the first box in STICK_SCROLL_GROUP under root that is on screen
## and has more text than fits, else fallback (a page). Gamepads can't otherwise reach a box that never
## takes focus (playtest 2026-12-07). Call every frame from a menu's _process.
static func stick_scroll(root: Node, fallback: ScrollContainer, delta: float) -> void:
	var y := 0.0
	for device in Input.get_connected_joypads():
		var v := Input.get_joy_axis(device, JOY_AXIS_RIGHT_Y)
		if absf(v) > absf(y):
			y = v
	if absf(y) <= PlayerInput.DEADZONE:
		return
	var target := fallback
	for node in root.get_tree().get_nodes_in_group(STICK_SCROLL_GROUP):
		var box := node as ScrollContainer
		if box and root.is_ancestor_of(box) and box.is_visible_in_tree() \
				and box.get_v_scroll_bar().max_value > box.size.y + 1.0:
			target = box
			break
	if target:
		target.scroll_vertical += int(y * STICK_SCROLL_SPEED * delta)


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
