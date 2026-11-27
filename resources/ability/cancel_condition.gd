class_name CancelCondition
extends BonusCondition
## The ability was used as a cancel (from an auto-attack, from an Art, or either).

enum From { AUTO, ART, ANY }

@export var from: From = From.ANY


func is_met(ctx: EffectContext) -> bool:
	var c := int(ctx.flags.get("cancel", CombatTypes.CancelType.NONE))
	match from:
		From.AUTO:
			return c == CombatTypes.CancelType.AUTO
		From.ART:
			return c == CombatTypes.CancelType.ART
		_:
			return c != CombatTypes.CancelType.NONE
