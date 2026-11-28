extends Node
## Root: swaps the active world scene and keeps the HUD alive across scenes.
## Flow: EventBus.scene_change_requested("title" | "farm" | "hive").
## Flags (after `--`): --smoke  boot every scene headless, print "[smoke] ok", quit.

const SCENES := {
	"title": "res://scenes/ui/title.tscn",
	"farm": "res://scenes/farm/farm.tscn",
	"hive": "res://scenes/hive/hive.tscn",
}

var current: Node = null
var hud: Node = null
var smoke := false

func _ready() -> void:
	smoke = "--smoke" in OS.get_cmdline_user_args()
	hud = load("res://scenes/ui/hud.tscn").instantiate()
	add_child(hud)
	EventBus.scene_change_requested.connect(func(n): call_deferred("_switch", n))
	_switch("title")
	if smoke:
		_run_smoke()

func _switch(scene_name: String) -> void:
	if not SCENES.has(scene_name):
		push_error("unknown scene " + scene_name)
		return
	if current:
		current.queue_free()
		await current.tree_exited
	GameState.phase = scene_name
	current = load(SCENES[scene_name]).instantiate()
	add_child(current)
	move_child(current, 0)   # HUD stays on top

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _run_smoke() -> void:
	print("[smoke] title")
	await _frames(10)
	GameState.new_run()
	for step in ["farm", "hive", "farm"]:
		EventBus.scene_change_requested.emit(step)
		await _frames(30)
		print("[smoke] ", step, " ok (", current.name, ")")
	# Fast-forward to the first raid dusk so the raid layer runs a little.
	SolClock.sol = SolClock.RAID_EVERY
	SolClock.t = SolClock.DUSK_T - 0.001
	await _frames(120)
	print("[smoke] raid hold=", SolClock.hold, " raid_count=", GameState.raid_count)
	print("[smoke] ok")
	get_tree().quit(0)
