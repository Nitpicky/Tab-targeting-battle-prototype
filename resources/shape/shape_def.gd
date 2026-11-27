class_name ShapeDef
extends Resource
## Generic flat area on the ground plane. Used by Art AoEs, enemy telegraphs,
## role auras and target markers. Local forward is -Z.

enum Kind { CIRCLE, CONE, LINE, DONUT }

@export var kind: Kind = Kind.CIRCLE
## Circle/cone/donut outer radius.
@export var radius := 5.0
## Donut safe-zone radius.
@export var inner_radius := 0.0
## Cone full opening angle.
@export_range(1.0, 360.0) var angle_deg := 90.0
## Line length (from origin along forward).
@export var length := 10.0
## Line full width.
@export var width := 2.0


## point_radius lets a body count as hit when its edge touches the area.
func contains(origin: Vector3, forward: Vector3, point: Vector3, point_radius := 0.0) -> bool:
	var d := Vector2(point.x - origin.x, point.z - origin.z)
	var f := Vector2(forward.x, forward.z)
	f = f.normalized() if f.length_squared() > 0.0001 else Vector2(0.0, -1.0)
	var dist := d.length()
	match kind:
		Kind.CIRCLE:
			return dist <= radius + point_radius
		Kind.DONUT:
			return dist <= radius + point_radius and dist >= inner_radius - point_radius
		Kind.CONE:
			if dist > radius + point_radius:
				return false
			if dist <= point_radius:
				return true
			# Widen the half-angle by the body's angular size.
			var half := deg_to_rad(angle_deg) * 0.5 + asin(clampf(point_radius / dist, 0.0, 1.0))
			return absf(f.angle_to(d)) <= half
		Kind.LINE:
			var along := d.dot(f)
			var lateral := absf(f.cross(d))
			return along >= -point_radius and along <= length + point_radius and lateral <= width * 0.5 + point_radius
	return false


## Network-safe representation (no Resource objects over the wire).
func to_dict() -> Dictionary:
	return {"k": kind, "r": radius, "ir": inner_radius, "a": angle_deg, "l": length, "w": width}


static func from_dict(d: Dictionary) -> ShapeDef:
	var s := ShapeDef.new()
	s.kind = clampi(int(d.get("k", 0)), 0, Kind.size() - 1) as Kind
	s.radius = clampf(float(d.get("r", 1.0)), 0.0, 200.0)
	s.inner_radius = clampf(float(d.get("ir", 0.0)), 0.0, 200.0)
	s.angle_deg = clampf(float(d.get("a", 90.0)), 1.0, 360.0)
	s.length = clampf(float(d.get("l", 1.0)), 0.0, 200.0)
	s.width = clampf(float(d.get("w", 1.0)), 0.0, 200.0)
	return s
