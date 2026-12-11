class_name AimAssist
extends RefCounted
## Gamepad aim assist: bends a stick aim toward the enemy closest to it in angle, inside a cone and a
## range. A stick is coarser than a mouse, so this evens the two out (Settings "aim_assist").

## Cone half-angle (degrees) and how far the aim turns toward the target (0..1) per strength.
const LEVELS := {"off": [0.0, 0.0], "light": [14.0, 0.6], "strong": [24.0, 1.0]}
const RANGE := 240.0


## Returns aim (normalized) turned toward the best target, or aim unchanged when nothing qualifies.
static func bend(aim: Vector2, origin: Vector2, targets: Array[Vector2], strength: String,
		reach: float = RANGE) -> Vector2:
	var level: Array = LEVELS.get(strength, LEVELS.off)
	var cone := deg_to_rad(float(level[0]))
	if cone <= 0.0 or aim == Vector2.ZERO:
		return aim
	var dir := aim.normalized()
	var best_angle := cone
	var best := Vector2.ZERO
	for pos: Vector2 in targets:
		var to := pos - origin
		var dist := to.length()
		if dist < 1.0 or dist > reach:
			continue
		var angle := absf(dir.angle_to(to))
		if angle <= best_angle:
			best_angle = angle
			best = to / dist
	if best == Vector2.ZERO:
		return dir
	return dir.slerp(best, float(level[1])).normalized()
