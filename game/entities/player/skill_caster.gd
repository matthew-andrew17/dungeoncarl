class_name SkillCaster
extends RefCounted
## Performs a contestant's ranged and utility skill deliveries from SkillDefinition data: projectile,
## lob, nova, buff, zone, trap, remote_view, remote_charge and summon (Ally). Melee combos, strikes and dashes are
## player states (PlayerCharacter) because they move the body. Damage follows BalanceSim's formula:
## base x rank factor x DAMAGE stat x attribute scaling.

const MUZZLE := 6.0


## A DamageSpec for a skill hit. base_damage is already rank-scaled (params_at's "damage", or a
## combo step's damage x damage_factor).
static func make_spec(player: PlayerCharacter, def: SkillDefinition, p: Dictionary, base_damage: float) -> DamageSpec:
	var stats := player.stats
	var amount := base_damage * stats.get_value(StatBlock.DAMAGE) * Attributes.scaling(stats, def.scaling)
	var spec := DamageSpec.new(amount, float(p.get("knockback", 0.0)))
	spec.damage_type = def.damage_type_in(p)
	spec.crit_chance = stats.get_value(StatBlock.CRIT_CHANCE)
	spec.crit_multiplier = stats.get_value(StatBlock.CRIT_MULTIPLIER)
	spec.hitstop = float(p.get("hitstop", 0.0))
	spec.shake = float(p.get("shake", 0.0))
	var melee := def.tags.has("melee")
	spec.ambush_multiplier = StealthRules.ambush(float(p.get("ambush", PlayerCharacter.AMBUSH_MULTIPLIER if melee else 1.0)), melee)
	if p.has("burn_dps"):
		spec.status = {"burn_dps": float(p.burn_dps) * Attributes.scaling(stats, def.scaling),
			"burn_time": float(p.get("burn_time", 2.0))}
	if p.has("bleed_dps"):
		var status := spec.status.duplicate()
		status["bleed_dps"] = float(p.bleed_dps) * stats.get_value(StatBlock.DAMAGE) * Attributes.scaling(stats, def.scaling)
		status["bleed_time"] = float(p.get("bleed_time", 3.0))
		spec.status = status
	spec.source = player
	return spec


## Where an aimed skill lands for a desired target: clamped to max_range and stopped short of walls.
static func aimed_point(player: PlayerCharacter, desired: Vector2, max_range: float) -> Vector2:
	var from := player.global_position
	var to := from + (desired - from).limit_length(max_range)
	return LobbedProjectile.impact_point(player.get_world_2d().direct_space_state, from, to)


## Casts a non-melee skill. `target` is the aimed point (aimed skills) or ignored. Returns false if
## the delivery isn't one this caster handles.
static func cast(player: PlayerCharacter, def: SkillDefinition, rank: int, target: Vector2) -> bool:
	var p := def.params_at(rank)
	var world := player.world
	match def.delivery:
		&"projectile":
			fire_projectiles(player, def, p, make_spec(player, def, p, float(p.damage)), player.facing)
		&"lob":
			var lob := LobbedProjectile.new().setup(Faction.PLAYER, player.global_position + Vector2(0, -1), target,
				float(p.flight), float(p.radius), make_spec(player, def, p, float(p.damage)), def.color)
			lob.noise = float(p.get("explosion_noise", 0.0))
			lob.cluster = int(p.get("cluster", 0))
			lob.lure = float(p.get("lure", 0.0))
			world.add_child(lob)
		&"nova":
			world.add_child(FlameNova.new().setup(Faction.PLAYER, player.global_position, float(p.radius),
				make_spec(player, def, p, float(p.damage)), def.color, float(p.get("explosion_noise", 0.0))))
		&"buff":
			player.apply_buff(def, p)
			if p.has("slow_radius"):
				for node in player.get_tree().get_nodes_in_group("enemies"):
					var e := node as EnemyBase
					if e and e.is_alive() and e.global_position.distance_to(player.global_position) <= float(p.slow_radius):
						e.apply_status({"slow": float(p.slow), "slow_time": float(p.slow_time)}, player)
		&"zone":
			var spec := make_spec(player, def, p, float(p.damage))
			spec.knockback = 0.0
			SkillZone.ground_layer(world).add_child(SkillZone.new().setup(Faction.PLAYER, target, zone_offsets(player, target, p),
				float(p.radius), float(p.duration), float(p.tick), spec, def.color))
		&"trap":
			var spec := make_spec(player, def, p, float(p.damage))
			spec.status = {"root_time": float(p.root_time)}
			world.add_child(SkillTrap.new().setup(target, float(p.radius), float(p.lifetime), spec, def.color))
		&"remote_view":
			world.add_child(VisionBeacon.new().setup(target, float(p.vision_radius), float(p.duration), def.color))
		&"remote_charge":
			var charge := RemoteCharge.new().setup(target, float(p.radius), float(p.get("explosion_noise", 0.0)),
				make_spec(player, def, p, float(p.damage)), def.color)
			world.add_child(charge)
			player.remote_charges[def.id] = charge
		&"summon":
			var dmg := make_spec(player, def, p, float(p.damage)).amount
			for i in int(p.get("count", 1)):
				var at := player.global_position + Vector2(-12, 8).rotated(i * PI * 0.7)
				var ally := Ally.new().setup(player, at, p, dmg, def.color)
				world.add_child(ally)
				EventBus.ally_summoned.emit(player, ally)
		_:
			return false
	if def.noise > 0.0:
		EventBus.noise_emitted.emit(player.global_position, def.noise, player)
	return true


## Spends a round of the contestant's loaded special ammo on a basic shot, if it fits this skill (its
## tag), and folds its effects into the shot params and spec. Returns the ammo used, or null.
static func apply_ammo(player: PlayerCharacter, def: SkillDefinition, shot: Dictionary, spec: DamageSpec) -> AmmoDefinition:
	var loaded := player.build.loaded_ammo()
	if loaded == null or not def.tags.has(String(loaded.tag)):
		return null
	var ammo := player.build.use_ammo()
	spec.amount *= ammo.damage_mult
	shot["pierce"] = int(shot.get("pierce", 0)) + ammo.pierce
	if not ammo.status.is_empty():
		var status := spec.status.duplicate()
		for key: Variant in ammo.status:
			status[str(key)] = float(ammo.status[key])
		spec.status = status
	if ammo.explode_radius > 0.0:
		shot["explode_radius"] = ammo.explode_radius
		shot["explosion_noise"] = ammo.explosion_noise
	shot["color"] = ammo.color
	shot["trail"] = ammo.trail
	if player.build.ammo_count(ammo.id) <= 0 and player.world:
		player.world.add_child(FloatingText.new().setup(player.global_position + Vector2(0, -28),
			"OUT OF %s" % ammo.display_name.to_upper(), Color(1.0, 0.6, 0.4), 8, 1.0))
	return ammo


## Fires `count` shots fanned over `spread` radians around a direction. A "color" param (special
## ammo) overrides the skill's colour.
static func fire_projectiles(player: PlayerCharacter, def: SkillDefinition, p: Dictionary, spec: DamageSpec,
		direction: Vector2) -> void:
	var count := maxi(1, int(p.get("count", 1)))
	var spread := float(p.get("spread", 0.0))
	var style := "arrow" if def.tags.has("bow") else "bolt"
	var shot := p.duplicate()
	shot["style"] = style
	for i in count:
		var angle := 0.0 if count == 1 else lerpf(-spread * 0.5, spread * 0.5, float(i) / (count - 1))
		var dir := direction.rotated(angle)
		player.world.add_child(SkillProjectile.new().setup(Faction.PLAYER, player.global_position + dir * MUZZLE,
			dir, spec, shot, shot.get("color", def.color)))


## Circle centers for a zone, relative to its target: a line across the aim if it has a "length".
static func zone_offsets(player: PlayerCharacter, target: Vector2, p: Dictionary) -> PackedVector2Array:
	var length := float(p.get("length", 0.0))
	var radius := float(p.radius)
	if length <= radius * 2.0:
		return PackedVector2Array([Vector2.ZERO])
	var aim := target - player.global_position
	var across := (aim.orthogonal() if aim.length() > 1.0 else player.facing.orthogonal()).normalized()
	var count := int(ceil(length / (radius * 1.4))) + 1
	var out := PackedVector2Array()
	for i in count:
		out.append(across * lerpf(-length * 0.5, length * 0.5, float(i) / (count - 1)))
	return out
