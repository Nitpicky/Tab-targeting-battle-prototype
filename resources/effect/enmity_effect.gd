class_name EnmityEffect
extends EffectDef
## Flat enmity (threat) on the recipient enemy, scaled by source enmity_gen_mult.

@export var amount := 1000.0


func apply(ctx: EffectContext) -> void:
	var r := get_recipient(ctx)
	if r == null or ctx.source == null:
		return
	EventBus.enmity_generated.emit(ctx.source.entity_id, r.entity_id, amount * ctx.source.stats.get_stat(&"enmity_gen_mult"))
