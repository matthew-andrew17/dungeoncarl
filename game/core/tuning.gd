class_name Tuning
## Global feel constants, tuned during playtests (ROADMAP M0 exit review).

## Movement happens in screen space; vertical speed can be scaled to taste for the isometric view.
static var vertical_speed_factor := 1.0


static func iso(v: Vector2) -> Vector2:
	return Vector2(v.x, v.y * vertical_speed_factor)
