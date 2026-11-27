class_name AbilityDef
extends Resource
## One generic action: auto-attack step, Art, Special, enemy attack or telegraphed AoE.
##
## Timeline: [cast_time: rooted, telegraph shown] -> effects apply (hit)
##           -> [recovery: rooted for Arts]; cancel window opens at the hit.

enum Targeting { ENEMY, ALLY, SELF, NONE }
## TARGET: area centered on the target at hit time. SELF: on the caster.
## TARGET_GROUND: on the target's position snapshotted at cast start (dodgeable).
enum AreaOrigin { TARGET, SELF, TARGET_GROUND }

@export var id: StringName = &"ability"
@export var display_name := "Ability"
@export_multiline var description := ""
@export var color := Color.WHITE

@export_group("Targeting")
@export var targeting: Targeting = Targeting.ENEMY
## Edge-to-edge range in meters.
@export var max_range := 3.0
## Null = single target.
@export var area: ShapeDef
@export var area_origin: AreaOrigin = AreaOrigin.TARGET
@export var area_affects_allies := false
## Show a ground telegraph during the cast (enemy AoEs). Origin is frozen at cast start.
@export var telegraphed := false

@export_group("Timing")
@export var cast_time := 0.3
@export var recovery := 0.5
@export var cancel_window := 0.4
@export var on_gcd := true
@export var cooldown: CooldownRule

@export_group("Payload")
@export var effects: Array[EffectDef] = []
@export var bonuses: Array[AbilityBonus] = []


func total_duration() -> float:
	return cast_time + recovery
