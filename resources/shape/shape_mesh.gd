class_name ShapeMesh
extends RefCounted
## Builds a flat ArrayMesh (XZ plane, forward -Z) for a ShapeDef.

const SEGMENTS := 48


static func build(shape: ShapeDef, y := 0.03) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	match shape.kind:
		ShapeDef.Kind.CIRCLE:
			_sector(st, shape.radius, TAU, y)
		ShapeDef.Kind.CONE:
			_sector(st, shape.radius, deg_to_rad(shape.angle_deg), y)
		ShapeDef.Kind.DONUT:
			_ring(st, shape.inner_radius, shape.radius, y)
		ShapeDef.Kind.LINE:
			var hw := shape.width * 0.5
			var l := shape.length
			_quad(st, Vector3(-hw, y, 0.0), Vector3(hw, y, 0.0), Vector3(hw, y, -l), Vector3(-hw, y, -l))
	return st.commit()


static func _dir(angle: float) -> Vector3:
	# angle 0 == forward (-Z)
	return Vector3(sin(angle), 0.0, -cos(angle))


static func _sector(st: SurfaceTool, r: float, angle: float, y: float) -> void:
	var steps := maxi(3, ceili(SEGMENTS * angle / TAU))
	var start := -angle * 0.5
	for i in steps:
		var a0 := start + angle * i / steps
		var a1 := start + angle * (i + 1) / steps
		st.add_vertex(Vector3(0.0, y, 0.0))
		st.add_vertex(_dir(a1) * r + Vector3(0.0, y, 0.0))
		st.add_vertex(_dir(a0) * r + Vector3(0.0, y, 0.0))


static func _ring(st: SurfaceTool, inner: float, outer: float, y: float) -> void:
	var up := Vector3(0.0, y, 0.0)
	for i in SEGMENTS:
		var a0 := TAU * i / SEGMENTS
		var a1 := TAU * (i + 1) / SEGMENTS
		_quad(st, _dir(a0) * inner + up, _dir(a1) * inner + up, _dir(a1) * outer + up, _dir(a0) * outer + up)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for v in [a, c, b, a, d, c]:
		st.add_vertex(v)
