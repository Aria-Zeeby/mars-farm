extends Node
## Juice helpers. OWNED BY UI/feel. Contract (safe to call from anywhere, no-ops in --smoke):
##   Fx.shake(strength: float)                         camera shake on the active Camera2D
##   Fx.float_text(world_pos: Vector2, text: String, color := Color.WHITE)
##   Fx.burst(world_pos: Vector2, color: Color, amount := 12)   small particle puff
##   Fx.hitstop(seconds := 0.05)
func shake(_strength: float) -> void:
	pass
func float_text(_pos: Vector2, _text: String, _color: Color = Color.WHITE) -> void:
	pass
func burst(_pos: Vector2, _color: Color, _amount: int = 12) -> void:
	pass
func hitstop(_seconds: float = 0.05) -> void:
	pass
