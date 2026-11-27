class_name RoleDef
extends Resource
## Role passives (Tank, Attacker, Healer...). Everything optional.

@export var id: StringName = &"role"
@export var display_name := "Role"
@export var color := Color.WHITE
## Applied permanently while the role is active (e.g. enmity_gen_mult +150%).
@export var stat_modifiers: Array[StatModifier] = []
## Constant enmity added to every enemy already fighting you.
@export var passive_enmity_per_second := 0.0
## Optional aura around the holder applying a status to allies inside.
@export var aura_shape: ShapeDef
@export var aura_status: StatusDef
@export var aura_interval := 0.5
