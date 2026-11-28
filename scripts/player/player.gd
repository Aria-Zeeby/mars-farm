extends CharacterBody2D
## The astronaut. OWNED BY Hive (combat). Used on farm and in hive.
## Contract: group "player"; set_camera_limits(rect); facing: Vector2; is_dodging(); HP lives in GameState.
const SPEED := 260.0
var facing := Vector2.DOWN
var camera: Camera2D
func _ready() -> void:
	add_to_group("player")
	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 14
	col.shape = shape
	add_child(col)
	camera = Camera2D.new()
	camera.position_smoothing_enabled = true
	add_child(camera)
func set_camera_limits(r: Rect2) -> void:
	camera.limit_left = int(r.position.x)
	camera.limit_top = int(r.position.y)
	camera.limit_right = int(r.end.x)
	camera.limit_bottom = int(r.end.y)
func is_dodging() -> bool:
	return false
func _physics_process(_d: float) -> void:
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if dir != Vector2.ZERO:
		facing = dir.normalized()
	velocity = dir * SPEED
	move_and_slide()
	queue_redraw()
func _draw() -> void:
	draw_circle(Vector2.ZERO, 16, Color(0.92, 0.92, 0.95))
	draw_circle(facing * 7, 7, Color(0.2, 0.6, 0.9))
