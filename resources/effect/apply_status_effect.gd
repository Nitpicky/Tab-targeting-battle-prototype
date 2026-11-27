class_name ApplyStatusEffect
extends EffectDef

@export var status: StatusDef
## <= 0 uses the status duration.
@export var duration_override := -1.0


func apply(ctx: EffectContext) -> void:
	var r := get_recipient(ctx)
	if r == null or r.is_dead or status == null:
		return
	r.statuses.apply(status, ctx.source.entity_id if ctx.source else -1, duration_override)
