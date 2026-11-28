extends Node
## Farm day/night tint. OWNED BY UI/feel. Lives under the HUD, but puts one CanvasModulate
## named "Daylight" into the farm world canvas (the player's parent). Never touches the hive.

const NODE_NAME := "Daylight"

var _mod: CanvasModulate = null

func _process(_d: float) -> void:
	if GameState.phase != "farm":
		_mod = null
		return
	if not is_instance_valid(_mod):
		_mod = null
		var player := get_tree().get_first_node_in_group("player")
		if player == null or player.get_parent() == null:
			return
		var world := player.get_parent()
		var existing := world.get_node_or_null(NODE_NAME)
		if existing is CanvasModulate:
			_mod = existing
		else:
			_mod = CanvasModulate.new()
			_mod.name = NODE_NAME
			world.add_child(_mod)
	var target := UiUtil.daylight_color(SolClock.t, SolClock.hold)
	_mod.color = _mod.color.lerp(target, 0.08)
