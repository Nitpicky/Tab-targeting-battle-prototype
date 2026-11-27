class_name StatModifier
extends Resource
## One change to one stat. final = (base + flat) * (1 + percent) * multiplier

@export var stat: StringName = &"attack"
@export var flat := 0.0
@export var percent := 0.0
@export var multiplier := 1.0
