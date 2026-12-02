class_name Stairs
extends Node2D
## Stairwell hatch down to the next floor. A contestant standing on it presses Interact to end the floor, as long as
## the whole (living) cast is gathered nearby. Deliberate input, so fights near the hatch never
## end a floor by accident. Lives on the floor-decal layer, under actors.

const RADIUS := 16.0
const GATHER_RADIUS := 140.0
const NAG_COOLDOWN := 3.0

var depth: int = 1
var used := false
var _someone_on := false
var _t := 0.0
var _last_nag := -100.0


func setup(p_position: Vector2, p_depth: int) -> Stairs:
	position = p_position
	depth = p_depth
	return self


func _ready() -> void:
	add_to_group("stairs")


func _physics_process(delta: float) -> void:
	_t += delta
	if used:
		return
	_someone_on = false
	var alive := PlayerRegistry.get_alive_players()
	for p in alive:
		var pc := p as PlayerCharacter
		if pc and is_on_hatch(pc.global_position):
			_someone_on = true
			if pc.input.interact_pressed:
				_try_use(alive)
	queue_redraw()


func is_on_hatch(point: Vector2) -> bool:
	var d := point - global_position
	return Vector2(d.x, d.y * 2.0).length() <= RADIUS


func _try_use(alive: Array[Node2D]) -> void:
	if used:
		return
	for p in alive:
		if p.global_position.distance_to(global_position) > GATHER_RADIUS:
			if _t - _last_nag >= NAG_COOLDOWN:
				_last_nag = _t
				EventBus.announcer_line.emit("Stairwell access denied: all living contestants must be present. Count harder.")
			return
	used = true
	EventBus.stairs_used.emit(depth)


func _draw() -> void:
	var outer := PackedVector2Array([Vector2(0, -9), Vector2(18, 0), Vector2(0, 9), Vector2(-18, 0)])
	var inner := PackedVector2Array([Vector2(0, -6), Vector2(12, 0), Vector2(0, 6), Vector2(-12, 0)])
	draw_colored_polygon(outer, Color("2b2f36"))
	draw_colored_polygon(inner, Color("07060a"))
	for i in 3:
		var y := -3.0 + i * 2.5
		var half := 8.0 - absf(y) * 1.4
		draw_line(Vector2(-half, y), Vector2(half, y), Color("6b5d52"), 1.0)
	var pulse := 0.6 + 0.4 * sin(_t * 4.0)
	draw_polyline(outer + PackedVector2Array([outer[0]]), Color(0.3, 1.0, 0.6, pulse), 1.0)
	var font := ThemeDB.fallback_font
	var text := "[E / B] DESCEND" if _someone_on else "STAIRS (DOWN, OBVIOUSLY)"
	draw_string(font, Vector2(-text.length() * 2.0, -14), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 7,
		Color(0.3, 1.0, 0.6, 1.0 if _someone_on else pulse))
