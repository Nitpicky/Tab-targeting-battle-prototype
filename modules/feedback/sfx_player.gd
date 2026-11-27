class_name SfxPlayer
extends Node3D
# PROTOTYPE: plays SfxBank sounds at combatant positions from EventBus events.

const POOL_SIZE := 24
const MAX_DISTANCE := 45.0

var settings: FeedbackSettings
var _bank: Dictionary = {}
var _pool: Array[AudioStreamPlayer3D] = []
var _next := 0
var _special_ready := false


func _ready() -> void:
	_bank = SfxBank.build_all()
	for i in POOL_SIZE:
		var p := AudioStreamPlayer3D.new()
		p.max_distance = MAX_DISTANCE
		p.unit_size = 8.0
		add_child(p)
		_pool.append(p)
	EventBus.ability_started.connect(func(c: int, _a: StringName, _t: float, _auto: bool) -> void: play(&"swing", c, 0.15))
	EventBus.damage_dealt.connect(func(_s: int, t: int, _n: int, crit: bool, _a: StringName) -> void: play(&"crit" if crit else &"hit", t, 0.1))
	EventBus.healed.connect(func(_s: int, t: int, _n: int, _a: StringName) -> void: play(&"heal", t))
	EventBus.cancel_performed.connect(func(c: int, _ty: int, _a: StringName) -> void: play(&"cancel", c))
	EventBus.bonus_triggered.connect(func(c: int, _a: StringName, _b: StringName) -> void: play(&"bonus", c))
	EventBus.telegraph_started.connect(func(c: int, _a: StringName, _s: Dictionary, _o: Vector3, _f: Vector3, _d: float) -> void: play(&"telegraph", c))
	EventBus.telegraph_resolved.connect(func(c: int, _a: StringName) -> void: play(&"boom", c))
	EventBus.weapon_swapped.connect(func(e: int, _i: int) -> void: play(&"swap", e))
	EventBus.combatant_died.connect(func(e: int) -> void: play(&"death", e))


func _process(_delta: float) -> void:
	var me := Entities.local_player()
	var combat := me.get_component(&"combat") if me else null
	var ready: bool = combat != null and combat.has_method(&"special_ratio") and combat.special_ratio() >= 1.0
	if ready and not _special_ready and me:
		play(&"special", me.entity_id)
	_special_ready = ready


func play(sound: StringName, entity_id: int, pitch_jitter := 0.05) -> void:
	if settings and not settings.sound:
		return
	var e := Entities.get_entity(entity_id)
	var stream: AudioStream = _bank.get(sound)
	if e == null or stream == null:
		return
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = stream
	p.volume_db = settings.volume_db if settings else 0.0
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	p.global_position = e.global_position + Vector3.UP
	p.play()
