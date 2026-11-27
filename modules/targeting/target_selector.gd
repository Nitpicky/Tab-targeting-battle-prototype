class_name TargetSelector
extends Node
## Local-player target selection: Tab / Shift+Tab (R / L on pad) cycle
## hostiles by distance, left click picks, Esc (ZR) clears.
## Predicts the target locally and sends a set_target intent.

const MAX_RANGE := 40.0

var combatant: Combatant
var _marker: MeshInstance3D


func _ready() -> void:
	combatant = get_parent() as Combatant
	var ring := ShapeDef.new()
	ring.kind = ShapeDef.Kind.DONUT
	ring.inner_radius = 0.9
	ring.radius = 1.0
	_marker = MeshInstance3D.new()
	_marker.mesh = ShapeMesh.build(ring, 0.04)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.85, 0.2)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_marker.material_override = mat
	_marker.top_level = true
	_marker.visible = false
	combatant.add_child.call_deferred(_marker)


func _exit_tree() -> void:
	if is_instance_valid(_marker):
		_marker.queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if not InputMap.has_action(&"target_next"):
		return
	if event.is_action_pressed(&"target_prev", false, true):
		cycle(-1)
	elif event.is_action_pressed(&"target_next", false, true):
		cycle(1)
	elif event.is_action_pressed(&"target_clear"):
		select(-1)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_pick(event.position)


func _process(_delta: float) -> void:
	if not _marker.is_inside_tree():
		return
	var t := Entities.get_entity(combatant.target_id)
	_marker.visible = t != null and not t.is_dead
	if _marker.visible:
		_marker.global_position = t.global_position
		var s := t.body_radius() + 0.35
		_marker.scale = Vector3(s, 1.0, s)


func candidates() -> Array[Combatant]:
	var out: Array[Combatant] = []
	for e in Entities.hostiles_of(combatant):
		if combatant.global_position.distance_to(e.global_position) <= MAX_RANGE:
			out.append(e)
	var origin := combatant.global_position
	out.sort_custom(func(a: Combatant, b: Combatant) -> bool:
		return origin.distance_squared_to(a.global_position) < origin.distance_squared_to(b.global_position))
	return out


func cycle(direction: int) -> Combatant:
	var list := candidates()
	if list.is_empty():
		return null
	var idx := -1
	for i in list.size():
		if list[i].entity_id == combatant.target_id:
			idx = i
	var next := (0 if direction > 0 else list.size() - 1) if idx == -1 else posmod(idx + direction, list.size())
	select(list[next].entity_id)
	return list[next]


func select(id: int) -> void:
	combatant.target_id = id
	Intents.submit({"type": &"set_target", "target": id})


func _pick(screen_pos: Vector2) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var from := cam.project_ray_origin(screen_pos)
	var query := PhysicsRayQueryParameters3D.create(from, from + cam.project_ray_normal(screen_pos) * 200.0, 2)
	query.exclude = [combatant.get_rid()]
	var hit := combatant.get_world_3d().direct_space_state.intersect_ray(query)
	if hit and hit.collider is Combatant:
		select((hit.collider as Combatant).entity_id)
