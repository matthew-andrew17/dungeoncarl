class_name BossArena
extends Node
## Locks the boss arena for the fight. The gates (BossGate) stay up until a contestant is inside the
## arena with the boss; then they drop, anyone still outside is pulled in (co-op: nobody watches
## from the corridor), and they lift again when the boss falls (or when nobody alive is left inside).

enum State { OPEN, SEALED, DONE }

var rect: Rect2i
var map: ArenaMap
var boss: EnemyBase
var gates: Array[BossGate] = []
var state := State.OPEN


func setup(p_rect: Rect2i, gate_cells: Array[Array], p_map: ArenaMap, world: Node, p_boss: EnemyBase) -> BossArena:
	rect = p_rect
	map = p_map
	boss = p_boss
	name = "BossArena"
	for cells in gate_cells:
		var gate := BossGate.new().setup(cells, map)
		world.add_child(gate)
		gates.append(gate)
	return self


func contains(point: Vector2) -> bool:
	return rect.has_point(map.world_to_cell(point))


func _physics_process(_delta: float) -> void:
	if state == State.DONE:
		return
	if not is_instance_valid(boss) or boss.is_queued_for_deletion() or not boss.health.is_alive():
		if state == State.SEALED:
			for g in gates:
				g.set_closed(false)
			EventBus.boss_arena_opened.emit(boss if is_instance_valid(boss) else null)
		state = State.DONE
		return
	var someone_inside := false
	for p in PlayerRegistry.get_alive_players():
		if contains(p.global_position):
			someone_inside = true
			break
	if state == State.OPEN and someone_inside and contains(boss.global_position):
		_seal()
	elif state == State.SEALED and not someone_inside:
		# Everyone inside fell (a respawn lands outside): lift the gates so they can come back.
		state = State.OPEN
		for g in gates:
			g.set_closed(false)


func _seal() -> void:
	state = State.SEALED
	var i := 0
	for p in PlayerRegistry.get_alive_players():
		if not contains(p.global_position):
			p.global_position = entry_point(p.global_position, i)
			i += 1
	for g in gates:
		g.set_closed(true)
	EventBus.boss_arena_sealed.emit(boss)


## Two cells inside the gate nearest to `from` (the i-th straggler lands a little to the side).
func entry_point(from: Vector2, i: int = 0) -> Vector2:
	var best := map.cell_to_world(rect.get_center())
	var best_d := INF
	for g in gates:
		for c in g.cells:
			for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var inside := c + dir * 2
				if not rect.has_point(c + dir) or not rect.has_point(inside) or not map.layout.is_walkable(inside):
					continue
				var d := from.distance_squared_to(map.cell_to_world(c))
				if d < best_d:
					best_d = d
					best = map.cell_to_world(inside)
	return best + Vector2(6.0 * (i % 2 * 2 - 1) * ceili(i / 2.0), 0.0)
