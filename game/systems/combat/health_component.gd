class_name HealthComponent
extends Node
## Health, death and invulnerability (dodge i-frames + post-hit grace).

signal damaged(result: DamageResult)
signal healed(amount: int)
signal died
signal changed(current: int, maximum: int)

var max_health: int = 100
var current: int = 100
## Invulnerability after taking a hit (prevents multi-hit shredding; no stun-lock).
var grace_period: float = 0.0
## Set by the owner, e.g. during dodge i-frames.
var invulnerable: bool = false
## Set while standing in a safe zone (Green Room): no damage, no hit flash.
var shielded: bool = false
## A contestant's health (Dev tools god mode makes these ignore damage).
var player: bool = false
var _grace_left: float = 0.0


func set_max(value: int, refill: bool = false) -> void:
	max_health = maxi(1, value)
	current = max_health if refill else mini(current, max_health)
	changed.emit(current, max_health)


## Sets current health directly (run state restore); 0 kills silently, without a death event.
func set_current(value: int) -> void:
	current = clampi(value, 0, max_health)
	changed.emit(current, max_health)


func is_alive() -> bool:
	return current > 0


func is_invulnerable() -> bool:
	return invulnerable or shielded or _grace_left > 0.0 or (player and DevTools.god_mode)


func grant_grace(seconds: float) -> void:
	_grace_left = maxf(_grace_left, seconds)


## Returns false if the hit was ignored (dead or invulnerable).
func apply_damage(result: DamageResult) -> bool:
	if not is_alive() or is_invulnerable():
		return false
	if player and result.amount > 0:
		result.amount = maxi(1, roundi(result.amount * Settings.damage_taken_scale()))
	current = maxi(0, current - result.amount)
	result.killed = current == 0
	_grace_left = grace_period
	damaged.emit(result)
	changed.emit(current, max_health)
	if result.killed:
		died.emit()
	return true


func heal(amount: int) -> void:
	if not is_alive() or amount <= 0:
		return
	var before := current
	current = mini(max_health, current + amount)
	if current != before:
		healed.emit(current - before)
		changed.emit(current, max_health)


func revive() -> void:
	current = max_health
	_grace_left = 0.0
	invulnerable = false
	changed.emit(current, max_health)


func _physics_process(delta: float) -> void:
	if _grace_left > 0.0:
		_grace_left -= delta
