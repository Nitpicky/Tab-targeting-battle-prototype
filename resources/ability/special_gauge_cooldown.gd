class_name SpecialGaugeCooldown
extends CooldownRule
## Ready when the owner's shared Special gauge is full; consumes it.
## Gauge fills when Arts trigger their bonuses (AbilityBonus.special_charge).
## Single level for v1 — swap this rule out for a multi-level one later.


func is_ready(_state: CooldownState, kit: Object) -> bool:
	return kit != null and kit.special_ratio() >= 1.0


func on_used(_state: CooldownState, kit: Object) -> void:
	if kit:
		kit.consume_special()


func progress(_state: CooldownState, kit: Object) -> float:
	return kit.special_ratio() if kit else 0.0
