class_name EffectDef
extends Resource
## Base class for anything an ability or status does. Subclass and override apply().
## Effects run on the server only.

enum Recipient { TARGET, SELF }

@export var recipient: Recipient = Recipient.TARGET


func apply(_ctx: EffectContext) -> void:
	pass


func get_recipient(ctx: EffectContext) -> Combatant:
	return ctx.source if recipient == Recipient.SELF else ctx.target
