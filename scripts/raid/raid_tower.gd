extends Node2D
## One built tower (visual only). RaidLayer does targeting and sets aim / flash / show_range.
var type: String = "needler"
var aim: float = -PI / 2.0       # radians, world space
var flash: float = 0.0           # seconds of muzzle flash left
var recoil: float = 0.0
var show_range: bool = false
var tower_range: float = 200.0
var _light: PointLight2D

static func light_texture() -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 128
	tex.height = 128
	return tex

func setup(t: String) -> void:
	type = t
	var d: Dictionary = Defs.TOWERS[t]
	tower_range = float(d["range"])

func _ready() -> void:
	_light = PointLight2D.new()
	_light.texture = light_texture()
	_light.texture_scale = 1.6
	_light.energy = 0.55
	_light.color = Color(1.0, 0.72, 0.4) if type == "needler" else Color(0.75, 1.0, 0.55)
	_light.position = Vector2(0, -14)
	add_child(_light)

func _process(delta: float) -> void:
	flash = max(0.0, flash - delta)
	recoil = max(0.0, recoil - delta * 6.0)
	_light.energy = 0.55 + flash * 6.0
	queue_redraw()

func _draw() -> void:
	if show_range:
		draw_circle(Vector2.ZERO, tower_range, Color(1, 0.85, 0.6, 0.05))
		draw_arc(Vector2.ZERO, tower_range, 0, TAU, 96, Color(1, 0.85, 0.6, 0.45), 2.0, true)
	var dir := Vector2.from_angle(aim)
	if type == "mortar":
		_draw_mortar(dir)
	else:
		_draw_needler(dir)

func _draw_needler(dir: Vector2) -> void:
	# Hex base
	var hex := PackedVector2Array()
	for i in 6:
		hex.append(Vector2.from_angle(TAU * i / 6.0 + PI / 6.0) * Vector2(24, 18) + Vector2(0, 2))
	draw_colored_polygon(hex, Color(0.32, 0.3, 0.33))
	draw_polyline(hex + PackedVector2Array([hex[0]]), Color(0.55, 0.53, 0.55), 2.0, true)
	var top := Vector2(0, -10)
	# Barrel
	var tip := top + dir * (26.0 - recoil * 5.0)
	draw_line(top, tip, Color(0.2, 0.2, 0.22), 7.0, true)
	draw_line(top, tip, Color(0.75, 0.72, 0.7), 3.0, true)
	# Turret body
	draw_circle(top, 12, Color(0.82, 0.76, 0.66))
	draw_circle(top, 12, Color(0.35, 0.3, 0.28), false, 2.0, true)
	draw_circle(top + dir * 4, 4.5, Color(1.0, 0.6, 0.25))
	if flash > 0.0:
		draw_circle(tip + dir * 4, 7.0 * (flash / 0.07), Color(1, 0.9, 0.5, 0.9))

func _draw_mortar(dir: Vector2) -> void:
	draw_circle(Vector2(0, 4), 26, Color(0.27, 0.27, 0.3))
	draw_circle(Vector2(0, 4), 26, Color(0.5, 0.5, 0.52), false, 2.0, true)
	var top := Vector2(0, -8)
	var tube_end := top + dir * (16.0 - recoil * 4.0) + Vector2(0, -8)
	draw_line(top, tube_end, Color(0.18, 0.2, 0.18), 18.0, true)
	draw_line(top, tube_end, Color(0.42, 0.55, 0.35), 12.0, true)
	draw_circle(tube_end, 7, Color(0.12, 0.15, 0.1))
	draw_circle(tube_end, 4, Color(0.6, 1.0, 0.45, 0.8))
	draw_circle(top, 10, Color(0.6, 0.66, 0.5))
	if flash > 0.0:
		draw_circle(tube_end, 14.0 * (flash / 0.12), Color(0.75, 1.0, 0.55, 0.7))
