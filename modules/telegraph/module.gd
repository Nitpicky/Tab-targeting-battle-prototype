extends GameModule
## Telegraph module: draws FFXIV-style ground AoE warnings from EventBus events.
## Visual only — hit detection is done by the combat module with the same ShapeDef.

const FILL_COLOR := Color(1.0, 0.45, 0.1, 0.45)
const BASE_COLOR := Color(1.0, 0.35, 0.05, 0.22)

var _active: Dictionary = {}  # "caster:ability" -> TelegraphDecal


func _install() -> void:
	EventBus.telegraph_started.connect(_on_started)
	EventBus.telegraph_resolved.connect(_on_resolved)


func active_count() -> int:
	return _active.size()


func _on_started(caster_id: int, ability_id: StringName, shape: Dictionary, origin: Vector3, forward: Vector3, duration: float) -> void:
	if Entities.world_root == null:
		return
	var key := "%d:%s" % [caster_id, ability_id]
	_remove(key)
	var decal := TelegraphDecal.new()
	decal.setup(ShapeDef.from_dict(shape), duration, BASE_COLOR, FILL_COLOR)
	Entities.world_root.add_child(decal)
	decal.global_position = Vector3(origin.x, 0.0, origin.z)
	if Vector2(forward.x, forward.z).length_squared() > 0.0001:
		decal.global_basis = Basis.looking_at(Vector3(forward.x, 0.0, forward.z), Vector3.UP)
	_active[key] = decal


func _on_resolved(caster_id: int, ability_id: StringName) -> void:
	var key := "%d:%s" % [caster_id, ability_id]
	var decal: TelegraphDecal = _active.get(key)
	_active.erase(key)
	if is_instance_valid(decal):
		decal.finish()


func _remove(key: String) -> void:
	var decal: TelegraphDecal = _active.get(key)
	_active.erase(key)
	if is_instance_valid(decal):
		decal.queue_free()
