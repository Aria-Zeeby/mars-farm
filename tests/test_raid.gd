extends SceneTree
## `godot --headless -s res://tests/test_raid.gd`. Prints "N checks, M failed".
var checks := 0
var failed := 0
func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		failed += 1
		print("FAIL: ", what)
func _initialize() -> void:
	var w1: Dictionary = RaidLogic.wave_for_raid(1, 1.0)
	ok(w1["skitter"] == 6 and w1["carapace"] == 0, "raid 1 = 6 skitters")
	var w2: Dictionary = RaidLogic.wave_for_raid(2, 1.0)
	ok(w2["skitter"] == 10 and w2["carapace"] == 1, "raid 2 = 10 + 1")
	var w3: Dictionary = RaidLogic.wave_for_raid(3, 0.5)
	ok(w3["skitter"] == 7 and w3["carapace"] == 1, "raid 3 at half strength")
	var wmin: Dictionary = RaidLogic.wave_for_raid(1, 0.01)
	ok(wmin["skitter"] == 1 and wmin["carapace"] == 0, "min 1, zero stays zero")
	ok(RaidLogic.lanes_for_raid(1) == [0] and RaidLogic.lanes_for_raid(2) == [0, 1], "lanes per raid")
	var sched: Array = RaidLogic.spawn_schedule(w2, [0, 1])
	ok(sched.size() == 11, "schedule size")
	var n_ca := 0
	var t_ok := true
	for s in sched:
		if s["kind"] == "carapace":
			n_ca += 1
		t_ok = t_ok and float(s["t"]) >= 0.0 and float(s["t"]) <= RaidLogic.SPAWN_WINDOW
	ok(n_ca == 1 and t_ok, "schedule kinds and times")
	ok(RaidLogic.spawn_schedule({"skitter": 0, "carapace": 0}, [0]).is_empty(), "empty wave")
	var line: Array = [Vector2(0, 0), Vector2(100, 0), Vector2(100, 50)]
	ok(is_equal_approx(RaidLogic.path_length(line), 150.0), "path length")
	ok(RaidLogic.pos_at(line, -5) == Vector2(0, 0), "pos clamp start")
	ok(RaidLogic.pos_at(line, 50).is_equal_approx(Vector2(50, 0)), "pos mid seg 1")
	ok(RaidLogic.pos_at(line, 125).is_equal_approx(Vector2(100, 25)), "pos mid seg 2")
	ok(RaidLogic.pos_at(line, 999) == Vector2(100, 50), "pos clamp end")
	ok(RaidLogic.dir_at(line, 120).is_equal_approx(Vector2.DOWN), "dir seg 2")
	ok(RaidLogic.in_arc(Vector2(30, 5), Vector2.ZERO, Vector2.RIGHT, 40, 90), "in arc")
	ok(not RaidLogic.in_arc(Vector2(-30, 0), Vector2.ZERO, Vector2.RIGHT, 40, 90), "behind arc")
	ok(not RaidLogic.in_arc(Vector2(60, 0), Vector2.ZERO, Vector2.RIGHT, 40, 90), "out of reach")
	var lane0: Array = WorldLayout.LANES[0]
	ok(RaidLogic.path_length(lane0) > 500.0, "lane 0 is long enough")
	print("%d checks, %d failed" % [checks, failed])
	quit(1 if failed else 0)
