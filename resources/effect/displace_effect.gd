class_name DisplaceEffect
extends EffectDef
## Moves the recipient (lunges, leaps, knockbacks). Collision aware.

enum Direction { TOWARD_OTHER, AWAY_FROM_OTHER, CASTER_FORWARD }

@export var direction: Direction = Direction.TOWARD_OTHER
@export var distance := 3.0


func apply(ctx: EffectContext) -> void:
	var r := get_recipient(ctx)
	if r == null or r.is_dead:
		return
	var other: Combatant = ctx.target if r == ctx.source else ctx.source
	var dir := Vector3.ZERO
	var dist := distance
	match direction:
		Direction.CASTER_FORWARD:
			dir = ctx.source.forward()
		Direction.TOWARD_OTHER, Direction.AWAY_FROM_OTHER:
			if other == null or other == r:
				return
			dir = other.global_position - r.global_position
			dir.y = 0.0
			if direction == Direction.TOWARD_OTHER:
				# Stop adjacent instead of passing through.
				dist = minf(distance, maxf(0.0, r.edge_distance_to(other) - 0.1))
			else:
				dir = -dir
	if dir.length_squared() < 0.0001 or dist <= 0.0:
		return
	r.displace(dir.normalized() * dist)
