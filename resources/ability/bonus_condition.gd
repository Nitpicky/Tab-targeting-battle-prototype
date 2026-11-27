class_name BonusCondition
extends Resource
## Base condition for AbilityBonus. Subclass to add new bonus triggers
## (they automatically feed the Special gauge through AbilityBonus).


func is_met(_ctx: EffectContext) -> bool:
	return false
