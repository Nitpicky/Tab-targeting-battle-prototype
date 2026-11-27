class_name Puppet
extends Node3D
# PROTOTYPE: procedural "puppet" made of primitives (torso, head, nose, weapon)
# that animates from EventBus events, so it works the same on every peer.
# Purely visual: it never changes game state. Delete modules/animation to revert.
#
# Rig:  Puppet > Root (lift, topple, jolt) > Hip (lean, twist, squash)
#         > Torso, Head, Nose, Shoulder (arm, reach) > weapon meshes

const STRIKE_TIME := 0.08
const POSE_SMOOTH := 14.0
const FLASH_TIME := 0.1
const FLINCH_TIME := 0.22
const HITSTOP := 0.06
const HITSTOP_CRIT := 0.1
const DEATH_TIME := 0.5
const SPAWN_POP_TIME := 0.35
const DANGER_COLOR := Color(1.0, 0.4, 0.05)

var combatant: Combatant
var _root: Node3D
var _hip: Node3D
var _shoulder: Node3D
var _weapon: Node3D
var _weapon_id: StringName = &""
var _torso_mat: StandardMaterial3D
var _weapon_mats: Array[StandardMaterial3D] = []
var _abilities: Dictionary = {}  # StringName -> AbilityDef

# animation state
var _pose: Dictionary = {}
var _clip: Dictionary = {}       # {style, cast, recovery, t, telegraphed, auto}
var _hitstop := 0.0
var _flash := 0.0
var _flinch := 0.0
var _jolt := Vector3.ZERO
var _death_t := -1.0
var _spawn_t := 1.0
var _time := 0.0
var _last_pos := Vector3.ZERO
var _speed := 0.0


func _ready() -> void:
	combatant = get_parent() as Combatant
	_build()
	_index_abilities()
	if combatant.fallback_body:
		combatant.fallback_body.visible = false
	_last_pos = combatant.global_position
	EventBus.ability_started.connect(_on_ability_started)
	EventBus.ability_resolved.connect(_on_ability_resolved)
	EventBus.action_interrupted.connect(_on_action_interrupted)
	EventBus.damage_dealt.connect(_on_damage)
	EventBus.combatant_died.connect(_on_died)
	EventBus.combatant_respawned.connect(_on_respawned)
	_spawn_t = 0.0


func _exit_tree() -> void:
	if is_instance_valid(combatant) and combatant.fallback_body:
		combatant.fallback_body.visible = true


## Is a swing/cast clip currently playing? (used by tests and feedback)
func is_playing() -> bool:
	return not _clip.is_empty()


func current_style() -> int:
	return int(_clip.get("style", -1))


func _process(delta: float) -> void:
	var pos := combatant.global_position
	var flat := Vector2(pos.x - _last_pos.x, pos.z - _last_pos.z).length()
	_speed = lerpf(_speed, flat / maxf(delta, 0.0001), clampf(delta * 10.0, 0.0, 1.0))
	_last_pos = pos
	_flash = maxf(0.0, _flash - delta)
	_update_materials()
	if _hitstop > 0.0:
		_hitstop -= delta
		return  # freeze the pose (visual hit-stop only; simulation keeps running)
	_time += delta
	_flinch = maxf(0.0, _flinch - delta)
	_jolt = _jolt.lerp(Vector3.ZERO, clampf(delta * 12.0, 0.0, 1.0))
	_spawn_t = minf(1.0, _spawn_t + delta / SPAWN_POP_TIME)
	_sync_weapon()
	var target := _target_pose(delta)
	if _clip.is_empty():
		_pose = _blend(_pose, target, clampf(delta * POSE_SMOOTH, 0.0, 1.0))
	else:
		_pose = target
	_apply_pose()


# --- pose selection ------------------------------------------------------------

func _target_pose(delta: float) -> Dictionary:
	if combatant.is_dead:
		return AnimStyles.REST
	if not _clip.is_empty():
		_clip.t += delta
		var cast: float = _clip.cast
		var rec: float = maxf(_clip.recovery, STRIKE_TIME + 0.05)
		var style: int = _clip.style
		var windup := AnimStyles.pose(style, "windup")
		var strike := AnimStyles.pose(style, "strike")
		var start: Dictionary = _clip.start
		var t: float = _clip.t
		if t < cast:
			return _blend(start, windup, ease(t / cast, -2.0))
		if t < cast + STRIKE_TIME:
			return _blend(windup, strike, (t - cast) / STRIKE_TIME)
		if t < cast + rec:
			return _blend(strike, _base_pose(), ease((t - cast - STRIKE_TIME) / (rec - STRIKE_TIME), 0.5))
		_clip = {}
	return _base_pose()


func _base_pose() -> Dictionary:
	var p: Dictionary
	if _speed > 0.6:
		var s := sin(_time * 13.0)
		p = {"arm": Vector3(-0.8 + s * 0.35, 0.25, 0.0), "lean": 0.22, "lift": absf(s) * 0.09, "twist": s * 0.12}
	elif _is_ready_stance():
		# Auto-attack windup tell: weapon comes up while standing with a target in range.
		var combat := combatant.get_component(&"combat")
		var w: float = combat.windup_ratio() if combat and combat.has_method(&"windup_ratio") else 1.0
		p = _blend(AnimStyles.REST, AnimStyles.READY, w)
	else:
		p = AnimStyles.REST.duplicate()
		p["squash"] = sin(_time * 2.2) * 0.02
	if _flinch > 0.0:
		var k := _flinch / FLINCH_TIME
		p["lean"] = float(p.get("lean", 0.0)) - 0.4 * k
		p["squash"] = float(p.get("squash", 0.0)) - 0.12 * k
	return p


func _is_ready_stance() -> bool:
	var t := Entities.get_entity(combatant.target_id)
	return t != null and not t.is_dead and combatant.is_hostile_to(t) and _speed < 0.3


# --- events -------------------------------------------------------------------------

func _on_ability_started(caster_id: int, ability_id: StringName, cast_time: float, is_auto: bool) -> void:
	if caster_id != combatant.entity_id:
		return
	var ab: AbilityDef = _abilities.get(ability_id)
	_clip = {
		"style": AnimStyles.style_for(ab), "cast": maxf(cast_time, 0.06),
		"recovery": ab.recovery if ab else 0.4, "t": 0.0, "start": _pose.duplicate(),
		"telegraphed": ab != null and ab.telegraphed, "auto": is_auto,
	}


func _on_ability_resolved(caster_id: int, _ability_id: StringName) -> void:
	# Keep the strike in sync with the server's hit moment.
	if caster_id == combatant.entity_id and not _clip.is_empty() and _clip.t < _clip.cast:
		_clip.t = _clip.cast


func _on_action_interrupted(caster_id: int, _ability_id: StringName) -> void:
	if caster_id == combatant.entity_id and not _clip.is_empty() and _clip.t < _clip.cast:
		_clip = {}  # cut before the hit: drop back to base pose (smoothed)


func _on_damage(source_id: int, target_id: int, _amount: int, is_crit: bool, _ability: StringName) -> void:
	var involved := source_id == combatant.entity_id or target_id == combatant.entity_id
	if involved and _setting(&"hitstop"):
		_hitstop = maxf(_hitstop, HITSTOP_CRIT if is_crit else HITSTOP)
	if target_id != combatant.entity_id:
		return
	_flash = FLASH_TIME
	_flinch = FLINCH_TIME
	var src := Entities.get_entity(source_id)
	if src and src != combatant:
		var away := combatant.global_position - src.global_position
		away.y = 0.0
		if away.length_squared() > 0.0001:
			_jolt = combatant.global_basis.inverse() * away.normalized() * 0.18


func _on_died(id: int) -> void:
	if id == combatant.entity_id:
		_death_t = 0.0
		_clip = {}


func _on_respawned(id: int) -> void:
	if id == combatant.entity_id:
		_death_t = -1.0
		_spawn_t = 0.0


# --- application ---------------------------------------------------------------------

func _apply_pose() -> void:
	var squash := float(_pose.get("squash", 0.0))
	var spawn_scale := 0.2 + 0.8 * ease(_spawn_t, 0.4)
	_hip.scale = Vector3(1.0 - squash * 0.5, 1.0 + squash, 1.0 - squash * 0.5) * spawn_scale
	_hip.rotation = Vector3(-float(_pose.get("lean", 0.0)), float(_pose.get("twist", 0.0)), 0.0)
	var arm: Vector3 = _pose.get("arm", Vector3.ZERO)
	_shoulder.rotation = arm
	_shoulder.position.z = -combatant.body_radius() * 0.2 + float(_pose.get("reach", 0.0))
	_root.position = Vector3(_jolt.x, float(_pose.get("lift", 0.0)), _jolt.z)
	if combatant.is_dead:
		if _death_t < 0.0:
			_death_t = DEATH_TIME  # already dead when we arrived
		_death_t = minf(DEATH_TIME, _death_t + get_process_delta_time())
		_root.rotation.x = lerpf(0.0, PI * 0.5, ease(_death_t / DEATH_TIME, 0.4))
	else:
		_root.rotation.x = 0.0


func _update_materials() -> void:
	var base := combatant.def.body_color.darkened(0.6) if combatant.is_dead else combatant.def.body_color
	_torso_mat.albedo_color = base
	var glow := Color.BLACK
	var energy := 0.0
	if _flash > 0.0 and _setting(&"flashes"):
		glow = Color.WHITE
		energy = 2.5 * (_flash / FLASH_TIME)
	elif not _clip.is_empty() and _clip.t < _clip.cast and (_clip.telegraphed or (_clip.auto and combatant.team == Combatant.Team.ENEMIES)):
		# Danger tell: enemies glow orange while winding up attacks.
		glow = DANGER_COLOR
		energy = (0.6 + 0.6 * sin(_time * 18.0)) * (1.0 if _clip.telegraphed else 0.5)
	_torso_mat.emission_enabled = energy > 0.0
	_torso_mat.emission = glow
	_torso_mat.emission_energy_multiplier = energy
	for m in _weapon_mats:
		m.emission_enabled = energy > 0.0
		m.emission = glow
		m.emission_energy_multiplier = energy * 0.7


# --- helpers ------------------------------------------------------------------------------

func _blend(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	t = clampf(t, 0.0, 1.0)
	var out := {}
	for k in ["lean", "twist", "squash", "lift", "reach"]:
		out[k] = lerpf(float(a.get(k, 0.0)), float(b.get(k, 0.0)), t)
	out["arm"] = (a.get("arm", Vector3.ZERO) as Vector3).lerp(b.get("arm", Vector3.ZERO), t)
	return out


func _setting(key: StringName) -> bool:
	var s := Services.get_service(&"feedback_settings")
	return true if s == null else bool(s.get(key))


func _index_abilities() -> void:
	var d := combatant.def
	var list: Array = []
	for w in d.weapons:
		if w:
			list.append_array(w.auto_chain)
			list.append_array(w.arts)
			list.append(w.special)
	if d.ai_rotation:
		for e in d.ai_rotation.entries:
			if e:
				list.append(e.ability)
	for ab in list:
		if ab:
			_abilities[ab.id] = ab
	combatant.class_kit_changed.connect(func(_k: ClassKitDef) -> void: _index_class_kit())
	_index_class_kit()


func _index_class_kit() -> void:
	if combatant.class_kit:
		for ab in combatant.class_kit.arts:
			if ab:
				_abilities[ab.id] = ab


func _build() -> void:
	var r := combatant.body_radius()
	var h := combatant.body_height()
	_root = Node3D.new()
	add_child(_root)
	_hip = Node3D.new()
	_root.add_child(_hip)
	_torso_mat = StandardMaterial3D.new()
	_torso_mat.albedo_color = combatant.def.body_color
	var torso := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = r
	cap.height = h * 0.82
	cap.material = _torso_mat
	torso.mesh = cap
	torso.position.y = h * 0.41
	_hip.add_child(torso)
	var head := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = r * 0.62
	sphere.height = r * 1.24
	sphere.material = _torso_mat
	head.mesh = sphere
	head.position.y = h * 0.82 + r * 0.45
	_hip.add_child(head)
	var nose := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.35, 0.22, 0.4) * r * 1.6
	var nose_mat := StandardMaterial3D.new()
	nose_mat.albedo_color = combatant.def.body_color.darkened(0.5)
	box.material = nose_mat
	nose.mesh = box
	nose.position = Vector3(0.0, h * 0.82 + r * 0.45, -r * 0.6)
	_hip.add_child(nose)
	_shoulder = Node3D.new()
	_shoulder.position = Vector3(r * 0.95, h * 0.62, 0.0)
	_hip.add_child(_shoulder)
	_pose = AnimStyles.REST.duplicate()


func _sync_weapon() -> void:
	var combat := combatant.get_component(&"combat")
	var w: WeaponKitDef = combat.current_weapon() if combat and combat.has_method(&"current_weapon") else null
	var id: StringName = w.id if w else &""
	if id == _weapon_id and _weapon:
		return
	_weapon_id = id
	if _weapon:
		_weapon.queue_free()
	_weapon_mats.clear()
	_weapon = Node3D.new()
	_shoulder.add_child(_weapon)
	var color := w.color if w else Color.GRAY
	var s := combatant.body_radius() / 0.45
	match id:
		&"sword":
			_part(Vector3(0.09, 0.09, 1.15), Vector3(0, 0, -0.75), color)
			_part(Vector3(0.36, 0.07, 0.07), Vector3(0, 0, -0.17), color.darkened(0.4))
		&"bow":
			_part(Vector3(0.06, 1.2, 0.06), Vector3(0, 0, -0.45), color)
			_part(Vector3(0.06, 0.35, 0.06), Vector3(0, 0.62, -0.33), color, Vector3(0.6, 0, 0))
			_part(Vector3(0.06, 0.35, 0.06), Vector3(0, -0.62, -0.33), color, Vector3(-0.6, 0, 0))
			_part(Vector3(0.015, 1.5, 0.015), Vector3(0, 0, -0.22), Color(0.95, 0.95, 0.9))
		&"golem_fists":
			_part(Vector3(0.6, 0.6, 0.6) * s, Vector3(0, 0, -0.55 * s), combatant.def.body_color.darkened(0.3))
		&"scrapling_claws":
			for i in 3:
				_part(Vector3(0.04, 0.04, 0.45), Vector3((i - 1) * 0.09, 0, -0.35), Color(0.9, 0.9, 0.8), Vector3(0, (i - 1) * 0.2, 0))
		_:
			if w:
				_part(Vector3(0.1, 0.1, 0.8), Vector3(0, 0, -0.5), color)
	_weapon.scale = Vector3.ONE * 0.01
	_weapon.create_tween().tween_property(_weapon, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _part(size: Vector3, pos: Vector3, color: Color, rot := Vector3.ZERO) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	b.material = mat
	m.mesh = b
	m.position = pos
	m.rotation = rot
	_weapon.add_child(m)
	_weapon_mats.append(mat)
