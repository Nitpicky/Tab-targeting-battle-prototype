class_name FloatingText
extends Node
# PROTOTYPE: styled damage numbers + pop-up callouts (Services: &"floating_text").
# Number styles: normal (white), crit (big yellow "!"), cancel/bonus tagged,
# damage taken (red, bigger on you), heals (green), statuses (blue buff / purple debuff).
# Callouts above the caster: AUTO/ART CANCEL, bonus names, weapon swaps.

const RISE := 1.3
const LIFE := 0.95

var settings: FeedbackSettings
var _pending: Array[Dictionary] = []
var _frame_bonuses: Dictionary = {}  # caster -> Array[StringName]
var _cancels: Dictionary = {}        # caster -> {ability, type}
var _flush_queued := false
var _callout_stack: Dictionary = {}  # entity id -> {t, n} so callouts stack instead of overlapping


func _ready() -> void:
	EventBus.damage_dealt.connect(_on_damage)
	EventBus.healed.connect(func(_s: int, t: int, amount: int, _a: StringName) -> void: _number(t, "+%d" % amount, Color(0.4, 1.0, 0.5), 1.0))
	EventBus.bonus_triggered.connect(_on_bonus)
	EventBus.cancel_performed.connect(_on_cancel)
	EventBus.status_applied.connect(_on_status)
	EventBus.weapon_swapped.connect(_on_swap)


func callout(entity_id: int, text: String, color: Color, size := 1.4) -> void:
	var e := Entities.get_entity(entity_id)
	if e == null:
		return
	# Your own callouts are loud; everyone else's are smaller and dimmer.
	if e != Entities.local_player():
		size *= 0.6
		color.a = 0.75
	var now := Time.get_ticks_msec() / 1000.0
	var st: Dictionary = _callout_stack.get(entity_id, {"t": -10.0, "n": 0})
	st.n = st.n + 1 if now - st.t < 0.6 else 0
	st.t = now
	_callout_stack[entity_id] = st
	var lift: float = e.body_height() + 1.3 + st.n * 0.45 * size
	_spawn(e.global_position + Vector3.UP * lift, text, color, size, 1.2, Vector3.ZERO, true)


func _on_damage(source_id: int, target_id: int, amount: int, is_crit: bool, ability_id: StringName) -> void:
	_pending.append({"src": source_id, "tgt": target_id, "amount": amount, "crit": is_crit, "ability": ability_id})
	_queue_flush()


func _on_bonus(caster_id: int, _ability_id: StringName, bonus_name: StringName) -> void:
	var list: Array = _frame_bonuses.get(caster_id, [])
	list.append(bonus_name)
	_frame_bonuses[caster_id] = list
	callout(caster_id, _humanize(bonus_name) + "!", Color(1.0, 0.75, 0.3), 1.2)
	_queue_flush()


func _on_cancel(caster_id: int, cancel_type: int, ability_id: StringName) -> void:
	_cancels[caster_id] = {"ability": ability_id, "type": cancel_type}
	var auto := cancel_type == CombatTypes.CancelType.AUTO
	callout(caster_id, "AUTO CANCEL!" if auto else "ART CANCEL!", Color(1.0, 0.9, 0.25) if auto else Color(0.4, 0.95, 1.0), 1.5)


func _on_status(target_id: int, status_id: StringName) -> void:
	var e := Entities.get_entity(target_id)
	if e == null:
		return
	var debuff := e.team == Combatant.Team.ENEMIES and status_id != &"guarded"
	_number(target_id, _humanize(status_id), Color(0.75, 0.45, 1.0) if debuff else Color(0.5, 0.8, 1.0), 0.8)


func _on_swap(entity_id: int, _index: int) -> void:
	var e := Entities.get_entity(entity_id)
	var combat := e.get_component(&"combat") if e else null
	if combat and combat.has_method(&"current_weapon") and combat.current_weapon():
		callout(entity_id, "Swap: " + combat.current_weapon().display_name, Color(0.85, 0.85, 1.0), 1.1)


func _queue_flush() -> void:
	if not _flush_queued:
		_flush_queued = true
		_flush.call_deferred()


## Deferred to the end of the frame: bonuses are emitted after the damage they modify.
func _flush() -> void:
	_flush_queued = false
	var me := Entities.local_player()
	for d in _pending:
		var target := Entities.get_entity(d.tgt)
		if target == null:
			continue
		var text := str(d.amount)
		var color := Color.WHITE
		var size := 1.0
		var tags := PackedStringArray()
		var cancel: Dictionary = _cancels.get(d.src, {})
		if not cancel.is_empty() and cancel.ability == d.ability:
			tags.append("CANCEL")
		for b: StringName in _frame_bonuses.get(d.src, []):
			tags.append(_humanize(b).to_upper())
		if d.crit:
			text += "!"
			color = Color(1.0, 0.85, 0.2)
			size = 1.5
		if not tags.is_empty():
			color = color.lerp(Color(1.0, 0.6, 0.2), 0.5)
			size += 0.2
			text += "\n" + " · ".join(tags)
		if target.team == Combatant.Team.PLAYERS:
			color = Color(1.0, 0.3, 0.25)
			size = 1.35 if target == me else 0.85
		_number(d.tgt, text, color, size)
	for d in _pending:
		if _cancels.has(d.src) and _cancels[d.src].ability == d.ability:
			_cancels.erase(d.src)
	_pending.clear()
	_frame_bonuses.clear()


func _number(entity_id: int, text: String, color: Color, size: float) -> void:
	if settings and not settings.damage_numbers:
		return
	var e := Entities.get_entity(entity_id)
	if e == null:
		return
	var jitter := Vector3(randf_range(-0.5, 0.5), randf_range(0.0, 0.3), randf_range(-0.5, 0.5))
	_spawn(e.global_position + Vector3.UP * (e.body_height() + 0.5), text, color, size, LIFE, jitter, false)


func _spawn(pos: Vector3, text: String, color: Color, size: float, life: float, jitter: Vector3, pop: bool) -> void:
	if Entities.world_root == null:
		return
	var l := Label3D.new()
	l.text = text
	l.modulate = color
	l.outline_modulate = Color(0, 0, 0, 0.9)
	l.font_size = int(56 * size)
	l.outline_size = 12
	l.pixel_size = 0.006
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 10
	Entities.world_root.add_child(l)
	l.global_position = pos + jitter
	l.scale = Vector3.ONE * (1.8 if pop else 1.4)
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y + (0.5 if pop else RISE), life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(l, "modulate:a", 0.0, life * 0.5).set_delay(life * 0.5)
	tw.chain().tween_callback(l.queue_free)


func _humanize(id: StringName) -> String:
	return String(id).replace("_", " ").capitalize()
