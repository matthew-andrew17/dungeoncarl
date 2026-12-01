extends Node
## Tracks all active players. There is deliberately no "the player" singleton:
## systems iterate players or ask for the nearest one (co-op readiness, design doc §10).

signal player_registered(player: Node2D)
signal player_unregistered(player: Node2D)

var _players: Array[Node2D] = []


func register(player: Node2D) -> void:
	if player in _players:
		return
	_players.append(player)
	player_registered.emit(player)


func unregister(player: Node2D) -> void:
	if player not in _players:
		return
	_players.erase(player)
	player_unregistered.emit(player)


func get_players() -> Array[Node2D]:
	return _players.duplicate()


func count() -> int:
	return _players.size()


func get_alive_players() -> Array[Node2D]:
	var alive: Array[Node2D] = []
	for p in _players:
		if _is_alive(p):
			alive.append(p)
	return alive


func get_nearest(position: Vector2, alive_only: bool = true) -> Node2D:
	var best: Node2D = null
	var best_dist := INF
	for p in _players:
		if alive_only and not _is_alive(p):
			continue
		var d := position.distance_squared_to(p.global_position)
		if d < best_dist:
			best_dist = d
			best = p
	return best


func _is_alive(p: Node2D) -> bool:
	return is_instance_valid(p) and (not p.has_method("is_alive") or p.is_alive())
