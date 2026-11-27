class_name EffectContext
extends RefCounted
## Everything an EffectDef needs to apply itself.

var source: Combatant
var target: Combatant
var ability: AbilityDef
var ability_id: StringName = &""
## Combined cancel x bonus multiplier for damage/heal effects.
var damage_multiplier := 1.0
var allow_crit := true
## Free-form facts about the hit: "cancel" (CombatTypes.CancelType), "auto" (bool)...
var flags: Dictionary = {}
