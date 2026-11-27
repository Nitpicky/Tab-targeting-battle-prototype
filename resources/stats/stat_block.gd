class_name StatBlock
extends Resource
## Base stats. Add a field here and it is instantly usable by StatModifier
## (stat names are the property names).

@export var max_hp := 3000.0
@export var attack := 100.0
@export var defense := 50.0
@export_range(0.0, 1.0) var crit_rate := 0.1
@export var crit_damage := 1.5
@export var move_speed := 6.0
@export var damage_dealt_mult := 1.0
@export var damage_taken_mult := 1.0
@export var enmity_gen_mult := 1.0


func get_base(stat: StringName) -> float:
	var v: Variant = get(stat)
	return float(v) if v != null else 0.0
