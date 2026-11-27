class_name AnimStyles
extends RefCounted
# PROTOTYPE: procedural animation styles for primitive puppets. Throwaway —
# delete modules/animation to go back to static capsules.
#
# A swing has 3 key poses: WINDUP (reached at the end of cast_time), STRIKE
# (snapped to right after the hit) and REST (eased back over recovery).
# Gameplay timing is authoritative; poses are stretched to fit it.
#
# Pose keys (all optional, default 0):
#   lean   torso pitch (rad, + = forward)      twist  torso yaw (rad)
#   arm    weapon pivot Euler (rad)            squash body scale-y offset
#   lift   body y offset (m)                   reach  weapon pivot z offset (m, - = forward)

enum Style { SLASH, BACKHAND, OVERHEAD, THRUST, SPIN, SHOOT, CAST, SLAM, BUFF, CLAW }

## arm.x: 0 = weapon pointing forward, + raised, - lowered. arm.y: + swings to the left.
const REST := {"arm": Vector3(-1.0, 0.25, 0.0)}
const READY := {"arm": Vector3(-0.2, 0.35, 0.0), "lean": 0.12, "squash": -0.04}

const POSES := {
	Style.SLASH: {
		"windup": {"twist": 0.7, "arm": Vector3(0.2, 1.5, 0.4), "lean": -0.05},
		"strike": {"twist": -0.6, "arm": Vector3(-0.3, -1.3, -0.3), "lean": 0.2},
	},
	Style.BACKHAND: {
		"windup": {"twist": -0.6, "arm": Vector3(0.2, -1.4, -0.3), "lean": -0.05},
		"strike": {"twist": 0.6, "arm": Vector3(-0.3, 1.4, 0.4), "lean": 0.2},
	},
	Style.OVERHEAD: {
		"windup": {"arm": Vector3(2.0, 0.0, 0.0), "lean": -0.25, "squash": 0.08, "lift": 0.1},
		"strike": {"arm": Vector3(-0.9, 0.0, 0.0), "lean": 0.45, "squash": -0.12},
	},
	Style.THRUST: {
		"windup": {"arm": Vector3(0.05, 0.0, 0.0), "reach": 0.35, "lean": -0.15, "twist": 0.3},
		"strike": {"arm": Vector3(0.0, 0.0, 0.0), "reach": -0.7, "lean": 0.35, "twist": -0.2},
	},
	Style.SPIN: {
		"windup": {"twist": 1.2, "arm": Vector3(-0.1, 1.3, 0.0), "squash": -0.1},
		"strike": {"twist": -TAU + 1.2, "arm": Vector3(-0.1, 1.3, 0.0), "squash": -0.05},
	},
	Style.SHOOT: {
		"windup": {"arm": Vector3(0.05, 0.0, 0.0), "reach": 0.3, "twist": 0.35},
		"strike": {"arm": Vector3(0.1, 0.0, 0.0), "reach": 0.0, "lean": -0.1, "twist": 0.3},
	},
	Style.CAST: {
		"windup": {"arm": Vector3(2.4, 0.0, 0.0), "lean": -0.15, "lift": 0.15, "squash": 0.06},
		"strike": {"arm": Vector3(-0.3, 0.0, 0.0), "lean": 0.3},
	},
	Style.SLAM: {
		"windup": {"arm": Vector3(2.6, 0.0, 0.0), "lean": -0.35, "lift": 0.35, "squash": 0.12},
		"strike": {"arm": Vector3(-1.1, 0.0, 0.0), "lean": 0.55, "lift": -0.05, "squash": -0.25},
	},
	Style.BUFF: {
		"windup": {"arm": Vector3(2.8, 0.0, 0.0), "squash": -0.12},
		"strike": {"arm": Vector3(2.9, 0.0, 0.0), "lift": 0.3, "squash": 0.15},
	},
	Style.CLAW: {
		"windup": {"twist": -0.5, "arm": Vector3(0.8, -0.8, 0.0), "lean": -0.1},
		"strike": {"twist": 0.5, "arm": Vector3(-0.6, 0.9, 0.0), "lean": 0.35},
	},
}

## Explicit overrides by ability id; everything else is guessed by style_for().
const OVERRIDES := {
	&"sword_auto_2": Style.BACKHAND, &"sword_auto_3": Style.OVERHEAD,
	&"rising_slash": Style.OVERHEAD, &"backstab_flurry": Style.THRUST,
	&"shield_bash": Style.THRUST, &"lunge": Style.THRUST, &"provoke": Style.BUFF,
	&"golem_auto_2": Style.OVERHEAD, &"shockwave": Style.SLAM, &"ground_slam": Style.SLAM,
	&"cleave": Style.SLASH, &"charge_line": Style.THRUST, &"spit": Style.CAST,
	&"scrap_auto_1": Style.CLAW, &"scrap_auto_2": Style.CLAW, &"scrap_auto_3": Style.OVERHEAD,
}


static func style_for(ability: AbilityDef) -> Style:
	if ability == null:
		return Style.SLASH
	if OVERRIDES.has(ability.id):
		return OVERRIDES[ability.id]
	if ability.targeting == AbilityDef.Targeting.SELF:
		return Style.BUFF
	if ability.area and ability.area_origin == AbilityDef.AreaOrigin.SELF and ability.area.kind == ShapeDef.Kind.CIRCLE:
		return Style.SPIN
	if ability.max_range > 6.0:
		return Style.SHOOT
	if ability.telegraphed:
		return Style.CAST
	return Style.SLASH


static func pose(style: Style, key: String) -> Dictionary:
	return POSES.get(style, POSES[Style.SLASH]).get(key, {})
