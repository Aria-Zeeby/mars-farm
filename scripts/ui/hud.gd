extends CanvasLayer
## HUD. OWNED BY UI/feel. Hidden on the title. Reads GameState / SolClock / EventBus only.
## Clock + credits + HP (top-left), inventory (top-right), farm tool bar (bottom), hive floor,
## toasts (top-centre), raid banner, controls help (H / F1, auto-shown first ~20 s on the farm), pause (Esc).
## Any node in group "modal_ui" that is visible blocks Esc-to-pause (so a trader panel can use Esc to close).

const HELP_AUTO_SECONDS := 20.0
const TOAST_SECONDS := 3.0
const MAX_TOASTS := 4
const TOOL_NAMES := ["Till", "Redroot", "Glowmelon", "Water"]

var root: Control
# clock panel
var sol_label: Label
var phase_label: Label
var raid_label: Label
var day_bar: DayBar
var credits_label: Label
var hp_bar: ProgressBar
var hp_label: Label
var _hp_fill: StyleBoxFlat
# inventory / hive
var inv_panel: PanelContainer
var inv_label: Label
var hive_panel: PanelContainer
var hive_label: Label
# tool bar
var toolbar: HBoxContainer
var tool_chips: Array[PanelContainer] = []
var tool_labels: Array[Label] = []
var _chip_on: StyleBoxFlat
var _chip_off: StyleBoxFlat
# toasts / banner / help / pause
var toast_box: VBoxContainer
var banner: Label
var banner_sub: Label
var banner_holder: Control
var _banner_tw: Tween
var help_panel: PanelContainer
var pause_menu: Control
var _resume_btn: Button

var _farm_time := 0.0
var _help_forced := -1        # -1 auto, 0 hidden, 1 shown
var _last_phase := ""
var _last_tool := -1

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_build_clock()
	_build_inventory()
	_build_toolbar()
	_build_toasts()
	_build_banner()
	_build_help()
	_build_pause()
	var dl := Node.new()
	dl.name = "DaylightDriver"
	dl.set_script(load("res://scripts/ui/daylight.gd"))
	dl.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(dl)

	EventBus.toast.connect(show_toast)
	EventBus.player_hp_changed.connect(_on_hp)
	EventBus.credits_changed.connect(func(_v): _refresh_credits())
	EventBus.inventory_changed.connect(_refresh_inventory)
	EventBus.raid_forecast.connect(_on_forecast)
	EventBus.raid_started.connect(_on_raid_started)
	EventBus.raid_ended.connect(_on_raid_ended)
	EventBus.hive_floor_entered.connect(func(_n): _refresh_inventory())
	_on_hp(GameState.hp, GameState.max_hp)
	_refresh_credits()
	_refresh_inventory()

# --- build -------------------------------------------------------------------
func _build_clock() -> void:
	var p := UiUtil.panel_container(UiUtil.panel(UiUtil.INK, 14))
	p.position = Vector2(16, 14)
	p.custom_minimum_size = Vector2(270, 0)
	root.add_child(p)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sol_label = UiUtil.label("Sol 1", 26, UiUtil.CREAM)
	phase_label = UiUtil.label("Day", 16, UiUtil.CREAM_DIM)
	phase_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	phase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	phase_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(sol_label)
	top.add_child(phase_label)
	v.add_child(top)
	day_bar = DayBar.new()
	day_bar.custom_minimum_size = Vector2(0, 12)
	day_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(day_bar)
	raid_label = UiUtil.label("", 16, UiUtil.TEAL)
	v.add_child(raid_label)
	var sep := HSeparator.new()
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sep.add_theme_color_override("separator", Color(1, 1, 1, 0.08))
	v.add_child(sep)
	credits_label = UiUtil.label("", 20, Color("f2c46d"))
	v.add_child(credits_label)
	var hp_row := HBoxContainer.new()
	hp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_row.add_theme_constant_override("separation", 8)
	hp_row.add_child(UiUtil.label("HP", 15, UiUtil.CREAM_DIM))
	hp_bar = ProgressBar.new()
	hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_bar.show_percentage = false
	hp_bar.custom_minimum_size = Vector2(150, 14)
	hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bg := UiUtil.panel(Color(1, 1, 1, 0.08), 7, Color(0, 0, 0, 0), 0)
	bg.shadow_size = 0
	_hp_fill = UiUtil.panel(UiUtil.TEAL, 7, Color(0, 0, 0, 0), 0)
	_hp_fill.shadow_size = 0
	hp_bar.add_theme_stylebox_override("background", bg)
	hp_bar.add_theme_stylebox_override("fill", _hp_fill)
	hp_row.add_child(hp_bar)
	hp_label = UiUtil.label("", 15, UiUtil.CREAM)
	hp_row.add_child(hp_label)
	v.add_child(hp_row)

func _build_inventory() -> void:
	inv_panel = UiUtil.panel_container(UiUtil.panel(UiUtil.INK, 14, Color(1, 1, 1, 0.06), 10))
	inv_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	inv_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	inv_panel.offset_right = -16
	inv_panel.offset_top = 14
	root.add_child(inv_panel)
	inv_label = UiUtil.label("", 17, UiUtil.CREAM)
	inv_panel.add_child(inv_label)

	hive_panel = UiUtil.panel_container(UiUtil.panel(Color(0.12, 0.06, 0.18, 0.88), 14, Color(0.25, 0.94, 0.82, 0.35), 10))
	hive_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	hive_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hive_panel.offset_top = 14
	root.add_child(hive_panel)
	hive_label = UiUtil.label("", 22, Color("c8fff4"))
	hive_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hive_panel.add_child(hive_label)

func _build_toolbar() -> void:
	toolbar = HBoxContainer.new()
	toolbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toolbar.add_theme_constant_override("separation", 10)
	toolbar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	toolbar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toolbar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	toolbar.offset_bottom = -16
	root.add_child(toolbar)
	_chip_off = UiUtil.panel(UiUtil.INK, 12, Color(1, 1, 1, 0.08), 8)
	_chip_on = UiUtil.panel(UiUtil.TERRACOTTA.darkened(0.1), 12, UiUtil.CREAM, 8)
	_chip_on.set_border_width_all(2)
	for i in 4:
		var chip := UiUtil.panel_container(_chip_off)
		chip.custom_minimum_size = Vector2(150, 0)
		var l := UiUtil.label("", 17, UiUtil.CREAM)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chip.add_child(l)
		toolbar.add_child(chip)
		tool_chips.append(chip)
		tool_labels.append(l)

func _build_toasts() -> void:
	toast_box = VBoxContainer.new()
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_box.add_theme_constant_override("separation", 6)
	toast_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast_box.offset_top = 82
	toast_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	root.add_child(toast_box)

func _build_banner() -> void:
	banner_holder = Control.new()
	banner_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	banner_holder.visible = false
	root.add_child(banner_holder)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.set_anchors_preset(Control.PRESET_HCENTER_WIDE)
	v.offset_top = -40
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	banner_holder.add_child(v)
	banner = UiUtil.label("", 64, UiUtil.CREAM, 14)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(banner)
	banner_sub = UiUtil.label("", 24, UiUtil.CREAM, 6)
	banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(banner_sub)

func _build_help() -> void:
	help_panel = UiUtil.panel_container(UiUtil.panel(UiUtil.INK_SOFT, 14, Color(1, 1, 1, 0.06), 10))
	help_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	help_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	help_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	help_panel.offset_right = -16
	help_panel.offset_bottom = -84
	help_panel.visible = false
	root.add_child(help_panel)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(UiUtil.label("CONTROLS  ·  H to hide", 13, UiUtil.TERRACOTTA.lightened(0.3)))
	v.add_child(UiUtil.controls_grid(UiUtil.TEAL, 15))
	help_panel.add_child(v)

func _build_pause() -> void:
	pause_menu = Control.new()
	pause_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_menu.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_menu.visible = false
	root.add_child(pause_menu)
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.03, 0.06, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_menu.add_child(dim)
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pause_menu.add_child(c)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiUtil.panel(UiUtil.INK, 18, Color(1, 1, 1, 0.1), 20))
	c.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	var t := UiUtil.label("Paused", 36, UiUtil.CREAM)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	_resume_btn = _menu_button(v, "Resume", UiUtil.TEAL.darkened(0.25), _resume)
	_menu_button(v, "Controls", UiUtil.INK_SOFT.lightened(0.15), func(): _set_help(not help_panel.visible))
	_menu_button(v, "Quit to title", UiUtil.TERRACOTTA, _quit_to_title)

func _menu_button(parent: Control, text: String, color: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(260, 50)
	UiUtil.style_button(b, color, 22)
	b.pressed.connect(func():
		Sfx.play("click")
		cb.call())
	parent.add_child(b)
	return b

# --- per frame -----------------------------------------------------------------
func _process(delta: float) -> void:
	var ph := GameState.phase
	visible = ph != "title"
	if ph != _last_phase:
		_on_phase_change(_last_phase, ph)
		_last_phase = ph
	if not visible:
		return
	if ph == "farm" and not get_tree().paused:
		_farm_time += delta
	sol_label.text = "Sol %d" % SolClock.sol
	phase_label.text = UiUtil.phase_name(SolClock.phase, SolClock.hold)
	day_bar.t = SolClock.t
	day_bar.raid = SolClock.hold
	day_bar.queue_redraw()
	raid_label.text = UiUtil.raid_text(SolClock.sol, SolClock.next_raid_sol(), SolClock.is_raid_sol(), SolClock.hold, SolClock.t, SolClock.DUSK_T)
	var urgent := SolClock.hold or (SolClock.is_raid_sol() and SolClock.t < SolClock.DUSK_T)
	if urgent:
		var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.006)
		raid_label.add_theme_color_override("font_color", UiUtil.DANGER.lerp(UiUtil.CREAM, 1.0 - pulse))
	else:
		raid_label.add_theme_color_override("font_color", UiUtil.TEAL)

	var on_farm := ph == "farm"
	toolbar.visible = on_farm
	hive_panel.visible = ph == "hive"
	if on_farm:
		_refresh_toolbar()
	if ph == "hive":
		hive_label.text = "Hive floor %d / %d   ·   Resin %d" % [GameState.hive_floor, Defs.HIVE_FLOORS, GameState.count("hive_resin")]
	var auto_help := on_farm and _farm_time < HELP_AUTO_SECONDS
	help_panel.visible = (_help_forced == 1) or (_help_forced == -1 and auto_help)

func _on_phase_change(prev: String, now: String) -> void:
	if now == "title":
		if get_tree().paused:
			get_tree().paused = false
		pause_menu.visible = false
		_farm_time = 0.0
		_help_forced = -1
		for c in toast_box.get_children():
			c.queue_free()
		banner_holder.visible = false
	elif prev == "title":
		_farm_time = 0.0
		_help_forced = -1
	_refresh_credits()
	_refresh_inventory()
	_on_hp(GameState.hp, GameState.max_hp)

func _refresh_toolbar() -> void:
	var tool := 1
	var fc := get_tree().get_first_node_in_group("farm_controller")
	if fc != null:
		var v = fc.get("current_tool")
		if typeof(v) == TYPE_INT:
			tool = v
	var texts := [
		"1  Till",
		"2  Redroot ×%d" % GameState.count("seed_redroot"),
		"3  Glowmelon ×%d" % GameState.count("seed_glowmelon"),
		"4  Water",
	]
	for i in 4:
		tool_labels[i].text = texts[i]
		var on := (i + 1) == tool
		tool_chips[i].add_theme_stylebox_override("panel", _chip_on if on else _chip_off)
	if tool != _last_tool:
		if _last_tool != -1 and tool >= 1 and tool <= 4:
			var chip := tool_chips[tool - 1]
			chip.pivot_offset = chip.size * 0.5
			chip.scale = Vector2(1.08, 1.08)
			chip.create_tween().tween_property(chip, "scale", Vector2.ONE, 0.15)
		_last_tool = tool

func _refresh_credits() -> void:
	if credits_label:
		credits_label.text = "◆ %d credits" % GameState.credits

func _refresh_inventory() -> void:
	if inv_label == null:
		return
	var parts: PackedStringArray = []
	for id in Defs.CROPS:
		var cname: String = Defs.CROPS[id]["name"]
		parts.append("%s %d" % [cname, GameState.count("crop_" + str(id))])
	parts.append("Resin %d" % GameState.count("hive_resin"))
	inv_label.text = "   ·   ".join(parts)

func _on_hp(hp: int, max_hp: int) -> void:
	if hp_bar == null:
		return
	var prev := hp_bar.value
	hp_bar.max_value = maxi(1, max_hp)
	hp_label.text = "%d/%d" % [hp, max_hp]
	var tw := hp_bar.create_tween()
	tw.tween_property(hp_bar, "value", float(hp), 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var frac := float(hp) / float(maxi(1, max_hp))
	var col := UiUtil.TEAL if frac > 0.5 else (Color("f2c46d") if frac > 0.25 else UiUtil.DANGER)
	if hp < prev:
		_hp_fill.bg_color = Color.WHITE
		var ctw := create_tween()
		ctw.tween_property(_hp_fill, "bg_color", col, 0.3)
	else:
		_hp_fill.bg_color = col

# --- toasts / banner ---------------------------------------------------------
func show_toast(text: String) -> void:
	while toast_box.get_child_count() >= MAX_TOASTS:
		var old := toast_box.get_child(0)
		toast_box.remove_child(old)
		old.queue_free()
	var p := UiUtil.panel_container(UiUtil.panel(UiUtil.INK, 12, Color(1, 1, 1, 0.08), 8))
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var l := UiUtil.label(text, 18, UiUtil.CREAM)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	p.modulate.a = 0.0
	toast_box.add_child(p)
	var tw := p.create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.15)
	tw.tween_interval(TOAST_SECONDS)
	tw.tween_property(p, "modulate:a", 0.0, 0.5)
	tw.tween_callback(p.queue_free)

func show_banner(title: String, sub: String, color: Color) -> void:
	banner.text = title
	banner.add_theme_color_override("font_color", color)
	banner_sub.text = sub
	banner_holder.visible = true
	if _banner_tw and _banner_tw.is_valid():
		_banner_tw.kill()
	var w := root.size.x if root.size.x > 0 else 1280.0
	banner_holder.position = Vector2(-w * 0.6, 0)
	banner_holder.modulate.a = 0.0
	_banner_tw = create_tween()
	_banner_tw.set_parallel(true)
	_banner_tw.tween_property(banner_holder, "position:x", 0.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tw.tween_property(banner_holder, "modulate:a", 1.0, 0.25)
	_banner_tw.chain().tween_interval(2.2)
	_banner_tw.chain().tween_property(banner_holder, "modulate:a", 0.0, 0.6)
	_banner_tw.chain().tween_callback(func(): banner_holder.visible = false)

func _on_forecast(_sol: int, lanes: Array, _strength: float) -> void:
	var names := UiUtil.lane_names(lanes)
	show_banner("RAID AT DUSK", ("Incoming from: " + names) if names != "" else "Build towers. Guard the crops.", Color("f2c46d"))

func _on_raid_started(raid_number: int) -> void:
	show_banner("THE SWARM IS HERE", "Raid %d · hold the dome" % raid_number, UiUtil.DANGER)

func _on_raid_ended(result: Dictionary) -> void:
	var killed: int = int(result.get("killed", 0))
	var lost: int = int(result.get("crops_lost", 0))
	show_banner("DOME HELD", "%d insects down · %d crops lost" % [killed, lost], UiUtil.TEAL)

# --- input -------------------------------------------------------------------
func _input(event: InputEvent) -> void:
	if GameState.phase == "title":
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.physical_keycode
		if k == KEY_H or k == KEY_F1:
			_set_help(not help_panel.visible)
			get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if GameState.phase == "title":
		return
	if event.is_action_pressed("pause") and not event.is_echo():
		if get_tree().paused:
			_resume()
		elif not _modal_open():
			_pause()
		get_viewport().set_input_as_handled()

func _modal_open() -> bool:
	for n in get_tree().get_nodes_in_group("modal_ui"):
		if n is CanvasItem and (n as CanvasItem).is_visible_in_tree():
			return true
		if n is CanvasLayer and (n as CanvasLayer).visible:
			return true
	return false

func _set_help(on: bool) -> void:
	_help_forced = 1 if on else 0
	help_panel.visible = on

func _pause() -> void:
	get_tree().paused = true
	pause_menu.visible = true
	_resume_btn.grab_focus()

func _resume() -> void:
	get_tree().paused = false
	pause_menu.visible = false

func _quit_to_title() -> void:
	_resume()
	EventBus.scene_change_requested.emit("title")

# --- day progress bar ------------------------------------------------------------
class DayBar extends Control:
	var t := 0.0
	var raid := false
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var r := h * 0.5
		# segments: dawn · day · dusk · night
		var segs := [
			[0.0, SolClock.DAY_T, Color("8f86a8")],
			[SolClock.DAY_T, SolClock.DUSK_T, Color("e8b07a")],
			[SolClock.DUSK_T, SolClock.NIGHT_T, UiUtil.DUSK_BLUE],
			[SolClock.NIGHT_T, 1.0, Color("2f3a63")],
		]
		for s in segs:
			var a: float = s[0]
			var b: float = s[1]
			var c: Color = s[2]
			draw_rect(Rect2(w * a, 0, w * (b - a), h), c.darkened(0.15))
		draw_rect(Rect2(0, 0, w * t, h), Color(1, 1, 1, 0.12))
		var x := clampf(w * t, r, w - r)
		var mc := UiUtil.DANGER if raid else UiUtil.CREAM
		draw_circle(Vector2(x, r), r + 2.0, Color(0, 0, 0, 0.35))
		draw_circle(Vector2(x, r), r, mc)
