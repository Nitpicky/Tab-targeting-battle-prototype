class_name CombatantDef
extends Resource
## Everything needed to spawn a Combatant. Modules read the fields they care
## about (controller, weapons, uses_enmity_table...) and ignore the rest.

@export var id: StringName = &"combatant"
@export var display_name := "Combatant"
@export_enum("Players", "Enemies") var team: int = 0
## &"player", &"enemy_ai", &"ally_ai" or &"none".
@export var controller: StringName = &"none"
@export var stats: StatBlock
## Up to two weapon kits; the first is active at spawn.
@export var weapons: Array[WeaponKitDef] = []
@export var class_kit: ClassKitDef
## Extra abilities for AI users (enemy AoEs, etc.).
@export var ai_rotation: AbilityRotationDef
@export var uses_enmity_table := false
@export var aggro_radius := 12.0
## < 0 = never respawn.
@export var respawn_delay := 5.0

@export_group("Body")
@export var body_color := Color(0.35, 0.55, 1.0)
@export var body_radius := 0.45
@export var body_height := 1.8
