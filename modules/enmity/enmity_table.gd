class_name EnmityTable
extends Node
## Threat list for one enemy (Xenoblade/FF style aggro).
## Damage taken -> threat = amount * attacker.enmity_gen_mult.
## Heals on someone already on the list -> healer gains threat.
## EnmityEffect / role passive enmity arrive through EventBus.enmity_generated.
## Duck-typed API used by AI: top_target(), add_threat(), get_threat(), clear().

const HEAL_ENMITY_FACTOR := 0.5

var combatant: Combatant
var _threat: Dictionary = {}  # entity id -> float


func _ready() -> void:
	combatant = get_parent() as Combatant
	EventBus.damage_dealt.connect(_on_damage)
	EventBus.healed.connect(_on_healed)
	EventBus.enmity_generated.connect(_on_enmity)
	EventBus.combatant_died.connect(_on_someone_died)
	combatant.died.connect(clear)


func add_threat(id: int, amount: float) -> void:
	if amount > 0.0:
		_threat[id] = float(_threat.get(id, 0.0)) + amount


func get_threat(id: int) -> float:
	return float(_threat.get(id, 0.0))


func has_entries() -> bool:
	return not _threat.is_empty()


func sorted_ids() -> Array:
	var ids := _threat.keys()
	ids.sort_custom(func(a: int, b: int) -> bool: return _threat[a] > _threat[b])
	return ids


func top_target() -> Combatant:
	for id: int in sorted_ids():
		var e := Entities.get_entity(id)
		if e and not e.is_dead and combatant.is_hostile_to(e):
			return e
		_threat.erase(id)
	return null


func clear() -> void:
	_threat.clear()


func _on_damage(source_id: int, target_id: int, amount: int, _crit: bool, _ability: StringName) -> void:
	if target_id != combatant.entity_id:
		return
	var src := Entities.get_entity(source_id)
	if src and combatant.is_hostile_to(src):
		add_threat(source_id, amount * src.stats.get_stat(&"enmity_gen_mult"))


func _on_healed(source_id: int, target_id: int, amount: int, _ability: StringName) -> void:
	if not _threat.has(target_id):
		return
	var src := Entities.get_entity(source_id)
	if src and combatant.is_hostile_to(src):
		add_threat(source_id, amount * HEAL_ENMITY_FACTOR * src.stats.get_stat(&"enmity_gen_mult"))


func _on_enmity(source_id: int, target_id: int, amount: float) -> void:
	if target_id == combatant.entity_id or (target_id == -1 and _threat.has(source_id)):
		add_threat(source_id, amount)


func _on_someone_died(id: int) -> void:
	_threat.erase(id)
