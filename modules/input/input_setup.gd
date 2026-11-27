class_name InputSetup
extends RefCounted
## Registers every input action in code so the module is self-contained.
##
## Controller layout is POSITIONAL, named after the Nintendo Switch buttons:
##   X (top)    = weapon Art 1     D-pad Up    = class Art 1
##   Y (left)   = weapon Art 2     D-pad Right = class Art 2
##   B (bottom) = weapon Art 3     D-pad Down  = class Art 3
##   A (right)  = Special          D-pad Left  = weapon swap
##   R / L = next / previous target, ZR = clear target, ZL = free.
## Godot's JOY_BUTTON_* names are Xbox-positional: A=bottom, B=right, X=left, Y=top.

const SLOT_ACTIONS: Array[StringName] = [
	&"art_weapon_1", &"art_weapon_2", &"art_weapon_3", &"art_special",
	&"art_class_1", &"art_class_2", &"art_class_3",
]


static func register_actions() -> void:
	_axis(&"move_left", KEY_A, JOY_AXIS_LEFT_X, -1.0)
	_axis(&"move_right", KEY_D, JOY_AXIS_LEFT_X, 1.0)
	_axis(&"move_forward", KEY_W, JOY_AXIS_LEFT_Y, -1.0)
	_axis(&"move_back", KEY_S, JOY_AXIS_LEFT_Y, 1.0)
	_axis(&"camera_left", KEY_NONE, JOY_AXIS_RIGHT_X, -1.0)
	_axis(&"camera_right", KEY_NONE, JOY_AXIS_RIGHT_X, 1.0)
	_axis(&"camera_up", KEY_NONE, JOY_AXIS_RIGHT_Y, -1.0)
	_axis(&"camera_down", KEY_NONE, JOY_AXIS_RIGHT_Y, 1.0)

	_button(&"art_weapon_1", KEY_1, JOY_BUTTON_Y)          # Switch X (top)
	_button(&"art_weapon_2", KEY_2, JOY_BUTTON_X)          # Switch Y (left)
	_button(&"art_weapon_3", KEY_3, JOY_BUTTON_A)          # Switch B (bottom)
	_button(&"art_special", KEY_R, JOY_BUTTON_B)           # Switch A (right)
	_button(&"art_class_1", KEY_4, JOY_BUTTON_DPAD_UP)
	_button(&"art_class_2", KEY_5, JOY_BUTTON_DPAD_RIGHT)
	_button(&"art_class_3", KEY_6, JOY_BUTTON_DPAD_DOWN)
	_button(&"swap_weapon", KEY_F, JOY_BUTTON_DPAD_LEFT)
	_button(&"target_next", KEY_TAB, JOY_BUTTON_RIGHT_SHOULDER)
	_button(&"target_prev", KEY_TAB, JOY_BUTTON_LEFT_SHOULDER, true)
	_button(&"target_clear", KEY_ESCAPE, -1)
	_add_trigger(&"target_clear", JOY_AXIS_TRIGGER_RIGHT)
	# PROTOTYPE: debug role toggle (Tank <-> Attacker).
	_button(&"debug_switch_role", KEY_F2, -1)


static func _ensure(action: StringName, deadzone := 0.3) -> bool:
	if InputMap.has_action(action):
		return false
	InputMap.add_action(action, deadzone)
	return true


static func _axis(action: StringName, key: Key, axis: JoyAxis, value: float) -> void:
	if not _ensure(action, 0.25):
		return
	if key != KEY_NONE:
		var k := InputEventKey.new()
		k.physical_keycode = key
		InputMap.action_add_event(action, k)
	var j := InputEventJoypadMotion.new()
	j.axis = axis
	j.axis_value = value
	InputMap.action_add_event(action, j)


static func _button(action: StringName, key: Key, joy: int, shift := false) -> void:
	if not _ensure(action):
		return
	var k := InputEventKey.new()
	k.physical_keycode = key
	k.shift_pressed = shift
	InputMap.action_add_event(action, k)
	if joy >= 0:
		var j := InputEventJoypadButton.new()
		j.button_index = joy as JoyButton
		InputMap.action_add_event(action, j)


static func _add_trigger(action: StringName, axis: JoyAxis) -> void:
	var j := InputEventJoypadMotion.new()
	j.axis = axis
	j.axis_value = 1.0
	InputMap.action_add_event(action, j)
