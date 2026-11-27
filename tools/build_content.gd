extends Node
# PROTOTYPE: one-shot generator for the starter content in res://content/.
# Run:  godot --headless --path . res://tools/build_content.tscn
# (a scene, not --script, so autoload names resolve)
# It OVERWRITES content/*.tres. Once you start hand-editing content in the
# editor, stop using this script (or delete it).

const ROOT := "res://content/"


func _ready() -> void:
	var statuses := _build_statuses()
	var roles := _build_roles(statuses)
	_build_class_kits(roles, statuses)
	var weapons := _build_weapons(statuses)
	_build_combatants(weapons)
	print("Content built.")
	get_tree().quit(0)


# --- helpers ---------------------------------------------------------------------------

func _save(res: Resource, path: String) -> Resource:
	var full := ROOT + path
	DirAccess.make_dir_recursive_absolute(full.get_base_dir())
	var err := ResourceSaver.save(res, full)
	assert(err == OK, "save failed: %s" % full)
	res.take_over_path(full)
	return res


func _mod(stat: StringName, flat := 0.0, percent := 0.0, multiplier := 1.0) -> StatModifier:
	var m := StatModifier.new()
	m.stat = stat
	m.flat = flat
	m.percent = percent
	m.multiplier = multiplier
	return m


func _dmg(power: float) -> DamageEffect:
	var e := DamageEffect.new()
	e.power = power
	return e


func _status_fx(status: StatusDef, recipient := EffectDef.Recipient.TARGET) -> ApplyStatusEffect:
	var e := ApplyStatusEffect.new()
	e.status = status
	e.recipient = recipient
	return e


func _displace(direction: DisplaceEffect.Direction, distance: float, recipient := EffectDef.Recipient.SELF) -> DisplaceEffect:
	var e := DisplaceEffect.new()
	e.direction = direction
	e.distance = distance
	e.recipient = recipient
	return e


func _time_cd(seconds: float) -> TimeCooldown:
	var c := TimeCooldown.new()
	c.seconds = seconds
	return c


func _charge_cd(hits: int) -> AutoChargeCooldown:
	var c := AutoChargeCooldown.new()
	c.hits_required = hits
	return c


func _shape(kind: ShapeDef.Kind, radius := 5.0, extra := {}) -> ShapeDef:
	var s := ShapeDef.new()
	s.kind = kind
	s.radius = radius
	for k: String in extra:
		s.set(k, extra[k])
	return s


func _bonus(bonus_name: StringName, conditions: Array, mult := 1.0, special := 0.0, extra_effects: Array = []) -> AbilityBonus:
	var b := AbilityBonus.new()
	b.bonus_name = bonus_name
	b.conditions.assign(conditions)
	b.damage_multiplier = mult
	b.special_charge = special
	b.extra_effects.assign(extra_effects)
	return b


func _positional(side: PositionalCondition.Facing) -> PositionalCondition:
	var c := PositionalCondition.new()
	c.required = side
	return c


func _cancel(from: CancelCondition.From) -> CancelCondition:
	var c := CancelCondition.new()
	c.from = from
	return c


## props: any AbilityDef property; "effects"/"bonuses" are arrays.
func _ability(path: String, id: StringName, display_name: String, props: Dictionary) -> AbilityDef:
	var a := AbilityDef.new()
	a.id = id
	a.display_name = display_name
	for k: String in props:
		if k == "effects":
			a.effects.assign(props[k])
		elif k == "bonuses":
			a.bonuses.assign(props[k])
		else:
			a.set(k, props[k])
	return _save(a, "abilities/%s.tres" % path)


func _auto(path: String, id: StringName, display_name: String, power: float, reach: float, cast: float, recovery: float) -> AbilityDef:
	return _ability(path, id, display_name, {
		"max_range": reach, "cast_time": cast, "recovery": recovery, "cancel_window": 0.4,
		"on_gcd": false, "effects": [_dmg(power)],
	})


# --- statuses --------------------------------------------------------------------------

func _build_statuses() -> Dictionary:
	var out := {}
	var defs := [
		["guarded", "Guarded", false, 1.5, [_mod(&"damage_taken_mult", 0, 0, 0.7)], Color(0.4, 0.7, 1.0)],
		["bulwark", "Bulwark", false, 8.0, [_mod(&"damage_taken_mult", 0, 0, 0.5)], Color(0.6, 0.8, 1.0)],
		["empowered", "Empowered", false, 10.0, [_mod(&"attack", 0, 0.25)], Color(1.0, 0.6, 0.2)],
		["crippled", "Crippled", true, 6.0, [_mod(&"move_speed", 0, -0.4)], Color(0.6, 0.3, 0.8)],
		["sundered", "Sundered", true, 10.0, [_mod(&"defense", 0, -0.3)], Color(0.8, 0.3, 0.3)],
	]
	for d: Array in defs:
		var s := StatusDef.new()
		s.id = StringName(d[0])
		s.display_name = d[1]
		s.is_debuff = d[2]
		s.duration = d[3]
		s.modifiers.assign(d[4])
		s.color = d[5]
		out[d[0]] = _save(s, "statuses/%s.tres" % d[0])
	return out


# --- roles & class kits -----------------------------------------------------------------

func _build_roles(statuses: Dictionary) -> Dictionary:
	var tank := RoleDef.new()
	tank.id = &"tank"
	tank.display_name = "Tank"
	tank.color = Color(0.35, 0.65, 1.0)
	tank.stat_modifiers.assign([_mod(&"enmity_gen_mult", 0, 1.5), _mod(&"max_hp", 0, 0.3), _mod(&"defense", 0, 0.5)])
	tank.passive_enmity_per_second = 40.0
	tank.aura_shape = _shape(ShapeDef.Kind.CIRCLE, 6.0)
	tank.aura_status = statuses.guarded
	var attacker := RoleDef.new()
	attacker.id = &"attacker"
	attacker.display_name = "Attacker"
	attacker.color = Color(1.0, 0.45, 0.3)
	attacker.stat_modifiers.assign([_mod(&"damage_dealt_mult", 0, 0.2)])
	return {
		"tank": _save(tank, "roles/tank.tres"),
		"attacker": _save(attacker, "roles/attacker.tres"),
	}


func _build_class_kits(roles: Dictionary, statuses: Dictionary) -> void:
	var provoke_enmity := EnmityEffect.new()
	provoke_enmity.amount = 2000.0
	var guardian := ClassKitDef.new()
	guardian.id = &"guardian"
	guardian.display_name = "Guardian"
	guardian.role = roles.tank
	guardian.arts.assign([
		_ability("guardian/provoke", &"provoke", "Provoke", {
			"max_range": 15.0, "cast_time": 0.2, "recovery": 0.4, "cooldown": _time_cd(12.0),
			"effects": [provoke_enmity], "color": Color(0.4, 0.7, 1.0),
		}),
		_ability("guardian/shield_bash", &"shield_bash", "Shield Bash", {
			"max_range": 3.0, "cast_time": 0.3, "recovery": 0.5, "cooldown": _time_cd(8.0),
			"effects": [_dmg(1.2)],
			"bonuses": [_bonus(&"frontal_bash", [_positional(PositionalCondition.Facing.FRONT)], 1.2, 25.0)],
		}),
		_ability("guardian/bulwark", &"bulwark", "Bulwark", {
			"targeting": AbilityDef.Targeting.SELF, "cast_time": 0.2, "recovery": 0.4, "cooldown": _time_cd(20.0),
			"effects": [_status_fx(statuses.bulwark)],
			"bonuses": [_bonus(&"steadfast", [_cancel(CancelCondition.From.ANY)], 1.0, 20.0)],
		}),
	])
	_save(guardian, "class_kits/guardian.tres")

	var striker := ClassKitDef.new()
	striker.id = &"striker"
	striker.display_name = "Striker"
	striker.role = roles.attacker
	striker.arts.assign([
		_ability("striker/lunge", &"lunge", "Lunge", {
			"max_range": 7.0, "cast_time": 0.25, "recovery": 0.5, "cooldown": _time_cd(9.0),
			"effects": [_displace(DisplaceEffect.Direction.TOWARD_OTHER, 6.0), _dmg(1.3)],
			"bonuses": [_bonus(&"lunge_cancel", [_cancel(CancelCondition.From.AUTO)], 1.2, 25.0)],
		}),
		_ability("striker/sunder", &"sunder", "Sunder", {
			"max_range": 3.0, "cast_time": 0.35, "recovery": 0.5, "cooldown": _charge_cd(6),
			"effects": [_dmg(1.0), _status_fx(statuses.sundered)],
			"bonuses": [_bonus(&"back_sunder", [_positional(PositionalCondition.Facing.BACK)], 1.3, 30.0)],
		}),
		_ability("striker/adrenaline", &"adrenaline", "Adrenaline", {
			"targeting": AbilityDef.Targeting.SELF, "cast_time": 0.2, "recovery": 0.3, "cooldown": _time_cd(25.0),
			"effects": [_status_fx(statuses.empowered)],
		}),
	])
	_save(striker, "class_kits/striker.tres")


# --- weapons -------------------------------------------------------------------------

func _build_weapons(statuses: Dictionary) -> Dictionary:
	var special_cd := SpecialGaugeCooldown.new()

	var sword := WeaponKitDef.new()
	sword.id = &"sword"
	sword.display_name = "Sword"
	sword.color = Color(0.8, 0.85, 0.9)
	sword.auto_chain.assign([
		_auto("sword/auto_1", &"sword_auto_1", "Slash", 0.6, 3.0, 0.25, 0.45),
		_auto("sword/auto_2", &"sword_auto_2", "Cross Slash", 0.7, 3.0, 0.25, 0.45),
		_auto("sword/auto_3", &"sword_auto_3", "Finisher", 1.0, 3.0, 0.35, 0.65),
	])
	sword.arts.assign([
		_ability("sword/rising_slash", &"rising_slash", "Rising Slash", {
			"max_range": 3.0, "cast_time": 0.3, "recovery": 0.6, "cancel_window": 0.5, "cooldown": _time_cd(6.0),
			"effects": [_dmg(2.0)],
			"bonuses": [_bonus(&"cancel_edge", [_cancel(CancelCondition.From.ANY)], 1.3, 25.0)],
		}),
		_ability("sword/backstab_flurry", &"backstab_flurry", "Backstab Flurry", {
			"max_range": 3.0, "cast_time": 0.4, "recovery": 0.6, "cooldown": _time_cd(8.0),
			"effects": [_dmg(1.8)],
			"bonuses": [_bonus(&"back_attack", [_positional(PositionalCondition.Facing.BACK)], 1.5, 35.0)],
		}),
		_ability("sword/whirlwind", &"whirlwind", "Whirlwind", {
			"targeting": AbilityDef.Targeting.NONE, "area": _shape(ShapeDef.Kind.CIRCLE, 4.0),
			"area_origin": AbilityDef.AreaOrigin.SELF, "cast_time": 0.4, "recovery": 0.6, "cooldown": _charge_cd(5),
			"effects": [_dmg(1.5)],
			"bonuses": [_bonus(&"whirl_cancel", [_cancel(CancelCondition.From.AUTO)], 1.0, 20.0)],
		}),
	])
	sword.special = _ability("sword/blade_tempest", &"blade_tempest", "Blade Tempest", {
		"targeting": AbilityDef.Targeting.NONE, "area": _shape(ShapeDef.Kind.CIRCLE, 6.0),
		"area_origin": AbilityDef.AreaOrigin.SELF, "cast_time": 0.8, "recovery": 0.8, "cooldown": special_cd,
		"effects": [_dmg(6.0)],
	})
	_save(sword, "weapons/sword.tres")

	var bow := WeaponKitDef.new()
	bow.id = &"bow"
	bow.display_name = "Bow"
	bow.color = Color(0.6, 0.45, 0.3)
	bow.auto_chain.assign([
		_auto("bow/auto_1", &"bow_auto_1", "Quick Shot", 0.45, 18.0, 0.3, 0.4),
		_auto("bow/auto_2", &"bow_auto_2", "Quick Shot", 0.5, 18.0, 0.3, 0.4),
		_auto("bow/auto_3", &"bow_auto_3", "Twin Shot", 0.55, 18.0, 0.3, 0.4),
		_auto("bow/auto_4", &"bow_auto_4", "Power Shot", 0.8, 18.0, 0.45, 0.6),
	])
	bow.arts.assign([
		_ability("bow/piercing_arrow", &"piercing_arrow", "Piercing Arrow", {
			"max_range": 18.0, "area": _shape(ShapeDef.Kind.LINE, 0.0, {"length": 20.0, "width": 1.5}),
			"area_origin": AbilityDef.AreaOrigin.SELF, "cast_time": 0.4, "recovery": 0.5, "cooldown": _time_cd(7.0),
			"effects": [_dmg(1.6)],
			"bonuses": [_bonus(&"art_chain", [_cancel(CancelCondition.From.ART)], 1.4, 25.0)],
		}),
		_ability("bow/crippling_shot", &"crippling_shot", "Crippling Shot", {
			"max_range": 18.0, "cast_time": 0.3, "recovery": 0.4, "cooldown": _charge_cd(4),
			"effects": [_dmg(1.2), _status_fx(statuses.crippled)],
			"bonuses": [_bonus(&"flank_shot", [_positional(PositionalCondition.Facing.SIDE_OR_BACK)], 1.0, 30.0)],
		}),
		_ability("bow/evasive_leap", &"evasive_leap", "Evasive Leap", {
			"max_range": 18.0, "cast_time": 0.2, "recovery": 0.4, "cooldown": _time_cd(10.0),
			"effects": [_dmg(1.0), _displace(DisplaceEffect.Direction.AWAY_FROM_OTHER, 5.0)],
		}),
	])
	bow.special = _ability("bow/rain_of_arrows", &"rain_of_arrows", "Rain of Arrows", {
		"max_range": 18.0, "area": _shape(ShapeDef.Kind.CIRCLE, 5.0), "area_origin": AbilityDef.AreaOrigin.TARGET,
		"cast_time": 0.8, "recovery": 0.6, "cooldown": special_cd, "effects": [_dmg(5.0)],
	})
	_save(bow, "weapons/bow.tres")

	var fists := WeaponKitDef.new()
	fists.id = &"golem_fists"
	fists.display_name = "Golem Fists"
	fists.auto_windup = 0.8
	fists.auto_chain.assign([
		_auto("golem/auto_1", &"golem_auto_1", "Smash", 0.8, 3.0, 0.4, 1.0),
		_auto("golem/auto_2", &"golem_auto_2", "Hammer", 1.0, 3.0, 0.5, 1.1),
	])
	_save(fists, "weapons/golem_fists.tres")

	var claws := WeaponKitDef.new()
	claws.id = &"scrapling_claws"
	claws.display_name = "Claws"
	claws.auto_chain.assign([
		_auto("scrapling/auto_1", &"scrap_auto_1", "Scratch", 0.5, 2.5, 0.25, 0.6),
		_auto("scrapling/auto_2", &"scrap_auto_2", "Scratch", 0.5, 2.5, 0.25, 0.6),
		_auto("scrapling/auto_3", &"scrap_auto_3", "Rend", 0.8, 2.5, 0.35, 0.8),
	])
	_save(claws, "weapons/scrapling_claws.tres")
	return {"sword": sword, "bow": bow, "fists": fists, "claws": claws}


# --- combatants ---------------------------------------------------------------------------

func _enemy_aoe(path: String, id: StringName, display_name: String, shape: ShapeDef, origin: AbilityDef.AreaOrigin, cast: float, cooldown: float, power: float) -> AbilityDef:
	var cd := _time_cd(cooldown)
	return _ability(path, id, display_name, {
		"max_range": 25.0, "area": shape, "area_origin": origin, "telegraphed": true,
		"cast_time": cast, "recovery": 0.6, "on_gcd": false, "cooldown": cd, "effects": [_dmg(power)],
	})


func _entry(ability: AbilityDef, delay: float) -> RotationEntry:
	var e := RotationEntry.new()
	e.ability = ability
	e.initial_delay = delay
	return e


func _stats(hp: float, attack: float, defense: float, crit := 0.1, speed := 6.0) -> StatBlock:
	var s := StatBlock.new()
	s.max_hp = hp
	s.attack = attack
	s.defense = defense
	s.crit_rate = crit
	s.move_speed = speed
	return s


func _build_combatants(w: Dictionary) -> void:
	var player := CombatantDef.new()
	player.id = &"player"
	player.display_name = "Player"
	player.controller = &"player"
	player.stats = _stats(3000, 100, 50)
	player.weapons.assign([w.sword, w.bow])
	player.class_kit = load(ROOT + "class_kits/guardian.tres")
	player.body_color = Color(0.3, 0.55, 1.0)
	_save(player, "combatants/player.tres")

	var companion := CombatantDef.new()
	companion.id = &"companion"
	companion.display_name = "Companion"
	companion.controller = &"ally_ai"
	companion.stats = _stats(3000, 100, 50)
	companion.weapons.assign([w.sword, w.bow])
	companion.class_kit = load(ROOT + "class_kits/striker.tres")
	companion.body_color = Color(0.35, 0.85, 0.5)
	_save(companion, "combatants/companion.tres")

	var golem_rot := AbilityRotationDef.new()
	golem_rot.entries.assign([
		_entry(_enemy_aoe("golem/shockwave", &"shockwave", "Shockwave",
			_shape(ShapeDef.Kind.DONUT, 12.0, {"inner_radius": 4.0}), AbilityDef.AreaOrigin.SELF, 3.0, 22.0, 4.0), 16.0),
		_entry(_enemy_aoe("golem/charge_line", &"charge_line", "Rending Line",
			_shape(ShapeDef.Kind.LINE, 0.0, {"length": 14.0, "width": 3.0}), AbilityDef.AreaOrigin.SELF, 2.0, 15.0, 3.0), 12.0),
		_entry(_enemy_aoe("golem/cleave", &"cleave", "Cleave",
			_shape(ShapeDef.Kind.CONE, 9.0, {"angle_deg": 90.0}), AbilityDef.AreaOrigin.SELF, 2.0, 12.0, 3.5), 8.0),
		_entry(_enemy_aoe("golem/ground_slam", &"ground_slam", "Ground Slam",
			_shape(ShapeDef.Kind.CIRCLE, 5.0), AbilityDef.AreaOrigin.TARGET_GROUND, 2.5, 10.0, 3.0), 4.0),
	])
	_save(golem_rot, "rotations/golem.tres")
	var golem := CombatantDef.new()
	golem.id = &"ironhide_golem"
	golem.display_name = "Ironhide Golem"
	golem.team = Combatant.Team.ENEMIES
	golem.controller = &"enemy_ai"
	golem.stats = _stats(40000, 120, 80, 0.05, 4.0)
	golem.weapons.assign([w.fists])
	golem.ai_rotation = golem_rot
	golem.uses_enmity_table = true
	golem.aggro_radius = 14.0
	golem.respawn_delay = 10.0
	golem.body_color = Color(0.6, 0.25, 0.2)
	golem.body_radius = 1.2
	golem.body_height = 3.5
	_save(golem, "combatants/ironhide_golem.tres")

	var scrap_rot := AbilityRotationDef.new()
	scrap_rot.entries.assign([
		_entry(_enemy_aoe("scrapling/spit", &"spit", "Acid Spit",
			_shape(ShapeDef.Kind.CIRCLE, 3.0), AbilityDef.AreaOrigin.TARGET_GROUND, 1.8, 12.0, 2.0), 5.0),
	])
	_save(scrap_rot, "rotations/scrapling.tres")
	var scrap := CombatantDef.new()
	scrap.id = &"scrapling"
	scrap.display_name = "Scrapling"
	scrap.team = Combatant.Team.ENEMIES
	scrap.controller = &"enemy_ai"
	scrap.stats = _stats(6000, 80, 30, 0.05, 5.0)
	scrap.weapons.assign([w.claws])
	scrap.ai_rotation = scrap_rot
	scrap.uses_enmity_table = true
	scrap.aggro_radius = 10.0
	scrap.respawn_delay = 8.0
	scrap.body_color = Color(0.75, 0.55, 0.2)
	scrap.body_radius = 0.5
	scrap.body_height = 1.2
	_save(scrap, "combatants/scrapling.tres")
