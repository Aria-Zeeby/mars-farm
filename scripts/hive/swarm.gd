extends Node2D
## Hive enemies + spitter globs. OWNED BY Hive. Light arrays of dictionaries (≤ 20 enemies), drawn in one _draw.
## Group "damageable_swarm": hit_at(pos, radius, damage) -> int, hit_in_arc(origin, dir, reach, arc_deg, damage) -> int.
## Every bite is telegraphed: crouch (squash) + eye flare + a red ring, then a short lunge.

signal died(kind: String, pos: Vector2)

const BODY_R := {"skitter": 13.0, "carapace": 24.0, "spitter": 16.0}
const SPEED_MULT := {"skitter": 1.55, "carapace": 1.3, "spitter": 1.2}
const WINDUP := {"skitter": 0.4, "carapace": 0.65, "spitter": 0.85}
const LUNGE := {"skitter": 380.0, "carapace": 220.0}
const RECOVER := {"skitter": 0.55, "carapace": 0.8}
const KNOCK := {"skitter": 260.0, "carapace": 70.0, "spitter": 180.0}
const BITE_RANGE := 22.0
const SPIT_COOLDOWN := 2.4
const GLOB_SPEED := 190.0
const GLOB_R := 11.0
const C_EYE := Color(1.0, 0.16, 0.12)

var player: Node2D
var glow: Node2D            # overlay canvas item (outside the CanvasModulate) for eyes / glows
var floor_num := 1
var phase := Vector2.ZERO
var pillars: Array = []
var enemies: Array = []
var globs: Array = []       # [{pos, vel, life, dmg}]
var _time := 0.0

func _ready() -> void:
	add_to_group("damageable_swarm")
	z_index = 1

func setup(spawns: Array, floor_number: int, floor_phase: Vector2, floor_pillars: Array) -> void:
	floor_num = floor_number
	phase = floor_phase
	pillars = floor_pillars
	enemies.clear()
	globs.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = HiveLogic.floor_seed(floor_number, GameState.raid_count) + 5
	for s in spawns:
		var kind: String = s["kind"]
		var st: Dictionary = Defs.INSECTS[kind]
		var hp: int = int(st["hp"])
		enemies.append({
			"kind": kind, "pos": s["pos"], "knock": Vector2.ZERO, "hp": hp, "max_hp": hp,
			"r": float(BODY_R[kind]), "speed": float(st["speed"]) * float(SPEED_MULT[kind]),
			"dmg": maxi(1, int(round(float(st["damage"]) * HiveLogic.damage_mult(floor_number)))),
			"color": st["color"], "state": "idle", "t": 0.0, "cd": rng.randf_range(0.5, 1.5),
			"flash": 0.0, "aggro": false, "anim": rng.randf() * TAU, "face": Vector2.from_angle(rng.randf() * TAU),
			"wander": Vector2.from_angle(rng.randf() * TAU), "bit": false, "alive": true,
		})
	queue_redraw()

func alive_count() -> int:
	var n := 0
	for e in enemies:
		if e["alive"]:
			n += 1
	return n

# --- damage in ----------------------------------------------------------------
func hit_at(pos: Vector2, radius: float, damage: int) -> int:
	var n := 0
	for e in enemies:
		if not e["alive"]:
			continue
		var ep: Vector2 = e["pos"]
		if ep.distance_to(pos) <= radius + float(e["r"]):
			_damage(e, damage, (ep - pos).normalized())
			n += 1
	return n

func hit_in_arc(origin: Vector2, dir: Vector2, reach: float, arc_deg: float, damage: int) -> int:
	var n := 0
	var half := deg_to_rad(arc_deg * 0.5)
	for e in enemies:
		if not e["alive"]:
			continue
		var to: Vector2 = (e["pos"] as Vector2) - origin
		var d := to.length()
		var r: float = e["r"]
		if d - r > reach:
			continue
		var slack := atan2(r, maxf(d, 1.0))
		if d < r + 8.0 or absf(dir.angle_to(to)) <= half + slack:
			_damage(e, damage, to.normalized() if d > 0.1 else dir)
			n += 1
	return n

func _damage(e: Dictionary, damage: int, push_dir: Vector2) -> void:
	e["hp"] = int(e["hp"]) - damage
	e["flash"] = 0.12
	e["aggro"] = true
	var kb: float = KNOCK[e["kind"]]
	e["knock"] = (e["knock"] as Vector2) + push_dir * kb
	# a hit interrupts a spitter's wind-up (rewarding aggression); biters keep their commitment
	if e["kind"] == "spitter" and e["state"] == "windup":
		e["state"] = "chase"
		e["cd"] = 1.0
	Fx.float_text(e["pos"], str(damage), Color(1.0, 0.95, 0.8))
	if int(e["hp"]) <= 0:
		e["alive"] = false
		Sfx.play("insect_die")
		Fx.burst(e["pos"], e["color"], 14)
		died.emit(e["kind"], e["pos"])

# --- sim ------------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	_time += delta
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Node2D
	var pp := Vector2(-99999, -99999)
	if player:
		pp = player.global_position
	var aggro_r := HiveLogic.aggro_radius(floor_num)
	for e in enemies:
		if not e["alive"]:
			continue
		_step_enemy(e, delta, pp, aggro_r)
	_separate()
	_step_globs(delta, pp)
	queue_redraw()
	if glow:
		glow.queue_redraw()

func _step_enemy(e: Dictionary, delta: float, pp: Vector2, aggro_r: float) -> void:
	var pos: Vector2 = e["pos"]
	var kind: String = e["kind"]
	var r: float = e["r"]
	var to_p := pp - pos
	var dist := to_p.length()
	var dir_p := to_p / maxf(dist, 0.001)
	var spd: float = e["speed"]
	var move := Vector2.ZERO
	e["flash"] = maxf(0.0, float(e["flash"]) - delta)
	e["cd"] = maxf(0.0, float(e["cd"]) - delta)
	e["t"] = float(e["t"]) - delta
	e["anim"] = float(e["anim"]) + delta * (12.0 if kind == "skitter" else 6.0)
	if not e["aggro"] and dist < aggro_r:
		e["aggro"] = true
		_alert_near(pos)
	var state: String = e["state"]
	match state:
		"idle":
			if e["aggro"]:
				e["state"] = "chase"
			else:
				if float(e["t"]) <= 0.0:
					e["t"] = randf_range(0.8, 2.0)
					e["wander"] = Vector2.from_angle(randf() * TAU) * randf_range(0.0, 0.35)
				move = (e["wander"] as Vector2) * spd
		"chase":
			if kind == "spitter":
				move = _spitter_move(e, dir_p, dist) * spd
				if float(e["cd"]) <= 0.0 and dist < 560.0:
					e["state"] = "windup"
					e["t"] = WINDUP[kind]
			else:
				move = dir_p * spd
				if dist < r + 14.0 + BITE_RANGE:
					e["state"] = "windup"
					var wind: float = WINDUP[kind]
					if floor_num == 1:
						wind *= 1.25
					e["t"] = wind
			e["face"] = dir_p
		"windup":
			e["face"] = (e["face"] as Vector2).slerp(dir_p, minf(1.0, delta * 4.0))
			move = -dir_p * 12.0   # rear back
			if float(e["t"]) <= 0.0:
				if kind == "spitter":
					_spit(e, pp)
					e["state"] = "chase"
					e["cd"] = SPIT_COOLDOWN + randf_range(0.0, 0.8)
				else:
					e["state"] = "bite"
					e["t"] = 0.14
					e["bit"] = false
		"bite":
			var face: Vector2 = e["face"]
			move = face * float(LUNGE[kind])
			if not e["bit"] and player and dist < r + 16.0:
				e["bit"] = true
				if not player.is_dodging():
					GameState.damage_player(int(e["dmg"]))
					Sfx.play("hit")
			if float(e["t"]) <= 0.0:
				e["state"] = "recover"
				e["t"] = RECOVER[kind]
		"recover":
			move = -dir_p * spd * 0.25
			if float(e["t"]) <= 0.0:
				e["state"] = "chase"
	var knock: Vector2 = e["knock"]
	pos += (move + knock) * delta
	e["knock"] = knock * exp(-9.0 * delta)
	# world: stay inside the chamber, out of pillars, off the player
	pos = HiveLogic.clamp_inside(pos, phase, r + 8.0)
	for p in pillars:
		var c: Vector2 = p[0]
		var pr: float = float(p[1]) + r
		var d := pos.distance_to(c)
		if d < pr:
			pos = c + (pos - c) / maxf(d, 0.001) * pr
	if dist < r + 15.0 and dist > 0.01:
		pos = pp - dir_p * (r + 15.0)
	e["pos"] = pos

func _spitter_move(e: Dictionary, dir_p: Vector2, dist: float) -> Vector2:
	var strafe := dir_p.orthogonal() * (1.0 if int(float(e["anim"]) / 9.0) % 2 == 0 else -1.0)
	if dist < 250.0:
		return -dir_p + strafe * 0.3
	if dist > 380.0:
		return dir_p + strafe * 0.2
	return strafe * 0.55

func _alert_near(pos: Vector2) -> void:
	for o in enemies:
		if o["alive"] and (o["pos"] as Vector2).distance_to(pos) < 260.0:
			o["aggro"] = true

func _separate() -> void:
	var n := enemies.size()
	for i in n:
		var a: Dictionary = enemies[i]
		if not a["alive"]:
			continue
		for j in range(i + 1, n):
			var b: Dictionary = enemies[j]
			if not b["alive"]:
				continue
			var ap: Vector2 = a["pos"]
			var bp: Vector2 = b["pos"]
			var min_d: float = float(a["r"]) + float(b["r"]) + 2.0
			var d := ap.distance_to(bp)
			if d < min_d and d > 0.001:
				var push := (ap - bp) / d * (min_d - d) * 0.5
				a["pos"] = ap + push
				b["pos"] = bp - push

func _spit(e: Dictionary, target: Vector2) -> void:
	var from: Vector2 = (e["pos"] as Vector2) + (e["face"] as Vector2) * 18.0
	var dir := (target - from).normalized()
	globs.append({"pos": from, "vel": dir * GLOB_SPEED, "life": 3.2, "dmg": int(e["dmg"])})
	Sfx.play("shoot")

func _step_globs(delta: float, pp: Vector2) -> void:
	var keep: Array = []
	for g in globs:
		var p: Vector2 = (g["pos"] as Vector2) + (g["vel"] as Vector2) * delta
		g["pos"] = p
		g["life"] = float(g["life"]) - delta
		var dead := float(g["life"]) <= 0.0 or not HiveLogic.inside(p, phase, 4.0)
		for pil in pillars:
			if p.distance_to(pil[0]) < float(pil[1]):
				dead = true
		if not dead and player and p.distance_to(pp) < GLOB_R + 12.0 and not player.is_dodging():
			GameState.damage_player(int(g["dmg"]))
			dead = true
		if dead:
			Fx.burst(p, Color(0.3, 1.0, 0.85), 8)
		else:
			keep.append(g)
	globs = keep

# --- look -----------------------------------------------------------------------
func _tint(e: Dictionary, c: Color) -> Color:
	if float(e["flash"]) > 0.0:
		return c.lerp(Color.WHITE, 0.85)
	return c

func _squash(e: Dictionary) -> Vector2:
	if e["state"] == "windup":
		var wind: float = WINDUP[e["kind"]]
		var k := 1.0 - clampf(float(e["t"]) / wind, 0.0, 1.0)
		return Vector2(1.0 - 0.18 * k, 1.0 + 0.14 * k)   # local x = forward: crouch shortens, widens
	if e["state"] == "bite":
		return Vector2(1.2, 0.88)
	return Vector2.ONE

func _draw() -> void:
	for e in enemies:
		if not e["alive"]:
			continue
		var pos: Vector2 = e["pos"]
		var r: float = e["r"]
		# shadow
		draw_set_transform(pos + Vector2(0, r * 0.55), 0.0, Vector2(1.0, 0.4))
		draw_circle(Vector2.ZERO, r * 1.1, Color(0, 0, 0, 0.35))
		draw_set_transform(pos, (e["face"] as Vector2).angle(), _squash(e))
		match e["kind"]:
			"skitter":
				_draw_skitter(e)
			"carapace":
				_draw_carapace(e)
			"spitter":
				_draw_spitter(e)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for g in globs:
		draw_circle(g["pos"], GLOB_R, Color(0.25, 0.85, 0.75, 0.9))

func _legs(e: Dictionary, pairs: int, leg_len: float, spread: float, width: float, col: Color) -> void:
	var a: float = e["anim"]
	for i in pairs:
		var x := (float(i) - (pairs - 1) * 0.5) * spread
		var w := sin(a + i * 1.7) * 3.0
		for s in [-1.0, 1.0]:
			var base := Vector2(x, s * 4.0)
			var knee := Vector2(x + w, s * (leg_len * 0.65))
			var foot := Vector2(x + w * 1.6 - 3.0, s * leg_len)
			draw_polyline(PackedVector2Array([base, knee, foot]), _tint(e, col), width)

func _draw_skitter(e: Dictionary) -> void:
	var c: Color = e["color"]
	_legs(e, 3, 16.0, 7.0, 2.2, c.darkened(0.55))
	draw_circle(Vector2(-5, 0), 11, _tint(e, c.darkened(0.15)))
	draw_circle(Vector2(-6, -3), 6, _tint(e, c.lightened(0.2)))
	draw_arc(Vector2(-5, 0), 8, PI * 0.6, PI * 1.4, 6, _tint(e, c.darkened(0.45)), 2.0)   # stripe
	draw_circle(Vector2(7, 0), 7.5, _tint(e, c.darkened(0.5)))
	draw_line(Vector2(12, -3), Vector2(17, -5), _tint(e, c.darkened(0.6)), 2.0)   # mandibles
	draw_line(Vector2(12, 3), Vector2(17, 5), _tint(e, c.darkened(0.6)), 2.0)

func _draw_carapace(e: Dictionary) -> void:
	var c: Color = e["color"]
	_legs(e, 3, 30.0, 12.0, 4.0, c.darkened(0.6))
	draw_set_transform(e["pos"], (e["face"] as Vector2).angle(), _squash(e) * Vector2(1.2, 0.95))
	draw_circle(Vector2.ZERO, 24, _tint(e, c.darkened(0.35)))
	draw_circle(Vector2(-2, 0), 21, _tint(e, c))
	draw_arc(Vector2(-4, -2), 15, PI * 0.9, PI * 1.5, 8, _tint(e, c.lightened(0.35)), 3.0)
	draw_line(Vector2(-22, 0), Vector2(14, 0), _tint(e, c.darkened(0.5)), 2.5)   # shell seam
	draw_set_transform(e["pos"], (e["face"] as Vector2).angle(), _squash(e))
	draw_circle(Vector2(24, 0), 10, _tint(e, c.darkened(0.6)))
	draw_line(Vector2(30, -6), Vector2(36, -9), _tint(e, Color(0.15, 0.08, 0.1)), 3.0)
	draw_line(Vector2(30, 6), Vector2(36, 9), _tint(e, Color(0.15, 0.08, 0.1)), 3.0)

func _draw_spitter(e: Dictionary) -> void:
	var c: Color = e["color"]
	_legs(e, 2, 18.0, 10.0, 2.0, c.darkened(0.6))
	var swell := 1.0
	if e["state"] == "windup":
		swell = 1.0 + 0.4 * (1.0 - clampf(float(e["t"]) / float(WINDUP["spitter"]), 0.0, 1.0))
	draw_circle(Vector2(-9, 0), 13.0 * swell, _tint(e, c.darkened(0.25)))
	draw_circle(Vector2(-11, -3), 6.0 * swell, _tint(e, c.lightened(0.3)))
	draw_line(Vector2(-2, 0), Vector2(8, 0), _tint(e, c.darkened(0.55)), 6.0)
	draw_circle(Vector2(12, 0), 7, _tint(e, c.darkened(0.55)))
	draw_circle(Vector2(18, 0), 3, _tint(e, Color(0.2, 0.5, 0.5)))   # spout

## Called by the hive's glow overlay during its _draw (unaffected by the CanvasModulate).
func draw_glow(ci: CanvasItem) -> void:
	for e in enemies:
		if not e["alive"]:
			continue
		var pos: Vector2 = e["pos"]
		var face: Vector2 = e["face"]
		var kind: String = e["kind"]
		var winding: bool = e["state"] == "windup"
		var k := 0.0
		if winding:
			k = 1.0 - clampf(float(e["t"]) / float(WINDUP[kind]), 0.0, 1.0)
		ci.draw_set_transform(pos, face.angle(), _squash(e))
		var ex := {"skitter": 11.0, "carapace": 28.0, "spitter": 15.0}[kind] as float
		var ey := {"skitter": 3.2, "carapace": 4.5, "spitter": 3.0}[kind] as float
		var er := 2.0 if kind != "carapace" else 2.8
		er *= 1.0 + 0.8 * k
		var halo := Color(C_EYE, 0.25 + 0.5 * k)
		for s in [-1.0, 1.0]:
			ci.draw_circle(Vector2(ex, ey * s), er * 2.6, halo)
			ci.draw_circle(Vector2(ex, ey * s), er, C_EYE.lightened(0.25 * k))
		if kind == "spitter":
			var swell := 1.0 + 0.4 * k
			ci.draw_circle(Vector2(-9, 0), 9.0 * swell, Color(0.3, 1.0, 0.85, 0.18 + 0.5 * k))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if winding and kind != "spitter":
			# telegraph ring closing in on the biter
			ci.draw_arc(pos, float(e["r"]) + 6.0 + (1.0 - k) * 14.0, 0, TAU, 20, Color(1.0, 0.3, 0.2, 0.25 + 0.55 * k), 2.0)
		# health pip for wounded tanks
		if kind == "carapace" and int(e["hp"]) < int(e["max_hp"]):
			var frac := float(e["hp"]) / float(e["max_hp"])
			ci.draw_line(pos + Vector2(-20, -34), pos + Vector2(20, -34), Color(0, 0, 0, 0.5), 4.0)
			ci.draw_line(pos + Vector2(-20, -34), pos + Vector2(-20 + 40.0 * frac, -34), Color(1.0, 0.35, 0.25), 4.0)
	for g in globs:
		var gp: Vector2 = g["pos"]
		var pulse := 0.5 + 0.5 * sin(_time * 14.0)
		ci.draw_circle(gp, GLOB_R * 2.0, Color(0.25, 1.0, 0.85, 0.15 + 0.1 * pulse))
		ci.draw_circle(gp, GLOB_R * 0.9, Color(0.55, 1.0, 0.9, 0.9))
		ci.draw_circle(gp + Vector2(-3, -3), 3.0, Color(1, 1, 1, 0.8))
