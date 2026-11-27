class_name OrbitCamera
extends Node3D
## Right mouse drag / right stick to orbit, wheel to zoom.

const MOUSE_SENS := 0.005
const STICK_SPEED := 2.5
const MIN_PITCH := -1.3
const MAX_PITCH := -0.08

var target: Node3D
var yaw := 0.0
var pitch := -0.55
var distance := 11.0
var _camera: Camera3D
var _rotating := false


func _ready() -> void:
	top_level = true
	_camera = Camera3D.new()
	_camera.fov = 65.0
	add_child(_camera)
	_camera.make_current()
	if target:
		global_position = target.global_position


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_RIGHT:
				_rotating = event.pressed
			MOUSE_BUTTON_WHEEL_UP:
				distance = maxf(4.0, distance - 0.8)
			MOUSE_BUTTON_WHEEL_DOWN:
				distance = minf(25.0, distance + 0.8)
	elif event is InputEventMouseMotion and _rotating:
		yaw -= event.relative.x * MOUSE_SENS
		pitch = clampf(pitch - event.relative.y * MOUSE_SENS, MIN_PITCH, MAX_PITCH)


func _process(delta: float) -> void:
	if InputMap.has_action(&"camera_left"):
		var look := Input.get_vector(&"camera_left", &"camera_right", &"camera_up", &"camera_down")
		yaw -= look.x * STICK_SPEED * delta
		pitch = clampf(pitch - look.y * STICK_SPEED * delta, MIN_PITCH, MAX_PITCH)
	if is_instance_valid(target):
		global_position = global_position.lerp(target.global_position + Vector3.UP * 1.5, minf(1.0, delta * 10.0))
	rotation = Vector3(pitch, yaw, 0.0)
	_camera.position = Vector3(0.0, 0.0, distance)
