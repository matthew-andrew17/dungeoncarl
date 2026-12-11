class_name Combat
## The single place where hits are resolved (future host-authoritative boundary for online co-op).


static func apply_hit(hitbox: Hitbox, hurtbox: Hurtbox) -> DamageResult:
	var health := hurtbox.health
	if health == null or not health.is_alive() or health.is_invulnerable():
		return null
	var spec := hitbox.spec
	var armor := hurtbox.stats.get_value(StatBlock.ARMOR) if hurtbox.stats else 0.0
	var target := hurtbox.get_parent()
	var ambush: bool = target.has_method("is_aware") and not target.is_aware()
	var result := Damage.resolve(spec, armor, Rng.stream(&"combat").randf(), ambush, creature_type_of(target),
		resistance_of(hurtbox.stats, spec.damage_type))
	# EnemyBase.is_aware() is false for AMBUSH_GRACE after the "!", so the waking blow and the
	# follow-ups inside the window all read as ambushes.
	result.unaware = ambush
	var direction := hurtbox.global_position - hitbox.knockback_origin()
	if direction.length_squared() < 0.01:
		direction = Vector2.RIGHT
	result.knockback = direction.normalized() * spec.knockback
	result.position = hurtbox.global_position
	if not health.apply_damage(result):
		return null

	if target.has_method("apply_knockback"):
		target.apply_knockback(result.knockback)
	var source: Node = spec.source if is_instance_valid(spec.source) else null
	EventBus.damage_dealt.emit(target, result, source)
	if result.killed:
		EventBus.entity_died.emit(target, source)
	elif not spec.status.is_empty() and target.has_method("apply_status"):
		target.apply_status(spec.status, source)
	GameFeel.hitstop(spec.hitstop * (1.5 if result.is_crit else 1.0))
	GameFeel.shake(spec.shake)
	return result


## The creature type a hit target counts as (Damage.TYPE_CHART); empty for players and props.
static func creature_type_of(target: Node) -> StringName:
	var enemy := target as EnemyBase
	return enemy.definition.creature_type if enemy and enemy.definition else &""


## The target's resistance to a damage type (0 without stats or a resist stat for it).
static func resistance_of(stats: StatBlock, damage_type: StringName) -> float:
	var stat := Damage.resist_stat(damage_type)
	return stats.get_value(stat) if stats and stat != &"" else 0.0


## Damage over time (burning): ignores armor, crits, grace and knockback. Returns null if ignored.
static func apply_dot(target: Actor, amount: float, damage_type: StringName, source: Node) -> DamageResult:
	var health := target.health
	if health == null or not health.is_alive() or health.invulnerable or health.shielded or amount <= 0.0:
		return null
	var result := DamageResult.new()
	result.damage_type = damage_type
	# Burning undead burn faster, but DoT ticks don't count as super-effective hits (no bark or hype spam).
	var raw := amount * Damage.effectiveness(damage_type, creature_type_of(target))
	result.amount = maxi(1, roundi(Damage.resist(raw, resistance_of(target.stats, damage_type))))
	result.position = target.global_position + Vector2(0, -10)
	# DoT ticks neither wait for nor restart the target's post-hit grace.
	var grace := health.grace_period
	var left := health._grace_left
	health.grace_period = 0.0
	health._grace_left = 0.0
	var landed := health.apply_damage(result)
	health.grace_period = grace
	health._grace_left = left
	if not landed:
		return null
	var credited: Node = source if is_instance_valid(source) else null
	EventBus.damage_dealt.emit(target, result, credited)
	if result.killed:
		EventBus.entity_died.emit(target, credited)
	return result
