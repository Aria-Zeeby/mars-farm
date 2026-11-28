class_name FarmProp
extends Node2D
## A y-sorted farm prop drawn with vector shapes. OWNED BY Farm.
## kind: "trader" (kiosk + robot vendor) · "bed" (hab pod) · "hive" (entrance mound) · "dome_glass" (overlay)
## The node sits at the prop's foot so the player sorts in front/behind correctly.

var kind := "trader"
var _time := 0.0

const CREAM := Color(0.97, 0.90, 0.76)
const RUST := Color(0.72, 0.30, 0.18)
const STEEL := Color(0.80, 0.82, 0.86)
const HIVE_DARK := Color(0.118, 0.059, 0.18)   # #1e0f2e
const HIVE_MID := Color(0.27, 0.13, 0.38)
const HIVE_LIGHT := Color(0.43, 0.24, 0.55)
const CYAN := Color(0.247, 0.94, 0.816)        # #3ff0d0

static func make(prop_kind: String, pos: Vector2) -> Node2D:
	var n: Node2D = FarmProp.new()
	n.set("kind", prop_kind)
	n.position = pos
	return n

static func radial_light(color: Color, energy: float, scale_px: float) -> PointLight2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 128
	tex.height = 128
	var l := PointLight2D.new()
	l.texture = tex
	l.color = color
	l.energy = energy
	l.texture_scale = scale_px / 128.0
	return l

func _ready() -> void:
	match kind:
		"trader":
			_add_blocker(Vector2(0, -6), Vector2(120, 34))
			var l := radial_light(Color(1.0, 0.8, 0.55), 0.7, 260.0)
			l.position = Vector2(0, -60)
			add_child(l)
		"bed":
			_add_blocker(Vector2(0, -22), Vector2(150, 50))
			var l := radial_light(Color(1.0, 0.85, 0.6), 0.5, 200.0)
			l.position = Vector2(0, -30)
			add_child(l)
		"hive":
			_add_blocker(Vector2(0, -70), Vector2(170, 60))
			var l := radial_light(CYAN, 1.1, 340.0)
			l.position = Vector2(0, -20)
			add_child(l)
		"dome_glass":
			z_index = 60
			z_as_relative = false

func _add_blocker(center: Vector2, size: Vector2) -> void:
	var body := StaticBody2D.new()
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = size
	col.shape = shape
	col.position = center
	body.add_child(col)
	add_child(body)

func _process(delta: float) -> void:
	_time += delta
	if kind != "dome_glass":
		queue_redraw()

func _draw() -> void:
	match kind:
		"trader":
			_draw_trader()
		"bed":
			_draw_bed()
		"hive":
			_draw_hive()
		"dome_glass":
			_draw_dome_glass()

# --- trader kiosk + robot vendor ---------------------------------------------
func _draw_trader() -> void:
	# Ground shadow
	_ellipse(Vector2(0, 14), Vector2(90, 18), Color(0.15, 0.06, 0.04, 0.35))
	# Back posts
	draw_rect(Rect2(-70, -110, 8, 110), STEEL.darkened(0.3))
	draw_rect(Rect2(62, -110, 8, 110), STEEL.darkened(0.3))
	# Robot vendor behind the counter
	var bob := sin(_time * 2.2) * 2.0
	var rb := Vector2(0, -38 + bob)
	draw_rect(Rect2(rb + Vector2(-22, -26), Vector2(44, 34)), STEEL)                 # torso
	draw_rect(Rect2(rb + Vector2(-22, -26), Vector2(44, 6)), STEEL.lightened(0.2))
	draw_circle(rb + Vector2(0, -12), 6, Color(0.95, 0.55, 0.25))                   # chest light
	var head := rb + Vector2(0, -46)
	draw_circle(head, 20, STEEL.lightened(0.1))
	draw_rect(Rect2(head + Vector2(-15, -9), Vector2(30, 18)), Color(0.12, 0.16, 0.22))  # face screen
	var blink := fmod(_time, 3.2) > 3.05
	if blink:
		draw_line(head + Vector2(-8, 0), head + Vector2(-3, 0), CYAN, 2.0)
		draw_line(head + Vector2(3, 0), head + Vector2(8, 0), CYAN, 2.0)
	else:
		draw_circle(head + Vector2(-6, -1), 3.2, CYAN)
		draw_circle(head + Vector2(6, -1), 3.2, CYAN)
	draw_arc(head + Vector2(0, 3), 5, 0.3, PI - 0.3, 8, CYAN, 1.5)                   # smile
	draw_line(head + Vector2(0, -20), head + Vector2(0, -32), STEEL.darkened(0.2), 2.0)
	var ant := 0.5 + 0.5 * sin(_time * 5.0)
	draw_circle(head + Vector2(0, -34), 4, Color(1.0, 0.45, 0.3).lerp(Color(1, 0.9, 0.6), ant))
	# Waving arm
	var wave := sin(_time * 3.0) * 0.5
	var sh := rb + Vector2(24, -20)
	var hand := sh + Vector2(cos(-1.1 + wave), sin(-1.1 + wave)) * 22.0
	draw_line(sh, hand, STEEL.darkened(0.15), 5.0)
	draw_circle(hand, 5, STEEL.lightened(0.15))
	# Counter
	draw_rect(Rect2(-64, -22, 128, 36), RUST)
	draw_rect(Rect2(-64, -22, 128, 7), RUST.lightened(0.25))
	draw_rect(Rect2(-56, -10, 112, 18), RUST.darkened(0.2))
	# Crates of produce on the counter
	draw_rect(Rect2(-52, -34, 26, 14), Color(0.55, 0.36, 0.22))
	for i in 3:
		draw_circle(Vector2(-46 + i * 7, -35), 4, Defs.CROPS["redroot"]["color"])
	draw_rect(Rect2(28, -34, 26, 14), Color(0.55, 0.36, 0.22))
	for i in 2:
		draw_circle(Vector2(35 + i * 11, -36), 5, Defs.CROPS["glowmelon"]["color"])
	# Striped awning
	var top := -118.0
	for i in 8:
		var x0 := -78.0 + i * 19.5
		var c := CREAM if i % 2 == 0 else RUST.lightened(0.1)
		draw_colored_polygon(PackedVector2Array([Vector2(x0, top), Vector2(x0 + 19.5, top), Vector2(x0 + 19.5, top + 24), Vector2(x0, top + 24)]), c)
		draw_circle(Vector2(x0 + 9.75, top + 24), 9.75, c)
	draw_line(Vector2(-78, top), Vector2(78, top), CREAM.darkened(0.3), 3.0)
	# Sign
	draw_rect(Rect2(-34, top - 22, 68, 20), Color(0.16, 0.12, 0.16))
	draw_rect(Rect2(-34, top - 22, 68, 20), CYAN, false, 1.5)
	draw_circle(Vector2(-20, top - 12), 4, Defs.CROPS["redroot"]["color"])
	draw_line(Vector2(-10, top - 12), Vector2(4, top - 12), CREAM, 2.0)
	draw_circle(Vector2(18, top - 12), 5, Color(1.0, 0.82, 0.3))   # coin

# --- hab pod (bed) -------------------------------------------------------------
func _draw_bed() -> void:
	_ellipse(Vector2(0, 6), Vector2(92, 20), Color(0.15, 0.06, 0.04, 0.35))
	# Legs
	draw_rect(Rect2(-60, -14, 8, 18), STEEL.darkened(0.35))
	draw_rect(Rect2(52, -14, 8, 18), STEEL.darkened(0.35))
	# Capsule body
	var body := Rect2(-80, -78, 160, 66)
	draw_rect(Rect2(body.position + Vector2(33, 0), Vector2(94, 66)), CREAM)
	draw_circle(Vector2(-47, -45), 33, CREAM)
	draw_circle(Vector2(47, -45), 33, CREAM)
	draw_rect(Rect2(-80, -30, 160, 10), CREAM.darkened(0.12))  # belly band
	draw_rect(Rect2(-60, -26, 120, 4), RUST)
	# Hatch with a cosy window
	draw_circle(Vector2(0, -50), 22, STEEL.darkened(0.1))
	var glow := 0.75 + 0.1 * sin(_time * 1.4)
	draw_circle(Vector2(0, -50), 17, Color(1.0, 0.78, 0.45) * Color(glow, glow, glow, 1))
	draw_arc(Vector2(0, -50), 17, 0, TAU, 32, STEEL.darkened(0.4), 2.0)
	draw_arc(Vector2(0, -50), 12, PI * 1.1, PI * 1.5, 8, Color(1, 1, 1, 0.6), 2.0)
	# Side window + vents
	draw_circle(Vector2(-50, -50), 9, Color(0.3, 0.42, 0.6))
	draw_circle(Vector2(-53, -53), 3, Color(1, 1, 1, 0.5))
	for i in 3:
		draw_line(Vector2(40 + i * 8, -60), Vector2(40 + i * 8, -40), CREAM.darkened(0.25), 2.0)
	# Status light
	draw_circle(Vector2(66, -66), 3.5, Color(0.5, 1.0, 0.55, 0.6 + 0.4 * sin(_time * 2.0)))
	# Little "Zz" decal
	draw_line(Vector2(-14, -84), Vector2(-6, -84), RUST, 2.0)
	draw_line(Vector2(-6, -84), Vector2(-14, -92), RUST, 2.0)
	draw_line(Vector2(-14, -92), Vector2(-6, -92), RUST, 2.0)

# --- hive entrance mound -----------------------------------------------------
func _draw_hive() -> void:
	_ellipse(Vector2(0, 10), Vector2(120, 26), Color(0.08, 0.03, 0.08, 0.45))
	# Lumpy organic mound built from overlapping blobs.
	var blobs := [[Vector2(-70, -30), 46], [Vector2(70, -34), 44], [Vector2(-34, -70), 56], [Vector2(36, -74), 54], [Vector2(0, -104), 50], [Vector2(0, -40), 60]]
	for b in blobs:
		draw_circle(b[0] + Vector2(0, 6), b[1], HIVE_DARK)
	for b in blobs:
		draw_circle(b[0], b[1], HIVE_MID)
	for b in blobs:
		draw_circle(b[0] + Vector2(-8, -10), float(b[1]) * 0.55, Color(HIVE_LIGHT, 0.55))
	# Ribbed resin ridges
	for i in 5:
		var x := -60.0 + i * 30.0
		draw_arc(Vector2(x, -40), 34, PI * 1.15, PI * 1.85, 10, Color(HIVE_DARK, 0.6), 3.0)
	# Bioluminescent nodes
	var spots := [Vector2(-80, -48), Vector2(-48, -98), Vector2(22, -122), Vector2(62, -86), Vector2(88, -38), Vector2(-20, -66), Vector2(40, -40)]
	for i in spots.size():
		var s: Vector2 = spots[i]
		var pulse := 0.5 + 0.5 * sin(_time * 2.4 + i * 1.3)
		draw_circle(s, 12 + pulse * 4, Color(CYAN, 0.12 + 0.1 * pulse))
		draw_circle(s, 5, Color(CYAN, 0.7 + 0.3 * pulse))
		draw_circle(s + Vector2(-1.5, -1.5), 2, Color(1, 1, 1, 0.8))
	# Dark opening with a glowing lip
	var op := Vector2(0, -22)
	var lip := 0.5 + 0.5 * sin(_time * 1.8)
	_ellipse(op, Vector2(52 + lip * 3, 34 + lip * 2), Color(CYAN, 0.22 + 0.15 * lip))
	_ellipse(op, Vector2(46, 30), HIVE_DARK.lightened(0.05))
	_ellipse(op + Vector2(0, 4), Vector2(38, 23), Color(0.04, 0.01, 0.06))
	# Faint eyes deep in the dark, now and then.
	if fmod(_time, 7.0) > 5.8:
		draw_circle(op + Vector2(-8, 4), 2.2, Color(1.0, 0.2, 0.15))
		draw_circle(op + Vector2(8, 4), 2.2, Color(1.0, 0.2, 0.15))
	# Drips / tendrils at the base
	for k in 6:
		var bx := -60.0 + k * 24.0
		draw_line(Vector2(bx, -4), Vector2(bx + 6, 8), HIVE_MID.darkened(0.2), 5.0)

# --- dome glass overlay (drawn above everything, very faint) -----------------
func _draw_dome_glass() -> void:
	var dc := WorldLayout.DOME_CENTER - position
	var dr := WorldLayout.DOME_RADIUS
	draw_arc(dc, dr, 0, TAU, 160, Color(CREAM, 0.55), 9.0)
	draw_arc(dc, dr - 7.0, 0, TAU, 160, Color(CREAM, 0.22), 3.0)
	draw_arc(dc, dr + 6.0, 0, TAU, 160, Color(0.35, 0.18, 0.12, 0.35), 2.0)
	# Glass sheen: a soft highlight on the upper-left of the dome.
	draw_arc(dc, dr * 0.9, PI * 1.08, PI * 1.42, 40, Color(1, 1, 1, 0.10), 26.0)
	draw_arc(dc, dr * 0.8, PI * 1.15, PI * 1.32, 30, Color(1, 1, 1, 0.07), 12.0)
	# Struts where the panels meet the rim.
	for k in 16:
		var ang := TAU * k / 16.0
		var d := Vector2(cos(ang), sin(ang))
		draw_line(dc + d * (dr - 12.0), dc + d * (dr + 4.0), Color(CREAM.darkened(0.2), 0.8), 4.0)
	draw_circle(dc, dr, Color(CREAM, 0.035))

func _ellipse(c: Vector2, r: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 28:
		var a := TAU * k / 28.0
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	draw_colored_polygon(pts, col)
