class_name AbilityBonus
extends Resource
## Conditional extra payoff on an ability. When ALL conditions pass:
## damage is multiplied, extra effects run, and the Special gauge charges.

@export var bonus_name: StringName = &"bonus"
@export var conditions: Array[BonusCondition] = []
@export var damage_multiplier := 1.0
@export var extra_effects: Array[EffectDef] = []
@export var special_charge := 0.0


func is_met(ctx: EffectContext) -> bool:
	for c in conditions:
		if c == null or not c.is_met(ctx):
			return false
	return true
