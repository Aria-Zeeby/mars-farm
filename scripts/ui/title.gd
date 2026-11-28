extends Control
## Title screen. OWNED BY UI/feel. Contract: on Play → GameState.new_run(); EventBus.scene_change_requested.emit("farm")
## Mars-at-dusk backdrop is drawn in code (_draw); widgets are built in _ready.

const MOTES := 70

var _time := 0.0
var _motes: Array[Vector3] = []   # x, y (0..1 of screen), speed
var _specks: Array[Vector2] = []  # hive specks, local to the hive mound (0..1)
var _play: Button

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in MOTES:
		_motes.append(Vector3(rng.randf(), rng.randf(), rng.randf_range(0.004, 0.02)))
	for i in 14:
		_specks.append(Vector2(rng.randf_range(0.15, 0.85), rng.randf_range(0.25, 0.9)))
	_build_ui()
	resized.connect(queue_redraw)

func _build_ui() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 14)
	center.add_child(col)

	var title := UiUtil.label("MARS FARM", 112, UiUtil.CREAM, 18)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_outline_color", UiUtil.RUST.darkened(0.45))
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.35))
	title.add_theme_constant_override("shadow_offset_y", 6)
	col.add_child(title)

	var tag := UiUtil.label("Grow by day. Hold the dome at dusk. Climb the hive.", 24, UiUtil.CREAM, 6)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(tag)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 18)
	col.add_child(spacer)

	_play = Button.new()
	_play.text = "Play"
	_play.custom_minimum_size = Vector2(240, 60)
	_play.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UiUtil.style_button(_play, UiUtil.TERRACOTTA, 28)
	_play.pressed.connect(_on_play)
	col.add_child(_play)

	var hint := UiUtil.label("Enter to start", 15, UiUtil.CREAM_DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(hint)

	var card := UiUtil.panel_container(UiUtil.panel(UiUtil.INK_SOFT, 16))
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var cv := VBoxContainer.new()
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cv.add_child(UiUtil.label("CONTROLS", 14, UiUtil.TERRACOTTA.lightened(0.25)))
	cv.add_child(UiUtil.controls_grid(UiUtil.TEAL, 16))
	card.add_child(cv)
	col.add_child(card)

	_play.call_deferred("grab_focus")

func _on_play() -> void:
	Sfx.play("click")
	_play.disabled = true
	GameState.new_run()
	EventBus.scene_change_requested.emit("farm")

func _unhandled_input(event: InputEvent) -> void:
	# Enter works even if focus wandered off the button.
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.physical_keycode
		if (k == KEY_ENTER or k == KEY_KP_ENTER) and not _play.disabled:
			get_viewport().set_input_as_handled()
			_on_play()

func _process(delta: float) -> void:
	_time += delta
	for i in _motes.size():
		var m := _motes[i]
		m.x += m.z * delta * 2.0
		m.y += sin(_time * 0.7 + i) * 0.0006
		if m.x > 1.05:
			m.x = -0.05
		_motes[i] = m
	queue_redraw()

func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 0 or h <= 0:
		return
	# Sky: rust at the horizon → dusk blue overhead.
	var sky_top := Color("2c3f6e")
	var sky_mid := Color("6f86b8")
	var sky_low := Color("d58a5e")
	var horizon := h * 0.68
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h * 0.42), Vector2(0, h * 0.42)]),
		PackedColorArray([sky_top, sky_top, sky_mid, sky_mid]))
	draw_polygon(PackedVector2Array([Vector2(0, h * 0.42), Vector2(w, h * 0.42), Vector2(w, horizon), Vector2(0, horizon)]),
		PackedColorArray([sky_mid, sky_mid, sky_low, sky_low]))
	# Small cool sun low near the horizon (Martian sunsets go blue around the sun).
	var sun := Vector2(w * 0.72, horizon - h * 0.06)
	for i in 6:
		draw_circle(sun, 12.0 + i * 16.0, Color(0.75, 0.85, 1.0, 0.07))
	draw_circle(sun, 10.0, Color(0.95, 0.97, 1.0, 0.95))
	# A few stars overhead.
	for i in 24:
		var sx := fmod(i * 197.31, w)
		var sy := fmod(i * 61.7, h * 0.3)
		var a := 0.25 + 0.25 * sin(_time * 1.3 + i)
		draw_circle(Vector2(sx, sy), 1.3, Color(1, 1, 1, a))

	# Far dunes.
	_dune(horizon - h * 0.02, h * 0.05, 0.004, 1.0, Color("9b4a32"))
	# Hive silhouette on the far right ridge.
	_hive(Vector2(w * 0.86, horizon + h * 0.01), h * 0.2)
	# Mid dunes.
	_dune(horizon + h * 0.05, h * 0.06, 0.006, 2.3, Color("7a3524"))
	# The dome on the left.
	_dome(Vector2(w * 0.2, horizon + h * 0.11), h * 0.11)
	# Near dunes.
	_dune(horizon + h * 0.16, h * 0.07, 0.0035, 4.1, Color("4a1f18"))

	# Dust motes drifting across.
	for m in _motes:
		var p := Vector2(m.x * w, m.y * h)
		draw_circle(p, 1.0 + m.z * 90.0, Color(1.0, 0.82, 0.66, 0.10 + m.z * 6.0))
	# Soft vignette at the bottom so the card reads.
	draw_polygon(PackedVector2Array([Vector2(0, h * 0.6), Vector2(w, h * 0.6), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0.05, 0.02, 0.03, 0.55), Color(0.05, 0.02, 0.03, 0.55)]))

func _dune(base_y: float, amp: float, freq: float, seed_off: float, color: Color) -> void:
	var w := size.x
	var pts := PackedVector2Array()
	var steps := 48
	for i in steps + 1:
		var x := w * i / steps
		var y := base_y - amp * (0.55 * sin(x * freq + seed_off) + 0.3 * sin(x * freq * 2.7 + seed_off * 1.7) + 0.15 * sin(x * freq * 6.1))
		pts.append(Vector2(x, y))
	pts.append(Vector2(w, size.y))
	pts.append(Vector2(0, size.y))
	draw_colored_polygon(pts, color)

func _dome(c: Vector2, r: float) -> void:
	# glow
	var pulse := 0.85 + 0.15 * sin(_time * 1.6)
	for i in 7:
		draw_circle(c, r * (1.1 + i * 0.22), Color(1.0, 0.86, 0.6, 0.05 * pulse))
	# glass half-disc
	var pts := PackedVector2Array()
	for i in 33:
		var a := PI + PI * i / 32.0
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	draw_colored_polygon(pts, Color(1.0, 0.9, 0.72, 0.85))
	draw_polyline(pts, Color(1.0, 0.97, 0.88), 2.0, true)
	# struts
	for i in range(1, 4):
		var a := PI + PI * i / 4.0
		draw_line(c, c + Vector2(cos(a), sin(a)) * r, Color(0.75, 0.55, 0.4, 0.6), 1.5, true)
	draw_arc(c, r * 0.55, PI, TAU, 24, Color(0.75, 0.55, 0.4, 0.6), 1.5, true)
	# base
	draw_rect(Rect2(c.x - r * 1.08, c.y - 3, r * 2.16, 7), Color("3a1a14"))

func _hive(base: Vector2, hgt: float) -> void:
	var wid := hgt * 0.9
	var pts := PackedVector2Array()
	for i in 25:
		var k := float(i) / 24.0
		var x := lerpf(-wid * 0.5, wid * 0.5, k)
		var bump := sin(k * PI) * hgt + sin(k * 17.0) * hgt * 0.04 + sin(k * 7.0) * hgt * 0.06
		pts.append(base + Vector2(x, -bump))
	pts.append(base + Vector2(wid * 0.5, 30))
	pts.append(base + Vector2(-wid * 0.5, 30))
	draw_colored_polygon(pts, Color(0.12, 0.06, 0.18, 0.72))
	for i in _specks.size():
		var s := _specks[i]
		var p := base + Vector2(lerpf(-wid * 0.35, wid * 0.35, s.x), -hgt * (1.0 - s.y) * 0.85 - 4)
		var a := 0.35 + 0.45 * (0.5 + 0.5 * sin(_time * 2.2 + i * 1.7))
		draw_circle(p, 5.0, Color(0.25, 0.94, 0.82, a * 0.25))
		draw_circle(p, 2.0, Color(0.25, 0.94, 0.82, a))
