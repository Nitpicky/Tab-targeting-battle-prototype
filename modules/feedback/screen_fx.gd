class_name ScreenFx
extends CanvasLayer
# PROTOTYPE: camera shake (via Camera3D h/v_offset, so no camera-module dependency)
# and a red edge vignette when the local player is hurt. Big hits, the local
# Special landing and AoEs resolving near you add trauma.

const DECAY := 2.2
const MAX_OFFSET := 0.35

var settings: FeedbackSettings
var _trauma := 0.0
var _hurt := 0.0
var _vignette: ColorRect
var _cam: Camera3D
var _t := 0.0


func _ready() -> void:
	layer = 5
	_vignette = ColorRect.new()
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform float strength = 0.0;
void fragment() {
	float d = distance(UV, vec2(0.5));
	COLOR = vec4(0.9, 0.05, 0.05, smoothstep(0.35, 0.75, d) * strength);
}"""
	mat.shader = sh
	_vignette.material = mat
	add_child(_vignette)
	EventBus.damage_dealt.connect(_on_damage)
	EventBus.ability_resolved.connect(_on_resolved)
	EventBus.telegraph_resolved.connect(_on_telegraph_resolved)


func add_trauma(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


func _process(delta: float) -> void:
	_t += delta
	_trauma = maxf(0.0, _trauma - DECAY * delta)
	_hurt = maxf(0.0, _hurt - 1.5 * delta)
	var flashes_on := settings == null or settings.flashes
	(_vignette.material as ShaderMaterial).set_shader_parameter("strength", _hurt if flashes_on else 0.0)
	var cam := get_viewport().get_camera_3d()
	if _cam and _cam != cam and is_instance_valid(_cam):
		_cam.h_offset = 0.0
		_cam.v_offset = 0.0
	_cam = cam
	if cam == null:
		return
	var shake_on := settings == null or settings.screen_shake
	var k := _trauma * _trauma * MAX_OFFSET * (settings.shake_strength if settings else 1.0) if shake_on else 0.0
	cam.h_offset = k * sin(_t * 47.0)
	cam.v_offset = k * cos(_t * 39.0)


func _on_damage(source_id: int, target_id: int, amount: int, is_crit: bool, _ability: StringName) -> void:
	var me := Entities.local_player()
	if me == null:
		return
	if target_id == me.entity_id:
		var frac := float(amount) / maxf(1.0, me.max_hp())
		_hurt = clampf(_hurt + frac * 6.0, 0.0, 0.85)
		add_trauma(clampf(frac * 5.0, 0.05, 0.6))
	elif source_id == me.entity_id and is_crit:
		add_trauma(0.12)


func _on_resolved(caster_id: int, ability_id: StringName) -> void:
	var me := Entities.local_player()
	if me == null or caster_id != me.entity_id:
		return
	var combat := me.get_component(&"combat")
	if combat and combat.has_method(&"slot_ability"):
		var special: AbilityDef = combat.slot_ability(CombatTypes.Slot.SPECIAL)
		if special and special.id == ability_id:
			add_trauma(0.55)


func _on_telegraph_resolved(caster_id: int, _ability: StringName) -> void:
	var me := Entities.local_player()
	var caster := Entities.get_entity(caster_id)
	if me and caster and me.global_position.distance_to(caster.global_position) < 18.0:
		add_trauma(0.3)
