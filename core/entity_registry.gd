extends Node
## Registry of every live Combatant (autoload "Entities").
##
## The server allocates ids; clients receive them through replication.
## Also owns the simulation clock (sim_time) so gameplay timing never depends
## on wall-clock time (headless tests run with --fixed-fps).

signal entity_registered(entity: Combatant)
signal entity_unregistered(entity: Combatant)

## Parent node for spawned combatants and world-space visuals. Set by the scene.
var world_root: Node3D
var sim_time := 0.0
var rng := RandomNumberGenerator.new()

var _next_id := 1
var _entities: Dictionary = {}  # int -> Combatant


func _physics_process(delta: float) -> void:
	sim_time += delta


func register(entity: Combatant) -> void:
	if entity.entity_id <= 0:
		entity.entity_id = _next_id
		_next_id += 1
	else:
		_next_id = maxi(_next_id, entity.entity_id + 1)
	_entities[entity.entity_id] = entity
	entity_registered.emit(entity)


func unregister(entity: Combatant) -> void:
	if _entities.get(entity.entity_id) == entity:
		_entities.erase(entity.entity_id)
		entity_unregistered.emit(entity)


func get_entity(id: int) -> Combatant:
	var e: Variant = _entities.get(id)
	return e if is_instance_valid(e) else null


func all() -> Array[Combatant]:
	var out: Array[Combatant] = []
	for e: Variant in _entities.values():
		if is_instance_valid(e):
			out.append(e)
	return out


## The player-controlled combatant owned by peer_id (one per peer).
func owned_by(peer_id: int) -> Combatant:
	for e in all():
		if e.owner_peer == peer_id and e.def.controller == &"player":
			return e
	return null


func local_player() -> Combatant:
	return owned_by(multiplayer.get_unique_id())


func hostiles_of(entity: Combatant, alive_only := true) -> Array[Combatant]:
	var out: Array[Combatant] = []
	for e in all():
		if entity.is_hostile_to(e) and (not alive_only or not e.is_dead):
			out.append(e)
	return out


func allies_of(entity: Combatant, include_self := true, alive_only := true) -> Array[Combatant]:
	var out: Array[Combatant] = []
	for e in all():
		if e.team == entity.team and (include_self or e != entity) and (not alive_only or not e.is_dead):
			out.append(e)
	return out
