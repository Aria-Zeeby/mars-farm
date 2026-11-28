extends Node2D
## Hive crawl. OWNED BY Hive. Top-down combat, floor by floor UP into the insects' hive.
## Contract: on enter GameState.hive_floor = 1 + EventBus.hive_floor_entered(1); leaving → scene_change_requested("farm").
## Each floor: seeded chamber (HiveLogic.build_floor), swarm (group "damageable_swarm"), resin loot, sealed stairs
## that open when the floor is clear, an exit hatch at the spawn. Death in here never ends the run.

const C_RESIN := Color(0.98, 0.62, 0.16)
const STAIRS_HEAL := 15
const PICKUP_R := 26.0
const MAGNET_R := 95.0

var player: Node2D
var chamber: Node2D
var swarm: Node2D
var glow_layer: CanvasLayer
var glow: Node2D
var stairs_light: PointLight2D

var floor_num := 1
var floor_seed := 0
var cleared := false
var kills := 0
var resin_this_trip := 0
var loot: Array = []        # [{pos: Vector2, t: float}]
var _leaving := false
var _time := 0.0
var _prompt := ""

func _ready() -> void:
	GameState.hive_floor = 1
	floor_num = 1
	var cm := CanvasModulate.new()
	cm.color = Color(0.74, 0.68, 0.86)
	add_child(cm)
	# overlay canvas that follows the camera but skips the CanvasModulate: eyes, globs, resin glow, prompts
	glow_layer = CanvasLayer.new()
	glow_layer.layer = 1
	glow_layer.follow_viewport_enabled = true
	add_child(glow_layer)
	glow = Node2D.new()
	glow.draw.connect(_draw_glow)
	glow_layer.add_child(glow)
	swarm = preload("res://scripts/hive/swarm.gd").new()
	swarm.name = "Swarm"
	swarm.glow = glow
	swarm.died.connect(_on_insect_died)
	add_child(swarm)
	stairs_light = PointLight2D.new()
	stairs_light.texture = preload("res://scripts/player/player.gd").make_light_texture()
	stairs_light.texture_scale = 2.0
	stairs_light.color = C_RESIN
	stairs_light.position = HiveLogic.STAIRS
	add_child(stairs_light)
	player = load("res://scenes/player/player.tscn").instantiate()
	player.position = HiveLogic.SPAWN
	player.facing = Vector2.UP
	add_child(player)
	player.set_camera_limits(Rect2(Vector2(-60, -60), HiveLogic.FLOOR_SIZE + Vector2(120, 120)))
	swarm.player = player
	EventBus.player_died.connect(_on_player_died)
	_build_floor(1)
	EventBus.hive_floor_entered.emit(1)
	EventBus.toast.emit("Hive floor 1: clear the swarm to open the way up")

func _build_floor(n: int) -> void:
	floor_num = n
	floor_seed = HiveLogic.floor_seed(n, GameState.raid_count)
	var data := HiveLogic.build_floor(n, floor_seed)
	if chamber:
		chamber.queue_free()
	chamber = preload("res://scripts/hive/chamber.gd").new()
	chamber.name = "Chamber%d" % n
	add_child(chamber)
	move_child(chamber, 1)   # just above the CanvasModulate, below everything that moves
	chamber.setup(data, floor_seed)
	swarm.setup(data["enemies"], n, data["phase"], data["pillars"])
	loot.clear()
	kills = 0
	cleared = false
	stairs_light.energy = 0.15

func _on_insect_died(kind: String, pos: Vector2) -> void:
	kills += 1
	GameState.stats["insects_killed"] = int(GameState.stats.get("insects_killed", 0)) + 1
	GameState.stats["hive_kills"] = int(GameState.stats.get("hive_kills", 0)) + 1
	EventBus.insect_killed.emit(kind, pos)
	if HiveLogic.rolls_drop(floor_seed, kills, kind):
		loot.append({"pos": pos, "t": 0.0})

func _on_cleared() -> void:
	cleared = true
	EventBus.hive_floor_cleared.emit(floor_num)
	GameState.floors_cleared_since_raid += 1
	GameState.stats["floors_cleared"] = int(GameState.stats.get("floors_cleared", 0)) + 1
	GameState.hive_best_floor = maxi(GameState.hive_best_floor, floor_num)
	Sfx.play("raid_end")
	Fx.shake(4.0)
	if floor_num >= Defs.HIVE_FLOORS:
		EventBus.toast.emit("Hive heart reached. E to head home")
	else:
		EventBus.toast.emit("Floor cleared: the next raid is weaker")

func _process(delta: float) -> void:
	_time += delta
	if not _leaving:
		if not cleared and swarm.alive_count() == 0:
			_on_cleared()
		_update_loot(delta)
	if cleared:
		stairs_light.energy = 0.9 + 0.25 * sin(_time * 3.0)
	_prompt = _current_prompt()
	glow.queue_redraw()

func _update_loot(delta: float) -> void:
	if player == null:
		return
	var pp := player.global_position
	var keep: Array = []
	for l in loot:
		var p: Vector2 = l["pos"]
		l["t"] = float(l["t"]) + delta
		var d := p.distance_to(pp)
		if d < MAGNET_R and float(l["t"]) > 0.35:
			p = p.move_toward(pp, (MAGNET_R - d + 60.0) * 4.0 * delta)
			l["pos"] = p
		if d < PICKUP_R and float(l["t"]) > 0.35:
			_pick_resin(p)
		else:
			keep.append(l)
	loot = keep

func _pick_resin(p: Vector2) -> void:
	GameState.add_item("hive_resin")
	resin_this_trip += 1
	EventBus.loot_picked.emit("hive_resin", 1)
	Sfx.play("pickup")
	Fx.float_text(p, "+1 resin", C_RESIN)

func _near(p: Vector2) -> bool:
	return player != null and player.global_position.distance_to(p) < WorldLayout.INTERACT_RADIUS

func _current_prompt() -> String:
	if _leaving:
		return ""
	if _near(HiveLogic.STAIRS):
		if not cleared:
			return "Sealed: %d left on this floor" % swarm.alive_count()
		return "E  head home" if floor_num >= Defs.HIVE_FLOORS else "E  climb to floor %d" % (floor_num + 1)
	if _near(HiveLogic.HATCH):
		return "E  exit hatch (back to the farm)"
	return ""

func _unhandled_input(event: InputEvent) -> void:
	if _leaving or not event.is_action_pressed("interact"):
		return
	if _near(HiveLogic.STAIRS) and cleared:
		if floor_num >= Defs.HIVE_FLOORS:
			_go_home()
		else:
			_climb()
		get_viewport().set_input_as_handled()
	elif _near(HiveLogic.HATCH):
		_go_home()
		get_viewport().set_input_as_handled()

func _climb() -> void:
	# the suit vacuum grabs any resin left lying around
	for l in loot:
		_pick_resin(l["pos"])
	loot.clear()
	Sfx.play("stairs")
	GameState.hive_floor += 1
	_build_floor(GameState.hive_floor)
	player.global_position = HiveLogic.SPAWN
	player.velocity = Vector2.ZERO
	player.facing = Vector2.UP
	player.camera.reset_smoothing()
	GameState.heal_player(STAIRS_HEAL)
	EventBus.hive_floor_entered.emit(floor_num)
	var extra := ""
	if floor_num == 2:
		extra = ": carapace beetles shrug off knockback"
	elif floor_num == 3:
		extra = ": spitters glow before they spit. Dodge through"
	EventBus.toast.emit("Floor %d%s" % [floor_num, extra])

func _go_home() -> void:
	if _leaving:
		return
	_leaving = true
	GameState.hive_floor = 0
	EventBus.scene_change_requested.emit("farm")

func _on_player_died(where: String) -> void:
	if where != "hive" or _leaving:
		return
	var lose := mini(HiveLogic.resin_lost(resin_this_trip), GameState.count("hive_resin"))
	if lose > 0:
		GameState.remove_item("hive_resin", lose)
	GameState.heal_player(int(GameState.max_hp * 0.5))
	GameState.stats["hive_breaches"] = int(GameState.stats.get("hive_breaches", 0)) + 1
	EventBus.toast.emit("Suit breach: dragged home" + (" (lost %d resin)" % lose if lose > 0 else ""))
	Fx.shake(8.0)
	_go_home()

# --- overlay drawing (not dimmed by the CanvasModulate) ---------------------------
func _draw_glow() -> void:
	_draw_stairs(glow)
	for l in loot:
		var p: Vector2 = l["pos"]
		var bob := sin(_time * 4.0 + p.x) * 2.5
		var q := p + Vector2(0, bob - 4.0)
		glow.draw_circle(q, 15, Color(C_RESIN, 0.18))
		glow.draw_circle(q, 7.5, C_RESIN)
		glow.draw_circle(q + Vector2(2, 3), 5, C_RESIN.darkened(0.2))
		glow.draw_circle(q + Vector2(-2.5, -2.5), 2.5, Color(1, 0.95, 0.7))
	swarm.draw_glow(glow)
	if _prompt != "" and player:
		var font := ThemeDB.fallback_font
		var fs := 15
		var w := font.get_string_size(_prompt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var at := player.global_position + Vector2(-w * 0.5, -46)
		glow.draw_rect(Rect2(at + Vector2(-8, -17), Vector2(w + 16, 24)), Color(0.05, 0.02, 0.08, 0.7))
		glow.draw_string(font, at, _prompt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.92, 1.0, 0.97))

func _draw_stairs(ci: CanvasItem) -> void:
	var s := HiveLogic.STAIRS
	var heart := floor_num >= Defs.HIVE_FLOORS
	# passage mouth: stacked resin arches climbing away from the player
	for i in 4:
		var k := float(3 - i)
		var c := s + Vector2(0, -k * 9.0)
		var r := 44.0 - k * 7.0
		var col := C_RESIN.darkened(0.55 + 0.1 * k) if not cleared else C_RESIN.lerp(Color(1, 0.9, 0.6), 0.1 * (3.0 - k))
		ci.draw_circle(c, r, Color(col, 0.95))
	if cleared:
		var pulse := 0.5 + 0.5 * sin(_time * 3.0)
		ci.draw_circle(s, 58 + 6 * pulse, Color(C_RESIN, 0.12 + 0.08 * pulse))
		if heart:
			ci.draw_circle(s + Vector2(0, -6), 14 + 3 * pulse, Color(1.0, 0.35, 0.25))
			ci.draw_circle(s + Vector2(-4, -10), 5, Color(1, 0.85, 0.7))
		else:
			for i in 3:   # chevrons pointing up
				var y := s.y - 4.0 - i * 9.0 - pulse * 3.0
				ci.draw_polyline(PackedVector2Array([Vector2(s.x - 10, y + 6), Vector2(s.x, y - 2), Vector2(s.x + 10, y + 6)]), Color(1, 0.95, 0.8, 0.9), 3.0)
	else:
		# sealed membrane with the swarm count etched in
		ci.draw_circle(s, 26, Color(0.25, 0.12, 0.18, 0.9))
		ci.draw_arc(s, 26, 0, TAU, 24, Color(0.6, 0.3, 0.2), 2.0)
		for i in 3:
			ci.draw_line(s + Vector2.from_angle(i * PI / 3.0) * 22.0, s - Vector2.from_angle(i * PI / 3.0) * 22.0, Color(0.5, 0.25, 0.18, 0.8), 2.0)
