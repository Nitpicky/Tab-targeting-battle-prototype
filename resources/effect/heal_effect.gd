class_name HealEffect
extends EffectDef
## Heal = source.attack * power + flat.

@export var power := 1.0
@export var flat := 0.0


func apply(ctx: EffectContext) -> void:
	var r := get_recipient(ctx)
	if r == null or ctx.source == null:
		return
	r.apply_heal((ctx.source.stats.get_stat(&"attack") * power + flat) * ctx.damage_multiplier, ctx.source, ctx.ability_id)
