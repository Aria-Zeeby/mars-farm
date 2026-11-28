extends SceneTree
## Hive pure-logic tests: `godot --headless -s res://tests/test_hive.gd`.
var checks := 0
var failed := 0
func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		failed += 1
		print("FAIL: ", what)

func _count(arr: Array, kind: String) -> int:
	return arr.filter(func(k): return k == kind).size()

func _initialize() -> void:
	# composition
	for rc in 4:
		var f1 := HiveLogic.floor_composition(1, HiveLogic.floor_seed(1, rc))
		var f2 := HiveLogic.floor_composition(2, HiveLogic.floor_seed(2, rc))
		var f3 := HiveLogic.floor_composition(3, HiveLogic.floor_seed(3, rc))
		ok(_count(f1, "skitter") == f1.size() and f1.size() >= 6, "floor 1 is skitters only")
		ok(_count(f2, "carapace") >= 2 and _count(f2, "spitter") == 0, "floor 2 adds carapace, no spitters")
		ok(_count(f3, "spitter") >= 3 and _count(f3, "carapace") >= 1, "floor 3 adds spitters")
		ok(f1.size() < f2.size() and f2.size() < f3.size(), "floors get bigger")
		ok(f3.size() <= HiveLogic.MAX_ENEMIES, "enemy cap")
	ok(HiveLogic.floor_seed(1, 0) != HiveLogic.floor_seed(1, 1), "seed depends on raid count")
	ok(HiveLogic.floor_seed(1, 0) != HiveLogic.floor_seed(2, 0), "seed depends on floor")
	# drops: deterministic, rates roughly right
	ok(HiveLogic.rolls_drop(42, 3, "skitter") == HiveLogic.rolls_drop(42, 3, "skitter"), "drop roll deterministic")
	var hits := 0
	for i in 1000:
		if HiveLogic.rolls_drop(99, i, "skitter"):
			hits += 1
	ok(hits > 200 and hits < 400, "skitter drop rate ~30%% (got %d)" % hits)
	hits = 0
	for i in 1000:
		if HiveLogic.rolls_drop(99, i, "carapace"):
			hits += 1
	ok(hits > 700, "carapace drops often")
	# resin loss
	ok(HiveLogic.resin_lost(0) == 0 and HiveLogic.resin_lost(1) == 0, "resin loss small")
	ok(HiveLogic.resin_lost(5) == 2 and HiveLogic.resin_lost(6) == 3, "resin loss is floor(half)")
	ok(HiveLogic.resin_lost(-3) == 0, "resin loss never negative")
	# floors: deterministic, readable layout
	for f in [1, 2, 3]:
		for rc in 6:
			var s := HiveLogic.floor_seed(f, rc)
			var a := HiveLogic.build_floor(f, s)
			var b := HiveLogic.build_floor(f, s)
			ok(a["template"] == b["template"] and a["pillars"].size() == b["pillars"].size() and a["phase"] == b["phase"], "build_floor deterministic")
			var ph: Vector2 = a["phase"]
			ok(HiveLogic.inside(HiveLogic.SPAWN, ph, 40.0) and HiveLogic.inside(HiveLogic.STAIRS, ph, 40.0), "spawn + stairs inside f%d rc%d" % [f, rc])
			ok(a["enemies"].size() == HiveLogic.floor_composition(f, s).size(), "every enemy placed")
			var far := true
			for e in a["enemies"]:
				if (e["pos"] as Vector2).distance_to(HiveLogic.SPAWN) < HiveLogic.MIN_ENEMY_SPAWN_DIST - 1.0:
					far = false
			ok(far, "enemies spawn away from the player")
			var clear := true
			for p in a["pillars"]:
				if (p[0] as Vector2).distance_to(HiveLogic.SPAWN) < 120.0 or (p[0] as Vector2).distance_to(HiveLogic.STAIRS) < 120.0:
					clear = false
			ok(clear, "spawn and stairs free of pillars")
			ok(a["nodules"].size() <= 6, "light budget")
	# shape helpers
	var ph0 := Vector2(0.3, 1.1)
	ok(HiveLogic.inside(HiveLogic.CENTER, ph0, 100.0), "centre inside")
	ok(not HiveLogic.inside(Vector2(5, 5), ph0), "corner outside")
	ok(HiveLogic.inside(HiveLogic.clamp_inside(Vector2(-500, 550), ph0, 30.0), ph0, 20.0), "clamp pulls inside")
	print("%d checks, %d failed" % [checks, failed])
	quit(1 if failed else 0)
