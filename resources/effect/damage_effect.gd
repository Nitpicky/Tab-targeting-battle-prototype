class_name DamageEffect
extends EffectDef
## Damage = source.attack * power * multipliers, mitigated by target defense.

@export var power := 1.0


func apply(ctx: EffectContext) -> void:
	var r := get_recipient(ctx)
	var src := ctx.source
	if r == null or src == null or r.is_dead:
		return
	var raw := src.stats.get_stat(&"attack") * power * ctx.damage_multiplier * src.stats.get_stat(&"damage_dealt_mult")
	var crit := ctx.allow_crit and Entities.rng.randf() < src.stats.get_stat(&"crit_rate")
	if crit:
		raw *= src.stats.get_stat(&"crit_damage")
	r.apply_damage(raw, src, ctx.ability_id, crit)
