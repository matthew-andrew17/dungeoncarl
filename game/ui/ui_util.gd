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
