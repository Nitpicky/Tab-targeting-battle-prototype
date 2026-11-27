class_name AbilityRotationDef
extends Resource
## Ordered list of abilities for AI users (first ready entry wins).
## Each ability's own cooldown rule paces it.

@export var entries: Array[RotationEntry] = []
