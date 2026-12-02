class_name ResourcePool
extends RefCounted
## A spendable pool that refills over time (mana now; stamina or rage later). Pure; unit tested.

var maximum: float = 0.0
var current: float = 0.0
## Per second.
var regen: float = 0.0


func _init(p_max: float = 0.0, p_regen: float = 0.0) -> void:
	maximum = maxf(0.0, p_max)
	current = maximum
	regen = p_regen


## Changes the cap and keeps the same fill fraction (a level-up shouldn't empty you).
func set_max(value: float) -> void:
	var ratio := ratio()
	maximum = maxf(0.0, value)
	current = maximum * ratio


func ratio() -> float:
	return 1.0 if maximum <= 0.0 else clampf(current / maximum, 0.0, 1.0)


func can_spend(amount: float) -> bool:
	return amount <= 0.0 or current + 0.0001 >= amount


func spend(amount: float) -> bool:
	if not can_spend(amount):
		return false
	current = maxf(0.0, current - maxf(0.0, amount))
	return true


func restore(amount: float) -> void:
	current = clampf(current + amount, 0.0, maximum)


func fill() -> void:
	current = maximum


func tick(delta: float) -> void:
	restore(regen * delta)
