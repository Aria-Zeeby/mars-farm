extends Node2D
## Raid / tower defense layer on the farm map. OWNED BY Defense.
## Contract: on a raid sol SolClock holds at dusk and emits dusk_started; we run the raid, then SolClock.release_hold().
## Persistent state lives in GameState (towers, raid_count, floors_cleared_since_raid); this node is rebuilt each farm visit.
## Group "damageable_swarm": hit_at(pos, radius, damage) and hit_in_arc(origin, dir, reach, arc_deg, damage) -> count hit.
## Insects are a packed-array sim (one loop, one _draw), not a node per insect.

const TowerScript := preload("res://scripts/raid/raid_tower.gd")
const KIND_NAMES := ["skitter", "carapace"]
const RADIUS := [9.0, 16.0]
const BITE_RANGE := 24.0
const BITE_WINDUP := 0.25
const BITE_COOLDOWN := 0.8
const PAD_RADIUS := 34.0
const SHELL_TIME := 0.7
const SLOW_TIME := 2.0
const OPTIONS := ["needler", "mortar"]

# --- insect sim (parallel packed arrays, swap-removed) --------------------
var i_kind := PackedInt32Array()
var i_lane := PackedInt32Array()
var i_dist := PackedFloat32Array()
var i_off := PackedFloat32Array()     # sideways offset from the lane centre line
var i_hp := PackedFloat32Array()
var i_flash := PackedFloat32Array()
var i_slow := PackedFloat32Array()
var i_bite := PackedFloat32Array()    # cooldown (>0) / windup (<0 counts up to 0)
var i_phase := PackedFloat32Array()   # leg-wiggle phase
var i_pos := PackedVector2Array()
var i_dir := PackedVector2Array()

# --- effects ---------------------------------------------------------------
var tracer_a := PackedVector2Array()
var tracer_b := PackedVector2Array()
var tracer_life := PackedFloat32Array()
var shell_from := PackedVector2Array()
var shell_to := PackedVector2Array()
var shell_t := PackedFloat32Array()
var shell_pad := PackedInt32Array()

# --- raid state ------------------------------------------------------------
var raid_active := false
var schedule: Array = []
var raid_time := 0.0
var killed := 0
var leaked := 0
var crops_lost := 0
var forecast_lanes: Array = []
var lane_len := PackedFloat32Array()

# --- towers / pads -----------------------------------------------------------
var tower_nodes: Dictionary = {}      # pad -> Node2D
var tower_cd: Dictionary = {}         # pad -> seconds
var picker_pad := -1
var picker_opt := 0
var near_pad := -1

var _time := 0.0
var _overlay: Node2D
var _font: Font
var _scratches: Array = []            # [Vector2 a, Vector2 b] per scratch, precomputed

func _ready() -> void:
	add_to_group("damageable_swarm")
	add_to_group("raid_layer")
	y_sort_enabled = true
	_font = ThemeDB.fallback_font
	for lane in WorldLayout.LANES:
		var pts: Array = lane
		lane_len.append(RaidLogic.path_length(pts))
	_build_scratches()
	_overlay = Node2D.new()
	_overlay.z_index = 5
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	for pad in GameState.towers:
		_spawn_tower(int(pad), str(GameState.towers[pad]))
	SolClock.sol_started.connect(_on_sol_started)
	SolClock.dusk_started.connect(_on_dusk)
	if SolClock.is_raid_sol() and SolClock.t < SolClock.DUSK_T and not SolClock.hold:
		_telegraph(SolClock.sol)
	elif SolClock.hold and SolClock.is_raid_sol() and SolClock.phase == "dusk":
		_start_raid()   # safety: a hold with no raid running (should not happen)

func _exit_tree() -> void:
	# The farm scene is freed when the player heads into the hive. Don't leave the clock held:
	# whatever is still alive raids the crops on its way out.
	if raid_active:
		for i in i_kind.size():
			if i_hp[i] > 0.0:
				_leak(i, false)
		_end_raid()

# =========================================================================
# Telegraph + raid flow
# =========================================================================
func _on_sol_started(sol: int) -> void:
	forecast_lanes = []
	if SolClock.is_raid_sol(sol):
		_telegraph(sol)

func _telegraph(sol: int) -> void:
	var raid_no := GameState.raid_count + 1
	forecast_lanes = RaidLogic.lanes_for_raid(raid_no, WorldLayout.LANES.size())
	var strength: float = GameState.raid_strength()
	EventBus.raid_forecast.emit(sol, forecast_lanes.duplicate(), strength)
	EventBus.toast.emit("Raid at dusk: " + _lane_names(forecast_lanes))
	Sfx.play("raid_warn")

func _lane_names(lanes: Array) -> String:
	var names: PackedStringArray = []
	for l in lanes:
		names.append(str(WorldLayout.LANE_NAMES[int(l)]))
	return " + ".join(names)

func _on_dusk(sol: int) -> void:
	if SolClock.is_raid_sol(sol) and not raid_active:
		_start_raid()

func _start_raid() -> void:
	GameState.raid_count += 1
	var n := GameState.raid_count
	var lanes: Array = RaidLogic.lanes_for_raid(n, WorldLayout.LANES.size())
	forecast_lanes = lanes
	var wave: Dictionary = RaidLogic.wave_for_raid(n, GameState.raid_strength())
	GameState.floors_cleared_since_raid = 0
	schedule = RaidLogic.spawn_schedule(wave, lanes)
	raid_time = 0.0
	killed = 0
	leaked = 0
	crops_lost = 0
	raid_active = true
	EventBus.raid_started.emit(n)
	Sfx.play("raid_start")
	Fx.shake(8.0)

func _end_raid() -> void:
	raid_active = false
	schedule = []
	forecast_lanes = []
	var result := {"raid_number": GameState.raid_count, "killed": killed, "leaked": leaked, "crops_lost": crops_lost}
	EventBus.raid_ended.emit(result)
	EventBus.toast.emit("Raid over: %d killed, %d crops lost" % [killed, crops_lost])
	Sfx.play("raid_end")
	SolClock.release_hold()

# =========================================================================
# Simulation
# =========================================================================
func _physics_process(delta: float) -> void:
	_time += delta
	if raid_active:
		raid_time += delta
		while not schedule.is_empty() and float(schedule[0]["t"]) <= raid_time:
			var s: Dictionary = schedule.pop_front()
			_spawn(KIND_NAMES.find(str(s["kind"])), int(s["lane"]))
	_step_insects(delta)
	_step_towers(delta)
	_step_effects(delta)
	_sweep()
	_update_pads()
	if raid_active and schedule.is_empty() and i_kind.is_empty():
		_end_raid()
	queue_redraw()
	_overlay.queue_redraw()

func _spawn(kind: int, lane: int) -> void:
	var d: Dictionary = Defs.INSECTS[KIND_NAMES[kind]]
	var pts: Array = WorldLayout.LANES[lane]
	i_kind.append(kind)
	i_lane.append(lane)
	i_dist.append(0.0)
	i_off.append(randf_range(-14.0, 14.0))
	i_hp.append(float(d["hp"]))
	i_flash.append(0.0)
	i_slow.append(0.0)
	i_bite.append(0.0)
	i_phase.append(randf() * TAU)
	i_pos.append(RaidLogic.pos_at(pts, 0.0))
	i_dir.append(RaidLogic.dir_at(pts, 0.0))

func _player() -> Node2D:
	return get_tree().get_first_node_in_group("player") as Node2D

func _step_insects(delta: float) -> void:
	var player := _player()
	var ppos := player.global_position if player else Vector2(INF, INF)
	var dodging := player != null and player.has_method("is_dodging") and bool(player.call("is_dodging"))
	for i in i_kind.size():
		if i_hp[i] <= 0.0:
			continue
		var kind := i_kind[i]
		var d: Dictionary = Defs.INSECTS[KIND_NAMES[kind]]
		i_flash[i] = max(0.0, i_flash[i] - delta)
		i_slow[i] = max(0.0, i_slow[i] - delta)
		var pos := i_pos[i]
		var near: bool = pos.distance_to(ppos) < BITE_RANGE + RADIUS[kind]
		# Bite: short wind-up telegraph, then damage, then cooldown.
		if i_bite[i] < 0.0:
			i_bite[i] += delta
			if i_bite[i] >= 0.0:
				i_bite[i] = BITE_COOLDOWN
				if near and not dodging:
					GameState.damage_player(int(d["damage"]))
					Sfx.play("player_hurt")
			continue   # stands still while winding up
		if i_bite[i] > 0.0:
			i_bite[i] = max(0.0, i_bite[i] - delta)
		elif near:
			i_bite[i] = -BITE_WINDUP
			continue
		var spd: float = float(d["speed"])
		if i_slow[i] > 0.0:
			spd *= float(Defs.TOWERS["mortar"]["slow"])
		if near:
			spd *= 0.35   # tangling with the player
		i_dist[i] += spd * delta
		i_phase[i] += delta * spd * 0.25
		var lane := i_lane[i]
		var pts: Array = WorldLayout.LANES[lane]
		if i_dist[i] >= lane_len[lane]:
			_leak(i, true)
			continue
		var dir := RaidLogic.dir_at(pts, i_dist[i])
		var wob := sin(_time * 3.0 + i_phase[i] * 0.3) * 4.0
		i_pos[i] = RaidLogic.pos_at(pts, i_dist[i]) + dir.orthogonal() * (i_off[i] + wob)
		i_dir[i] = i_dir[i].lerp(dir, clamp(delta * 8.0, 0.0, 1.0)).normalized()

func _leak(i: int, fx: bool) -> void:
	var pts: Array = WorldLayout.LANES[i_lane[i]]
	var end_pt: Vector2 = pts[pts.size() - 1]
	i_hp[i] = -1000.0   # removed by _sweep without counting a kill
	leaked += 1
	var cell = GameState.eat_crop_near(end_pt)
	if cell != null:
		crops_lost += 1
	if fx:
		Fx.float_text(end_pt, "-crop" if cell != null else "leak", Color(1.0, 0.3, 0.25))

func _sweep() -> void:
	var i := 0
	while i < i_kind.size():
		if i_hp[i] <= 0.0:
			_remove(i)
		else:
			i += 1

func _remove(i: int) -> void:
	var last := i_kind.size() - 1
	if i != last:
		i_kind[i] = i_kind[last]; i_lane[i] = i_lane[last]; i_dist[i] = i_dist[last]
		i_off[i] = i_off[last]; i_hp[i] = i_hp[last]; i_flash[i] = i_flash[last]
		i_slow[i] = i_slow[last]; i_bite[i] = i_bite[last]; i_phase[i] = i_phase[last]
		i_pos[i] = i_pos[last]; i_dir[i] = i_dir[last]
	i_kind.resize(last); i_lane.resize(last); i_dist.resize(last); i_off.resize(last)
	i_hp.resize(last); i_flash.resize(last); i_slow.resize(last); i_bite.resize(last)
	i_phase.resize(last); i_pos.resize(last); i_dir.resize(last)

## Apply damage to insect i. Returns true if it was alive. Kills are counted immediately; removal happens in _sweep.
func _damage(i: int, dmg: float) -> bool:
	if i_hp[i] <= 0.0:
		return false
	i_hp[i] -= dmg
	i_flash[i] = 0.08
	if i_hp[i] <= 0.0:
		i_hp[i] = 0.0
		var kind: String = KIND_NAMES[i_kind[i]]
		killed += 1
		GameState.stats["insects_killed"] = int(GameState.stats.get("insects_killed", 0)) + 1
		EventBus.insect_killed.emit(kind, i_pos[i])
		Sfx.play("insect_die")
		var col: Color = Defs.INSECTS[kind]["color"]
		Fx.burst(i_pos[i], col, 10 if i_kind[i] == 0 else 18)
	else:
		Sfx.play("hit")
	return true

# --- player-facing API (group "damageable_swarm") --------------------------
func hit_at(pos: Vector2, radius: float, damage: int) -> int:
	var n := 0
	for i in i_kind.size():
		if i_hp[i] > 0.0 and i_pos[i].distance_to(pos) <= radius + RADIUS[i_kind[i]]:
			if _damage(i, damage):
				n += 1
	return n

func hit_in_arc(origin: Vector2, dir: Vector2, reach: float, arc_deg: float, damage: int) -> int:
	var n := 0
	for i in i_kind.size():
		if i_hp[i] > 0.0 and RaidLogic.in_arc(i_pos[i], origin, dir, reach, arc_deg, RADIUS[i_kind[i]]):
			if _damage(i, damage):
				n += 1
	return n

func alive_count() -> int:
	var n := 0
	for i in i_kind.size():
		if i_hp[i] > 0.0:
			n += 1
	return n

# =========================================================================
# Towers
# =========================================================================
func _spawn_tower(pad: int, type: String) -> void:
	if pad < 0 or pad >= WorldLayout.TOWER_PADS.size() or not Defs.TOWERS.has(type):
		return
	var t: Node2D = TowerScript.new()
	t.setup(type)
	t.position = WorldLayout.TOWER_PADS[pad]
	add_child(t)
	tower_nodes[pad] = t
	tower_cd[pad] = 0.0

## Living insect furthest along its lane within range of p, or -1.
func _pick_target(p: Vector2, rng: float) -> int:
	var best := -1
	var best_prog := -1.0
	for i in i_kind.size():
		if i_hp[i] <= 0.0:
			continue
		if i_pos[i].distance_to(p) <= rng:
			var prog := i_dist[i] / lane_len[i_lane[i]]
			if prog > best_prog:
				best_prog = prog
				best = i
	return best

func _step_towers(delta: float) -> void:
	var player := _player()
	for pad in tower_nodes:
		var t: Node2D = tower_nodes[pad]
		var d: Dictionary = Defs.TOWERS[t.type]
		var tpos: Vector2 = t.position
		if player:
			t.show_range = player.global_position.distance_to(tpos) < WorldLayout.INTERACT_RADIUS + 40.0
		tower_cd[pad] = max(0.0, float(tower_cd[pad]) - delta)
		var target := _pick_target(tpos, float(d["range"]))
		if target < 0:
			continue
		var want := (i_pos[target] - tpos).angle()
		t.aim = lerp_angle(t.aim, want, clamp(delta * 14.0, 0.0, 1.0))
		if float(tower_cd[pad]) > 0.0 or abs(angle_difference(t.aim, want)) > 0.35:
			continue
		tower_cd[pad] = 1.0 / float(d["fire_rate"])
		t.recoil = 1.0
		Sfx.play("shoot")
		var muzzle := tpos + Vector2(0, -10) + Vector2.from_angle(t.aim) * 28.0
		if t.type == "mortar":
			t.flash = 0.12
			var lane := i_lane[target]
			var kd: Dictionary = Defs.INSECTS[KIND_NAMES[i_kind[target]]]
			var lead: float = i_dist[target] + float(kd["speed"]) * SHELL_TIME * (0.5 if i_slow[target] > 0.0 else 1.0)
			var pts: Array = WorldLayout.LANES[lane]
			shell_from.append(muzzle)
			shell_to.append(RaidLogic.pos_at(pts, min(lead, lane_len[lane])))
			shell_t.append(0.0)
			shell_pad.append(int(pad))
		else:
			t.flash = 0.07
			tracer_a.append(muzzle)
			tracer_b.append(i_pos[target])
			tracer_life.append(0.09)
			_damage(target, float(d["damage"]))

func _step_effects(delta: float) -> void:
	var i := 0
	while i < tracer_life.size():
		tracer_life[i] -= delta
		if tracer_life[i] <= 0.0:
			tracer_a.remove_at(i); tracer_b.remove_at(i); tracer_life.remove_at(i)
		else:
			i += 1
	var md: Dictionary = Defs.TOWERS["mortar"]
	i = 0
	while i < shell_t.size():
		shell_t[i] += delta / SHELL_TIME
		if shell_t[i] >= 1.0:
			var at := shell_to[i]
			var splash: float = float(md["splash"])
			for k in i_kind.size():
				if i_hp[k] > 0.0 and i_pos[k].distance_to(at) <= splash + RADIUS[i_kind[k]]:
					i_slow[k] = SLOW_TIME
					_damage(k, float(md["damage"]))
			Fx.burst(at, Color(0.7, 1.0, 0.5), 16)
			Fx.shake(2.0)
			shell_from.remove_at(i); shell_to.remove_at(i); shell_t.remove_at(i); shell_pad.remove_at(i)
		else:
			i += 1

# =========================================================================
# Build pads
# =========================================================================
func _update_pads() -> void:
	var player := _player()
	near_pad = -1
	if player == null:
		picker_pad = -1
		return
	var best := WorldLayout.INTERACT_RADIUS
	for p in WorldLayout.TOWER_PADS.size():
		var dpos: Vector2 = WorldLayout.TOWER_PADS[p]
		var dd := player.global_position.distance_to(dpos)
		if dd < best:
			best = dd
			near_pad = p
	if picker_pad != near_pad:
		picker_pad = -1

func _input(event: InputEvent) -> void:
	if near_pad < 0 or GameState.towers.has(near_pad):
		return
	if picker_pad == near_pad:
		if event.is_action_pressed("tool_1") or event.is_action_pressed("move_left"):
			picker_opt = 0
			Sfx.play("click")
			if event.is_action_pressed("tool_1"):
				get_viewport().set_input_as_handled()
		elif event.is_action_pressed("tool_2") or event.is_action_pressed("move_right"):
			picker_opt = 1
			Sfx.play("click")
			if event.is_action_pressed("tool_2"):
				get_viewport().set_input_as_handled()
		elif event.is_action_pressed("interact"):
			get_viewport().set_input_as_handled()
			_try_build(near_pad, OPTIONS[picker_opt])
	elif event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		picker_pad = near_pad
		picker_opt = 0
		Sfx.play("click")

func _try_build(pad: int, type: String) -> void:
	if GameState.towers.has(pad):
		return
	var cost: int = int(Defs.TOWERS[type]["cost"])
	if not GameState.spend(cost):
		Sfx.play("denied")
		EventBus.toast.emit("Need %d credits" % cost)
		return
	GameState.towers[pad] = type
	_spawn_tower(pad, type)
	picker_pad = -1
	EventBus.tower_built.emit(pad, type)
	Sfx.play("build")
	Fx.burst(WorldLayout.TOWER_PADS[pad], Color(1.0, 0.8, 0.5), 14)

# =========================================================================
# Drawing
# =========================================================================
func _build_scratches() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7331
	for li in WorldLayout.LANES.size():
		var pts: Array = WorldLayout.LANES[li]
		var d := 20.0
		while d < lane_len[li]:
			var c := RaidLogic.pos_at(pts, d)
			var dir := RaidLogic.dir_at(pts, d)
			var side := dir.orthogonal() * rng.randf_range(-20.0, 20.0)
			var a := c + side
			var b := a + dir.rotated(rng.randf_range(-0.5, 0.5)) * rng.randf_range(6.0, 14.0)
			_scratches.append([a, b])
			d += rng.randf_range(14.0, 30.0)

func _lane_mouth(li: int) -> Vector2:
	var pts: Array = WorldLayout.LANES[li]
	# The first point sits just off the map; put the burrow where the lane enters the world.
	var d := 0.0
	while d < lane_len[li] and not WorldLayout.WORLD_RECT.grow(-30).has_point(RaidLogic.pos_at(pts, d)):
		d += 8.0
	return RaidLogic.pos_at(pts, d)

func _draw() -> void:
	_draw_lanes()
	_draw_pads()
	_draw_insects()

func _draw_lanes() -> void:
	for li in WorldLayout.LANES.size():
		var pts := PackedVector2Array(WorldLayout.LANES[li])
		draw_polyline(pts, Color(0.36, 0.17, 0.1, 0.18), 84.0, true)
		draw_polyline(pts, Color(0.38, 0.18, 0.11, 0.3), 62.0, true)
		draw_polyline(pts, Color(0.42, 0.2, 0.12, 0.5), 42.0, true)
		draw_polyline(pts, Color(0.47, 0.24, 0.15, 0.35), 18.0, true)
	for s in _scratches:
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		draw_line(a, b, Color(0.28, 0.12, 0.08, 0.55), 1.5, true)
	for li in WorldLayout.LANES.size():
		var m := _lane_mouth(li)
		var hot := forecast_lanes.has(li)
		var pulse := 0.5 + 0.5 * sin(_time * (6.0 if raid_active else 3.0))
		var glow := 0.18 + (0.35 + 0.35 * pulse if hot else 0.0)
		draw_circle(m, 58, Color(0.9, 0.15, 0.1, glow * 0.35))
		draw_circle(m, 40, Color(0.95, 0.2, 0.12, glow * 0.6))
		draw_circle(m, 32, Color(0.3, 0.13, 0.08))
		draw_circle(m, 24, Color(0.1, 0.04, 0.04))
		draw_circle(m, 12, Color(0.6, 0.08, 0.05, 0.4 + glow))
		for k in 7:
			var ang := TAU * k / 7.0 + li
			var a := m + Vector2.from_angle(ang) * 30.0
			var b := m + Vector2.from_angle(ang + 0.25) * 48.0
			draw_line(a, b, Color(0.22, 0.09, 0.06), 2.0, true)

func _draw_pads() -> void:
	for p in WorldLayout.TOWER_PADS.size():
		var c: Vector2 = WorldLayout.TOWER_PADS[p]
		draw_circle(c + Vector2(0, 5), PAD_RADIUS + 2, Color(0, 0, 0, 0.25))
		draw_circle(c, PAD_RADIUS, Color(0.44, 0.43, 0.45))
		draw_circle(c, PAD_RADIUS - 6, Color(0.33, 0.32, 0.35))
		draw_circle(c, PAD_RADIUS, Color(0.65, 0.63, 0.62), false, 2.0, true)
		for k in 6:
			draw_circle(c + Vector2.from_angle(TAU * k / 6.0) * (PAD_RADIUS - 3), 2.0, Color(0.75, 0.72, 0.68))
		if not GameState.towers.has(p):
			var hl := 0.5 + 0.5 * sin(_time * 4.0) if p == near_pad else 0.0
			draw_arc(c, PAD_RADIUS - 12, 0, TAU, 32, Color(1.0, 0.75, 0.35, 0.25 + hl * 0.5), 3.0, true)
			draw_line(c + Vector2(-8, 0), c + Vector2(8, 0), Color(1.0, 0.8, 0.5, 0.5), 2.0)
			draw_line(c + Vector2(0, -8), c + Vector2(0, 8), Color(1.0, 0.8, 0.5, 0.5), 2.0)

func _ellipse(c: Vector2, rx: float, ry: float, n: int = 14) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in n:
		var a := TAU * k / n
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts

func _draw_insects() -> void:
	for i in i_kind.size():
		if i_hp[i] <= 0.0:
			continue
		var winding := i_bite[i] < 0.0
		var sc := 1.0 + (0.18 * (1.0 + i_bite[i] / BITE_WINDUP) if winding else 0.0)
		draw_set_transform(i_pos[i], i_dir[i].angle(), Vector2(sc, sc))
		if i_kind[i] == 0:
			_draw_skitter(i, winding)
		else:
			_draw_carapace(i, winding)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _legs(i: int, xs: Array, span: float, w: float, col: Color) -> void:
	for k in xs.size():
		var x: float = xs[k]
		var wig := sin(i_phase[i] + k * 2.1) * 3.0
		for sgn in [-1.0, 1.0]:
			var a := Vector2(x, sgn * 2.0)
			var knee := Vector2(x + wig * sgn, sgn * span * 0.7)
			var foot := Vector2(x + wig * sgn - 3.0, sgn * span)
			draw_polyline(PackedVector2Array([a, knee, foot]), col, w, true)

func _eyes(x: float, y: float, r: float, hot: bool) -> void:
	var glow := Color(1.0, 0.1, 0.05, 0.45 if hot else 0.25)
	for sgn in [-1.0, 1.0]:
		draw_circle(Vector2(x, sgn * y), r * 2.4, glow)
		draw_circle(Vector2(x, sgn * y), r, Color(1.0, 0.18, 0.1))
		draw_circle(Vector2(x + r * 0.3, sgn * y - r * 0.3), r * 0.35, Color(1.0, 0.8, 0.7))

func _draw_skitter(i: int, winding: bool) -> void:
	var white := i_flash[i] > 0.0
	var base: Color = Defs.INSECTS["skitter"]["color"]
	var body := Color.WHITE if white else base
	var dark := Color.WHITE if white else base.darkened(0.55)
	draw_set_transform(i_pos[i] + Vector2(0, 4), i_dir[i].angle(), Vector2.ONE)
	draw_colored_polygon(_ellipse(Vector2(-2, 0), 11, 6), Color(0, 0, 0, 0.22))
	var sc := 1.0 + (0.18 * (1.0 + i_bite[i] / BITE_WINDUP) if winding else 0.0)
	draw_set_transform(i_pos[i], i_dir[i].angle(), Vector2(sc, sc))
	_legs(i, [-3.0, 1.0, 5.0], 9.0, 1.6, dark)
	draw_colored_polygon(_ellipse(Vector2(-5, 0), 7.0, 5.5), body)
	draw_colored_polygon(_ellipse(Vector2(-6, 0), 4.0, 2.6), body.lightened(0.25))
	draw_circle(Vector2(2, 0), 3.6, body.darkened(0.15))
	draw_circle(Vector2(7, 0), 3.8, dark)
	# mandibles + antennae
	draw_line(Vector2(9, -1.5), Vector2(12, -3.5), dark, 1.4, true)
	draw_line(Vector2(9, 1.5), Vector2(12, 3.5), dark, 1.4, true)
	var aw := sin(_time * 9.0 + i_phase[i]) * 1.5
	draw_line(Vector2(8, -2), Vector2(14, -7 + aw), dark, 1.0, true)
	draw_line(Vector2(8, 2), Vector2(14, 7 - aw), dark, 1.0, true)
	_eyes(8.0, 1.8, 1.3, winding)

func _draw_carapace(i: int, winding: bool) -> void:
	var white := i_flash[i] > 0.0
	var base: Color = Defs.INSECTS["carapace"]["color"]
	var body := Color.WHITE if white else base
	var dark := Color.WHITE if white else base.darkened(0.6)
	var sc := 1.0 + (0.18 * (1.0 + i_bite[i] / BITE_WINDUP) if winding else 0.0)
	draw_set_transform(i_pos[i] + Vector2(0, 6), i_dir[i].angle(), Vector2.ONE)
	draw_colored_polygon(_ellipse(Vector2(-1, 0), 19, 13), Color(0, 0, 0, 0.25))
	draw_set_transform(i_pos[i], i_dir[i].angle(), Vector2(sc, sc))
	_legs(i, [-8.0, -1.0, 6.0], 17.0, 3.0, dark)
	# shell: two halves split down the middle, ridges and studs
	draw_colored_polygon(_ellipse(Vector2(-2, 0), 17, 14, 18), dark)
	draw_colored_polygon(_ellipse(Vector2(-2, 0), 15, 12.5, 18), body)
	draw_colored_polygon(_ellipse(Vector2(-4, -5), 8, 4, 10), body.lightened(0.25))
	draw_line(Vector2(-18, 0), Vector2(12, 0), dark, 2.0, true)
	for sx in [-10.0, -3.0]:
		draw_circle(Vector2(sx, -6), 2.0, dark)
		draw_circle(Vector2(sx, 6), 2.0, dark)
	# head + horn
	draw_circle(Vector2(14, 0), 6.5, dark)
	draw_colored_polygon(PackedVector2Array([Vector2(17, -2), Vector2(26, 0), Vector2(17, 2)]), dark.lightened(0.2))
	_eyes(16.0, 3.2, 2.0, winding)

func _draw_overlay() -> void:
	# Tracers
	for k in tracer_life.size():
		var a := tracer_life[k] / 0.09
		_overlay.draw_line(tracer_a[k], tracer_b[k], Color(1.0, 0.85, 0.45, a), 2.5, true)
		_overlay.draw_circle(tracer_b[k], 3.0 * a + 1.0, Color(1.0, 0.95, 0.7, a))
	# Mortar shells: lobbed arc + landing marker
	for k in shell_t.size():
		var t := shell_t[k]
		var p := shell_from[k].lerp(shell_to[k], t) + Vector2(0, -sin(t * PI) * 110.0)
		_overlay.draw_arc(shell_to[k], 26.0 + 10.0 * (1.0 - t), 0, TAU, 24, Color(0.7, 1.0, 0.5, 0.25 + t * 0.4), 2.0, true)
		_overlay.draw_circle(p, 7.0, Color(0.25, 0.35, 0.2))
		_overlay.draw_circle(p, 4.5, Color(0.7, 1.0, 0.5))
	# Build prompt / picker
	if near_pad >= 0 and not GameState.towers.has(near_pad):
		var c: Vector2 = WorldLayout.TOWER_PADS[near_pad]
		if picker_pad == near_pad:
			for o in OPTIONS.size():
				var td: Dictionary = Defs.TOWERS[OPTIONS[o]]
				var cost: int = int(td["cost"])
				var r := Rect2(c + Vector2(-150 + o * 154, -112), Vector2(146, 48))
				var sel := o == picker_opt
				var afford := GameState.credits >= cost
				_overlay.draw_rect(r, Color(0.1, 0.07, 0.08, 0.85))
				_overlay.draw_rect(r, Color(1.0, 0.78, 0.4) if sel else Color(0.5, 0.45, 0.4), false, 2.0)
				var label := "%d  %s" % [o + 1, td["name"]]
				_overlay.draw_string(_font, r.position + Vector2(8, 20), label, HORIZONTAL_ALIGNMENT_LEFT, 134, 15, Color(1, 0.95, 0.85))
				_overlay.draw_string(_font, r.position + Vector2(8, 40), "%dc · %s" % [cost, td["desc"]], HORIZONTAL_ALIGNMENT_LEFT, 134, 12,
					Color(1.0, 0.85, 0.5) if afford else Color(1.0, 0.4, 0.35))
			_overlay.draw_string(_font, c + Vector2(-150, -54), "[E] build   [1/2] choose", HORIZONTAL_ALIGNMENT_CENTER, 300, 13, Color(1, 0.95, 0.85, 0.9))
		else:
			_overlay.draw_string(_font, c + Vector2(-100, -48), "[E] Build tower", HORIZONTAL_ALIGNMENT_CENTER, 200, 15, Color(1, 0.95, 0.85))
