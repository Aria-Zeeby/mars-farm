extends CanvasLayer
## Trader UI (its own CanvasLayer, layer 20). OWNED BY Farm.
## Keys while open: 1 sell crops · 2 sell resin · 3 buy redroot seed · 4 buy glowmelon seed · E / Esc close.
## While open it swallows input so farm tools don't react.

signal closed

var is_open := false
var _info: Label
var _buttons: Array[Button] = []

func _ready() -> void:
	layer = 20
	add_to_group("modal_ui")  # HUD skips Esc-to-pause while this is visible
	visible = false
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.13, 0.08, 0.09, 0.94)
	sb.border_color = Color(0.97, 0.90, 0.76, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(380, 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var title := Label.new()
	title.text = "Bolt's Produce Swap"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.247, 0.94, 0.816))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	_info = Label.new()
	_info.add_theme_color_override("font_color", Color(0.97, 0.90, 0.76))
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_info)
	box.add_child(HSeparator.new())
	for i in 4:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 34)
		var idx := i + 1
		b.pressed.connect(func() -> void: do_action(idx))
		box.add_child(b)
		_buttons.append(b)
	var close := Button.new()
	close.text = "Close   [E / Esc]"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(close_panel)
	box.add_child(close)
	EventBus.credits_changed.connect(func(_v: int) -> void: _refresh())
	EventBus.inventory_changed.connect(_refresh)

func open() -> void:
	is_open = true
	visible = true
	_refresh()
	Sfx.play("click")

func close_panel() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	closed.emit()

func _refresh() -> void:
	if _info == null:
		return
	var inv := GameState.inventory
	_info.text = "Credits %d   ·   Redroot %d · Glowmelon %d · Resin %d\nSeeds: redroot %d · glowmelon %d" % [
		GameState.credits, GameState.count("crop_redroot"), GameState.count("crop_glowmelon"), GameState.count("hive_resin"),
		GameState.count("seed_redroot"), GameState.count("seed_glowmelon")]
	var crops := FarmLogic.crop_sale_value(inv)
	var resin := FarmLogic.resin_sale_value(inv)
	var rs: int = int(Defs.CROPS["redroot"]["seed_cost"])
	var gs: int = int(Defs.CROPS["glowmelon"]["seed_cost"])
	_buttons[0].text = "[1]  Sell all crops   +%dc" % crops
	_buttons[1].text = "[2]  Sell hive resin   +%dc" % resin
	_buttons[2].text = "[3]  Buy redroot seed   %dc" % rs
	_buttons[3].text = "[4]  Buy glowmelon seed   %dc" % gs
	_buttons[0].disabled = crops == 0
	_buttons[1].disabled = resin == 0
	_buttons[2].disabled = GameState.credits < rs
	_buttons[3].disabled = GameState.credits < gs

func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = (event as InputEventKey).physical_keycode
		if k >= KEY_1 and k <= KEY_4:
			do_action(k - KEY_1 + 1)
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("interact") or event.is_action_pressed("pause"):
		close_panel()
		get_viewport().set_input_as_handled()
		return
	# Swallow gameplay actions (but not mouse clicks, which the buttons need).
	for a in ["primary", "secondary", "skip_sol", "dodge", "tool_1", "tool_2", "tool_3", "tool_4"]:
		if event is InputEventKey and event.is_action(a):
			get_viewport().set_input_as_handled()
			return

## 1 sell crops · 2 sell resin · 3 buy redroot seed · 4 buy glowmelon seed. Returns credits gained (negative = spent), 0 on denial.
func do_action(idx: int) -> int:
	var fx_pos := WorldLayout.TRADER_POS + Vector2(0, -150)
	match idx:
		1:
			var total := FarmLogic.crop_sale_value(GameState.inventory)
			if total == 0:
				return _deny("No crops to sell")
			for id in Defs.CROPS:
				var item := FarmLogic.crop_item(id)
				GameState.remove_item(item, GameState.count(item))
			GameState.add_credits(total)
			_sold(total, fx_pos)
			return total
		2:
			var total := FarmLogic.resin_sale_value(GameState.inventory)
			if total == 0:
				return _deny("No hive resin to sell")
			GameState.remove_item("hive_resin", GameState.count("hive_resin"))
			GameState.add_credits(total)
			_sold(total, fx_pos)
			return total
		3, 4:
			var crop := "redroot" if idx == 3 else "glowmelon"
			var cost: int = int(Defs.CROPS[crop]["seed_cost"])
			if not GameState.spend(cost):
				return _deny("Not enough credits")
			GameState.add_item(FarmLogic.seed_item(crop), 1)
			Sfx.play("buy")
			Fx.float_text(fx_pos, "+1 %s seed" % Defs.CROPS[crop]["name"], Color(0.97, 0.90, 0.76))
			return -cost
	return 0

func _sold(total: int, at: Vector2) -> void:
	Sfx.play("sell")
	Fx.float_text(at, "+%dc" % total, Color(1.0, 0.85, 0.35))
	Fx.burst(at, Color(1.0, 0.85, 0.35), 14)

func _deny(msg: String) -> int:
	Sfx.play("denied")
	EventBus.toast.emit(msg)
	return 0
