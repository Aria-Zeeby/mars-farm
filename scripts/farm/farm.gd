extends Node2D
## Farm world. OWNED BY Farm. Must keep: a Player instance (group "player"), the RaidLayer instance,
## and call player.set_camera_limits(WorldLayout.WORLD_RECT).
var player: Node2D
func _ready() -> void:
	y_sort_enabled = true
	add_child(load("res://scenes/raid/raid_layer.tscn").instantiate())
	player = load("res://scenes/player/player.tscn").instantiate()
	player.position = WorldLayout.PLAYER_SPAWN
	add_child(player)
	player.set_camera_limits(WorldLayout.WORLD_RECT)
func _draw() -> void:
	draw_rect(WorldLayout.WORLD_RECT, Color(0.55, 0.27, 0.18))
	draw_circle(WorldLayout.DOME_CENTER, WorldLayout.DOME_RADIUS, Color(0.7, 0.4, 0.3, 0.5))
	draw_rect(WorldLayout.farm_rect(), Color(0.35, 0.2, 0.12))
	draw_circle(WorldLayout.HIVE_ENTRANCE_POS, 40, Color(0.3, 0.1, 0.4))
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and player.global_position.distance_to(WorldLayout.HIVE_ENTRANCE_POS) < WorldLayout.INTERACT_RADIUS:
		EventBus.scene_change_requested.emit("hive")
