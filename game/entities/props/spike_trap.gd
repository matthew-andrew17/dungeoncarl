class_name SpikeTrap
extends Node2D
## "Liability Waiver Plate": stepping on it signs the waiver. After a readable click-and-glow
## telegraph, spikes hit everyone standing on it (players and enemies alike), then it re-arms.
## Lives on the floor-decal layer, under actors.

enum Phase { ARMED, TELEGRAPH, ACTIVE, COOLDOWN }

const TRIGGER_RADIUS := 9.0
const HIT_RADIUS := 11.0
const TELEGRAPH_TIME := 0.6
const ACTIVE_TIME := 0.15
const COOLDOWN_TIME := 2.0
const DAMAGE := 14.0
const KNOCKBACK := 60.0

var phase: Phase = Phase.ARMED
var _t := 0.0
var _hitboxes: Array[Hitbox] = []


func setup(p_position: Vector2) -> SpikeTrap:
	position = p_position
	return self


func _ready() -> void:
	add_to_group("hazards")
	# One hitbox per faction so the spikes hurt everybody.
	for faction in [Faction.PLAYER, Faction.ENEMY]:
		var hb := Hitbox.new()
		hb.occluder_mask = 0
		add_child(hb)
		hb.setup(faction, HIT_RADIUS)
		_hitboxes.append(hb)


func is_telegraphing() -> bool:
	return phase == Phase.TELEGRAPH


func telegraph_progress() -> float:
	return clampf(_t / TELEGRAPH_TIME, 0.0, 1.0) if phase == Phase.TELEGRAPH else 0.0


func danger_zone() -> Dictionary:
	return {"position": global_position, "radius": HIT_RADIUS}


func _physics_process(delta: float) -> void:
	_t += delta
	match phase:
		Phase.ARMED:
			if _someone_on_plate():
				_set_phase(Phase.TELEGRAPH)
				EventBus.trap_triggered.emit(self)
		Phase.TELEGRAPH:
			if _t >= TELEGRAPH_TIME:
				_set_phase(Phase.ACTIVE)
				var spec := DamageSpec.new(DAMAGE, KNOCKBACK)
				spec.hitstop = 0.03
				spec.shake = 1.0
				for hb in _hitboxes:
					hb.activate(spec)
		Phase.ACTIVE:
			if _t >= ACTIVE_TIME:
				for hb in _hitboxes:
					hb.deactivate()
				_set_phase(Phase.COOLDOWN)
		Phase.COOLDOWN:
			if _t >= COOLDOWN_TIME:
				_set_phase(Phase.ARMED)
	queue_redraw()


func _set_phase(p: Phase) -> void:
	phase = p
	_t = 0.0


func _someone_on_plate() -> bool:
	for p in PlayerRegistry.get_alive_players():
		if _on_plate(p.global_position):
			return true
	for node in get_tree().get_nodes_in_group("enemies"):
		if _on_plate((node as Node2D).global_position):
			return true
	return false


## The plate is a flattened diamond, so test in iso-squashed space.
func _on_plate(point: Vector2) -> bool:
	var d := point - global_position
	return Vector2(d.x, d.y * 2.0).length() <= TRIGGER_RADIUS * 1.5


func _draw() -> void:
	var plate := PackedVector2Array([Vector2(0, -6), Vector2(12, 0), Vector2(0, 6), Vector2(-12, 0)])
	var base := Color("5a5f66")
	if phase == Phase.TELEGRAPH and int(_t * 16.0) % 2 == 0:
		base = Color(0.9, 0.2, 0.15)
	elif phase == Phase.COOLDOWN:
		base = base.darkened(0.3)
	draw_colored_polygon(plate, base)
	draw_polyline(plate + PackedVector2Array([plate[0]]), Color("2e3136"), 1.0)
	# Hazard stripes: the fine print.
	for i in range(-2, 3):
		draw_line(Vector2(i * 4 - 2, -1), Vector2(i * 4 + 2, 1), Color(0.95, 0.8, 0.2, 0.8), 1.0)
	if phase == Phase.TELEGRAPH:
		var k := telegraph_progress()
		draw_arc(Vector2.ZERO, HIT_RADIUS * (1.0 - k) + 2.0, 0.0, TAU, 16, Color(1, 0.3, 0.2, 0.9), 1.0)
	if phase == Phase.ACTIVE or (phase == Phase.COOLDOWN and _t < 0.3):
		for p: Vector2 in [Vector2(-6, 0), Vector2(0, -3), Vector2(6, 0), Vector2(0, 3), Vector2(0, 0)]:
			draw_colored_polygon(PackedVector2Array([p + Vector2(-1.5, 0), p + Vector2(0, -9), p + Vector2(1.5, 0)]), Color("d8dde3"))
