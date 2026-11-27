class_name TargetStatusCondition
extends BonusCondition
## Target currently has a status (e.g. hit a Crippled enemy).

@export var status_id: StringName = &""


func is_met(ctx: EffectContext) -> bool:
	return ctx.target != null and ctx.target.statuses.has(status_id)
