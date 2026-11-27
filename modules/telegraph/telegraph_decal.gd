class_name TelegraphDecal
extends Node3D
## One ground telegraph: faint full shape + a fill that grows until the hit.

const FLASH_TIME := 0.2

var shape: ShapeDef
var duration := 1.0
var _elapsed := 0.0
var _fill: MeshInstance3D
var _finishing := false


func setup(p_shape: ShapeDef, p_duration: float, base_color: Color, fill_color: Color) -> void:
	shape = p_shape
	duration = maxf(p_duration, 0.01)
	add_child(_make_mesh(base_color, 0.02))
	_fill = _make_mesh(fill_color, 0.03)
	add_child(_fill)
	_set_fill(0.0)


func finish() -> void:
	if _finishing:
		return
	_finishing = true
	_set_fill(1.0)
	(_fill.material_override as StandardMaterial3D).albedo_color.a = 0.85
	get_tree().create_timer(FLASH_TIME).timeout.connect(queue_free)


func _process(delta: float) -> void:
	if _finishing:
		return
	_elapsed += delta
	_set_fill(_elapsed / duration)
	if _elapsed > duration + 2.0:
		queue_free()  # safety net if the resolve event never arrives


func _set_fill(t: float) -> void:
	t = clampf(t, 0.02, 1.0)
	match shape.kind:
		ShapeDef.Kind.LINE:
			_fill.scale = Vector3(1.0, 1.0, t)
		ShapeDef.Kind.DONUT:
			(_fill.material_override as StandardMaterial3D).albedo_color.a = 0.1 + 0.4 * t
		_:
			_fill.scale = Vector3(t, 1.0, t)


func _make_mesh(color: Color, y: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = ShapeMesh.build(shape, y)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = color
	m.material_override = mat
	return m
