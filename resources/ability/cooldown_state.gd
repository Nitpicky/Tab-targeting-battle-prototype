class_name CooldownState
extends RefCounted
## Per-combatant runtime value for one ability's CooldownRule
## (remaining seconds, current charge...). Rules are shared Resources, so
## state must live here, never on the rule.

var value := 0.0
