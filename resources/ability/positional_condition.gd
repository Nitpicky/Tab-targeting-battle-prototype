class_name PositionalCondition
extends BonusCondition
## Front / side / back of the target, relative to where the target faces.

enum Facing { FRONT, SIDE, BACK, SIDE_OR_BACK }

@export var required: Facing = Facing.BACK


func is_met(ctx: EffectContext) -> bool:
	if ctx.source == null or ctx.target == null or ctx.source == ctx.target:
		return false
	var side := side_of(ctx.source, ctx.target)
	if required == Facing.SIDE_OR_BACK:
		return side == Facing.SIDE or side == Facing.BACK
	return side == required


static func side_of(attacker: Combatant, defender: Combatant) -> Facing:
	var to_attacker := attacker.global_position - defender.global_position
	to_attacker.y = 0.0
	if to_attacker.length_squared() < 0.0001:
		return Facing.FRONT
	var dot := defender.forward().dot(to_attacker.normalized())
	if dot >= 0.7071:
		return Facing.FRONT
	if dot <= -0.7071:
		return Facing.BACK
	return Facing.SIDE
