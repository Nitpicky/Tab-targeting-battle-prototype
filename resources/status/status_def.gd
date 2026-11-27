class_name StatusDef
extends Resource
## Buff/debuff: stat modifiers plus optional periodic effects.

@export var id: StringName = &"status"
@export var display_name := "Status"
@export var is_debuff := false
@export var color := Color.WHITE
## <= 0 means permanent until removed.
@export var duration := 5.0
@export var max_stacks := 1
@export var modifiers: Array[StatModifier] = []
@export var tick_interval := 1.0
@export var tick_effects: Array[EffectDef] = []
