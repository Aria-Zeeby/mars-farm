extends Node
## All run state lives here (survives scene switches between farm and hive).
## Systems own the *meaning* of their slice; GameState just stores it and emits change signals.

var phase: String = "title"     # "title" | "farm" | "hive"
var credits: int = 0
var inventory: Dictionary = {}  # item_id -> int  (seed_redroot, seed_glowmelon, crop_redroot, crop_glowmelon, hive_resin)

## Farm slice (owned by scripts/farm). cell(Vector2i) -> {"tilled":bool, "watered":bool, "crop":String, "growth":int, "ready":bool}
var plots: Dictionary = {}

## Defense slice (owned by scripts/raid). pad_index(int) -> tower_type(String)
var towers: Dictionary = {}
var raid_count: int = 0

## Player / hive slice (owned by scripts/player + scripts/hive)
var max_hp: int = Defs.PLAYER_MAX_HP
var hp: int = Defs.PLAYER_MAX_HP
var hive_floor: int = 0                 # 0 = not in hive, 1..Defs.HIVE_FLOORS
var hive_best_floor: int = 0
var floors_cleared_since_raid: int = 0  # reduces the next raid; reset by Defense when a raid starts

var stats: Dictionary = {}              # free-form counters for the end-of-demo summary

func _ready() -> void:
	new_run()

func new_run() -> void:
	credits = Defs.START_CREDITS
	inventory = Defs.START_SEEDS.duplicate()
	plots = {}
	for x in WorldLayout.FARM_SIZE.x:
		for y in WorldLayout.FARM_SIZE.y:
			plots[Vector2i(x, y)] = empty_plot()
	towers = {}
	raid_count = 0
	max_hp = Defs.PLAYER_MAX_HP
	hp = max_hp
	hive_floor = 0
	hive_best_floor = 0
	floors_cleared_since_raid = 0
	stats = {"harvested": 0, "insects_killed": 0, "crops_lost": 0, "floors_cleared": 0}
	SolClock.reset()
	EventBus.credits_changed.emit(credits)
	EventBus.inventory_changed.emit()

static func empty_plot() -> Dictionary:
	return {"tilled": false, "watered": false, "crop": "", "growth": 0, "ready": false}

# --- credits -------------------------------------------------------------
func add_credits(n: int) -> void:
	credits += n
	EventBus.credits_changed.emit(credits)

func spend(n: int) -> bool:
	if credits < n:
		return false
	credits -= n
	EventBus.credits_changed.emit(credits)
	return true

# --- inventory -----------------------------------------------------------
func count(item: String) -> int:
	return int(inventory.get(item, 0))

func add_item(item: String, n: int = 1) -> void:
	inventory[item] = count(item) + n
	EventBus.inventory_changed.emit()

func remove_item(item: String, n: int = 1) -> bool:
	if count(item) < n:
		return false
	inventory[item] = count(item) - n
	EventBus.inventory_changed.emit()
	return true

# --- farm helpers used by Defense ------------------------------------------
## Cells that currently hold a crop.
func planted_cells() -> Array:
	var out: Array = []
	for c in plots:
		if plots[c]["crop"] != "":
			out.append(c)
	return out

## A raid insect reached the crops: destroy the planted crop nearest to world_pos. Returns the cell or null.
func eat_crop_near(world_pos: Vector2):
	var best = null
	var best_d := INF
	for c in planted_cells():
		var d := WorldLayout.cell_to_world(c).distance_squared_to(world_pos)
		if d < best_d:
			best_d = d
			best = c
	if best == null:
		return null
	var p: Dictionary = plots[best]
	p["crop"] = ""
	p["growth"] = 0
	p["ready"] = false
	p["watered"] = false
	stats["crops_lost"] = int(stats.get("crops_lost", 0)) + 1
	EventBus.crop_eaten.emit(best)
	EventBus.plot_changed.emit(best)
	return best

# --- player --------------------------------------------------------------
func damage_player(amount: int) -> void:
	hp = max(0, hp - amount)
	EventBus.player_hp_changed.emit(hp, max_hp)
	if hp == 0:
		EventBus.player_died.emit(phase)

func heal_player(amount: int) -> void:
	hp = min(max_hp, hp + amount)
	EventBus.player_hp_changed.emit(hp, max_hp)

## Next raid size multiplier: each hive floor cleared since the last raid shrinks it by 25% (floor 40%).
func raid_strength() -> float:
	return max(0.4, 1.0 - 0.25 * floors_cleared_since_raid)
