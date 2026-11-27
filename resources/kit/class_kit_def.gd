class_name ClassKitDef
extends Resource
## The class kit: 3 class Arts (D-pad Up/Right/Down, keys 4/5/6) + role.
## Stays the same when swapping weapons.

@export var id: StringName = &"class"
@export var display_name := "Class"
@export var arts: Array[AbilityDef] = []
@export var role: RoleDef
