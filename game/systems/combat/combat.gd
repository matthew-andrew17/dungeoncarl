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
	var result := Damage.resolve(spec, armor, Rng.stream(&"combat").randf(), ambush)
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
	GameFeel.hitstop(spec.hitstop * (1.5 if result.is_crit else 1.0))
	GameFeel.shake(spec.shake)
	return result
