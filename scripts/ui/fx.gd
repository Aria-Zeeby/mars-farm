extends Node
## Juice helpers. OWNED BY UI/feel. Contract (safe to call from anywhere, no-ops in --smoke):
##   Fx.shake(strength: float)                         camera shake on the active Camera2D
##   Fx.float_text(world_pos: Vector2, text: String, color := Color.WHITE)
##   Fx.burst(world_pos: Vector2, color: Color, amount := 12)   small particle puff
##   Fx.hitstop(seconds := 0.05)

const MAX_SHAKE := 24.0
const HITSTOP_SCALE := 0.08

var _enabled := true
var _trauma := 0.0            # shake amplitude in px
var _shake_cam: Camera2D = null
var _hitstop_until := 0       # msec, real time

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_enabled = DisplayServer.get_name() != "headless"

func _cam() -> Camera2D:
	var vp := get_viewport()
	return vp.get_camera_2d() if vp else null

func shake(strength: float) -> void:
	if not _enabled:
		return
	_trauma = minf(MAX_SHAKE, maxf(_trauma, strength))

func float_text(pos: Vector2, text: String, color: Color = Color.WHITE) -> void:
	if not _enabled:
		return
	var host := _world_host()
	if host == null:
		return
	var holder := Node2D.new()
	holder.top_level = true
	holder.z_index = 100
	holder.global_position = pos + Vector2(randf_range(-6, 6), -18)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color(0.08, 0.04, 0.05, 0.85))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(160, 30)
	l.position = Vector2(-80, -15)
	holder.add_child(l)
	host.add_child(holder)
	holder.scale = Vector2(0.6, 0.6)
	var tw := holder.create_tween().set_parallel(true)
	tw.tween_property(holder, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(holder, "global_position", holder.global_position + Vector2(0, -46), 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(holder, "modulate:a", 0.0, 0.35).set_delay(0.55)
	tw.chain().tween_callback(holder.queue_free)

func burst(pos: Vector2, color: Color, amount: int = 12) -> void:
	if not _enabled:
		return
	var host := _world_host()
	if host == null:
		return
	var p := CPUParticles2D.new()
	p.top_level = true
	p.z_index = 90
	p.global_position = pos
	p.one_shot = true
	p.emitting = false
	p.amount = clampi(amount, 1, 64)
	p.lifetime = 0.55
	p.explosiveness = 0.95
	p.direction = Vector2.UP
	p.spread = 180.0
	p.gravity = Vector2(0, 160)
	p.initial_velocity_min = 60.0
	p.initial_velocity_max = 170.0
	p.damping_min = 80.0
	p.damping_max = 140.0
	p.scale_amount_min = 2.5
	p.scale_amount_max = 5.0
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0))
	p.scale_amount_curve = curve
	var g := Gradient.new()
	g.set_color(0, color.lightened(0.2))
	g.set_color(1, Color(color.r, color.g, color.b, 0.0))
	p.color_ramp = g
	host.add_child(p)
	p.finished.connect(p.queue_free)
	p.emitting = true

func hitstop(seconds: float = 0.05) -> void:
	if not _enabled or seconds <= 0.0 or not is_inside_tree():
		return
	seconds = minf(seconds, 0.25)
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	if until <= _hitstop_until:
		return
	_hitstop_until = until
	Engine.time_scale = HITSTOP_SCALE
	# real-time timer: process_always, ignore_time_scale
	get_tree().create_timer(seconds, true, false, true).timeout.connect(_end_hitstop)

func _end_hitstop() -> void:
	if Time.get_ticks_msec() >= _hitstop_until - 2:
		Engine.time_scale = 1.0

func _process(delta: float) -> void:
	if not _enabled:
		return
	# safety net: time_scale must never stay dipped
	if Engine.time_scale != 1.0 and Time.get_ticks_msec() > _hitstop_until + 120:
		Engine.time_scale = 1.0
	var cam := _cam()
	if cam != _shake_cam:
		if is_instance_valid(_shake_cam):
			_shake_cam.offset = Vector2.ZERO
		_shake_cam = cam
	if cam == null:
		_trauma = 0.0
		return
	if _trauma > 0.05 and not get_tree().paused:
		var real_dt := delta / maxf(Engine.time_scale, 0.001)
		cam.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _trauma
		_trauma = maxf(0.0, _trauma - _trauma * 9.0 * real_dt - 6.0 * real_dt)
	elif cam.offset != Vector2.ZERO:
		cam.offset = Vector2.ZERO
		_trauma = 0.0

## World-space parent for floating effects: the player's parent (the world), else the camera's parent.
func _world_host() -> Node:
	var player := get_tree().get_first_node_in_group("player")
	if player and player.get_parent():
		return player.get_parent()
	var cam := _cam()
	if cam and cam.get_parent():
		return cam.get_parent()
	return get_tree().current_scene
