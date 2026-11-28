extends Node2D
## One hive floor's static chamber: wax/chitin rim + pillars (StaticBody2D), violet honeycomb floor,
## resin drips, bioluminescent nodules (a few PointLight2D), the exit hatch. Drawn once. OWNED BY Hive.

const C_DEEP := Color(0.09, 0.04, 0.09)
const C_WAX_DARK := Color(0.3, 0.15, 0.13)
const C_WAX := Color(0.48, 0.28, 0.17)
const C_WAX_HI := Color(0.66, 0.42, 0.24)
const C_CHITIN := Color(0.16, 0.07, 0.13)
const C_FLOOR := Color("#1e0f2e")
const C_FLOOR_HI := Color(0.17, 0.09, 0.25)
const C_HEX := Color(0.26, 0.14, 0.34, 0.55)
const C_RESIN := Color(0.98, 0.62, 0.16)
const C_BIO := Color("#3ff0d0")

var data: Dictionary = {}
var phase := Vector2.ZERO
var _rng := RandomNumberGenerator.new()
var _seed := 0

func setup(floor_data: Dictionary, seed_value: int) -> void:
	data = floor_data
	phase = data["phase"]
	_seed = seed_value + 99
	_rng.seed = _seed
	_build_collision()
	_build_lights()
	queue_redraw()

func _build_collision() -> void:
	var body := StaticBody2D.new()
	body.name = "Walls"
	add_child(body)
	var rim := CollisionPolygon2D.new()
	rim.build_mode = CollisionPolygon2D.BUILD_SEGMENTS
	var pts := HiveLogic.rim_polygon(phase, 64, 4.0)
	pts.append(pts[0])
	rim.polygon = pts
	body.add_child(rim)
	for p in data["pillars"]:
		var cs := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = float(p[1]) - 4.0
		cs.shape = circle
		cs.position = p[0]
		body.add_child(cs)

func _build_lights() -> void:
	var tex := preload("res://scripts/player/player.gd").make_light_texture()
	for n in data["nodules"]:
		var l := PointLight2D.new()
		l.texture = tex
		l.texture_scale = 2.6
		l.color = C_BIO
		l.energy = 0.85
		l.position = n
		add_child(l)

func _blob(center: Vector2, r: float, wob: float, n: int = 18) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var off := _rng.randf() * TAU
	for i in n:
		var a := TAU * float(i) / n
		var k := 1.0 + wob * sin(3.0 * a + off) + wob * 0.5 * sin(5.0 * a + off * 2.0)
		pts.append(center + Vector2.from_angle(a) * r * k)
	return pts

func _draw() -> void:
	if data.is_empty():
		return
	_rng.seed = _seed   # same look on every redraw
	var size := HiveLogic.FLOOR_SIZE
	draw_rect(Rect2(Vector2(-600, -600), size + Vector2(1200, 1200)), C_DEEP)
	# rim: layered wax bands out → in
	draw_colored_polygon(HiveLogic.rim_polygon(phase, 64, -70.0), C_WAX_DARK.darkened(0.3))
	draw_colored_polygon(HiveLogic.rim_polygon(phase, 64, -34.0), C_WAX_DARK)
	draw_colored_polygon(HiveLogic.rim_polygon(phase, 64, -12.0), C_WAX)
	var floor_poly := HiveLogic.rim_polygon(phase, 64, 0.0)
	draw_colored_polygon(floor_poly, C_FLOOR)
	# soft floor variation
	for i in 9:
		var p := Vector2(_rng.randf_range(250, 1350), _rng.randf_range(200, 900))
		if HiveLogic.inside(p, phase, 80.0):
			draw_circle(p, _rng.randf_range(70, 150), Color(C_FLOOR_HI, 0.45))
	# honeycomb etched into the floor
	var hr := 30.0
	var hw := sqrt(3.0) * hr
	var row := 0
	var y := 60.0
	while y < size.y:
		var x := 40.0 + (hw * 0.5 if row % 2 == 1 else 0.0)
		while x < size.x:
			var c := Vector2(x, y)
			if HiveLogic.inside(c, phase, 26.0):
				var hex := PackedVector2Array()
				for k in 7:
					hex.append(c + Vector2.from_angle(PI / 6.0 + k * PI / 3.0) * (hr - 3.0))
				draw_polyline(hex, C_HEX, 1.5)
			x += hw
		y += hr * 1.5
		row += 1
	# rim lip + lumps
	var lip := floor_poly.duplicate()
	lip.append(lip[0])
	draw_polyline(lip, C_WAX_HI, 4.0)
	draw_polyline(HiveLogic.rim_polygon(phase, 64, 6.0) + PackedVector2Array([HiveLogic.rim_point(0.0, phase, 6.0)]), Color(C_CHITIN, 0.8), 3.0)
	for i in 40:
		var a := TAU * float(i) / 40.0 + _rng.randf() * 0.08
		var lp := HiveLogic.rim_point(a, phase, -6.0)
		draw_circle(lp, _rng.randf_range(10, 22), C_WAX if i % 3 else C_WAX_HI.darkened(0.15))
	# drips of resin hanging off the rim toward the centre
	for d in data["drips"]:
		var dp: Vector2 = d
		var inward := (HiveLogic.CENTER - dp).normalized()
		var length := _rng.randf_range(10, 26)
		var w := _rng.randf_range(3.5, 6.0)
		var tipc := dp + inward * length
		draw_colored_polygon(PackedVector2Array([dp + inward.orthogonal() * w, tipc, dp - inward.orthogonal() * w]), Color(C_RESIN, 0.75))
		draw_circle(tipc, w * 0.8, Color(C_RESIN, 0.9))
		draw_circle(tipc - inward * 1.5 + inward.orthogonal() * 1.2, w * 0.3, Color(1, 0.9, 0.6, 0.9))
	# pillars: shadow, wax body, chitin edge, highlight, a drip or two
	for p in data["pillars"]:
		var pc: Vector2 = p[0]
		var r: float = p[1]
		draw_set_transform(pc + Vector2(6, r * 0.35), 0.0, Vector2(1.0, 0.55))
		draw_circle(Vector2.ZERO, r * 1.05, Color(0, 0, 0, 0.4))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var body := _blob(pc, r, 0.07)
		draw_colored_polygon(body, C_WAX_DARK)
		draw_colored_polygon(_blob(pc + Vector2(-2, -3), r * 0.86, 0.06), C_WAX)
		draw_colored_polygon(_blob(pc + Vector2(-r * 0.22, -r * 0.25), r * 0.45, 0.1), C_WAX_HI)
		var edge := body.duplicate()
		edge.append(edge[0])
		draw_polyline(edge, C_CHITIN, 3.0)
		for k in 6:
			var cell := pc + Vector2.from_angle(_rng.randf() * TAU) * r * _rng.randf_range(0.2, 0.6)
			draw_arc(cell, r * 0.12, 0, TAU, 6, Color(C_CHITIN, 0.5), 1.5)
		var dpos := pc + Vector2(_rng.randf_range(-r * 0.5, r * 0.5), r * 0.8)
		draw_colored_polygon(PackedVector2Array([dpos + Vector2(-4, -6), dpos + Vector2(4, -6), dpos + Vector2(0, 12)]), Color(C_RESIN, 0.8))
		draw_circle(dpos + Vector2(0, 11), 3.5, C_RESIN)
	# nodules
	for n in data["nodules"]:
		var np: Vector2 = n
		draw_circle(np, 19, Color(C_BIO, 0.18))
		draw_circle(np, 12, C_BIO.darkened(0.35))
		draw_circle(np + Vector2(-3, -3), 7, C_BIO)
		draw_circle(np + Vector2(-5, -5), 2.5, Color(0.9, 1, 1))
		for k in 3:
			var bud := np + Vector2.from_angle(k * 2.1 + 0.5) * 18.0
			draw_circle(bud, 4.5, C_BIO.darkened(0.15))
	# exit hatch (suit tech dropped in from below)
	var h := HiveLogic.HATCH
	draw_circle(h, 34, Color(0.12, 0.08, 0.1))
	draw_circle(h, 30, Color(0.5, 0.44, 0.4))
	draw_circle(h, 24, Color(0.3, 0.26, 0.25))
	draw_arc(h, 27, 0, TAU, 28, Color(0.84, 0.4, 0.18), 3.0)
	draw_line(h + Vector2(-16, 0), h + Vector2(16, 0), Color(0.6, 0.55, 0.5), 4.0)
	draw_line(h + Vector2(0, -16), h + Vector2(0, 16), Color(0.6, 0.55, 0.5), 4.0)
	draw_circle(h, 6, Color(0.84, 0.4, 0.18))
