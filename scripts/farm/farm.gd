extends Node2D
## Farm world + farm controller. OWNED BY Farm.
## Must keep: a Player instance (group "player"), the RaidLayer instance, player.set_camera_limits(WORLD_RECT).
## Controller contract: group "farm_controller", current_tool: int (1 till · 2 redroot · 3 glowmelon · 4 water).
## Controls: 1-4 pick tool · LMB/J use tool on the target cell (harvests a ripe crop with any tool)
##           E trade / sleep / enter hive (near each) · Z skip to the next morning.

const REACH := WorldLayout.TILE * 2.5
const POIS := {
	"trader": [WorldLayout.TRADER_POS, "E  Trade"],
	"bed": [WorldLayout.BED_POS, "E  Sleep till morning"],
	"hive": [WorldLayout.HIVE_ENTRANCE_POS, "E  Climb into the hive"],
}

var current_tool: int = FarmLogic.TOOL_TILL
var player: Node2D
var plots_view: Node2D
var trader: CanvasLayer
var prompt: Label
var _use_mouse := false

func _ready() -> void:
	y_sort_enabled = true
	add_to_group("farm_controller")
	add_child(load("res://scripts/farm/farm_ground.gd").new())
	plots_view = load("res://scripts/farm/farm_plots.gd").new()
	add_child(plots_view)
	add_child(load("res://scenes/raid/raid_layer.tscn").instantiate())
	add_child(FarmProp.make("trader", WorldLayout.TRADER_POS))
	add_child(FarmProp.make("bed", WorldLayout.BED_POS))
	add_child(FarmProp.make("hive", WorldLayout.HIVE_ENTRANCE_POS))
	add_child(FarmProp.make("dome_glass", WorldLayout.DOME_CENTER))
	_add_world_walls()
	player = load("res://scenes/player/player.tscn").instantiate()
	player.position = WorldLayout.PLAYER_SPAWN
	add_child(player)
	player.set_camera_limits(WorldLayout.WORLD_RECT)
	prompt = _make_prompt()
	add_child(prompt)
	trader = load("res://scripts/farm/trader_panel.gd").new()
	add_child(trader)
	SolClock.sol_started.connect(_on_sol_started)
	EventBus.player_died.connect(_on_player_died)

# --- input ---------------------------------------------------------------
func _unhandled_input(event: InputEvent) -> void:
	if trader.is_open:
		return
	if event is InputEventMouseMotion:
		_use_mouse = true
	elif event is InputEventKey and event.pressed:
		for a in ["move_up", "move_down", "move_left", "move_right"]:
			if event.is_action(a):
				_use_mouse = false
	for i in 4:
		if event.is_action_pressed("tool_%d" % (i + 1)):
			set_tool(i + 1)
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("primary"):
		if event is InputEventMouseButton:
			_use_mouse = true
		elif event is InputEventKey:
			_use_mouse = false
		if use_tool():
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("skip_sol"):
		sleep()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("interact"):
		match _nearest_poi():
			"trader":
				trader.open()
			"bed":
				sleep()
			"hive":
				EventBus.scene_change_requested.emit("hive")
			_:
				return   # not ours: leave it for Defense (tower pads)
		get_viewport().set_input_as_handled()

func set_tool(t: int) -> void:
	current_tool = clampi(t, 1, 4)
	Sfx.play("click")

# --- farming -------------------------------------------------------------
func target_cell() -> Vector2i:
	var facing: Vector2 = Vector2.DOWN
	var f: Variant = player.get("facing")
	if f is Vector2:
		facing = f
	return FarmLogic.target_cell(player.global_position, facing, get_global_mouse_position(), _use_mouse, REACH)

## Uses the current tool on the target cell. Returns true if a farm cell was targeted.
func use_tool() -> bool:
	var c := target_cell()
	if not WorldLayout.is_farm_cell(c):
		return false
	if not GameState.plots.has(c):
		GameState.plots[c] = GameState.empty_plot()
	var p: Dictionary = GameState.plots[c]
	var at := WorldLayout.cell_to_world(c)
	var action := FarmLogic.action_for(p, current_tool)
	if action == "harvest":
		var got := FarmLogic.harvest(p)
		GameState.add_item(FarmLogic.crop_item(got), 1)
		GameState.stats["harvested"] = int(GameState.stats.get("harvested", 0)) + 1
		EventBus.crop_harvested.emit(got, c)
		Sfx.play("harvest")
		var col: Color = Defs.CROPS[got]["color"]
		Fx.burst(at, col, 16)
		Fx.float_text(at + Vector2(0, -30), "+1 %s" % Defs.CROPS[got]["name"], col)
	elif action == "till":
		FarmLogic.till(p)
		Sfx.play("till")
		Fx.burst(at, Color(0.62, 0.36, 0.22), 10)
	elif action == "plant":
		var crop := FarmLogic.crop_for_tool(current_tool)
		var crop_name: String = String(Defs.CROPS[crop]["name"]).to_lower()
		if not GameState.remove_item(FarmLogic.seed_item(crop), 1):
			Sfx.play("denied")
			EventBus.toast.emit("No %s seeds. The trader sells them." % crop_name)
			return true
		FarmLogic.plant(p, crop)
		Sfx.play("plant")
		Fx.burst(at, Color(0.45, 0.8, 0.4), 8)
	elif action == "water":
		FarmLogic.water(p)
		Sfx.play("water")
		Fx.burst(at, Color(0.5, 0.75, 1.0), 12)
	else:
		Sfx.play("denied")
		return true
	EventBus.plot_changed.emit(c)
	return true

func _target_valid(c: Vector2i) -> bool:
	if not WorldLayout.is_farm_cell(c) or not GameState.plots.has(c):
		return false
	var action := FarmLogic.action_for(GameState.plots[c], current_tool)
	if action == "plant":
		return GameState.count(FarmLogic.seed_item(FarmLogic.crop_for_tool(current_tool))) > 0
	return action != ""

func _on_sol_started(_sol: int) -> void:
	for c in GameState.plots:
		if FarmLogic.grow(GameState.plots[c]):
			EventBus.plot_changed.emit(c)

# --- bed / sleep ---------------------------------------------------------
func sleep() -> void:
	if SolClock.hold:
		Sfx.play("denied")
		EventBus.toast.emit("Can't sleep during a raid")
		return
	SolClock.advance_sol()
	EventBus.toast.emit("Sol %d. Good morning." % SolClock.sol)

func _on_player_died(where: String) -> void:
	if where != "farm" or player == null:
		return
	player.global_position = WorldLayout.PLAYER_SPAWN
	GameState.heal_player(int(GameState.max_hp * 0.5))
	EventBus.toast.emit("Suit rebooted at the dome")

# --- prompts -------------------------------------------------------------
func _nearest_poi() -> String:
	if player == null:
		return ""
	var best := ""
	var best_d: float = WorldLayout.INTERACT_RADIUS
	for k in POIS:
		var pos: Vector2 = POIS[k][0]
		var d := player.global_position.distance_to(pos)
		if d <= best_d:
			best_d = d
			best = k
	return best

func _make_prompt() -> Label:
	var l := Label.new()
	l.z_index = 80
	l.z_as_relative = false
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", Color(0.98, 0.93, 0.80))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.07, 0.08, 0.8)
	sb.border_color = Color(0.247, 0.94, 0.816, 0.7)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	l.add_theme_stylebox_override("normal", sb)
	l.visible = false
	return l

func _process(_delta: float) -> void:
	if player == null:
		return
	var c := Vector2i(-1, -1)
	if not trader.is_open:
		c = target_cell()
	plots_view.set("target", c)
	plots_view.set("target_valid", _target_valid(c))
	var poi := "" if trader.is_open else _nearest_poi()
	prompt.visible = poi != ""
	if poi != "":
		prompt.text = String(POIS[poi][1])
		prompt.reset_size()
		var anchor: Vector2 = POIS[poi][0]
		var lift := 190.0 if poi == "hive" else (170.0 if poi == "trader" else 125.0)
		prompt.position = anchor + Vector2(-prompt.size.x * 0.5, -lift)

func _add_world_walls() -> void:
	var r := WorldLayout.WORLD_RECT
	var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	var body := StaticBody2D.new()
	for i in 4:
		var col := CollisionShape2D.new()
		var s := SegmentShape2D.new()
		s.a = corners[i]
		s.b = corners[(i + 1) % 4]
		col.shape = s
		body.add_child(col)
	add_child(body)
