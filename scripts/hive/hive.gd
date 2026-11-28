extends Node2D
## Hive crawl. OWNED BY Hive. Contract: on enter GameState.hive_floor = 1; leaving → scene_change_requested("farm").
var player: Node2D
func _ready() -> void:
	GameState.hive_floor = 1
	EventBus.hive_floor_entered.emit(1)
	player = load("res://scenes/player/player.tscn").instantiate()
	player.position = Vector2(640, 600)
	add_child(player)
	player.set_camera_limits(Rect2(0, 0, 1280, 960))
func _draw() -> void:
	draw_rect(Rect2(0, 0, 1280, 960), Color(0.12, 0.06, 0.18))
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		GameState.hive_floor = 0
		EventBus.scene_change_requested.emit("farm")
