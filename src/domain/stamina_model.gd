class_name StaminaModel
extends RefCounted
## Daily physical stamina tracker (0..100) consumed by farming, foraging, and slow sprinting.

var max_stamina: float = 100.0
var current: float = 100.0


func configure(cfg: Dictionary) -> void:
	max_stamina = maxf(20.0, float(cfg.get("max", 100.0)))
	current = clampf(current, 0.0, max_stamina)


func can_afford(amount: float) -> bool:
	return current >= maxf(0.0, amount) - 0.01


func consume(amount: float) -> bool:
	var cost := maxf(0.0, amount)
	if not can_afford(cost):
		return false
	current = clampf(current - cost, 0.0, max_stamina)
	return true


func drain(rate_per_sec: float, delta: float) -> bool:
	if delta <= 0.0 or rate_per_sec <= 0.0:
		return current > 0.01
	current = maxf(0.0, current - rate_per_sec * delta)
	return current > 0.01


func restore(amount: float) -> void:
	current = clampf(current + maxf(0.0, amount), 0.0, max_stamina)


func reset_morning(penalty: float = 0.0) -> void:
	current = clampf(max_stamina - maxf(0.0, penalty), 20.0, max_stamina)


func get_ratio() -> float:
	return clampf(current / maxf(1.0, max_stamina), 0.0, 1.0)


func to_dict() -> Dictionary:
	return {
		"max_stamina": max_stamina,
		"current": snappedf(current, 0.01),
	}


func from_dict(data: Dictionary) -> void:
	max_stamina = maxf(20.0, float(data.get("max_stamina", 100.0)))
	current = clampf(float(data.get("current", max_stamina)), 0.0, max_stamina)
