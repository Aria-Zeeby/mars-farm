extends Node2D
## Draws the crop grid from GameState.plots plus the target-cell highlight. OWNED BY Farm.
## Pure view: redraws every frame (40 cells, cheap) so ripe crops can bob and glow.

const TILE := WorldLayout.TILE
const DRY := Color(0.56, 0.31, 0.20)
const TILLED := Color(0.40, 0.21, 0.13)
const WET := Color(0.25, 0.13, 0.10)
const BORDER := Color(0.86, 0.78, 0.64)
const LEAF := Color(0.42, 0.78, 0.38)
const LEAF_DARK := Color(0.24, 0.52, 0.28)

var target := Vector2i(-1, -1)
var target_valid := false
var _time := 0.0

func _ready() -> void:
	z_index = -10
	z_as_relative = false
	EventBus.plot_changed.connect(func(_c: Vector2i) -> void: queue_redraw())

func _process(delta: float) -> void:
	_time += delta
	queue_redraw()

func _plot(c: Vector2i) -> Dictionary:
	if not GameState.plots.has(c):
		GameState.plots[c] = GameState.empty_plot()
	return GameState.plots[c]

func _draw() -> void:
	var fr := WorldLayout.farm_rect()
	# Raised planter frame.
	draw_rect(fr.grow(10), Color(0.25, 0.12, 0.08, 0.45))
	draw_rect(fr.grow(7), BORDER)
	draw_rect(fr.grow(7), BORDER.darkened(0.35), false, 2.0)
	draw_rect(fr.grow(2), Color(0.30, 0.16, 0.10))
	for x in WorldLayout.FARM_SIZE.x:
		for y in WorldLayout.FARM_SIZE.y:
			_draw_cell(Vector2i(x, y))
	# Frame corner bolts.
	for corner in [fr.position, Vector2(fr.end.x, fr.position.y), fr.end, Vector2(fr.position.x, fr.end.y)]:
		draw_circle(corner, 5, BORDER.darkened(0.45))
	if WorldLayout.is_farm_cell(target):
		var rect := Rect2(WorldLayout.FARM_ORIGIN + Vector2(target) * TILE, Vector2(TILE, TILE)).grow(-2)
		var col := Color(0.45, 1.0, 0.55) if target_valid else Color(1.0, 0.35, 0.3)
		var pulse := 0.55 + 0.25 * sin(_time * 6.0)
		draw_rect(rect, Color(col, 0.12 * pulse))
		draw_rect(rect, Color(col, pulse), false, 3.0)

func _draw_cell(c: Vector2i) -> void:
	var p := _plot(c)
	var rect := Rect2(WorldLayout.FARM_ORIGIN + Vector2(c) * TILE, Vector2(TILE, TILE)).grow(-2)
	var tilled: bool = bool(p.get("tilled", false))
	var watered: bool = bool(p.get("watered", false))
	var soil := DRY
	if tilled:
		soil = WET if watered else TILLED
	draw_rect(rect, soil)
	if not tilled:
		# Dry crust: a few cracks.
		var h := (c.x * 73 + c.y * 31) % 5
		var o := rect.position
		draw_line(o + Vector2(12 + h * 3, 14), o + Vector2(30, 26 + h), DRY.darkened(0.2), 1.5)
		draw_line(o + Vector2(30, 26 + h), o + Vector2(44, 22), DRY.darkened(0.2), 1.5)
		draw_line(o + Vector2(20, 44), o + Vector2(36 + h * 2, 50), DRY.darkened(0.18), 1.5)
	else:
		# Furrows.
		for i in 3:
			var fy := rect.position.y + 14.0 + i * 16.0
			draw_line(Vector2(rect.position.x + 6, fy), Vector2(rect.end.x - 6, fy), soil.darkened(0.3), 3.0)
			draw_line(Vector2(rect.position.x + 6, fy + 3), Vector2(rect.end.x - 6, fy + 3), soil.lightened(0.12), 1.0)
		if watered:
			draw_rect(rect, Color(0.35, 0.55, 0.85, 0.10))
			draw_circle(rect.position + Vector2(16, 20), 3, Color(0.6, 0.8, 1.0, 0.35))
			draw_circle(rect.position + Vector2(44, 40), 2, Color(0.6, 0.8, 1.0, 0.35))
	draw_rect(rect, Color(0, 0, 0, 0.18), false, 1.0)
	var crop: String = String(p.get("crop", ""))
	if crop != "":
		_draw_crop(WorldLayout.cell_to_world(c), crop, FarmLogic.stage(p), float(c.x * 1.7 + c.y * 2.3))

func _draw_crop(at: Vector2, crop: String, st: int, phase: float) -> void:
	var col: Color = Defs.CROPS[crop]["color"]
	var base := at + Vector2(0, 10)
	match st:
		FarmLogic.STAGE_SPROUT:
			draw_line(base, base + Vector2(0, -10), LEAF_DARK, 2.0)
			_leaf(base + Vector2(0, -10), Vector2(-8, -4), LEAF)
			_leaf(base + Vector2(0, -10), Vector2(8, -5), LEAF)
		FarmLogic.STAGE_LEAFY:
			draw_circle(base + Vector2(0, 2), 12, Color(0, 0, 0, 0.18))
			for k in 5:
				var ang := -PI * 0.5 + (k - 2) * 0.55
				_leaf(base, Vector2(cos(ang), sin(ang)) * 16.0, LEAF if k % 2 == 0 else LEAF_DARK)
			draw_circle(base + Vector2(0, -3), 4, col.darkened(0.3))
		FarmLogic.STAGE_RIPE:
			var bob := sin(_time * 3.0 + phase) * 2.0
			var glow := 0.5 + 0.5 * sin(_time * 4.0 + phase)
			draw_circle(base + Vector2(0, 3), 15, Color(0, 0, 0, 0.22))
			draw_circle(base + Vector2(0, -6 + bob), 22 + glow * 3, Color(col, 0.10 + 0.08 * glow))
			for k in 4:
				var ang := -PI * 0.5 + (k - 1.5) * 0.7
				_leaf(base, Vector2(cos(ang), sin(ang)) * 15.0, LEAF_DARK)
			if crop == "glowmelon":
				var mc := base + Vector2(0, -6 + bob)
				draw_circle(mc, 12, col.darkened(0.25))
				draw_circle(mc, 10, col)
				for s in 3:
					draw_arc(mc, 10 - s * 3.5, -PI * 0.9, -PI * 0.1, 10, col.darkened(0.3), 1.5)
				draw_circle(mc + Vector2(-4, -4), 3, Color(1, 1, 1, 0.6))
			else:
				var rc := base + Vector2(0, -3 + bob)
				var bulb := PackedVector2Array([rc + Vector2(0, 12), rc + Vector2(-9, 2), rc + Vector2(-7, -7), rc + Vector2(0, -10), rc + Vector2(7, -7), rc + Vector2(9, 2)])
				draw_colored_polygon(bulb, col)
				draw_line(rc + Vector2(-4, -3), rc + Vector2(2, 1), col.darkened(0.35), 1.5)
				draw_circle(rc + Vector2(-3, -5), 2.5, Color(1, 1, 1, 0.5))
				_leaf(rc + Vector2(0, -9), Vector2(-7, -10), LEAF)
				_leaf(rc + Vector2(0, -9), Vector2(7, -11), LEAF)

func _leaf(from: Vector2, dir: Vector2, col: Color) -> void:
	var n := Vector2(-dir.y, dir.x).normalized() * dir.length() * 0.3
	var tip := from + dir
	var mid := from + dir * 0.5
	draw_colored_polygon(PackedVector2Array([from, mid + n, tip, mid - n]), col)
