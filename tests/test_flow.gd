extends SceneTree
## Flow test: `godot --headless -s res://tests/test_flow.gd`.
## Instantiates scenes/main.tscn and drives title -> farm -> forced raid -> hive -> farm,
## asserting no stuck states. Time is compressed with Engine.time_scale. Prints "N checks, M failed".
const TIME_SCALE := 8.0
const RAID_TIMEOUT_FRAMES := 3600   # ~60 s real time at 60 fps, ~8 game-minutes at 8x
var checks := 0
var failed := 0
var main: Node
var raid_ended_count := 0
var GS: Node
var SC: Node
var EB: Node

func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		failed += 1
		print("FAIL: ", what)

func _initialize() -> void:
	_run.call_deferred()

func frames(n: int) -> void:
	for i in n:
		await process_frame

func scene_name() -> String:
	var c = main.get("current")
	return (c as Node).name if c else ""

## Wait until GS.phase == p and a world scene is mounted (up to n frames).
func wait_phase(p: String, n: int = 120) -> bool:
	for i in n:
		await process_frame
		if GS.phase == p and main.get("current") != null and is_instance_valid(main.get("current")):
			return true
	return false

func press_interact() -> void:
	var ev := InputEventAction.new()
	ev.action = "interact"
	ev.pressed = true
	Input.parse_input_event(ev)
	await process_frame
	var up := InputEventAction.new()
	up.action = "interact"
	up.pressed = false
	Input.parse_input_event(up)
	await process_frame

func kill_swarm() -> bool:
	for i in 60:
		var sw = get_first_node_in_group("damageable_swarm")
		if sw == null or not sw.has_method("alive_count"):
			await process_frame
			continue
		if int(sw.call("alive_count")) == 0:
			return true
		sw.call("hit_at", Vector2(800, 500), 100000.0, 100000)
		await process_frame
	return false

func hive_node() -> Node:
	return main.get("current")

func _run() -> void:
	GS = root.get_node("GameState")
	SC = root.get_node("SolClock")
	EB = root.get_node("EventBus")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	EB.raid_ended.connect(func(_r): raid_ended_count += 1)
	ok(await wait_phase("title"), "boots to title")

	# title -> farm (what the Play button does)
	GS.new_run()
	EB.scene_change_requested.emit("farm")
	ok(await wait_phase("farm"), "title -> farm")
	await frames(10)
	ok(get_first_node_in_group("player") != null, "farm has a player")
	ok(get_first_node_in_group("raid_layer") != null, "farm has a raid layer")
	var sol0: int = SC.sol
	var t0: float = SC.t
	await frames(30)
	ok(SC.t > t0 or SC.sol > sol0, "clock runs on the farm")

	# force a raid: raid sol, just before dusk, time compressed
	Engine.time_scale = TIME_SCALE
	SC.sol = SC.RAID_EVERY
	SC.t = SC.DUSK_T - 0.002
	var held := false
	var released := false
	for i in RAID_TIMEOUT_FRAMES:
		await process_frame
		if SC.hold:
			held = true
		if held and GS.raid_count == 1 and not SC.hold:
			released = true
			break
	Engine.time_scale = 1.0
	ok(held, "raid sol dusk sets SC.hold")
	ok(GS.raid_count == 1, "raid_count == 1 (got %d)" % GS.raid_count)
	ok(released, "raid finished and hold released (hold=%s)" % SC.hold)
	ok(raid_ended_count == 1, "raid_ended emitted once (got %d)" % raid_ended_count)
	ok(SC.phase == "night", "clock in night after raid (got %s)" % SC.phase)
	var t1: float = SC.t
	await frames(30)
	ok(SC.t > t1 or SC.sol > SC.RAID_EVERY, "clock runs again after raid")

	# farm -> hive (clock must pause)
	EB.scene_change_requested.emit("hive")
	ok(await wait_phase("hive"), "farm -> hive")
	await frames(10)
	ok(GS.hive_floor >= 1, "hive sets hive_floor >= 1")
	ok(get_first_node_in_group("player") != null, "hive has a player")
	var th: float = SC.t
	var sh: int = SC.sol
	await frames(30)
	ok(SC.t == th and SC.sol == sh, "clock paused in the hive")
	ok(not SC.hold, "no hold while in the hive")

	# hive -> farm
	GS.hive_floor = 0
	EB.scene_change_requested.emit("farm")
	ok(await wait_phase("farm"), "hive -> farm")
	await frames(10)
	ok(get_first_node_in_group("raid_layer") != null, "farm rebuilt with raid layer")
	ok(not SC.hold, "no stuck hold after return")
	ok(GS.raid_count == 1, "raid_count survives scene switches")
	ok(raid_ended_count == 1, "no phantom raid on return")
	var tf: float = SC.t
	var sf: int = SC.sol
	await frames(30)
	ok(SC.t > tf or SC.sol > sf, "clock runs after returning to farm")

	# edge: leave for the hive mid-raid; the raid must end and the hold must not stick
	SC.sol = SC.RAID_EVERY * 2
	SC.t = SC.DUSK_T - 0.001
	var held2 := false
	for i in 300:
		await process_frame
		if SC.hold:
			held2 = true
			break
	ok(held2, "second raid holds the clock")
	EB.scene_change_requested.emit("hive")
	ok(await wait_phase("hive"), "farm -> hive mid-raid")
	await frames(5)
	ok(not SC.hold, "hold released when leaving mid-raid")
	ok(GS.raid_count == 2, "raid_count == 2 after mid-raid exit")
	GS.hive_floor = 0
	EB.scene_change_requested.emit("farm")
	ok(await wait_phase("farm"), "hive -> farm after mid-raid exit")
	await frames(10)
	ok(not SC.hold, "no stuck hold after mid-raid round trip")

	# hive crawl: floor 1 -> clear -> stairs -> floor 2 -> hatch -> farm
	var HL = load("res://scripts/hive/hive_logic.gd")
	EB.scene_change_requested.emit("hive")
	ok(await wait_phase("hive"), "farm -> hive (crawl)")
	await frames(10)
	ok(GS.hive_floor == 1, "crawl starts on floor 1")
	ok(await kill_swarm(), "floor 1 swarm killable")
	await frames(5)
	ok(hive_node().get("cleared") == true, "floor 1 cleared")
	var pl: Node2D = get_first_node_in_group("player")
	pl.global_position = HL.STAIRS
	await frames(2)
	await press_interact()
	await frames(5)
	ok(GS.hive_floor == 2, "stairs -> floor 2 (got %d)" % GS.hive_floor)
	ok(not hive_node().get("cleared") == true, "floor 2 starts sealed")
	pl = get_first_node_in_group("player")
	pl.global_position = HL.HATCH
	await frames(2)
	await press_interact()
	ok(await wait_phase("farm"), "hatch -> farm")
	ok(GS.hive_floor == 0, "hive_floor reset on exit")
	ok(not SC.hold, "no hold after crawl")

	# hive death -> dragged home at half hp
	EB.scene_change_requested.emit("hive")
	ok(await wait_phase("hive"), "farm -> hive (death)")
	await frames(10)
	GS.damage_player(GS.hp)
	ok(await wait_phase("farm"), "hive death -> farm")
	await frames(5)
	ok(GS.hp == int(GS.max_hp * 0.5), "hp = max/2 after hive death (got %d/%d)" % [GS.hp, GS.max_hp])
	ok(GS.hive_floor == 0, "hive_floor reset after death")

	print("%d checks, %d failed" % [checks, failed])
	quit(1 if failed else 0)
