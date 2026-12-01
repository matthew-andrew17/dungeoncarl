extends Node
## Debug toggles. F3 toggles the overlay and hitbox drawing.

signal changed

var show_overlay := false
var show_hitboxes := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.keycode == KEY_F3:
		show_overlay = not show_overlay
		show_hitboxes = show_overlay
		changed.emit()
