class_name StatusContainer
extends RefCounted
## Active StatusDef instances on one Combatant (server authoritative).

var _owner: Combatant
var _active: Dictionary = {}  # StringName id -> {def, remaining, stacks, source, tick}


func _init(owner: Combatant) -> void:
	_owner = owner


func apply(status: StatusDef, source_id: int, duration_override := -1.0) -> void:
	if status == null:
		return
	var duration := duration_override if duration_override > 0.0 else status.duration
	var remaining := duration if duration > 0.0 else INF
	var is_new := not _active.has(status.id)
	if is_new:
		_active[status.id] = {"def": status, "remaining": remaining, "stacks": 1, "source": source_id, "tick": 0.0}
	else:
		var e: Dictionary = _active[status.id]
		e.remaining = maxf(e.remaining, remaining)
		e.stacks = mini(e.stacks + 1, maxi(status.max_stacks, 1))
		e.source = source_id
	_refresh_mods(status.id)
	if is_new:
		EventBus.status_applied.emit(_owner.entity_id, status.id)


func remove(id: StringName) -> void:
	if _active.erase(id):
		_owner.stats.clear_modifiers(_key(id))


func has(id: StringName) -> bool:
	return _active.has(id)


func ids() -> Array:
	return _active.keys()


func remaining(id: StringName) -> float:
	return _active[id].remaining if _active.has(id) else 0.0


func clear() -> void:
	for id: StringName in _active.keys():
		remove(id)


func tick(delta: float) -> void:
	for id: StringName in _active.keys():
		if not _active.has(id):
			continue
		var e: Dictionary = _active[id]
		var def: StatusDef = e.def
		if not def.tick_effects.is_empty() and def.tick_interval > 0.0:
			e.tick += delta
			while e.tick >= def.tick_interval:
				e.tick -= def.tick_interval
				_run_tick(e)
		e.remaining -= delta
		if e.remaining <= 0.0:
			remove(id)


func _run_tick(e: Dictionary) -> void:
	var def: StatusDef = e.def
	var ctx := EffectContext.new()
	ctx.source = Entities.get_entity(e.source)
	if ctx.source == null:
		ctx.source = _owner
	ctx.target = _owner
	ctx.ability_id = def.id
	ctx.allow_crit = false
	for effect: EffectDef in def.tick_effects:
		if effect:
			effect.apply(ctx)


func _refresh_mods(id: StringName) -> void:
	var e: Dictionary = _active[id]
	var def: StatusDef = e.def
	var mods: Array = []
	for i in e.stacks:
		mods.append_array(def.modifiers)
	_owner.stats.set_modifiers(_key(id), mods)


func _key(id: StringName) -> StringName:
	return StringName("status:%s" % id)
