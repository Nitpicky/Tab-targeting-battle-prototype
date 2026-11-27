class_name CombatComponent
extends Node
## Server-authoritative battle logic for one Combatant.
##
## Auto-attacks (Xenoblade 3 style): only while standing still with a hostile
## target in range. After stopping, wait weapon.auto_windup, then run the
## weapon's auto chain step by step (looping). Moving interrupts the auto and
## resets the chain to step 1. No stutter-step: movement always restarts the windup.
##
## Cancels (Xenoblade style): using an Art inside the cancel window that opens
## when an auto-attack hit lands (AUTO cancel) or when an Art's hit lands
## (ART cancel). A cancel multiplies the Art's damage, enables CancelCondition
## bonuses, and keeps the auto chain where it was. Any other Art use resets
## the chain to step 1. Cancels do not stack.
##
## Arts root the user (action_locked) for cast_time + recovery.
##
## On clients this component only mirrors replicated state for the UI.

const NONE := CombatTypes.CancelType.NONE
const AUTO := CombatTypes.CancelType.AUTO
const ART := CombatTypes.CancelType.ART
const SPECIAL_GAUGE_MAX := 100.0
const WEAPON_SWAP_COOLDOWN := 10.0
## Extra meters tolerated between use and hit for single-target abilities.
const RESOLVE_RANGE_LEEWAY := 1.5

## Optional global cooldown after Arts flagged on_gcd (0 = disabled).
var global_cooldown := 0.0

var combatant: Combatant
var weapons: Array[WeaponKitDef] = []
var active_weapon := 0
var special_gauge := 0.0
var swap_cooldown := 0.0
var gcd_remaining := 0.0
var chain_index := 0
var windup := 0.0
var cancel_type_open: int = NONE
var cancel_window_left := 0.0

var _cooldowns: Dictionary = {}  # AbilityDef -> CooldownState
var _owned: Dictionary = {}      # AbilityDef -> true
var _action: ActionState = null
var _view: Dictionary = {}       # client mirror


class ActionState:
	var ability: AbilityDef
	var is_auto := false
	var elapsed := 0.0
	var resolved := false
	var target_id := -1
	var origin := Vector3.ZERO
	var forward := Vector3.FORWARD
	var cancel_type := 0
	var weapon: WeaponKitDef


func _ready() -> void:
	combatant = get_parent() as Combatant
	weapons.assign(combatant.def.weapons)
	combatant.class_kit_changed.connect(func(_k: ClassKitDef) -> void: _ensure_states())
	combatant.died.connect(_on_died)
	_ensure_states()


func _physics_process(delta: float) -> void:
	if not combatant.is_authority():
		return
	_tick_timers(delta)
	if combatant.is_dead:
		return
	if _action:
		_advance_action(delta)
	_update_auto(delta)


# --- public API (server) -----------------------------------------------------------

func current_weapon() -> WeaponKitDef:
	return weapons[active_weapon] if active_weapon < weapons.size() else null


func slot_ability(slot: int) -> AbilityDef:
	var w := current_weapon()
	match slot:
		CombatTypes.Slot.WEAPON_1, CombatTypes.Slot.WEAPON_2, CombatTypes.Slot.WEAPON_3:
			return w.arts[slot] if w and slot < w.arts.size() else null
		CombatTypes.Slot.SPECIAL:
			return w.special if w else null
		CombatTypes.Slot.CLASS_1, CombatTypes.Slot.CLASS_2, CombatTypes.Slot.CLASS_3:
			var kit := combatant.class_kit
			var i := slot - CombatTypes.Slot.CLASS_1
			return kit.arts[i] if kit and i < kit.arts.size() else null
	return null


func request_slot(slot: int) -> String:
	if slot < 0 or slot >= CombatTypes.SLOT_COUNT:
		return "slot out of range"
	return try_use_ability(slot_ability(slot))


## "" if the ability could be used right now, otherwise why not.
func can_use(ability: AbilityDef) -> String:
	if ability == null:
		return "empty slot"
	if not _owned.has(ability):
		return "ability not owned"
	if combatant.is_dead:
		return "dead"
	if _action and not _action.is_auto:
		if not (_action.resolved and cancel_window_left > 0.0 and cancel_type_open == ART):
			return "busy"
	var state: CooldownState = _cooldowns.get(ability)
	if ability.cooldown and state and not ability.cooldown.is_ready(state, self):
		return "cooldown"
	if ability.on_gcd and gcd_remaining > 0.0:
		return "global cooldown"
	if ability.targeting == AbilityDef.Targeting.ENEMY:
		var t := _resolve_target(ability)
		if t == null:
			return "no target"
		if combatant.edge_distance_to(t) > ability.max_range:
			return "out of range"
	return ""


func try_use_ability(ability: AbilityDef) -> String:
	var reason := can_use(ability)
	if not reason.is_empty():
		return reason
	var cancel: int = cancel_type_open if cancel_window_left > 0.0 else NONE
	if cancel == NONE:
		chain_index = 0
	if _action:
		_end_action()
	_close_cancel_window()
	var state: CooldownState = _cooldowns.get(ability)
	if ability.cooldown and state:
		ability.cooldown.on_used(state, self)
	if ability.on_gcd and global_cooldown > 0.0:
		gcd_remaining = global_cooldown
	if cancel != NONE:
		EventBus.cancel_performed.emit(combatant.entity_id, cancel, ability.id)
	_begin_action(ability, false, _resolve_target(ability), cancel)
	return ""


func request_swap() -> String:
	if weapons.size() < 2:
		return "no second weapon"
	if combatant.is_dead:
		return "dead"
	if swap_cooldown > 0.0:
		return "cooldown"
	if _action and not _action.is_auto:
		return "busy"
	if _action:
		_end_action()
	active_weapon = (active_weapon + 1) % weapons.size()
	swap_cooldown = WEAPON_SWAP_COOLDOWN
	_reset_chain(true)
	_close_cancel_window()
	EventBus.weapon_swapped.emit(combatant.entity_id, active_weapon)
	return ""


func special_ratio() -> float:
	if not combatant.is_authority():
		return float(_view.get("sg", 0.0)) / SPECIAL_GAUGE_MAX
	return clampf(special_gauge / SPECIAL_GAUGE_MAX, 0.0, 1.0)


func consume_special() -> void:
	special_gauge = 0.0


func add_special(amount: float) -> void:
	special_gauge = clampf(special_gauge + amount, 0.0, SPECIAL_GAUGE_MAX)


func engage_range() -> float:
	var w := current_weapon()
	return w.engage_range() if w else 2.0


# --- queries that also work on clients (UI) ----------------------------------------------

func is_casting_art() -> bool:
	if combatant.is_authority():
		return _action != null and not _action.is_auto
	return not String(_view.get("a", "")).is_empty() and not bool(_view.get("au", false))


func current_action_name() -> String:
	if combatant.is_authority():
		return _action.ability.display_name if _action else ""
	return String(_view.get("an", ""))


## 0..1 progress through the cast (pre-hit) part of the current action.
func cast_progress() -> float:
	var elapsed: float
	var cast: float
	if combatant.is_authority():
		if _action == null:
			return 0.0
		elapsed = _action.elapsed
		cast = _action.ability.cast_time
	else:
		elapsed = float(_view.get("ae", 0.0))
		cast = float(_view.get("ac", 0.0))
	return 1.0 if cast <= 0.0 else clampf(elapsed / cast, 0.0, 1.0)


func current_cast_time() -> float:
	if combatant.is_authority():
		return _action.ability.cast_time if _action else 0.0
	return float(_view.get("ac", 0.0))


func slot_progress(slot: int) -> float:
	if not combatant.is_authority():
		var cd: PackedFloat32Array = _view.get("cd", PackedFloat32Array())
		return cd[slot] if slot < cd.size() else 0.0
	var ab := slot_ability(slot)
	if ab == null:
		return 0.0
	var state: CooldownState = _cooldowns.get(ab)
	return ab.cooldown.progress(state, self) if ab.cooldown and state else 1.0


func open_cancel_type() -> int:
	if combatant.is_authority():
		return cancel_type_open if cancel_window_left > 0.0 else NONE
	return int(_view.get("cw", NONE))


## 0..1 progress of the stand-still windup before the next auto-attack.
func windup_ratio() -> float:
	var w := current_weapon()
	if w == null or w.auto_windup <= 0.0:
		return 1.0
	var v := windup if combatant.is_authority() else float(_view.get("wu", 0.0))
	return clampf(v / w.auto_windup, 0.0, 1.0)


func chain_length() -> int:
	var w := current_weapon()
	return w.auto_chain.size() if w else 0


func swap_ratio() -> float:
	var left := swap_cooldown if combatant.is_authority() else float(_view.get("sw", 0.0))
	return clampf(1.0 - left / WEAPON_SWAP_COOLDOWN, 0.0, 1.0)


# --- replication ------------------------------------------------------------------------

func get_net_state() -> Dictionary:
	var cd := PackedFloat32Array()
	for i in CombatTypes.SLOT_COUNT:
		cd.append(slot_progress(i))
	var a := _action
	return {
		"w": active_weapon, "c": chain_index, "sg": special_gauge, "sw": swap_cooldown, "cd": cd,
		"cw": open_cancel_type(), "wu": windup,
		"a": String(a.ability.id) if a else "", "an": a.ability.display_name if a else "",
		"au": a.is_auto if a else false, "ae": a.elapsed if a else 0.0, "ac": a.ability.cast_time if a else 0.0,
	}


func apply_net_state(s: Dictionary) -> void:
	_view = s
	active_weapon = clampi(int(s.get("w", 0)), 0, maxi(weapons.size() - 1, 0))
	chain_index = int(s.get("c", 0))
	special_gauge = float(s.get("sg", 0.0))


# --- internals ----------------------------------------------------------------------------

func _ensure_states() -> void:
	var all: Array[AbilityDef] = []
	for w in weapons:
		if w:
			all.append_array(w.arts)
			all.append(w.special)
	if combatant.class_kit:
		all.append_array(combatant.class_kit.arts)
	if combatant.def.ai_rotation:
		for entry in combatant.def.ai_rotation.entries:
			if entry:
				all.append(entry.ability)
	_owned.clear()
	for ab in all:
		if ab == null:
			continue
		_owned[ab] = true
		if ab.cooldown and not _cooldowns.has(ab):
			_cooldowns[ab] = ab.cooldown.create_state()


func _tick_timers(delta: float) -> void:
	for ab: AbilityDef in _cooldowns:
		ab.cooldown.tick(_cooldowns[ab], delta)
	gcd_remaining = maxf(0.0, gcd_remaining - delta)
	swap_cooldown = maxf(0.0, swap_cooldown - delta)
	if cancel_window_left > 0.0:
		cancel_window_left -= delta
		if cancel_window_left <= 0.0:
			_close_cancel_window()


func _update_auto(delta: float) -> void:
	if combatant.is_moving() and (_action == null or _action.is_auto):
		if _action:
			_end_action()
		_reset_chain(true)
		_close_cancel_window()
		return
	if _action:
		return
	var target := _auto_target()
	if target == null:
		windup = 0.0
		return
	windup += delta
	var w := current_weapon()
	if windup >= w.auto_windup:
		_begin_action(w.auto_chain[chain_index % w.auto_chain.size()], true, target, NONE)


func _auto_target() -> Combatant:
	var w := current_weapon()
	if w == null or w.auto_chain.is_empty():
		return null
	var t := Entities.get_entity(combatant.target_id)
	if t == null or t.is_dead or not combatant.is_hostile_to(t):
		return null
	var step := w.auto_chain[chain_index % w.auto_chain.size()]
	if step == null or combatant.edge_distance_to(t) > step.max_range:
		return null
	return t


func _resolve_target(ability: AbilityDef) -> Combatant:
	var t := Entities.get_entity(combatant.target_id)
	match ability.targeting:
		AbilityDef.Targeting.ENEMY:
			return t if t and not t.is_dead and combatant.is_hostile_to(t) else null
		AbilityDef.Targeting.ALLY:
			return t if t and not t.is_dead and t.team == combatant.team else combatant
	return null


func _begin_action(ability: AbilityDef, is_auto: bool, target: Combatant, cancel: int) -> void:
	var a := ActionState.new()
	a.ability = ability
	a.is_auto = is_auto
	a.target_id = target.entity_id if target else -1
	a.cancel_type = cancel
	a.weapon = current_weapon()
	if target and target != combatant:
		# Players face via their own controller; server-driven entities turn here.
		if combatant.def.controller != &"player":
			combatant.face_towards(target.global_position)
		var to_t := target.global_position - combatant.global_position
		to_t.y = 0.0
		a.forward = to_t.normalized() if to_t.length_squared() > 0.0001 else combatant.forward()
	else:
		a.forward = combatant.forward()
	a.origin = combatant.global_position if ability.area_origin == AbilityDef.AreaOrigin.SELF or target == null else target.global_position
	_action = a
	if not is_auto:
		combatant.action_locked = true
	EventBus.ability_started.emit(combatant.entity_id, ability.id, ability.cast_time, is_auto)
	if ability.telegraphed and ability.area:
		EventBus.telegraph_started.emit(combatant.entity_id, ability.id, ability.area.to_dict(), a.origin, a.forward, ability.cast_time)
	if ability.cast_time <= 0.0:
		_advance_action(0.0)


func _advance_action(delta: float) -> void:
	var a := _action
	a.elapsed += delta
	if not a.resolved and a.elapsed >= a.ability.cast_time:
		a.resolved = true
		_resolve(a)
		if _action != a:
			return
		_open_cancel_window(AUTO if a.is_auto else ART, a.ability.cancel_window)
	if a.elapsed >= a.ability.total_duration():
		_end_action()


func _end_action() -> void:
	var a := _action
	if a == null:
		return
	_action = null
	if not a.is_auto:
		combatant.action_locked = false
	if a.elapsed < a.ability.total_duration():
		EventBus.action_interrupted.emit(combatant.entity_id, a.ability.id)
	if not a.resolved and a.ability.telegraphed and a.ability.area:
		EventBus.telegraph_resolved.emit(combatant.entity_id, a.ability.id)


func _resolve(a: ActionState) -> void:
	var ab := a.ability
	var target := Entities.get_entity(a.target_id)
	var targets: Array[Combatant] = []
	if ab.area:
		var origin := a.origin
		var fwd := a.forward
		var frozen := ab.telegraphed or ab.area_origin == AbilityDef.AreaOrigin.TARGET_GROUND
		if not frozen:
			if ab.area_origin == AbilityDef.AreaOrigin.SELF or target == null:
				origin = combatant.global_position
			else:
				origin = target.global_position
			if target and target != combatant:
				var to_t := target.global_position - combatant.global_position
				to_t.y = 0.0
				if to_t.length_squared() > 0.0001:
					fwd = to_t.normalized()
		var pool := Entities.allies_of(combatant) if ab.area_affects_allies else Entities.hostiles_of(combatant)
		for c in pool:
			if ab.area.contains(origin, fwd, c.global_position, c.body_radius()):
				targets.append(c)
	else:
		match ab.targeting:
			AbilityDef.Targeting.SELF, AbilityDef.Targeting.NONE:
				targets.append(combatant)
			_:
				if target and not target.is_dead and combatant.edge_distance_to(target) <= ab.max_range + RESOLVE_RANGE_LEEWAY:
					targets.append(target)
	_apply_payload(a, targets, target)
	if a.is_auto:
		_on_auto_resolved(not targets.is_empty())
	EventBus.ability_resolved.emit(combatant.entity_id, ab.id)
	if ab.telegraphed and ab.area:
		EventBus.telegraph_resolved.emit(combatant.entity_id, ab.id)


func _apply_payload(a: ActionState, targets: Array[Combatant], main_target: Combatant) -> void:
	var ab := a.ability
	var cancel_mult := 1.0
	if a.cancel_type != NONE:
		cancel_mult = a.weapon.cancel_damage_multiplier if a.weapon else 1.25
	var triggered: Array[AbilityBonus] = []
	var self_ctx: EffectContext = null
	for t in targets:
		var ctx := _make_ctx(a, t, cancel_mult)
		var bonus_mult := 1.0
		var extra: Array[EffectDef] = []
		for b in ab.bonuses:
			if b and b.is_met(ctx):
				bonus_mult *= b.damage_multiplier
				extra.append_array(b.extra_effects)
				if not triggered.has(b):
					triggered.append(b)
		ctx.damage_multiplier = cancel_mult * bonus_mult
		for e in ab.effects + extra:
			if e and e.recipient == EffectDef.Recipient.TARGET:
				e.apply(ctx)
		if self_ctx == null:
			self_ctx = ctx
	if self_ctx == null:
		self_ctx = _make_ctx(a, main_target, cancel_mult)
	var self_effects: Array[EffectDef] = []
	self_effects.append_array(ab.effects)
	for b in triggered:
		self_effects.append_array(b.extra_effects)
	for e in self_effects:
		if e and e.recipient == EffectDef.Recipient.SELF:
			e.apply(self_ctx)
	for b in triggered:
		add_special(b.special_charge)
		EventBus.bonus_triggered.emit(combatant.entity_id, ab.id, b.bonus_name)


func _make_ctx(a: ActionState, target: Combatant, mult: float) -> EffectContext:
	var ctx := EffectContext.new()
	ctx.source = combatant
	ctx.target = target
	ctx.ability = a.ability
	ctx.ability_id = a.ability.id
	ctx.damage_multiplier = mult
	ctx.flags = {"cancel": a.cancel_type, "auto": a.is_auto}
	return ctx


func _on_auto_resolved(hit: bool) -> void:
	if hit:
		for ab: AbilityDef in _cooldowns:
			ab.cooldown.notify_auto_hit(_cooldowns[ab])
	var n := maxi(1, chain_length())
	chain_index = (chain_index + 1) % n
	EventBus.auto_chain_advanced.emit(combatant.entity_id, chain_index)


func _open_cancel_window(type: int, seconds: float) -> void:
	if seconds <= 0.0:
		return
	cancel_type_open = type
	cancel_window_left = seconds


func _close_cancel_window() -> void:
	cancel_type_open = NONE
	cancel_window_left = 0.0


func _reset_chain(include_windup: bool) -> void:
	chain_index = 0
	if include_windup:
		windup = 0.0


func _on_died() -> void:
	_end_action()
	_reset_chain(true)
	_close_cancel_window()
