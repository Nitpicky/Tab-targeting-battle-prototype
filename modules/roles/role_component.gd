class_name RoleComponent
extends Node
## Applies the current class kit's RoleDef.
## Server: permanent stat modifiers, passive enmity, aura status on allies inside aura_shape.
## Everyone: draws the aura ring (Xenoblade 3 style defender circle).

const MOD_KEY := &"role"

var combatant: Combatant
var role: RoleDef
var _aura_acc := 0.0
var _ring: MeshInstance3D


func _ready() -> void:
	combatant = get_parent() as Combatant
	combatant.class_kit_changed.connect(_apply_kit)
	_apply_kit(combatant.class_kit)


func _apply_kit(kit: ClassKitDef) -> void:
	role = kit.role if kit else null
	if combatant.is_authority():
		combatant.stats.set_modifiers(MOD_KEY, role.stat_modifiers if role else [])
	_rebuild_ring()


func _physics_process(delta: float) -> void:
	if role == null or combatant.is_dead or not combatant.is_authority():
		return
	if role.passive_enmity_per_second > 0.0:
		EventBus.enmity_generated.emit(combatant.entity_id, -1, role.passive_enmity_per_second * delta)
	if role.aura_shape and role.aura_status:
		_aura_acc += delta
		if _aura_acc >= role.aura_interval:
			_aura_acc = 0.0
			for ally in Entities.allies_of(combatant):
				if role.aura_shape.contains(combatant.global_position, combatant.forward(), ally.global_position, ally.body_radius()):
					ally.statuses.apply(role.aura_status, combatant.entity_id)


func _process(_delta: float) -> void:
	if _ring:
		_ring.visible = not combatant.is_dead


func _rebuild_ring() -> void:
	if _ring:
		_ring.queue_free()
		_ring = null
	if role == null or role.aura_shape == null:
		return
	_ring = MeshInstance3D.new()
	_ring.mesh = ShapeMesh.build(role.aura_shape, 0.02)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var c := role.color
	c.a = 0.18
	mat.albedo_color = c
	_ring.material_override = mat
	combatant.add_child.call_deferred(_ring)
