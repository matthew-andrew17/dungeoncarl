class_name StrikeClock
extends RefCounted
## The floor's strike timer (pure logic; unit tested). When it runs out the crew starts striking
## the set (overtime hazards). Generous by design: it keeps runs moving, it isn't meant to stress.

## Seconds left at which a warning fires.
const WARNINGS: Array[int] = [120, 60, 30, 10]

var duration: float
var left: float


func _init(p_duration: float, p_left: float = -1.0) -> void:
	duration = p_duration
	left = p_duration if p_left < 0.0 else minf(p_left, p_duration)


func is_overtime() -> bool:
	return left <= 0.0


## Advances the clock. Returns the warnings crossed this tick (seconds left), with 0 meaning the
## timer just ran out.
func tick(delta: float) -> Array[int]:
	var crossed: Array[int] = []
	if left <= 0.0 or delta <= 0.0:
		return crossed
	var before := left
	left = maxf(0.0, left - delta)
	for w in WARNINGS:
		if before > w and left <= w:
			crossed.append(w)
	if left <= 0.0:
		crossed.append(0)
	return crossed


## Adds time (shop "Contractual Extension"); ends overtime.
func extend(seconds: float) -> void:
	left += seconds
	duration = maxf(duration, left)


static func format(seconds: float) -> String:
	var s := maxi(0, ceili(seconds))
	return "%d:%02d" % [s / 60, s % 60]
