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
var _mana_toggle := false
var _finisher_toggle := false
var _release_slot := -1
var _skill_wait := 0.0
## The bot's own coin flips, seeded the same every run: the global randf() is randomised at start-up,
## which made the same smoke seed play out differently (and fail at random) from run to run.
var _rng := RandomNumberGenerator.new()
## When false the bot ignores telegraphs (used to probe how punishing enemies are).
var avoids_danger := true
## Class the bot takes at the Casting Call (&"" = the first one offered).
var preferred_class: StringName = &""
## Drinks a potion below this health fraction.
const POTION_AT := 0.35
const MANA_POTION_AT := 0.15
## Seconds between skill casts, so bots don't dump every slot in one frame.
const SKILL_GAP := 0.5
const ITEM_SEEK_RADIUS := 220.0


func _init() -> void:
	_rng.seed = 0x5EED_B07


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
	if player.mana_potions > 0 and player.mana.ratio() < MANA_POTION_AT:
		_mana_toggle = not _mana_toggle
		out.mana_potion = _mana_toggle
	_manage_build(player)

	var danger := _find_danger(player) if avoids_danger else {}
	if not danger.is_empty():
		var away: Vector2 = (player.global_position - danger.position)
		if away.length_squared() < 0.01:
			away = Vector2.RIGHT.rotated(_rng.randf() * TAU)
		if danger.has("dir"):
			# A lane attack (a charge): step out sideways instead of running down the lane.
			var side: Vector2 = (danger.dir as Vector2).orthogonal()
			away = side * (1.0 if away.dot(side) >= 0.0 else -1.0)
		out.move = away.normalized()
		out.dodge = danger.urgent and player.can_dodge()
		return

	var enemy := _nearest_enemy(player)
	if enemy == null:
		var loot := _nearest_item(player)
		if loot:
			out.move = _move_toward(player, loot.global_position, delta)
			return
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
	var distance := to_enemy.length()
	out.aim = to_enemy
	out.aim_distance = distance
	if player.hype.is_full() and not player.finisher_locked() and player.finisher_contract() != null and _count_enemies_near(player.global_position, PlayerCharacter.FINISHER_RADIUS * 0.8) >= 2:
		_finisher_toggle = not _finisher_toggle
		out.finisher = _finisher_toggle
	if player.safe:
		out.move = _move_toward(player, enemy.global_position, delta)
		return
	if _use_skills(player, enemy, distance, out):
		out.move = Vector2.ZERO
		return
	var basic := player.basic_def()
	if basic.delivery == &"projectile":
		var reach := float(player.basic_params().range) * 0.8
		var clear := _has_clear_shot(player, enemy.global_position)
		if distance <= reach and clear:
			if player.basic_params().has("charge_time"):
				# Bows: hold to full draw, then let go.
				out.attack = not (player.state == PlayerCharacter.State.DRAW and player.draw_charge() >= 1.0)
			else:
				out.attack = true
			# Keep some distance, ranged-class style.
			out.move = -to_enemy.normalized() * 0.6 if distance < reach * 0.4 else Vector2.ZERO
			return
		if player.state == PlayerCharacter.State.DRAW:
			out.attack = true
		out.move = _move_toward(player, enemy.global_position, delta)
		return
	if distance <= ATTACK_RANGE:
		out.attack = true
		return
	out.move = _move_toward(player, enemy.global_position, delta)


## Fires one slotted skill if it's ready and worth it. Aimed skills are pressed for one frame (enter
## AIM) and released the next (cast); a remote charge is detonated on the following press.
func _use_skills(player: PlayerCharacter, enemy: EnemyBase, distance: float, out: Dictionary) -> bool:
	if _release_slot >= 0:
		_release_slot = -1
		return true
	_skill_wait = maxf(0.0, _skill_wait - player.get_physics_process_delta_time())
	if player.state != PlayerCharacter.State.IDLE and player.state != PlayerCharacter.State.MOVE:
		return player.state == PlayerCharacter.State.AIM
	for i in player.build.slots.size():
		var def := player.slot_def(i)
		if def == null:
			continue
		if def.delivery == &"remote_charge" and player.has_charge_out(def.id):
			var charge := player.remote_charges[def.id] as Node2D
			if _count_enemies_near(charge.global_position, 44.0) >= 1:
				out["skill_%d" % (i + 1)] = true
				return true
			continue
		if _skill_wait > 0.0 or not player.can_cast(def) or not _worth_casting(player, def, enemy, distance):
			continue
		out["skill_%d" % (i + 1)] = true
		_skill_wait = SKILL_GAP
		if def.is_aimed():
			_release_slot = i
		return true
	return false


func _worth_casting(player: PlayerCharacter, def: SkillDefinition, enemy: EnemyBase, distance: float) -> bool:
	var p := def.params_at(player.build.rank(def.id))
	var crowd := _count_enemies_near(enemy.global_position, 40.0)
	match def.delivery:
		&"buff":
			if float(p.get("heal", 0.0)) > 0.0:
				return player.health.current < player.health.max_health * 0.6
			return distance <= 90.0
		&"nova":
			return distance <= float(p.radius) * 0.8
		&"strike":
			return distance <= float(p.reach) + float(p.radius) * 0.8
		&"dash":
			return distance <= float(p.distance) and distance > 30.0 and _has_clear_shot(player, enemy.global_position)
		&"projectile":
			return distance <= float(p.range) * 0.8 and _has_clear_shot(player, enemy.global_position)
		&"lob":
			return distance <= float(p.max_range) and (enemy is Spitter or crowd >= 3) \
				and _has_clear_shot(player, enemy.global_position)
		&"summon":
			return distance <= 160.0
		&"zone", &"trap", &"remote_charge":
			return distance <= float(p.max_range) and crowd >= 2 and _has_clear_shot(player, enemy.global_position)
	return false


## Bots don't use menus: they take level-up cards (new skills first, then ranks), put attribute
## points into the class's main attribute and wear anything that scores higher than what they have on.
func _manage_build(player: PlayerCharacter) -> void:
	var offer := player.open_offer()
	if not offer.is_empty():
		var best := 0
		var best_score := -1
		for i in offer.size():
			var score: int = {"skill": 4, "rank": 3, "perk": 1}.get(str(offer[i].type), 0)
			if score > best_score:
				best_score = score
				best = i
		player.choose_offer(best)
	while player.build.stat_points > 0 and player.spend_stat_point(player.build.class_def().main_attribute()):
		pass
	var bag := player.build.bag
	for i in bag.size():
		var worn := player.build.equipped(bag[i].slot)
		if worn == null or bag[i].score() > worn.score():
			player.build.equip_from_bag(i)
			player.refresh_build()
			return


## Once a floor is clear, stock up on potions at the Green Room terminal like a sensible human would.
## Bots don't use menus, so they buy through the run director directly.
func _shop_for_potions(player: PlayerCharacter, delta: float, out: Dictionary) -> bool:
	var tree := player.get_tree()
	var director := tree.get_first_node_in_group("run_director") as RunDirector
	var terminal := tree.get_first_node_in_group("shop_terminals") as ShopTerminal
	if director == null or terminal == null:
		return false
	var want := ""
	var potion := ShopCatalog.find("potion")
	var mana_potion := ShopCatalog.find("mana_potion")
	if player.potions < int(potion.max) and player.gold >= director.price(potion, player):
		want = "potion"
	elif _uses_mana(player) and player.mana_potions < int(mana_potion.max) and player.gold >= director.price(mana_potion, player):
		want = "mana_potion"
	if want == "":
		return false
	if player.global_position.distance_to(terminal.global_position) <= ShopTerminal.USE_RADIUS:
		director.buy(player, want)
	else:
		out.move = _move_toward(player, terminal.global_position, delta)
	return true


func _uses_mana(player: PlayerCharacter) -> bool:
	for i in player.build.slots.size():
		var def := player.slot_def(i)
		if def and def.mana_cost > 0.0:
			return true
	return false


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


## Item pickups worth walking to: close by, and room in the bag.
func _nearest_item(player: PlayerCharacter) -> Pickup:
	if player.build.bag.size() >= CharacterBuild.BAG_SIZE:
		return null
	var best: Pickup = null
	var best_d := ITEM_SEEK_RADIUS
	for node in player.get_tree().get_nodes_in_group("item_pickups"):
		var d := player.global_position.distance_to((node as Node2D).global_position)
		if d < best_d:
			best_d = d
			best = node as Pickup
	return best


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
				return {"position": zone.position, "urgent": not zone.get("lingering", false) and float(node.telegraph_progress()) > 0.4}
	return {}
