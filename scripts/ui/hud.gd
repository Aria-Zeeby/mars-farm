extends CanvasLayer
## HUD. OWNED BY UI/feel. Hidden on the title. Reads GameState / SolClock / EventBus only.
var label: Label
func _ready() -> void:
	layer = 10
	label = Label.new()
	label.position = Vector2(12, 8)
	add_child(label)
func _process(_d: float) -> void:
	visible = GameState.phase != "title"
	label.text = "Sol %d  %s   Credits %d   HP %d/%d" % [SolClock.sol, SolClock.phase, GameState.credits, GameState.hp, GameState.max_hp]
