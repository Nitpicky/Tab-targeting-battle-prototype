class_name WorldCues
extends Node
# PROTOTYPE: per-combatant world-space cues, rebuilt each frame from state:
# - enemies: overhead cast bar while casting, "!" when targeting YOU,
#   a ground line to whoever they are attacking
# - local player: chain pips over the head, a windup ring that fills before the
#   first auto, a pulsing gold ring while a cancel window is open, a blue ring
#   when the Special is ready.

const BAR_SEGMENTS := 10
const LINE_WIDTH := 0.07

var settings: FeedbackSettings
var _cues: Dictionary = {}  # entity id -> {label: Label3D, line: MeshInstance3D}
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _special_ring: MeshInstance3D
var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	var enabled := settings == null or settings.overhead_cues
	var alive := {}
	if Entities.world_root and enabled:
		for e in Entities.all():
			alive[e.entity_id] = true
			_update_entity(e)
	for id: int in _cues.keys():
		if not alive.has(id):
			_free_cue(id)
	_update_player_rings(enabled)


func _update_entity(e: Combatant) -> void:
	var cue: Dictionary = _cues.get(e.entity_id, {})
	if cue.is_empty() or not is_instance_valid(cue.label):
		cue = _make_cue()
		_cues[e.entity_id] = cue
	var label: Label3D = cue.label
	var line: MeshInstance3D = cue.line
	var me := Entities.local_player()
	var combat := e.get_component(&"combat")
	var lines := PackedStringArray()
	label.modulate = Color.WHITE
	if e.is_dead:
		label.visible = false
		line.visible = false
		return
	if e == me and combat and combat.has_method(&"chain_length"):
		var pips := ""
		for i in combat.chain_length():
			pips += "●" if i < combat.chain_index else "○"
		lines.append(pips)
		label.modulate = Color(1.0, 0.95, 0.7)
	if e.team == Combatant.Team.ENEMIES:
		if combat and combat.has_method(&"is_casting_art") and combat.is_casting_art() and combat.current_cast_time() > 0.3:
			var filled := int(round(combat.cast_progress() * BAR_SEGMENTS))
			lines.append(combat.current_action_name())
			lines.append("●".repeat(filled) + "○".repeat(BAR_SEGMENTS - filled))
			label.modulate = Color(1.0, 0.6, 0.2)
		if me and e.target_id == me.entity_id:
			lines.insert(0, "!")
			if lines.size() == 1:
				label.modulate = Color(1.0, 0.25, 0.2)
	label.text = "\n".join(lines)
	label.visible = not lines.is_empty()
	label.global_position = e.global_position + Vector3.UP * (e.body_height() + 0.9)
	# Aggro line: enemy -> its player target.
	var t := Entities.get_entity(e.target_id)
	var show_line := e.team == Combatant.Team.ENEMIES and t != null and not t.is_dead
	line.visible = show_line
	if show_line:
		var a := Vector3(e.global_position.x, 0.06, e.global_position.z)
		var b := Vector3(t.global_position.x, 0.06, t.global_position.z)
		var dist := a.distance_to(b)
		if dist < 0.05:
			line.visible = false
		else:
			line.global_position = (a + b) * 0.5
			line.global_basis = Basis.looking_at(b - a, Vector3.UP) * Basis.from_scale(Vector3(1.0, 1.0, dist))
			(line.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.2, 0.15, 0.55) if t == me else Color(1.0, 0.6, 0.2, 0.3)


func _update_player_rings(enabled: bool) -> void:
	var me := Entities.local_player()
	if _ring == null and Entities.world_root:
		_ring = _make_ring(0.95, 1.1)
		_ring_mat = _ring.material_override
		_special_ring = _make_ring(1.25, 1.35)
		(_special_ring.material_override as StandardMaterial3D).albedo_color = Color(0.4, 0.7, 1.0, 0.7)
	if _ring == null or not is_instance_valid(_ring):
		_ring = null
		return
	var combat := me.get_component(&"combat") if me else null
	if not enabled or me == null or me.is_dead or combat == null or not combat.has_method(&"open_cancel_type"):
		_ring.visible = false
		_special_ring.visible = false
		return
	var pos := Vector3(me.global_position.x, 0.0, me.global_position.z)
	_ring.global_position = pos
	_special_ring.global_position = pos
	_special_ring.visible = combat.special_ratio() >= 1.0
	var open: int = combat.open_cancel_type()
	if open != CombatTypes.CancelType.NONE:
		var pulse := 1.0 + 0.12 * sin(_t * 25.0)
		_ring.visible = true
		_ring.scale = Vector3(pulse, 1.0, pulse)
		_ring_mat.albedo_color = Color(1.0, 0.85, 0.2, 0.9) if open == CombatTypes.CancelType.AUTO else Color(0.3, 0.9, 1.0, 0.9)
		return
	var target := Entities.get_entity(me.target_id)
	var w: float = combat.windup_ratio()
	var winding := target != null and not target.is_dead and me.is_hostile_to(target) and w < 1.0 and w > 0.0
	_ring.visible = winding
	if winding:
		var s := lerpf(0.3, 1.0, w)
		_ring.scale = Vector3(s, 1.0, s)
		_ring_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.35 + 0.4 * w)


func _make_cue() -> Dictionary:
	var label := Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 44
	label.outline_size = 10
	label.pixel_size = 0.006
	label.no_depth_test = true
	label.render_priority = 5
	Entities.world_root.add_child(label)
	var line := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(LINE_WIDTH, 0.01, 1.0)
	line.mesh = box
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	line.material_override = mat
	Entities.world_root.add_child(line)
	return {"label": label, "line": line}


func _make_ring(inner: float, outer: float) -> MeshInstance3D:
	var shape := ShapeDef.new()
	shape.kind = ShapeDef.Kind.DONUT
	shape.inner_radius = inner
	shape.radius = outer
	var m := MeshInstance3D.new()
	m.mesh = ShapeMesh.build(shape, 0.05)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.material_override = mat
	m.visible = false
	Entities.world_root.add_child(m)
	return m


func _free_cue(id: int) -> void:
	var cue: Dictionary = _cues[id]
	_cues.erase(id)
	for k in ["label", "line"]:
		if is_instance_valid(cue[k]):
			cue[k].queue_free()
