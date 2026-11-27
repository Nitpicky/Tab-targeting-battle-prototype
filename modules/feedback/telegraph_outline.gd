class_name TelegraphOutline
extends Node
# PROTOTYPE: crisp bright edge around every telegraph (works alongside or
# without the telegraph module) and a white flash on resolve.

const EDGE := 0.12
const SEGMENTS := 48
const COLOR := Color(1.0, 0.75, 0.2, 0.95)

var settings: FeedbackSettings
var _active: Dictionary = {}


func _ready() -> void:
	EventBus.telegraph_started.connect(_on_started)
	EventBus.telegraph_resolved.connect(_on_resolved)


func _on_started(caster_id: int, ability_id: StringName, shape_data: Dictionary, origin: Vector3, forward: Vector3, duration: float) -> void:
	if Entities.world_root == null:
		return
	var key := "%d:%s" % [caster_id, ability_id]
	_drop(key)
	var shape := ShapeDef.from_dict(shape_data)
	var m := MeshInstance3D.new()
	m.mesh = _outline_mesh(shape)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = COLOR
	m.material_override = mat
	Entities.world_root.add_child(m)
	m.global_position = Vector3(origin.x, 0.0, origin.z)
	if Vector2(forward.x, forward.z).length_squared() > 0.0001:
		m.global_basis = Basis.looking_at(Vector3(forward.x, 0.0, forward.z), Vector3.UP)
	_active[key] = m
	# Edge pulses faster as the hit approaches.
	var tw := m.create_tween().set_loops(maxi(1, int(duration / 0.25)))
	tw.tween_property(mat, "albedo_color:a", 0.45, 0.125)
	tw.tween_property(mat, "albedo_color:a", 0.95, 0.125)
	get_tree().create_timer(duration + 2.0).timeout.connect(func() -> void: _drop(key))


func _on_resolved(caster_id: int, ability_id: StringName) -> void:
	var key := "%d:%s" % [caster_id, ability_id]
	var m: Variant = _active.get(key)
	_active.erase(key)
	if not is_instance_valid(m):
		return
	var mat := (m as MeshInstance3D).material_override as StandardMaterial3D
	if settings == null or settings.flashes:
		mat.albedo_color = Color(1, 1, 1, 1)
	var tw := (m as MeshInstance3D).create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.3)
	tw.tween_callback(m.queue_free)


func _drop(key: String) -> void:
	var m: Variant = _active.get(key)
	_active.erase(key)
	if is_instance_valid(m):
		m.queue_free()


func _outline_mesh(shape: ShapeDef) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match shape.kind:
		ShapeDef.Kind.CIRCLE:
			_loop(st, _arc(shape.radius, -PI, PI), true)
		ShapeDef.Kind.DONUT:
			_loop(st, _arc(shape.radius, -PI, PI), true)
			_loop(st, _arc(shape.inner_radius, -PI, PI), true)
		ShapeDef.Kind.CONE:
			var half := deg_to_rad(shape.angle_deg) * 0.5
			var pts := [Vector3.ZERO]
			pts.append_array(_arc(shape.radius, -half, half))
			_loop(st, pts, true)
		ShapeDef.Kind.LINE:
			var hw := shape.width * 0.5
			_loop(st, [Vector3(-hw, 0, 0), Vector3(hw, 0, 0), Vector3(hw, 0, -shape.length), Vector3(-hw, 0, -shape.length)], true)
	return st.commit()


func _arc(r: float, a0: float, a1: float) -> Array:
	var pts := []
	for i in SEGMENTS + 1:
		var a := lerpf(a0, a1, float(i) / SEGMENTS)
		pts.append(Vector3(sin(a), 0.0, -cos(a)) * r)
	return pts


func _loop(st: SurfaceTool, pts: Array, closed: bool) -> void:
	var n := pts.size()
	for i in (n if closed else n - 1):
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[(i + 1) % n]
		var dir := (b - a)
		if dir.length_squared() < 0.000001:
			continue
		var side := dir.normalized().cross(Vector3.UP) * EDGE * 0.5
		var y := Vector3(0, 0.045, 0)
		for v in [a - side + y, b - side + y, b + side + y, a - side + y, b + side + y, a + side + y]:
			st.add_vertex(v)
