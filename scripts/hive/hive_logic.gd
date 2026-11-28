class_name HiveLogic
## Pure, seeded hive rules (no nodes). OWNED BY Hive. Tested in tests/test_hive.gd.
## The chamber is an organic blob: an ellipse around CENTER with radii RADII, wobbled by two sine terms.

const FLOOR_SIZE := Vector2(1600, 1100)
const CENTER := Vector2(800, 550)
const RADII := Vector2(700, 450)
const WOBBLE_AMP := Vector2(0.05, 0.03)
const SPAWN := Vector2(800, 860)        # player arrives here (bottom); exit hatch just below
const HATCH := Vector2(800, 925)
const STAIRS := Vector2(800, 205)       # resin passage up (top)
const MAX_ENEMIES := 20
const MIN_ENEMY_SPAWN_DIST := 430.0

const DROP_CHANCE := {"skitter": 0.3, "carapace": 0.8, "spitter": 0.5}
## Per-floor tuning: damage multiplier, aggro radius.
const FLOOR_DAMAGE_MULT := [0.7, 1.0, 1.2]
const FLOOR_AGGRO := [460.0, 560.0, 680.0]

const TEMPLATES := ["ring", "twin_rows", "scatter", "pocket"]

static func floor_seed(floor_num: int, raid_count: int) -> int:
	return floor_num * 7919 + raid_count * 104729 + 1337

static func damage_mult(floor_num: int) -> float:
	return float(FLOOR_DAMAGE_MULT[clampi(floor_num - 1, 0, FLOOR_DAMAGE_MULT.size() - 1)])

static func aggro_radius(floor_num: int) -> float:
	return float(FLOOR_AGGRO[clampi(floor_num - 1, 0, FLOOR_AGGRO.size() - 1)])

## Which insects live on a floor. Floor 1 skitters; floor 2 adds carapace; floor 3 adds spitters.
static func floor_composition(floor_num: int, seed_value: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out: Array = []
	var sk := 0
	var ca := 0
	var sp := 0
	match clampi(floor_num, 1, 3):
		1:
			sk = rng.randi_range(6, 8)
		2:
			sk = rng.randi_range(7, 9)
			ca = rng.randi_range(2, 3)
		3:
			sk = rng.randi_range(8, 10)
			ca = 3
			sp = rng.randi_range(3, 4)
	for i in sk:
		out.append("skitter")
	for i in ca:
		out.append("carapace")
	for i in sp:
		out.append("spitter")
	if out.size() > MAX_ENEMIES:
		out.resize(MAX_ENEMIES)
	return out

## Seeded drop roll for the n-th kill on a floor.
static func rolls_drop(seed_value: int, kill_index: int, kind: String) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 31 + kill_index * 977 + 7
	return rng.randf() < float(DROP_CHANCE.get(kind, 0.3))

## Resin lost on a suit breach: half of what was picked up this trip, rounded down.
static func resin_lost(picked_this_trip: int) -> int:
	return maxi(0, picked_this_trip) / 2

# --- chamber shape --------------------------------------------------------
static func rim_scale(theta: float, phase: Vector2) -> float:
	return 1.0 + WOBBLE_AMP.x * sin(3.0 * theta + phase.x) + WOBBLE_AMP.y * sin(5.0 * theta + phase.y)

static func rim_point(theta: float, phase: Vector2, inset: float = 0.0) -> Vector2:
	var k := rim_scale(theta, phase)
	var dir := Vector2(cos(theta) * RADII.x, sin(theta) * RADII.y)
	var p := CENTER + dir * k
	return p - (p - CENTER).normalized() * inset

static func rim_polygon(phase: Vector2, n: int = 64, inset: float = 0.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		pts.append(rim_point(TAU * float(i) / n, phase, inset))
	return pts

## Is p inside the chamber, at least `margin` px from the rim (approximate)?
static func inside(p: Vector2, phase: Vector2, margin: float = 0.0) -> bool:
	var d := p - CENTER
	var nd := Vector2(d.x / RADII.x, d.y / RADII.y)
	var theta := atan2(nd.y, nd.x)
	var rim_len := (rim_point(theta, phase) - CENTER).length()
	return d.length() <= rim_len - margin

## Pull p back inside the chamber (margin px from the rim).
static func clamp_inside(p: Vector2, phase: Vector2, margin: float) -> Vector2:
	if inside(p, phase, margin):
		return p
	var d := p - CENTER
	var nd := Vector2(d.x / RADII.x, d.y / RADII.y)
	var theta := atan2(nd.y, nd.x)
	return rim_point(theta, phase, margin)

## Build a floor: rim wobble, pillars from a hand-made room piece (jittered), nodules, drips, enemy spawns.
## Returns {template, phase: Vector2, pillars: [[Vector2, radius]], nodules: [Vector2], drips: [Vector2], enemies: [{kind, pos}]}
static func build_floor(floor_num: int, seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var phase := Vector2(rng.randf() * TAU, rng.randf() * TAU)
	# keep the spawn and stairs ends calm: re-roll the wobble until both are comfortably inside
	for i in 20:
		if inside(SPAWN, phase, 60.0) and inside(HATCH, phase, 0.0) and inside(STAIRS, phase, 60.0):
			break
		phase = Vector2(rng.randf() * TAU, rng.randf() * TAU)
	var template: String = TEMPLATES[rng.randi() % TEMPLATES.size()]
	var raw: Array = []
	match template:
		"ring":
			var n := rng.randi_range(5, 6)
			var off := rng.randf() * TAU
			for i in n:
				var a := off + TAU * float(i) / n
				raw.append([CENTER + Vector2(cos(a) * 270.0, sin(a) * 170.0), rng.randf_range(38, 56)])
		"twin_rows":
			for row in [430.0, 680.0]:
				for x in [470.0, 800.0, 1130.0]:
					raw.append([Vector2(x + rng.randf_range(-50, 50), row + rng.randf_range(-25, 25)), rng.randf_range(36, 54)])
		"scatter":
			for i in 7:
				raw.append([Vector2(rng.randf_range(260, 1340), rng.randf_range(300, 780)), rng.randf_range(32, 58)])
		"pocket":
			raw.append([CENTER + Vector2(rng.randf_range(-60, 60), rng.randf_range(-30, 30)), rng.randf_range(95, 115)])
			for i in 3:
				var a := rng.randf() * TAU
				raw.append([CENTER + Vector2(cos(a) * 420.0, sin(a) * 230.0), rng.randf_range(34, 48)])
	var pillars: Array = []
	for pr in raw:
		var pp: Vector2 = pr[0]
		var r: float = pr[1]
		if not inside(pp, phase, r + 60.0):
			continue
		if pp.distance_to(SPAWN) < r + 150.0 or pp.distance_to(STAIRS) < r + 150.0:
			continue
		var clash := false
		for q in pillars:
			if pp.distance_to(q[0]) < r + float(q[1]) + 70.0:
				clash = true
		if not clash:
			pillars.append([pp, r])
	# bioluminescent nodules on the rim (each gets a light: keep it ≤ 6)
	var nodules: Array = []
	var nn := rng.randi_range(5, 6)
	for i in nn:
		var a := TAU * (float(i) + rng.randf_range(0.2, 0.8)) / nn
		nodules.append(rim_point(a, phase, 22.0))
	var drips: Array = []
	for i in 22:
		drips.append(rim_point(rng.randf() * TAU, phase, 8.0))
	# enemies
	var enemies: Array = []
	for kind in floor_composition(floor_num, seed_value):
		var pos := Vector2.ZERO
		for attempt in 40:
			pos = Vector2(rng.randf_range(160, 1440), rng.randf_range(140, 860))
			if not inside(pos, phase, 50.0) or pos.distance_to(SPAWN) < MIN_ENEMY_SPAWN_DIST:
				continue
			var blocked := false
			for q in pillars:
				if pos.distance_to(q[0]) < float(q[1]) + 30.0:
					blocked = true
			if not blocked:
				break
		if pos.distance_to(SPAWN) < MIN_ENEMY_SPAWN_DIST:
			pos = STAIRS + Vector2(rng.randf_range(-200, 200), 60)
		enemies.append({"kind": kind, "pos": pos})
	return {"template": template, "phase": phase, "pillars": pillars, "nodules": nodules, "drips": drips, "enemies": enemies}
