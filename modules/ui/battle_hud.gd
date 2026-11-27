class_name BattleHud
extends CanvasLayer
## PROTOTYPE HUD built from plain Controls: player/party frames, target frame
## with cast bar, hotbar with cooldown sweeps, chain pips, cancel prompt,
## Special gauge, weapon swap, event feed and floating damage numbers.
## Reads the local player's components through duck typing; tolerates any missing.

const SLOT_KEYS := ["1 / X", "2 / Y", "3 / B", "R / A", "4 / Up", "5 / Right", "6 / Down"]
const SLOT_SIZE := Vector2(96, 64)
const FEED_LINES := 7

var _player_label: Label
var _player_hp: ProgressBar
var _status_label: Label
var _party_label: Label
var _target_box: VBoxContainer
var _target_label: Label
var _target_hp: ProgressBar
var _cast_bar: ProgressBar
var _cast_label: Label
var _slots: Array[Dictionary] = []
var _swap_slot: Dictionary
var _chain_label: Label
var _cancel_label: Label
var _special_bar: ProgressBar
var _weapon_label: Label
var _feed_label: Label
var _feed: PackedStringArray = []


func _ready() -> void:
	layer = 10
	_build()
	EventBus.damage_dealt.connect(_on_damage)
	EventBus.healed.connect(_on_healed)
	EventBus.cancel_performed.connect(_on_cancel)
	EventBus.bonus_triggered.connect(_on_bonus)
	EventBus.weapon_swapped.connect(_on_swapped)
	EventBus.combatant_died.connect(_on_died)


func _process(_delta: float) -> void:
	var me := Entities.local_player()
	visible = me != null
	if me == null:
		return
	var kit := me.class_kit
	var role_name := kit.role.display_name if kit and kit.role else "-"
	_player_label.text = "%s  [%s / %s]%s" % [me.def.display_name, kit.display_name if kit else "-", role_name, "  (DEAD)" if me.is_dead else ""]
	_player_hp.value = me.hp_ratio() * 100.0
	_status_label.text = "Status: " + (", ".join(PackedStringArray(me.status_ids())) if not me.status_ids().is_empty() else "-")
	_update_party(me)
	_update_target(me)
	_update_combat(me)


# --- updates -------------------------------------------------------------------------

func _update_party(me: Combatant) -> void:
	var lines := PackedStringArray()
	for a in Entities.allies_of(me, false, false):
		lines.append("%s  %d / %d" % [a.def.display_name, a.hp, a.max_hp()])
	_party_label.text = "Party\n" + "\n".join(lines) if not lines.is_empty() else ""


func _update_target(me: Combatant) -> void:
	var t := Entities.get_entity(me.target_id)
	_target_box.visible = t != null
	if t == null:
		return
	var tot := Entities.get_entity(t.target_id)
	_target_label.text = "%s   %d / %d%s" % [t.def.display_name, t.hp, t.max_hp(), ("   >> " + tot.def.display_name) if tot else ""]
	_target_hp.value = t.hp_ratio() * 100.0
	var tc := t.get_component(&"combat")
	var casting: bool = tc != null and tc.is_casting_art() and tc.current_cast_time() > 0.0
	_cast_bar.visible = casting
	_cast_label.visible = casting
	if casting:
		_cast_bar.value = tc.cast_progress() * 100.0
		_cast_label.text = "Casting: " + tc.current_action_name()


func _update_combat(me: Combatant) -> void:
	var c := me.get_component(&"combat")
	if c == null:
		return
	var w: WeaponKitDef = c.current_weapon()
	var open: int = c.open_cancel_type()
	for i in _slots.size():
		var slot := _slots[i]
		var ab: AbilityDef = c.slot_ability(i)
		var p: float = c.slot_progress(i)
		(slot.name as Label).text = ab.display_name if ab else "-"
		var shade := slot.shade as ColorRect
		shade.size = Vector2(SLOT_SIZE.x, SLOT_SIZE.y * (1.0 - p))
		var ready := ab != null and p >= 1.0
		(slot.panel as Panel).self_modulate = Color(1.4, 1.2, 0.4) if ready and open != CombatTypes.CancelType.NONE else (Color.WHITE if ready else Color(0.6, 0.6, 0.6))
	var sp: float = c.swap_ratio()
	(_swap_slot.shade as ColorRect).size = Vector2(SLOT_SIZE.x, SLOT_SIZE.y * (1.0 - sp))
	(_swap_slot.name as Label).text = "Swap"
	var n: int = c.chain_length()
	var pips := ""
	for i in n:
		pips += "● " if i < c.chain_index else "○ "
	_chain_label.text = "Chain  %s" % pips
	_cancel_label.visible = open != CombatTypes.CancelType.NONE
	_cancel_label.text = "AUTO CANCEL!" if open == CombatTypes.CancelType.AUTO else "ART CANCEL!"
	_special_bar.value = c.special_ratio() * 100.0
	var other := ""
	if c.weapons.size() > 1:
		var ow: WeaponKitDef = c.weapons[(c.active_weapon + 1) % c.weapons.size()]
		other = "   (stowed: %s)" % ow.display_name
	_weapon_label.text = "Weapon: %s%s" % [w.display_name if w else "-", other]


# --- events ----------------------------------------------------------------------------

func _on_damage(source_id: int, target_id: int, amount: int, is_crit: bool, _ability: StringName) -> void:
	var t := Entities.get_entity(target_id)
	if t == null:
		return
	var color := Color(1.0, 0.35, 0.3) if t.team == Combatant.Team.PLAYERS else Color.WHITE
	if is_crit:
		color = Color(1.0, 0.85, 0.2)
	_float_text(t, ("%d!" if is_crit else "%d") % amount, color)
	if source_id == _local_id() and is_crit:
		_push_feed("Critical %d" % amount)


func _on_healed(_source_id: int, target_id: int, amount: int, _ability: StringName) -> void:
	var t := Entities.get_entity(target_id)
	if t:
		_float_text(t, "+%d" % amount, Color(0.4, 1.0, 0.5))


func _on_cancel(caster_id: int, cancel_type: int, ability_id: StringName) -> void:
	if caster_id == _local_id():
		_push_feed("%s cancel -> %s" % ["Auto" if cancel_type == CombatTypes.CancelType.AUTO else "Art", ability_id])


func _on_bonus(caster_id: int, _ability_id: StringName, bonus_name: StringName) -> void:
	if caster_id == _local_id():
		_push_feed("Bonus: %s" % bonus_name)


func _on_swapped(entity_id: int, _index: int) -> void:
	if entity_id == _local_id():
		_push_feed("Weapon swapped")


func _on_died(entity_id: int) -> void:
	var e := Entities.get_entity(entity_id)
	if e:
		_push_feed("%s was defeated" % e.def.display_name)


func _local_id() -> int:
	var me := Entities.local_player()
	return me.entity_id if me else -1


func _push_feed(line: String) -> void:
	_feed.append(line)
	if _feed.size() > FEED_LINES:
		_feed.remove_at(0)
	_feed_label.text = "\n".join(_feed)


func _float_text(target: Combatant, text: String, color: Color) -> void:
	# A richer floating-text provider (feedback module) replaces these numbers.
	if Entities.world_root == null or Services.has_service(&"floating_text"):
		return
	var l := Label3D.new()
	l.text = text
	l.modulate = color
	l.font_size = 64
	l.outline_size = 10
	l.pixel_size = 0.006
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	Entities.world_root.add_child(l)
	var jitter := Vector3(Entities.rng.randf_range(-0.4, 0.4), 0.0, Entities.rng.randf_range(-0.4, 0.4))
	l.global_position = target.global_position + Vector3.UP * (target.def.body_height + 0.6) + jitter
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y + 1.2, 0.9)
	tw.tween_property(l, "modulate:a", 0.0, 0.9)
	tw.chain().tween_callback(l.queue_free)


# --- layout ----------------------------------------------------------------------------

func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var left := VBoxContainer.new()
	left.position = Vector2(20, 20)
	left.custom_minimum_size = Vector2(340, 0)
	root.add_child(left)
	_player_label = _label(left, "")
	_player_hp = _bar(left, Color(0.3, 0.85, 0.4))
	_status_label = _label(left, "")
	_party_label = _label(left, "")

	_target_box = VBoxContainer.new()
	_target_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_target_box.position = Vector2(-220, 20)
	_target_box.custom_minimum_size = Vector2(440, 0)
	root.add_child(_target_box)
	_target_label = _label(_target_box, "")
	_target_hp = _bar(_target_box, Color(0.9, 0.3, 0.25))
	_cast_label = _label(_target_box, "")
	_cast_bar = _bar(_target_box, Color(1.0, 0.6, 0.15))

	var bottom := VBoxContainer.new()
	bottom.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bottom.position = Vector2(-430, -190)
	bottom.custom_minimum_size = Vector2(860, 0)
	root.add_child(bottom)
	_cancel_label = _label(bottom, "")
	_cancel_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2))
	_cancel_label.add_theme_font_size_override("font_size", 26)
	var info := HBoxContainer.new()
	bottom.add_child(info)
	_weapon_label = _label(info, "")
	_weapon_label.custom_minimum_size = Vector2(420, 0)
	_chain_label = _label(info, "")
	var bar_row := HBoxContainer.new()
	bottom.add_child(bar_row)
	var special_caption := _label(bar_row, "Special ")
	special_caption.custom_minimum_size = Vector2(80, 0)
	_special_bar = _bar(bar_row, Color(0.5, 0.7, 1.0))
	_special_bar.custom_minimum_size = Vector2(400, 14)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	bottom.add_child(row)
	for i in SLOT_KEYS.size():
		_slots.append(_slot(row, SLOT_KEYS[i]))
		if i == 3:
			var gap := Control.new()
			gap.custom_minimum_size = Vector2(16, 0)
			row.add_child(gap)
	_swap_slot = _slot(row, "F / Left")

	_feed_label = Label.new()
	_feed_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_feed_label.position = Vector2(20, -200)
	root.add_child(_feed_label)

	var help := Label.new()
	help.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	help.position = Vector2(-420, 20)
	help.text = "WASD move  RMB orbit  Wheel zoom\nTab/Shift+Tab or click: target  Esc: clear\n1-3 weapon Arts  R Special  4-6 class Arts\nF swap weapon  F2 toggle Tank/Attacker (debug)"
	root.add_child(help)


func _label(parent: Control, text: String) -> Label:
	var l := Label.new()
	l.text = text
	parent.add_child(l)
	return l


func _bar(parent: Control, color: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(0, 16)
	b.show_percentage = false
	b.value = 100.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	b.add_theme_stylebox_override("fill", fill)
	parent.add_child(b)
	return b


func _slot(parent: Control, key_text: String) -> Dictionary:
	var panel := Panel.new()
	panel.custom_minimum_size = SLOT_SIZE
	panel.clip_contents = true
	parent.add_child(panel)
	var name_label := Label.new()
	name_label.position = Vector2(4, 4)
	name_label.size = Vector2(SLOT_SIZE.x - 8, 36)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	name_label.add_theme_font_size_override("font_size", 12)
	panel.add_child(name_label)
	var key := Label.new()
	key.text = key_text
	key.position = Vector2(4, SLOT_SIZE.y - 20)
	key.add_theme_font_size_override("font_size", 11)
	key.add_theme_color_override("font_color", Color(0.7, 0.8, 1.0))
	panel.add_child(key)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.55)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(shade)
	return {"panel": panel, "name": name_label, "shade": shade}
