extends Node2D
## Static Mars ground under everything on the farm map. OWNED BY Farm.
## Terracotta base, dust patches, craters, pebbles and rocks (seeded, so the map is stable),
## and the warmer floor + rim footing of the glass dome. Never draws lanes or pads (Defense owns them),
## and keeps rocks off WorldLayout.LANES / TOWER_PADS / points of interest.

const SEED := 7177
const BASE := Color(0.62, 0.30, 0.19)
const DARK := Color(0.42, 0.19, 0.12)
const LIGHT := Color(0.80, 0.47, 0.30)
const DUST := Color(0.88, 0.62, 0.42)
const DOME_FLOOR := Color(0.78, 0.46, 0.30)

var _patches: Array = []   # [pos, radius, color]
var _craters: Array = []   # [pos, radius]
var _rocks: Array = []     # [pos, PackedVector2Array, shade]
var _pebbles: Array = []   # [pos, radius, color]

func _ready() -> void:
	z_index = -20
	z_as_relative = false
	_generate()
	queue_redraw()

## True if p is far enough from lanes, pads, the farm grid and points of interest to hold a prop.
static func is_clear(p: Vector2, margin: float) -> bool:
	for lane in WorldLayout.LANES:
		for i in range(lane.size() - 1):
			var a: Vector2 = lane[i]
			var b: Vector2 = lane[i + 1]
			if Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) < margin + 40.0:
				return false
	for pad in WorldLayout.TOWER_PADS:
		if (pad as Vector2).distance_to(p) < margin + 70.0:
			return false
	for poi in [WorldLayout.TRADER_POS, WorldLayout.BED_POS, WorldLayout.HIVE_ENTRANCE_POS, WorldLayout.PLAYER_SPAWN]:
		if (poi as Vector2).distance_to(p) < margin + 120.0:
			return false
	if WorldLayout.farm_rect().grow(margin + 30.0).has_point(p):
		return false
	return true

func _in_dome(p: Vector2, pad: float = 0.0) -> bool:
	return p.distance_to(WorldLayout.DOME_CENTER) < WorldLayout.DOME_RADIUS + pad

func _generate() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var r := WorldLayout.WORLD_RECT
	# Big soft value patches give the ground its range.
	for i in 70:
		var p := Vector2(rng.randf_range(r.position.x, r.end.x), rng.randf_range(r.position.y, r.end.y))
		var tone := rng.randf()
		var col: Color = DARK if tone < 0.45 else (LIGHT if tone < 0.85 else DUST)
		col.a = rng.randf_range(0.10, 0.22)
		_patches.append([p, rng.randf_range(60.0, 220.0), col])
	# Craters outside the dome.
	var tries := 0
	while _craters.size() < 14 and tries < 400:
		tries += 1
		var p := Vector2(rng.randf_range(40, r.end.x - 40), rng.randf_range(40, r.end.y - 40))
		var rad := rng.randf_range(22.0, 70.0)
		if _in_dome(p, rad + 30.0) or not is_clear(p, rad):
			continue
		_craters.append([p, rad])
	# Rocks: chunky irregular polygons.
	tries = 0
	while _rocks.size() < 46 and tries < 1500:
		tries += 1
		var p := Vector2(rng.randf_range(30, r.end.x - 30), rng.randf_range(30, r.end.y - 30))
		var size := rng.randf_range(8.0, 26.0)
		if _in_dome(p, 20.0) and size > 12.0:
			continue
		if not is_clear(p, size):
			continue
		var pts := PackedVector2Array()
		var n := rng.randi_range(6, 9)
		for k in n:
			var ang := TAU * k / n + rng.randf_range(-0.25, 0.25)
			var rr := size * rng.randf_range(0.7, 1.15)
			pts.append(Vector2(cos(ang) * rr, sin(ang) * rr * 0.72))
		_rocks.append([p, pts, rng.randf_range(0.0, 1.0)])
	# Pebbles everywhere except the farm grid: tiny value noise.
	for i in 520:
		var p := Vector2(rng.randf_range(0, r.end.x), rng.randf_range(0, r.end.y))
		if WorldLayout.farm_rect().grow(6).has_point(p):
			continue
		var col: Color = DARK.darkened(0.15) if rng.randf() < 0.6 else LIGHT.lightened(0.1)
		col.a = rng.randf_range(0.35, 0.7)
		_pebbles.append([p, rng.randf_range(1.5, 4.0), col])

func _draw() -> void:
	var r := WorldLayout.WORLD_RECT
	draw_rect(r, BASE)
	for pa in _patches:
		draw_circle(pa[0], pa[1], pa[2])
		draw_circle(pa[0], float(pa[1]) * 0.6, pa[2])
	# Dome floor: warmer, smoother, with a darker footing ring under the glass.
	var dc := WorldLayout.DOME_CENTER
	var dr := WorldLayout.DOME_RADIUS
	draw_circle(dc, dr + 14.0, Color(0.30, 0.14, 0.09, 0.35))
	draw_circle(dc, dr, DOME_FLOOR)
	draw_circle(dc, dr * 0.82, Color(0.84, 0.52, 0.34, 0.45))
	draw_circle(dc, dr * 0.55, Color(0.88, 0.58, 0.38, 0.35))
	# Floor panel seams inside the dome.
	for k in 12:
		var ang := TAU * k / 12.0
		draw_line(dc + Vector2(cos(ang), sin(ang)) * dr * 0.35, dc + Vector2(cos(ang), sin(ang)) * (dr - 6.0), Color(0.55, 0.30, 0.20, 0.18), 2.0)
	draw_arc(dc, dr * 0.35, 0, TAU, 64, Color(0.55, 0.30, 0.20, 0.18), 2.0)
	draw_arc(dc, dr * 0.7, 0, TAU, 96, Color(0.55, 0.30, 0.20, 0.14), 2.0)
	for cr in _craters:
		var p: Vector2 = cr[0]
		var rad: float = cr[1]
		draw_circle(p + Vector2(0, rad * 0.12), rad * 1.12, Color(LIGHT, 0.35))   # raised lip
		draw_circle(p, rad, DARK)
		draw_circle(p + Vector2(rad * 0.12, rad * 0.16), rad * 0.78, Color(0.33, 0.14, 0.09))
		draw_arc(p, rad, PI * 1.05, PI * 1.95, 24, Color(DUST, 0.55), 3.0)       # lit far rim
	for pb in _pebbles:
		draw_circle(pb[0], pb[1], pb[2])
	for rk in _rocks:
		var p: Vector2 = rk[0]
		var pts: PackedVector2Array = rk[1]
		var shade: float = rk[2]
		var body := DARK.lerp(BASE, shade * 0.6)
		var shadow := PackedVector2Array()
		var top := PackedVector2Array()
		for v in pts:
			shadow.append(p + v * Vector2(1.15, 0.9) + Vector2(4, 6))
			top.append(p + v * 0.62 + Vector2(-2, -3))
		draw_colored_polygon(shadow, Color(0.2, 0.08, 0.05, 0.35))
		var body_pts := PackedVector2Array()
		for v in pts:
			body_pts.append(p + v)
		draw_colored_polygon(body_pts, body)
		draw_colored_polygon(top, body.lightened(0.22))
