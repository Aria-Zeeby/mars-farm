class_name UiUtil
## Pure UI helpers + shared style (no autoload access, so tests can call them directly).

const CREAM := Color("f4e9d8")
const CREAM_DIM := Color("cbbfae")
const TERRACOTTA := Color("c8643c")
const RUST := Color("8a3b22")
const TEAL := Color("3fc7b4")
const INK := Color(0.11, 0.07, 0.08, 0.86)
const INK_SOFT := Color(0.16, 0.10, 0.11, 0.78)
const DANGER := Color("e4573f")
const DUSK_BLUE := Color("6f86b8")

const CONTROLS_TEXT := "WASD move · LMB/J use tool (farm) / swing (hive) · RMB/K shoot · Space dodge · E interact · 1-4 tools · Z sleep · Esc pause"
const CONTROLS_ROWS := [
	["WASD", "move"],
	["LMB / J", "use tool (farm) · swing (hive)"],
	["RMB / K", "shoot"],
	["Space", "dodge"],
	["E", "interact"],
	["1-4", "tools"],
	["Z", "sleep to next sol"],
	["Esc", "pause"],
	["H / F1", "this help"],
]

## Countdown line for the HUD clock.
static func raid_text(sol: int, next_raid: int, raid_today: bool, hold: bool, t: float, dusk_t: float = 0.72) -> String:
	if hold:
		return "RAID: HOLD THE DOME"
	if raid_today and t < dusk_t:
		return "RAID AT DUSK"
	var n: int = maxi(1, next_raid - sol)
	return "Raid in %d sol%s" % [n, "" if n == 1 else "s"]

static func phase_name(phase: String, hold: bool) -> String:
	if hold:
		return "Raid"
	return phase.capitalize()

## Farm tint for a CanvasModulate. t = SolClock.t (0..1). Value never drops below ~0.35.
static func daylight_color(t: float, hold: bool) -> Color:
	if hold:
		return DUSK_BLUE
	var keys := [
		[0.00, Color(0.46, 0.50, 0.70)],  # pre-dawn
		[0.08, Color(1.00, 0.93, 0.86)],  # warm peach day
		[0.50, Color(1.00, 0.95, 0.88)],
		[0.64, Color(1.00, 0.84, 0.64)],  # golden late afternoon
		[0.72, DUSK_BLUE],                # Mars blue dusk
		[0.85, Color(0.38, 0.43, 0.64)],  # night begins
		[1.00, Color(0.35, 0.40, 0.62)],  # deep navy, still readable
	]
	t = clamp(t, 0.0, 1.0)
	for i in range(1, keys.size()):
		var a: Array = keys[i - 1]
		var b: Array = keys[i]
		var ta: float = a[0]
		var tb: float = b[0]
		if t <= tb:
			var ca: Color = a[1]
			var cb: Color = b[1]
			var c := ca.lerp(cb, (t - ta) / maxf(0.0001, tb - ta))
			return _floor_value(c, 0.35)
	return keys[keys.size() - 1][1]

static func _floor_value(c: Color, v: float) -> Color:
	var m: float = max(c.r, max(c.g, c.b))
	if m < v and m > 0.0:
		var k := v / m
		return Color(c.r * k, c.g * k, c.b * k, c.a)
	return c

static func lane_names(lanes: Array) -> String:
	var out: PackedStringArray = []
	for l in lanes:
		if typeof(l) == TYPE_INT and l >= 0 and l < WorldLayout.LANE_NAMES.size():
			out.append(WorldLayout.LANE_NAMES[l])
		else:
			out.append(str(l))
	return ", ".join(out)

# --- style -------------------------------------------------------------------
static func panel(bg: Color = INK, radius: int = 14, border: Color = Color(1, 1, 1, 0.06), pad: int = 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.set_border_width_all(1)
	s.border_color = border
	s.shadow_color = Color(0, 0, 0, 0.28)
	s.shadow_size = 8
	s.shadow_offset = Vector2(0, 3)
	s.content_margin_left = pad + 4
	s.content_margin_right = pad + 4
	s.content_margin_top = pad
	s.content_margin_bottom = pad
	s.anti_aliasing = true
	return s

static func style_button(b: Button, accent: Color = TERRACOTTA, font_size: int = 22) -> void:
	var normal := panel(accent, 12, Color(1, 1, 1, 0.12), 10)
	normal.shadow_size = 6
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = accent.lightened(0.12)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = accent.darkened(0.15)
	pressed.shadow_size = 2
	var focus := normal.duplicate() as StyleBoxFlat
	focus.bg_color = accent.lightened(0.08)
	focus.border_color = CREAM
	focus.set_border_width_all(3)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("focus", focus)
	b.add_theme_color_override("font_color", CREAM)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_focus_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", CREAM)
	b.add_theme_font_size_override("font_size", font_size)

static func label(text: String, size: int = 18, color: Color = CREAM, outline: int = 0) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if outline > 0:
		l.add_theme_constant_override("outline_size", outline)
		l.add_theme_color_override("font_outline_color", Color(0.08, 0.04, 0.05, 0.9))
	return l

static func panel_container(style: StyleBoxFlat) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", style)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

## Grid of key / meaning rows for the controls card and help panel.
static func controls_grid(key_color: Color = TEAL, size: int = 16) -> GridContainer:
	var g := GridContainer.new()
	g.columns = 2
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 3)
	for row in CONTROLS_ROWS:
		var r: Array = row
		g.add_child(label(str(r[0]), size, key_color))
		g.add_child(label(str(r[1]), size, CREAM))
	return g
