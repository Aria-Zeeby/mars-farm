extends CharacterBody2D
## The astronaut. OWNED BY Hive (combat). Used on the farm and in the hive.
## Contract: group "player"; set_camera_limits(rect); facing: Vector2; is_dodging(); HP lives in GameState.
## Combat: hits go to every node in group "damageable_swarm" via
##   hit_at(pos, radius, damage) -> int   and   hit_in_arc(origin, dir, reach, arc_deg, damage) -> int
## is_dodging() is true while the player cannot be hit (dash i-frames AND the 0.5 s post-hurt i-frames),
## so enemy code only needs that one check before calling GameState.damage_player().

const SPEED := 260.0
const ACCEL := 2200.0
const FRICTION := 2600.0

const DODGE_TIME := 0.22
const DODGE_SPEED := 640.0
const DODGE_COOLDOWN := 0.6
const HURT_IFRAMES := 0.5

const SWING_COOLDOWN := 0.35
const SWING_REACH := 70.0
const SWING_ARC := 100.0
const SWING_DAMAGE := 12

const SHOT_COOLDOWN := 0.45
const SHOT_DAMAGE := 8
const SHOT_SPEED := 700.0

const C_SUIT := Color(0.95, 0.9, 0.8)
const C_SUIT_SHADE := Color(0.78, 0.7, 0.6)
const C_RUST := Color(0.84, 0.4, 0.18)
const C_VISOR := Color(0.09, 0.13, 0.22)
const C_GLINT := Color(0.5, 1.0, 0.95)

var facing := Vector2.DOWN
var camera: Camera2D
var light: PointLight2D
var projectiles: Node2D

var _dodge_t := 0.0
var _dodge_cd := 0.0
var _dodge_dir := Vector2.DOWN
var _hurt_t := 0.0
var _swing_cd := 0.0
var _swing_fx := 0.0
var _swing_dir := Vector2.RIGHT
var _shot_cd := 0.0
var _aim_hold := 0.0          # faces the mouse for a moment after attacking
var _walk_t := 0.0
var _ghosts: Array = []       # [{pos: Vector2 (global), t: float}]
var _ghost_tick := 0.0
var _last_hp := -1
var _blink := 0.0

func _ready() -> void:
	add_to_group("player")
	z_index = 2
	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 14
	col.shape = shape
	add_child(col)
	camera = Camera2D.new()
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 7.0
	camera.zoom = Vector2(1.1, 1.1)
	add_child(camera)
	light = PointLight2D.new()
	light.texture = make_light_texture()
	light.texture_scale = 2.2
	light.color = Color(1.0, 0.92, 0.8)
	light.energy = 0.4
	add_child(light)
	_last_hp = GameState.hp
	EventBus.player_hp_changed.connect(_on_hp_changed)
	call_deferred("_attach_projectiles")

## Radial soft light texture (shared helper; the hive uses it for nodules too).
static func make_light_texture(size: int = 256) -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.45, Color(1, 1, 1, 0.35))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = size
	tex.height = size
	return tex

func _attach_projectiles() -> void:
	var parent := get_parent()
	if parent == null:
		return
	projectiles = preload("res://scripts/player/projectiles.gd").new()
	projectiles.name = "PlayerProjectiles"
	projectiles.owner_body = self
	parent.add_child(projectiles)

func set_camera_limits(r: Rect2) -> void:
	camera.limit_left = int(r.position.x)
	camera.limit_top = int(r.position.y)
	camera.limit_right = int(r.end.x)
	camera.limit_bottom = int(r.end.y)
	if is_inside_tree():
		camera.reset_smoothing()

func is_dodging() -> bool:
	return _dodge_t > 0.0 or _hurt_t > 0.0

func is_dashing() -> bool:
	return _dodge_t > 0.0

func _on_hp_changed(hp: int, _max_hp: int) -> void:
	if _last_hp >= 0 and hp < _last_hp:
		_hurt_t = HURT_IFRAMES
		Sfx.play("player_hurt")
		Fx.shake(5.0)
	_last_hp = hp

func _aim_dir() -> Vector2:
	var d := get_global_mouse_position() - global_position
	if d.length() < 4.0:
		return facing
	return d.normalized()

func _physics_process(delta: float) -> void:
	_dodge_cd = maxf(0.0, _dodge_cd - delta)
	_hurt_t = maxf(0.0, _hurt_t - delta)
	_swing_cd = maxf(0.0, _swing_cd - delta)
	_swing_fx = maxf(0.0, _swing_fx - delta)
	_shot_cd = maxf(0.0, _shot_cd - delta)
	_aim_hold = maxf(0.0, _aim_hold - delta)
	_blink += delta
	var alive := GameState.hp > 0
	var dir := Vector2.ZERO
	if alive:
		dir = Input.get_vector("move_left", "move_right", "move_up", "move_down")

	if _dodge_t > 0.0:
		_dodge_t -= delta
		velocity = _dodge_dir * DODGE_SPEED
		_ghost_tick -= delta
		if _ghost_tick <= 0.0:
			_ghost_tick = 0.04
			_ghosts.append({"pos": global_position, "t": 0.25})
	else:
		var target := dir * SPEED
		var rate := ACCEL if dir != Vector2.ZERO else FRICTION
		velocity = velocity.move_toward(target, rate * delta)
		if alive and Input.is_action_just_pressed("dodge") and _dodge_cd <= 0.0:
			_dodge_dir = dir.normalized() if dir != Vector2.ZERO else facing
			_dodge_t = DODGE_TIME
			_dodge_cd = DODGE_COOLDOWN + DODGE_TIME
			_ghost_tick = 0.0
			Sfx.play("dodge")

	if alive and _dodge_t <= 0.0:
		if GameState.phase == "hive" and Input.is_action_pressed("primary") and _swing_cd <= 0.0:
			_swing()
		if Input.is_action_pressed("secondary") and _shot_cd <= 0.0:
			_shoot()

	if _aim_hold > 0.0:
		facing = _aim_dir()
	elif dir != Vector2.ZERO:
		facing = dir.normalized()

	move_and_slide()
	if velocity.length() > 20.0:
		_walk_t += delta * velocity.length() / 26.0
	for g in _ghosts:
		g["t"] = float(g["t"]) - delta
	_ghosts = _ghosts.filter(func(g): return float(g["t"]) > 0.0)
	if GameState.phase == "farm":
		light.energy = 0.15 + 0.45 * SolClock.darkness()
	else:
		light.energy = 0.55
	queue_redraw()

func _swing() -> void:
	_swing_cd = SWING_COOLDOWN
	_swing_fx = 0.16
	_swing_dir = _aim_dir()
	_aim_hold = 0.3
	facing = _swing_dir
	Sfx.play("swing")
	var hits := 0
	for n in get_tree().get_nodes_in_group("damageable_swarm"):
		if n.has_method("hit_in_arc"):
			hits += int(n.hit_in_arc(global_position, _swing_dir, SWING_REACH, SWING_ARC, SWING_DAMAGE))
	if hits > 0:
		Sfx.play("hit")
		Fx.hitstop(0.045)
		Fx.shake(3.0 + hits)

func _shoot() -> void:
	_shot_cd = SHOT_COOLDOWN
	var d := _aim_dir()
	_aim_hold = 0.3
	facing = d
	Sfx.play("shoot")
	if projectiles and is_instance_valid(projectiles):
		projectiles.spawn(global_position + d * 20.0, d * SHOT_SPEED, SHOT_DAMAGE)

# --- look -------------------------------------------------------------------
func _c(col: Color) -> Color:
	if _hurt_t > HURT_IFRAMES - 0.12:
		return col.lerp(Color.WHITE, 0.85)
	return col

func _draw() -> void:
	# afterimages (global → local)
	for g in _ghosts:
		var gp: Vector2 = g["pos"] - global_position
		var a: float = float(g["t"]) / 0.25 * 0.35
		draw_circle(gp, 15, Color(0.55, 0.95, 1.0, a))
		draw_circle(gp + Vector2(0, -9), 11, Color(0.75, 1.0, 1.0, a * 0.8))
	# i-frame blink after the hurt flash
	var blink_off := _hurt_t > 0.0 and _hurt_t < HURT_IFRAMES - 0.12 and _dodge_t <= 0.0 and int(_blink * 20.0) % 2 == 0
	var bob := 0.0
	if velocity.length() > 20.0:
		bob = sin(_walk_t) * 1.6
	# shadow
	draw_set_transform(Vector2(0, 15), 0.0, Vector2(1.0, 0.38))
	draw_circle(Vector2.ZERO, 17, Color(0, 0, 0, 0.35))
	draw_set_transform(Vector2(0, bob), 0.0, Vector2.ONE)
	if blink_off:
		draw_circle(Vector2.ZERO, 15, Color(1, 1, 1, 0.25))
	else:
		_draw_body()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# facing indicator
	var tip := facing * 30.0
	var side := facing.orthogonal() * 5.0
	draw_colored_polygon(PackedVector2Array([tip, facing * 22.0 + side, facing * 22.0 - side]), Color(0.5, 1.0, 0.95, 0.55))
	if _swing_fx > 0.0:
		_draw_swoosh()

func _draw_body() -> void:
	var f := facing
	var behind := f.y < -0.3   # facing away: the backpack is drawn over the body
	if not behind:
		_draw_pack(-f)
	var step := 0.0
	if velocity.length() > 20.0:
		step = sin(_walk_t) * 3.0
	draw_circle(Vector2(-7, 12 + step), 5, _c(C_RUST.darkened(0.25)))
	draw_circle(Vector2(7, 12 - step), 5, _c(C_RUST.darkened(0.25)))
	# torso
	draw_circle(Vector2(0, 2), 15, _c(C_SUIT_SHADE))
	draw_circle(Vector2(0, 0), 14, _c(C_SUIT))
	draw_arc(Vector2(0, 2), 12.5, 0.25, PI - 0.25, 12, _c(C_RUST), 3.0)   # belt
	draw_circle(Vector2(0, 4) + f * 6.0, 2.4, _c(C_RUST))                     # chest badge
	# helmet
	var hc := Vector2(0, -11)
	draw_circle(hc, 12.5, _c(C_SUIT_SHADE))
	draw_circle(hc + Vector2(0, -1), 11.5, _c(C_SUIT))
	if f.y > -0.85:
		var vc := hc + f * 4.0 + Vector2(0, 0.5)
		draw_circle(vc, 8.2, _c(C_VISOR))
		draw_arc(vc, 8.2, 0, TAU, 20, _c(C_RUST), 1.6)
		draw_circle(vc + Vector2(-3, -3), 2.2, _c(C_GLINT))
		draw_arc(vc, 5.5, -2.4, -1.6, 6, Color(C_GLINT, 0.7), 1.4)
	if behind:
		_draw_pack(-f)

func _draw_pack(back: Vector2) -> void:
	var pc := Vector2(back.x * 11.0, back.y * 6.0 - 2.0)
	draw_circle(pc, 8.5, _c(C_RUST.darkened(0.1)))
	draw_circle(pc + Vector2(0, -1), 7, _c(C_RUST))
	var low := GameState.hp <= GameState.max_hp * 0.3
	var on := int(_blink * (6.0 if low else 1.5)) % 2 == 0
	var lc := Color(1.0, 0.25, 0.2) if low else Color(0.4, 1.0, 0.6)
	draw_circle(pc + Vector2(0, -2), 2.3, lc if on else lc.darkened(0.6))

func _draw_swoosh() -> void:
	var a := _swing_fx / 0.16
	var base := _swing_dir.angle()
	var half := deg_to_rad(SWING_ARC * 0.5)
	var steps := 14
	# the blade sweeps across the arc while it fades
	var a0 := base - half
	var a1 := a0 + half * 2.0 * clampf((1.0 - a) * 1.6 + 0.2, 0.0, 1.0)
	var outer := PackedVector2Array()
	var pts := PackedVector2Array()
	for i in steps + 1:
		var t := a0 + (a1 - a0) * float(i) / steps
		outer.append(Vector2.from_angle(t) * SWING_REACH)
	pts.append_array(outer)
	for i in range(steps, -1, -1):
		var t := a0 + (a1 - a0) * float(i) / steps
		pts.append(Vector2.from_angle(t) * 26.0)
	draw_colored_polygon(pts, Color(0.75, 1.0, 0.95, 0.35 * a))
	draw_polyline(outer, Color(0.9, 1.0, 1.0, 0.85 * a), 3.0)
