extends Node
## Headless smoke test: scripted fights asserting the battle rules.
## Run: godot --headless --path . --fixed-fps 60 res://tests/smoke/smoke_test.tscn
## Exit code 0 = all passed. Prefer tests/run_smoke.sh (also greps for script errors).

const PLAYER_DEF := "res://content/combatants/player.tres"
const ALLY_DEF := "res://content/combatants/companion.tres"
const BOSS_DEF := "res://content/combatants/ironhide_golem.tres"
const STRIKER_KIT := "res://content/class_kits/striker.tres"
const ARENA_SCENE := "res://scenes/arena/arena.tscn"
const FPS := 60

var world: Node3D
var _failures: PackedStringArray = []
var _current := ""
var _events: Dictionary = {}  # signal name -> Array of arg arrays


func _ready() -> void:
	_record_events()
	_run.call_deferred()


func _run() -> void:
	var tests: Array[Callable] = [
		test_shapes, test_cooldown_rules, test_module_discovery, test_targeting,
		test_auto_windup_and_chain, test_movement_resets_chain, test_auto_cancel_keeps_chain,
		test_plain_art_resets_chain, test_art_cancel, test_positional_bonus_and_special,
		test_auto_charge_art, test_weapon_swap, test_art_roots, test_telegraph_hit_and_dodge,
		test_enmity_and_tank, test_tank_aura, test_death_and_respawn, test_intent_validation,
		test_animation_and_feedback, test_arena_battle,
	]
	var passed := 0
	for t in tests:
		_current = t.get_method()
		var before := _failures.size()
		_setup_world()
		await t.call()
		await _teardown_world()
		if _failures.size() == before:
			passed += 1
			print("  PASS  ", _current)
		else:
			print("  FAIL  ", _current)
	print("")
	for f in _failures:
		print("  - ", f)
	print("SMOKE RESULT: %d/%d passed" % [passed, tests.size()])
	get_tree().quit(0 if _failures.is_empty() else 1)


# --- tests -----------------------------------------------------------------------------

func test_shapes() -> void:
	var o := Vector3.ZERO
	var f := Vector3.FORWARD
	var circle := _shape(ShapeDef.Kind.CIRCLE, {"radius": 5.0})
	check(circle.contains(o, f, Vector3(3, 0, 3)), "circle contains inside point")
	check(not circle.contains(o, f, Vector3(6, 0, 0)), "circle excludes outside point")
	check(circle.contains(o, f, Vector3(5.3, 0, 0), 0.5), "circle counts body radius")
	var cone := _shape(ShapeDef.Kind.CONE, {"radius": 8.0, "angle_deg": 90.0})
	check(cone.contains(o, f, Vector3(0, 0, -5)), "cone hits in front")
	check(not cone.contains(o, f, Vector3(0, 0, 5)), "cone misses behind")
	check(not cone.contains(o, f, Vector3(5, 0, -1)), "cone misses outside angle")
	var line := _shape(ShapeDef.Kind.LINE, {"length": 10.0, "width": 2.0})
	check(line.contains(o, f, Vector3(0.5, 0, -9)), "line hits along length")
	check(not line.contains(o, f, Vector3(2, 0, -5)), "line misses beside")
	check(not line.contains(o, f, Vector3(0, 0, 3)), "line misses behind")
	var donut := _shape(ShapeDef.Kind.DONUT, {"radius": 10.0, "inner_radius": 4.0})
	check(donut.contains(o, f, Vector3(7, 0, 0)), "donut hits ring")
	check(not donut.contains(o, f, Vector3(1, 0, 0)), "donut safe inside")
	check(not donut.contains(o, f, Vector3(12, 0, 0)), "donut misses outside")
	var round_trip := ShapeDef.from_dict(donut.to_dict())
	check(round_trip.kind == donut.kind and is_equal_approx(round_trip.inner_radius, 4.0), "shape dict round trip")


func test_cooldown_rules() -> void:
	var t := TimeCooldown.new()
	t.seconds = 2.0
	var ts := t.create_state()
	check(t.is_ready(ts, null), "time cooldown starts ready")
	t.on_used(ts, null)
	check(not t.is_ready(ts, null), "time cooldown blocks after use")
	t.tick(ts, 2.0)
	check(t.is_ready(ts, null), "time cooldown ready after its duration")
	var c := AutoChargeCooldown.new()
	c.hits_required = 3
	var cs := c.create_state()
	c.on_used(cs, null)
	c.notify_auto_hit(cs)
	c.notify_auto_hit(cs)
	check(not c.is_ready(cs, null) and is_equal_approx(c.progress(cs, null), 2.0 / 3.0), "auto charge partial")
	c.notify_auto_hit(cs)
	check(c.is_ready(cs, null), "auto charge ready after N hits")


func test_module_discovery() -> void:
	var names := ModuleLoader.module_names()
	for m in ["combat", "targeting", "enmity", "telegraph", "roles", "ai", "input", "camera", "ui", "net", "steam", "animation", "feedback"]:
		check(names.has(m), "module '%s' discovered" % m)
	check(Services.has_service(&"net"), "net service registered")


func test_targeting() -> void:
	var p := spawn_player(Vector3(0, 0, 0))
	var near := spawn_dummy(Vector3(0, 0, -4))
	var far := spawn_dummy(Vector3(0, 0, -12))
	await frames(2)
	check(_intent({"type": &"set_target", "target": near.entity_id}).is_empty(), "set_target accepted")
	check(p.target_id == near.entity_id, "target set on server")
	check(not _intent({"type": &"set_target", "target": 9999}).is_empty(), "unknown target rejected")
	var sel := p.get_component(&"target_selector") as TargetSelector
	check(sel != null, "local player has a TargetSelector")
	if sel:
		sel.select(-1)
		check(sel.cycle(1) == near, "Tab picks nearest hostile first")
		check(sel.cycle(1) == far, "Tab cycles to the next hostile")
		check(sel.cycle(-1) == near, "Shift+Tab cycles back")
	far.die()
	check(not _intent({"type": &"set_target", "target": far.entity_id}).is_empty(), "dead target rejected")


func test_auto_windup_and_chain() -> void:
	var p := spawn_player(Vector3(0, 0, -2))
	var d := spawn_dummy(Vector3.ZERO)
	var combat := _combat(p)
	var w := combat.current_weapon()
	await frames(2)
	_clear_events()
	_intent({"type": &"set_target", "target": d.entity_id})
	var start := Entities.sim_time
	var first_hit := await wait_for(func() -> bool: return _damage_to(d.entity_id) > 0, 3.0)
	var elapsed := Entities.sim_time - start
	check(first_hit, "auto-attack lands while standing still")
	check(elapsed >= w.auto_windup, "first auto waits for the windup (%.2fs >= %.2fs)" % [elapsed, w.auto_windup])
	check(elapsed <= w.auto_windup + w.auto_chain[0].cast_time + 0.15, "first auto not delayed (%.2fs)" % elapsed)
	await wait_for(func() -> bool: return _events_of(&"auto_chain_advanced").size() >= w.auto_chain.size() + 1, 8.0)
	var steps: Array = []
	for e in _events_of(&"auto_chain_advanced"):
		if e[0] == p.entity_id:
			steps.append(e[1])
	check(steps.slice(0, 4) == [1, 2, 0, 1], "chain advances 1,2,3 then loops (got %s)" % [steps])


func test_movement_resets_chain() -> void:
	var p := spawn_player(Vector3(0, 0, -2))
	var d := spawn_dummy(Vector3.ZERO)
	var combat := _combat(p)
	await frames(2)
	_intent({"type": &"set_target", "target": d.entity_id})
	await wait_for(func() -> bool: return combat.chain_index == 1, 3.0)
	check(combat.chain_index == 1, "chain reached step 2")
	_clear_events()
	await move(p, Vector3(0.6, 0, 0), 30)
	check(combat.chain_index == 0, "moving resets the chain to step 1")
	check(_damage_to(d.entity_id) == 0, "no auto-attacks while moving")
	# After stopping, the windup must elapse again (no stutter-step).
	var stop_time := Entities.sim_time
	await wait_for(func() -> bool: return _damage_to(d.entity_id) > 0, 3.0)
	check(Entities.sim_time - stop_time >= combat.current_weapon().auto_windup, "windup restarts after moving")


func test_auto_cancel_keeps_chain() -> void:
	var p := spawn_player(Vector3(0, 0, -2))
	var d := spawn_dummy(Vector3.ZERO)
	var combat := _combat(p)
	await frames(2)
	_intent({"type": &"set_target", "target": d.entity_id})
	await wait_for(func() -> bool: return combat.chain_index == 1, 3.0)
	check(combat.open_cancel_type() == CombatTypes.CancelType.AUTO, "cancel window opens after an auto hit")
	_clear_events()
	check(_intent({"type": &"use_slot", "slot": CombatTypes.Slot.WEAPON_1}).is_empty(), "Rising Slash used in the window")
	var cancels := _events_of(&"cancel_performed")
	check(cancels.size() == 1 and cancels[0][1] == CombatTypes.CancelType.AUTO, "AUTO cancel performed")
	check(combat.chain_index == 1, "auto cancel keeps the chain position")
	await wait_for(func() -> bool: return _damage_to(d.entity_id) > 0, 2.0)
	check(_has_bonus(&"cancel_edge"), "cancel bonus triggered")
	check(combat.special_gauge > 0.0, "bonus charged the Special gauge")
	var art_damage := _damage_to(d.entity_id)
	# Expected: attack 100 * power 2.0 * cancel 1.25 * bonus 1.3, defense 50 -> x(100/150), role tank: no dmg mult.
	var expected := 100.0 * 2.0 * 1.25 * 1.3 * 100.0 / 150.0
	check(absf(art_damage - expected) <= 1.0, "cancel damage multiplier applied (%d vs %.0f)" % [art_damage, expected])
	# Next auto after the Art must be chain step 2 (index 1) -> advances to 2.
	_clear_events()
	await wait_for(func() -> bool: return not _events_of(&"auto_chain_advanced").is_empty(), 3.0)
	var adv := _events_of(&"auto_chain_advanced")
	check(not adv.is_empty() and adv[0][1] == 2, "chain resumes at step 2 after the cancel")


func test_plain_art_resets_chain() -> void:
	var p := spawn_player(Vector3(0, 0, -2))
	var d := spawn_dummy(Vector3.ZERO)
	var combat := _combat(p)
	await frames(2)
	_intent({"type": &"set_target", "target": d.entity_id})
	await wait_for(func() -> bool: return combat.chain_index == 2, 4.0)
	check(combat.chain_index == 2, "chain reached step 3")
	_intent({"type": &"set_target", "target": -1})
	await seconds(1.0)
	check(combat.open_cancel_type() == CombatTypes.CancelType.NONE, "cancel window expired")
	_intent({"type": &"set_target", "target": d.entity_id})
	_clear_events()
	check(_intent({"type": &"use_slot", "slot": CombatTypes.Slot.WEAPON_1}).is_empty(), "plain Art used")
	check(_events_of(&"cancel_performed").is_empty(), "no cancel outside the window")
	check(combat.chain_index == 0, "plain Art resets the chain to step 1")
	await wait_for(func() -> bool: return _damage_to(d.entity_id) > 0, 2.0)
	var expected := 100.0 * 2.0 * 100.0 / 150.0
	check(absf(_damage_to(d.entity_id) - expected) <= 1.0, "plain Art has no cancel multiplier")


func test_art_cancel() -> void:
	var p := spawn_player(Vector3(0, 0, -2))
	var d := spawn_dummy(Vector3.ZERO)
	var combat := _combat(p)
	await frames(2)
	_intent({"type": &"set_target", "target": d.entity_id})
	check(_intent({"type": &"use_slot", "slot": CombatTypes.Slot.WEAPON_1}).is_empty(), "first Art used")
	check(_intent({"type": &"use_slot", "slot": CombatTypes.Slot.CLASS_2}) == "busy", "second Art blocked before the first hits")
	await wait_for(func() -> bool: return combat.open_cancel_type() == CombatTypes.CancelType.ART, 2.0)
	_clear_events()
	check(_intent({"type": &"use_slot", "slot": CombatTypes.Slot.CLASS_2}).is_empty(), "Shield Bash used in the Art window")
	var cancels := _events_of(&"cancel_performed")
	check(cancels.size() == 1 and cancels[0][1] == CombatTypes.CancelType.ART, "ART cancel performed")


func test_positional_bonus_and_special() -> void:
	# Dummy faces -Z (forward). Player at +Z is behind it.
	var p := spawn_player(Vector3(0, 0, 2))
	var d := spawn_dummy(Vector3.ZERO)
	var combat := _combat(p)
	await frames(2)
	_intent({"type": &"set_target", "target": d.entity_id})
	_clear_events()
	check(_intent({"type": &"use_slot", "slot": CombatTypes.Slot.WEAPON_2}).is_empty(), "Backstab Flurry used from behind")
	await wait_for(func() -> bool: return _damage_to(d.entity_id) > 0, 2.0)
	check(_has_bonus(&"back_attack"), "back attack bonus triggered")
	check(is_equal_approx(combat.special_gauge, 35.0), "back attack charged 35 Special")
	check(_intent({"type": &"use_slot", "slot": CombatTypes.Slot.SPECIAL}) == "cooldown", "Special locked until gauge is full")
	await seconds(1.2)
	combat.special_gauge = CombatComponent.SPECIAL_GAUGE_MAX  # test hook
	check(_intent({"type": &"use_slot", "slot": CombatTypes.Slot.SPECIAL}).is_empty(), "Special usable at full gauge")
	check(combat.special_gauge == 0.0, "Special consumes the gauge")
	# Front: no back bonus.
	var p2 := spawn_player(Vector3(2, 0, -2.5), 7)
	_clear_events()
	var c2 := _combat(p2)
	p2.target_id = d.entity_id
	check(c2.try_use_ability(c2.slot_ability(CombatTypes.Slot.WEAPON_2)).is_empty(), "Backstab used from the side/front")
	await wait_for(func() -> bool: return _damage_to(d.entity_id) > 0, 2.0)
	check(not _has_bonus(&"back_attack"), "no back bonus when not behind")


func test_auto_charge_art() -> void:
	var p := spawn_player(Vector3(0, 0, -2))
	var d := spawn_dummy(Vector3.ZERO)
	var combat := _combat(p)
	await frames(2)
	_intent({"type": &"set_target", "target": d.entity_id})
	check(_intent({"type": &"use_slot", "slot": CombatTypes.Slot.WEAPON_3}).is_empty(), "Whirlwind starts charged")
	await wait_for(func() -> bool: return not combat.is_casting_art(), 2.0)
	check(_intent({"type": &"use_slot", "slot": CombatTypes.Slot.WEAPON_3}) == "cooldown", "Whirlwind needs auto hits to recharge")
	await wait_for(func() -> bool: return combat.slot_progress(CombatTypes.Slot.WEAPON_3) >= 1.0, 10.0)
	check(combat.slot_progress(CombatTypes.Slot.WEAPON_3) >= 1.0, "Whirlwind recharged by 5 auto hits")


func test_weapon_swap() -> void:
	var p := spawn_player(Vector3(0, 0, -2))
	var d := spawn_dummy(Vector3.ZERO)
	var combat := _combat(p)
	await frames(2)
	_intent({"type": &"set_target", "target": d.entity_id})
	check(_intent({"type": &"use_slot", "slot": CombatTypes.Slot.WEAPON_1}).is_empty(), "sword Art used before swap")
	check(_intent({"type": &"swap_weapon"}) == "busy", "cannot swap while rooted by an Art")
	await wait_for(func() -> bool: return not combat.is_casting_art(), 2.0)
	combat.special_gauge = 40.0
	var sword_art := combat.slot_ability(CombatTypes.Slot.WEAPON_1)
	check(_intent({"type": &"swap_weapon"}).is_empty(), "swap accepted")
	check(combat.current_weapon().id == &"bow", "bow is now active")
	check(combat.slot_ability(CombatTypes.Slot.WEAPON_1) != sword_art, "weapon Arts swapped with the kit")
	check(combat.slot_ability(CombatTypes.Slot.CLASS_1) == p.class_kit.arts[0], "class Arts unchanged")
	check(combat.chain_index == 0, "swap resets the chain")
	check(is_equal_approx(combat.special_gauge, 40.0), "Special gauge is shared across weapons")
	check(_intent({"type": &"swap_weapon"}) == "cooldown", "swap has a cooldown")
	await seconds(CombatComponent.WEAPON_SWAP_COOLDOWN + 0.1)
	check(_intent({"type": &"swap_weapon"}).is_empty(), "swap back after cooldown")
	check(combat.slot_progress(CombatTypes.Slot.WEAPON_1) >= 1.0, "stowed sword Art cooldown kept ticking")


func test_art_roots() -> void:
	var p := spawn_player(Vector3(0, 0, -2))
	var d := spawn_dummy(Vector3.ZERO)
	await frames(2)
	_intent({"type": &"set_target", "target": d.entity_id})
	_intent({"type": &"use_slot", "slot": CombatTypes.Slot.WEAPON_1})
	check(p.action_locked, "Art roots the user")
	await seconds(1.0)
	check(not p.action_locked, "root ends after cast + recovery")
	# Lunge displaces but must not count as movement (chain survives).
	p.set_class_kit(load(STRIKER_KIT))
	var combat := _combat(p)
	p.teleport(Vector3(0, 0, -6))
	await frames(2)
	check(_intent({"type": &"use_slot", "slot": CombatTypes.Slot.CLASS_1}).is_empty(), "Lunge used")
	await wait_for(func() -> bool: return not combat.is_casting_art(), 2.0)
	check(p.edge_distance_to(d) < 1.0, "Lunge moved the user next to the target")
	check(not p.is_moving(), "displacement does not count as player movement")


func test_telegraph_hit_and_dodge() -> void:
	var p := spawn_player(Vector3(0, 0, 6))
	var boss := spawn(_def(BOSS_DEF, {"controller": &"none"}), Vector3.ZERO, 1)
	var combat := _combat(boss)
	var slam: AbilityDef = boss.def.ai_rotation.entries[3].ability
	await frames(2)
	boss.target_id = p.entity_id
	_clear_events()
	check(combat.try_use_ability(slam).is_empty(), "boss starts Ground Slam")
	var tele := _events_of(&"telegraph_started")
	check(tele.size() == 1 and tele[0][2].get("k") == ShapeDef.Kind.CIRCLE, "telegraph_started with circle shape")
	var telegraph_module := ModuleLoader.get_module(&"telegraph")
	await frames(2)
	check(telegraph_module.active_count() == 1, "telegraph decal drawn")
	await wait_for(func() -> bool: return not _events_of(&"telegraph_resolved").is_empty(), 4.0)
	check(_damage_to(p.entity_id) > 0, "standing in the AoE gets you hit")
	await seconds(1.0)
	await frames(15)
	check(telegraph_module.active_count() == 0, "decal removed after resolve")
	# Dodge: same cast, player walks out during the cast.
	_clear_events()
	await seconds(10.5)  # Ground Slam cooldown
	check(combat.try_use_ability(slam).is_empty(), "boss casts Ground Slam again")
	await move(p, Vector3(0.25, 0, 0), 40)  # 10 m sideways, well outside r=5
	await wait_for(func() -> bool: return not _events_of(&"telegraph_resolved").is_empty(), 4.0)
	check(_damage_to(p.entity_id) == 0, "leaving the telegraph dodges it")
	# Shapes of every boss AoE exist and are telegraphed.
	var kinds := {}
	for entry in boss.def.ai_rotation.entries:
		check(entry.ability.telegraphed, "%s is telegraphed" % entry.ability.id)
		kinds[entry.ability.area.kind] = true
	check(kinds.size() == 4, "boss uses circle, cone, line and donut")


func test_enmity_and_tank() -> void:
	var tank := spawn_player(Vector3(0, 0, -3))
	var striker := spawn(_def(ALLY_DEF, {"controller": &"none"}), Vector3(0, 0, 3), 1)
	var enemy := spawn_dummy(Vector3.ZERO)
	await frames(2)
	var table := enemy.get_component(&"enmity") as EnmityTable
	check(table != null, "enemy has an enmity table")
	check(tank.stats.get_stat(&"enmity_gen_mult") > striker.stats.get_stat(&"enmity_gen_mult"), "tank role raises enmity generation")
	enemy.apply_damage(1500.0, striker, &"test")
	enemy.apply_damage(900.0, tank, &"test")
	check(table.top_target() == tank, "tank holds aggro despite dealing less damage")
	var before := table.get_threat(tank.entity_id)
	await seconds(1.0)
	check(table.get_threat(tank.entity_id) > before + 30.0, "tank generates passive enmity over time")
	var striker_threat := table.get_threat(striker.entity_id)
	await seconds(0.5)
	check(is_equal_approx(table.get_threat(striker.entity_id), striker_threat), "attacker has no passive enmity")


func test_tank_aura() -> void:
	var tank := spawn_player(Vector3.ZERO)
	var inside := spawn(_def(ALLY_DEF, {"controller": &"none"}), Vector3(3, 0, 0), 1)
	var outside := spawn(_def(ALLY_DEF, {"controller": &"none"}), Vector3(15, 0, 0), 1)
	var enemy := spawn_dummy(Vector3(0, 0, -10))
	await seconds(1.0)
	check(inside.statuses.has(&"guarded"), "ally inside the tank circle is Guarded")
	check(not outside.statuses.has(&"guarded"), "ally outside is not Guarded")
	check(tank.statuses.has(&"guarded"), "tank is inside its own circle")
	var a := inside.apply_damage(1000.0, enemy, &"test")
	var b := outside.apply_damage(1000.0, enemy, &"test")
	check(a < b and absf(float(a) / b - 0.7) < 0.02, "circle mitigates damage by 30%% (%d vs %d)" % [a, b])


func test_death_and_respawn() -> void:
	var p := spawn_player(Vector3(4, 0, 4))
	var enemy := spawn_dummy(Vector3.ZERO)
	await frames(2)
	_clear_events()
	p.apply_damage(1e9, enemy, &"test")
	check(p.is_dead, "lethal damage kills")
	check(_events_of(&"combatant_died").size() == 1, "death event emitted")
	check(not _intent({"type": &"use_slot", "slot": 0}).is_empty(), "dead players cannot use Arts")
	p.teleport(Vector3(10, 0, 10))
	await seconds(p.def.respawn_delay + 0.2)
	check(not p.is_dead and p.hp == p.max_hp(), "respawned at full HP")
	check(p.global_position.distance_to(Vector3(4, 0, 4)) < 0.1, "respawned at spawn point")


func test_intent_validation() -> void:
	var p := spawn_player(Vector3.ZERO)
	await frames(2)
	check(_intent({"type": &"use_slot", "slot": 99}) == "slot out of range", "slot range checked")
	check(_intent({"type": &"use_slot"}) != "", "missing field rejected")
	check(_intent({"type": &"use_slot", "slot": "1"}) != "", "mistyped field rejected")
	check(_intent({"type": &"use_slot", "slot": 1, "actor": 5}) == "unexpected fields", "extra fields rejected")
	check(_intent({"type": &"teleport"}) == "unknown intent type", "unknown intent rejected")
	check(Intents.receive(424242, {"type": &"swap_weapon"}) == "peer owns no actor", "peers can only act as their own entity")
	var limiter := IntentRateLimiter.new()
	var allowed := 0
	for i in 40:
		if limiter.allow(5, 0.0):
			allowed += 1
	check(allowed == int(IntentRateLimiter.CAPACITY), "rate limiter caps bursts (%d)" % allowed)
	check(p != null, "player alive")


# PROTOTYPE: covers the throwaway animation/feedback modules; delete with them.
func test_animation_and_feedback() -> void:
	if ModuleLoader.get_module(&"animation") == null or ModuleLoader.get_module(&"feedback") == null:
		return
	var p := spawn_player(Vector3(0, 0, -2))
	var d := spawn_dummy(Vector3.ZERO)
	await frames(3)
	var pp := p.get_component(&"puppet")
	var dp := d.get_component(&"puppet")
	check(pp != null and dp != null, "every combatant gets a puppet")
	check(not p.fallback_body.visible, "puppet hides the fallback capsule")
	check(Services.has_service(&"floating_text") and Services.has_service(&"feedback_settings"), "feedback services registered")
	_intent({"type": &"set_target", "target": d.entity_id})
	d.target_id = p.entity_id
	await frames(3)
	check(_find_label("!") != null, "enemy targeting you shows a ! cue")
	var labels_before := _count_labels()
	check(_intent({"type": &"use_slot", "slot": CombatTypes.Slot.WEAPON_1}).is_empty(), "Art used")
	await frames(1)
	check(pp.is_playing() and pp.current_style() == AnimStyles.Style.OVERHEAD, "Rising Slash plays the overhead swing")
	await wait_for(func() -> bool: return _damage_to(d.entity_id) > 0, 2.0)
	await frames(2)
	check(dp._flash > 0.0 or dp._flinch > 0.0, "hit target flashes / flinches")
	check(_count_labels() > labels_before, "damage number spawned")
	await seconds(1.0)
	check(not pp.is_playing(), "clip ends after recovery")
	# Auto cancel produces a callout.
	await wait_for(func() -> bool: return _combat(p).open_cancel_type() == CombatTypes.CancelType.AUTO, 4.0)
	_intent({"type": &"use_slot", "slot": CombatTypes.Slot.CLASS_2})
	await frames(2)
	check(_find_label("AUTO CANCEL!") != null, "AUTO CANCEL! callout shown")
	# Settings toggle hit-stop off.
	var settings: Resource = Services.get_service(&"feedback_settings")
	settings.set(&"hitstop", false)
	dp._hitstop = 0.0
	d.apply_damage(10.0, p, &"test")
	check(dp._hitstop == 0.0, "hit-stop respects the settings toggle")
	settings.set(&"hitstop", true)
	# Telegraph outline + death topple.
	var boss := spawn(_def(BOSS_DEF, {"controller": &"none"}), Vector3(0, 0, -12), 1)
	await frames(2)
	boss.target_id = p.entity_id
	_combat(boss).try_use_ability(boss.def.ai_rotation.entries[3].ability)
	await frames(2)
	var outline := ModuleLoader.get_module(&"feedback").get_children().filter(func(n: Node) -> bool: return n is TelegraphOutline)
	check(not outline.is_empty() and outline[0]._active.size() == 1, "telegraph outline drawn")
	d.die()
	await seconds(0.6)
	check(dp._root.rotation.x > 1.0, "dead combatant topples over")


func _count_labels() -> int:
	return world.find_children("*", "Label3D", true, false).size()


func _find_label(text: String) -> Label3D:
	for l in world.find_children("*", "Label3D", true, false):
		if (l as Label3D).text.contains(text) and (l as Label3D).visible:
			return l
	return null


func test_arena_battle() -> void:
	world.queue_free()
	await frames(1)
	var arena: Node3D = load(ARENA_SCENE).instantiate()
	add_child(arena)
	await frames(5)
	var enemies := 0
	for e in Entities.all():
		if e.team == Combatant.Team.ENEMIES:
			enemies += 1
	check(enemies == 3, "arena spawned boss + 2 mobs (%d)" % enemies)
	var me := Entities.local_player()
	check(me != null, "arena spawned the local player")
	var boss: Combatant = null
	for e in Entities.all():
		if e.def.id == &"ironhide_golem":
			boss = e
	check(boss != null, "boss present")
	if me == null or boss == null:
		arena.queue_free()
		return
	_clear_events()
	me.teleport(boss.global_position + Vector3(0, 0, 5))
	_intent({"type": &"set_target", "target": boss.entity_id})
	await seconds(22.0)
	check(_damage_to(boss.entity_id) > 0, "boss took damage")
	check(not _events_of(&"telegraph_started").is_empty(), "boss cast telegraphed AoEs")
	var companion_hits := 0
	for e in _events_of(&"damage_dealt"):
		var src := Entities.get_entity(e[0])
		if src and src.def.controller == &"ally_ai":
			companion_hits += 1
	check(companion_hits > 0, "companion joined the fight")
	_intent({"type": &"switch_role"})
	check(me.class_kit.id == &"striker", "debug role switch works")
	arena.queue_free()
	await frames(2)


# --- helpers ------------------------------------------------------------------------------

func check(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append("%s: %s" % [_current, msg])


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func seconds(t: float) -> void:
	await frames(ceili(t * FPS))


func wait_for(cond: Callable, timeout: float) -> bool:
	var limit := ceili(timeout * FPS)
	for i in limit:
		if cond.call():
			return true
		await get_tree().physics_frame
	return cond.call()


## Moves the body by step each frame for n frames (simulates walking).
func move(c: Combatant, step: Vector3, n: int) -> void:
	for i in n:
		c.global_position += step
		await get_tree().physics_frame
	await frames(1)


func spawn(def: CombatantDef, pos: Vector3, owner_peer: int) -> Combatant:
	var c := Combatant.new()
	c.setup(def, owner_peer)
	c.position = pos
	world.add_child(c)
	return c


func spawn_player(pos: Vector3, owner_peer := 1) -> Combatant:
	var def := _def(PLAYER_DEF, {})
	def.stats.crit_rate = 0.0
	return spawn(def, pos, owner_peer)


func spawn_dummy(pos: Vector3) -> Combatant:
	var def := CombatantDef.new()
	def.id = &"dummy"
	def.display_name = "Dummy"
	def.team = Combatant.Team.ENEMIES
	def.stats = StatBlock.new()
	def.stats.max_hp = 1e7
	def.stats.defense = 50.0
	def.stats.crit_rate = 0.0
	def.uses_enmity_table = true
	def.respawn_delay = -1.0
	def.body_radius = 0.5
	return spawn(def, pos, 1)


func _def(path: String, overrides: Dictionary) -> CombatantDef:
	var def := (load(path) as CombatantDef).duplicate() as CombatantDef
	def.stats = def.stats.duplicate()
	for k: String in overrides:
		def.set(k, overrides[k])
	return def


func _combat(c: Combatant) -> CombatComponent:
	return c.get_component(&"combat") as CombatComponent


func _intent(intent: Dictionary) -> String:
	return Intents.receive(multiplayer.get_unique_id(), intent)


func _shape(kind: ShapeDef.Kind, props: Dictionary) -> ShapeDef:
	var s := ShapeDef.new()
	s.kind = kind
	for k: String in props:
		s.set(k, props[k])
	return s


func _setup_world() -> void:
	world = Node3D.new()
	world.name = "TestWorld"
	add_child(world)
	Entities.world_root = world
	_clear_events()


func _teardown_world() -> void:
	if is_instance_valid(world):
		world.queue_free()
	await frames(2)


func _record_events() -> void:
	for sig in EventBus.get_signal_list():
		var sig_name: StringName = sig.name
		var argc: int = sig.args.size()
		_events[sig_name] = []
		match argc:
			1: EventBus.connect(sig_name, func(a): _events[sig_name].append([a]))
			2: EventBus.connect(sig_name, func(a, b): _events[sig_name].append([a, b]))
			3: EventBus.connect(sig_name, func(a, b, c): _events[sig_name].append([a, b, c]))
			4: EventBus.connect(sig_name, func(a, b, c, d): _events[sig_name].append([a, b, c, d]))
			5: EventBus.connect(sig_name, func(a, b, c, d, e): _events[sig_name].append([a, b, c, d, e]))
			6: EventBus.connect(sig_name, func(a, b, c, d, e, f): _events[sig_name].append([a, b, c, d, e, f]))


func _clear_events() -> void:
	for k in _events:
		_events[k] = []


func _events_of(sig_name: StringName) -> Array:
	return _events.get(sig_name, [])


func _damage_to(id: int) -> int:
	var total := 0
	for e in _events_of(&"damage_dealt"):
		if e[1] == id:
			total += e[2]
	return total


func _has_bonus(bonus_name: StringName) -> bool:
	for e in _events_of(&"bonus_triggered"):
		if e[2] == bonus_name:
			return true
	return false
