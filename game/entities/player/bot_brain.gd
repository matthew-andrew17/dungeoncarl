class_name BotBrain
extends RefCounted
## Simple AI that produces the same intents a human would. Used for automated smoke tests,
## the co-op spike, and later as a balance-simulation driver.

const ATTACK_RANGE := 24.0
const DANGER_MARGIN := 10.0
const REPATH_INTERVAL := 0.3

var _path := PackedVector2Array()
var _path_index := 0
var _repath := 0.0
var _respawn_toggle := false
var _interact_toggle := false
var _potion_toggle := false
## When false the bot ignores telegraphs (used to probe how punishing enemies are).
var avoids_danger := true
## Drinks a potion below this health fraction.
const POTION_AT := 0.35


func think(me: Node2D, delta: float, out: Dictionary) -> void:
	var player := me as PlayerCharacter
	if player == null:
		return
	if not player.is_alive():
		_respawn_toggle = not _respawn_toggle
		out.attack = _respawn_toggle
		return
	if player.potions > 0 and player.health.current < player.health.max_health * POTION_AT:
		_potion_toggle = not _potion_toggle
		out.potion = _potion_toggle

	var danger := _find_danger(player) if avoids_danger else {}
	if not danger.is_empty():
		var away: Vector2 = (player.global_position - danger.position)
		if away.length_squared() < 0.01:
			away = Vector2.RIGHT.rotated(randf() * TAU)
		if danger.has("dir"):
			# A lane attack (a charge): step out sideways instead of running down the lane.
			var side: Vector2 = (danger.dir as Vector2).orthogonal()
			away = side * (1.0 if away.dot(side) >= 0.0 else -1.0)
		out.move = away.normalized()
		out.dodge = danger.urgent and player.can_dodge()
		return

	var enemy := _nearest_enemy(player)
	if enemy == null:
		if _shop_for_potions(player, delta, out):
			return
		var stairs := player.get_tree().get_first_node_in_group("stairs") as Stairs
		var goal := stairs.global_position if stairs else player.spawn_position
		if stairs and stairs.is_on_hatch(player.global_position):
			_interact_toggle = not _interact_toggle
			out.interact = _interact_toggle
		if player.global_position.distance_to(goal) > (4.0 if stairs else 24.0):
			out.move = _move_toward(player, goal, delta)
		else:
			out.move = Vector2.ZERO
		return

	var to_enemy := enemy.global_position - player.global_position
	out.aim = to_enemy
	out.aim_distance = to_enemy.length()
	if to_enemy.length() <= ATTACK_RANGE and not player.safe:
		out.attack = true
		return
	if player.skill_cooldown <= 0.0 and player.state != PlayerCharacter.State.AIM \
			and to_enemy.length() <= PlayerCharacter.GRENADE_MAX_RANGE \
			and (enemy is Spitter or _count_enemies_near(enemy.global_position, 40.0) >= 3) \
			and _has_clear_shot(player, enemy.global_position):
		out.skill = true
	out.move = _move_toward(player, enemy.global_position, delta)


## Once a floor is clear, stock up on potions at the Green Room terminal like a sensible human would.
## Bots don't use menus, so they buy through the run director directly.
func _shop_for_potions(player: PlayerCharacter, delta: float, out: Dictionary) -> bool:
	var tree := player.get_tree()
	var director := tree.get_first_node_in_group("run_director") as RunDirector
	var terminal := tree.get_first_node_in_group("shop_terminals") as ShopTerminal
	if director == null or terminal == null or player.potions >= int(ShopCatalog.find("potion").max) \
			or player.gold < director.price(ShopCatalog.find("potion")):
		return false
	if player.global_position.distance_to(terminal.global_position) <= ShopTerminal.USE_RADIUS:
		director.buy(player, "potion")
	else:
		out.move = _move_toward(player, terminal.global_position, delta)
	return true


func _has_clear_shot(player: PlayerCharacter, goal: Vector2) -> bool:
	var map := player.get_tree().get_first_node_in_group("arena_map") as ArenaMap
	return map == null or map.has_line_of_sight(player.global_position, goal, 0.0, Layers.WORLD)


func _move_toward(player: PlayerCharacter, goal: Vector2, delta: float) -> Vector2:
	var map := player.get_tree().get_first_node_in_group("arena_map") as ArenaMap
	if map == null or map.has_line_of_sight(player.global_position, goal, player.body_radius):
		return (goal - player.global_position).normalized()
	_repath -= delta
	if _repath <= 0.0 or _path_index >= _path.size():
		_path = map.find_path(player.global_position, goal)
		_path_index = 1
		_repath = REPATH_INTERVAL
	while _path_index < _path.size() and player.global_position.distance_to(_path[_path_index]) < 6.0:
		_path_index += 1
	var next := _path[_path_index] if _path_index < _path.size() else goal
	return (next - player.global_position).normalized()


func _nearest_enemy(player: PlayerCharacter) -> EnemyBase:
	var best: EnemyBase = null
	var best_d := INF
	for node in player.get_tree().get_nodes_in_group("enemies"):
		var e := node as EnemyBase
		if e == null or not e.is_alive():
			continue
		var d := player.global_position.distance_squared_to(e.global_position)
		if d < best_d:
			best_d = d
			best = e
	return best


func _count_enemies_near(pos: Vector2, radius: float) -> int:
	var n := 0
	for node in Engine.get_main_loop().get_nodes_in_group("enemies"):
		if (node as Node2D).global_position.distance_to(pos) <= radius:
			n += 1
	return n


## Returns {position, urgent} for the most pressing threat, or {} if safe.
func _find_danger(player: PlayerCharacter) -> Dictionary:
	var tree := player.get_tree()
	for node in tree.get_nodes_in_group("enemies"):
		var e := node as EnemyBase
		if e and e.is_telegraphing():
			var zone := e.danger_zone()
			if not zone.is_empty() and player.global_position.distance_to(zone.position) <= float(zone.radius) + DANGER_MARGIN:
				var threat := {"position": e.global_position, "urgent": e.telegraph_progress() > 0.55}
				if zone.has("dir"):
					threat.position = zone.position
					threat.dir = zone.dir
				return threat
	for node in tree.get_nodes_in_group("lobbed_projectiles"):
		var p := node as LobbedProjectile
		if p and p.faction == Faction.ENEMY and player.global_position.distance_to(p.target) <= p.radius + DANGER_MARGIN:
			return {"position": p.target, "urgent": p.progress() > 0.6}
	# Traps, overtime rigs: anything in "hazards" with the telegraph interface.
	for node in tree.get_nodes_in_group("hazards"):
		if node.has_method("is_telegraphing") and node.is_telegraphing():
			var zone: Dictionary = node.danger_zone()
			if player.global_position.distance_to(zone.position) <= float(zone.radius) + DANGER_MARGIN:
				return {"position": zone.position, "urgent": float(node.telegraph_progress()) > 0.4}
	return {}
