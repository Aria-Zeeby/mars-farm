extends Control
## Title screen. OWNED BY UI/feel. Contract: on Play → GameState.new_run(); EventBus.scene_change_requested.emit("farm")
func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var b := Button.new()
	b.text = "Play"
	b.position = Vector2(580, 340)
	b.pressed.connect(func():
		GameState.new_run()
		EventBus.scene_change_requested.emit("farm"))
	add_child(b)
