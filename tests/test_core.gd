extends SceneTree
## Plain SceneTree test: `godot --headless -s res://tests/test_core.gd`. Prints "N checks, M failed".
var checks := 0
var failed := 0
func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		failed += 1
		print("FAIL: ", what)
func _initialize() -> void:
	ok(WorldLayout.world_to_cell(WorldLayout.cell_to_world(Vector2i(3, 2))) == Vector2i(3, 2), "cell round trip")
	ok(WorldLayout.is_farm_cell(Vector2i(0, 0)) and not WorldLayout.is_farm_cell(WorldLayout.FARM_SIZE), "farm bounds")
	ok(Defs.CROPS.has("redroot") and Defs.TOWERS.has("needler"), "defs")
	print("%d checks, %d failed" % [checks, failed])
	quit(1 if failed else 0)
