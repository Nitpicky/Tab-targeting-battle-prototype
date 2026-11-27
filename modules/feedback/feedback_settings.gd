class_name FeedbackSettings
extends Resource
# PROTOTYPE: accessibility / juice toggles (Services: &"feedback_settings").
# Read by duck typing (s.get(&"hitstop")), so other modules never depend on this class.

@export var screen_shake := true
@export_range(0.0, 2.0) var shake_strength := 1.0
@export var flashes := true
@export var hitstop := true
@export var sound := true
@export_range(-40.0, 6.0) var volume_db := -6.0
@export var damage_numbers := true
@export var overhead_cues := true
