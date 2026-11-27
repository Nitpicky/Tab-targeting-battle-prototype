extends GameModule
# PROTOTYPE: feedback module — juice for readability: styled damage numbers and
# pop-ups, overhead/ground cues, screen shake + damage vignette, telegraph
# outlines and generated placeholder SFX. Visual/audio only, driven by EventBus
# (replicated), so it works on every peer. Delete this folder to revert.

var settings := FeedbackSettings.new()


func _install() -> void:
	Services.register(&"feedback_settings", settings)
	for node: Node in [FloatingText.new(), WorldCues.new(), ScreenFx.new(), TelegraphOutline.new(), SfxPlayer.new()]:
		node.set(&"settings", settings)
		add_child(node)
	Services.register(&"floating_text", get_child(0))


func _exit_tree() -> void:
	Services.unregister(&"feedback_settings")
	Services.unregister(&"floating_text")
