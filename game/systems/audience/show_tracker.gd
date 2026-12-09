class_name ShowTracker
extends Node
## Turns gameplay into show moments (GAME_DESIGN §6): hype for the contestant who did it, favour
## with their patron (likes / dislikes by tag) and loot boxes (boss kills, viral finishers, new
## patron tiers). Kills by a contestant's ally count as theirs; trap kills go to the nearest one.

## Finishers that kill at least this many pay a Silver box.
const FINISHER_BOX_KILLS := 5
## Seconds between a patron's toasts for the same contestant (favour still counts).
const PATRON_TOAST_COOLDOWN := 6.0
const TRAP_CREDIT_RADIUS := 400.0
const CLOSE_DODGE_RADIUS := 40.0

var _time := 0.0
var _toast_at := {}


## Banks a loot box on a contestant (upgraded a tier at Must-See hype or better).
static func award_box(player: PlayerCharacter, tier: int, reason: String) -> int:
	var final := LootBox.award_tier(tier, player.hype.value)
	player.boxes.append(final)
	EventBus.loot_box_awarded.emit(player, final, reason)
	return final


## Signs a patron (switching resets favour; signing the same one again does nothing).
static func sign_patron(player: PlayerCharacter, id: StringName) -> bool:
	if player.patron == id or GameContent.patron(id) == null:
		return false
	player.patron = id
	player.favour = 0
	player.patron_best = 0
	player.refresh_build()
	var def := GameContent.patron(id)
	EventBus.patron_signed.emit(player, id)
	EventBus.patron_line.emit(def.display_name, def.signed_line, def.color)
	if def.finisher_tier <= 0:
		EventBus.patron_line.emit(def.display_name, def.finisher_line, def.color)
		EventBus.finisher_contract_signed.emit(player, def.id)
	return true


## Applies a patron reaction to a tagged moment; returns the favour change.
static func apply_tag(player: PlayerCharacter, tag: StringName) -> int:
	var def := player.patron_def()
	if def == null:
		return 0
	var points := def.points_for(tag)
	if points == 0:
		return 0
	var before := def.tier_for(player.favour)
	player.favour = maxi(0, player.favour + points)
	var tier := def.tier_for(player.favour)
	if tier != before:
		player.refresh_build()
	EventBus.patron_favour_changed.emit(player, def.id, points, tier)
	if tier > player.patron_best:
		var best_before := player.patron_best
		player.patron_best = tier
		EventBus.patron_line.emit(def.display_name, "Sponsorship tier %d: %s" % [tier, def.tier_power_text[tier - 1]], def.color)
		if tier >= def.finisher_tier and best_before < def.finisher_tier:
			EventBus.patron_line.emit(def.display_name, def.finisher_line, def.color)
			EventBus.finisher_contract_signed.emit(player, def.id)
		award_box(player, mini(LootBox.Tier.PLATINUM, tier), "%s tier %d" % [def.display_name, tier])
	return points


func _ready() -> void:
	EventBus.damage_dealt.connect(_on_damage)
	EventBus.secret_found.connect(func(_k: String, pos: Vector2) -> void:
		var p := _nearest_player(pos, INF)
		if p:
			p.add_hype(&"secret")
			_tag(p, &"secret"))
	EventBus.story_found.connect(func(p: Node, _org: StringName, _depth: int) -> void:
		var pc := p as PlayerCharacter
		if pc and pc.is_alive():
			pc.add_hype(&"story"))
	EventBus.potion_used.connect(func(p: Node) -> void: _tag(p as PlayerCharacter, &"potion"))
	EventBus.green_room_entered.connect(func(p: Node) -> void: _tag(p as PlayerCharacter, &"green_room"))
	EventBus.guild_rank_bought.connect(func(p: Node, _skill: StringName) -> void: _tag(p as PlayerCharacter, &"guild_training"))
	EventBus.bailout_used.connect(func(p: Node) -> void: _tag(p as PlayerCharacter, &"bailout"))
	EventBus.item_bought.connect(func(p: Node, _id: String) -> void: _tag(p as PlayerCharacter, &"item_bought"))
	EventBus.player_dodged.connect(_on_dodged)
	EventBus.finisher_used.connect(func(p: Node, kills: int) -> void:
		var pc := p as PlayerCharacter
		if pc == null:
			return
		_tag(pc, &"finisher")
		if kills >= FINISHER_BOX_KILLS:
			award_box(pc, LootBox.Tier.SILVER, "a %d-kill finisher" % kills))


func _process(delta: float) -> void:
	_time += delta


## Who gets the credit for a hit: a contestant, a contestant's ally's owner, or (no source: traps,
## falling rigs) the nearest contestant.
func _credit(source: Node, at: Vector2) -> PlayerCharacter:
	if source is PlayerCharacter:
		return source
	if source != null and source.has_method("owner_player"):
		return source.owner_player()
	if source == null:
		return _nearest_player(at, TRAP_CREDIT_RADIUS)
	return null


func _on_damage(target: Node, result: DamageResult, source: Node) -> void:
	var enemy := target as EnemyBase
	if enemy == null:
		return
	var player := _credit(source, enemy.global_position)
	if player == null or not player.is_alive():
		return
	var boss := enemy.definition.behavior == &"boss"
	if result.effectiveness > 1.0 and player.finisher_window <= 0.0:
		player.add_hype(&"super_effective")
	if not result.killed:
		if player.finisher_window <= 0.0:
			player.add_hype(&"boss_hit" if boss else &"hit")
		return
	var tags: Array[StringName] = []
	if source == null:
		tags.append(&"trap_kill")
	else:
		tags.append(StringName("kill_%s" % result.damage_type))
	if result.is_crit:
		tags.append(&"crit_kill")
	if result.is_ambush:
		tags.append(&"ambush")
	if enemy.is_leader:
		tags.append(&"leader_kill")
	if enemy.is_fleeing():
		tags.append(&"flee_kill")
	if enemy.is_ghoul:
		tags.append(&"ghoul_kill")
	if boss:
		tags.append(&"boss_kill")
	if float(player.health.current) / float(maxi(1, player.health.max_health)) < HypeMeter.LOW_HP:
		tags.append(&"low_hp_kill")
	if player.is_sneaking():
		tags.append(&"sneak_kill")
	if player.finisher_window > 0.0:
		player.finisher_kills += 1
	elif not enemy.is_ghoul:
		player.add_hype(&"kill")
	for tag in tags:
		if not (player.finisher_window > 0.0 and tag != &"boss_kill"):
			player.add_hype(tag)
		_tag(player, tag)
	if boss:
		for p in _players():
			if p.is_alive():
				award_box(p, LootBox.Tier.GOLD, "the boss")


func _on_dodged(p: Node) -> void:
	var pc := p as PlayerCharacter
	if pc == null:
		return
	for node in get_tree().get_nodes_in_group("enemies"):
		var e := node as EnemyBase
		# Any nearby enemy that is after you (also inside its ambush grace window); rolling past a
		# sleeping one is not a close dodge.
		if e and e.is_alive() and e.target != null and e.global_position.distance_to(pc.global_position) <= CLOSE_DODGE_RADIUS:
			pc.add_hype(&"close_dodge")
			return


func _tag(player: PlayerCharacter, tag: StringName) -> void:
	if player == null:
		return
	var points := apply_tag(player, tag)
	if points == 0:
		return
	var key := player.get_instance_id()
	if _time - float(_toast_at.get(key, -999.0)) < PATRON_TOAST_COOLDOWN:
		return
	_toast_at[key] = _time
	var def := player.patron_def()
	var lines := def.like_lines if points > 0 else def.dislike_lines
	var text := lines[Rng.stream(&"announcer").randi() % lines.size()]
	EventBus.patron_line.emit(def.display_name, "%s  (%+d favour)" % [text, points], def.color)


func _players() -> Array[PlayerCharacter]:
	var out: Array[PlayerCharacter] = []
	for node in get_tree().get_nodes_in_group("players"):
		if node is PlayerCharacter:
			out.append(node)
	return out


func _nearest_player(at: Vector2, radius: float) -> PlayerCharacter:
	var best: PlayerCharacter = null
	var best_d := radius
	for p in _players():
		var d := p.global_position.distance_to(at)
		if p.is_alive() and d <= best_d:
			best = p
			best_d = d
	return best
