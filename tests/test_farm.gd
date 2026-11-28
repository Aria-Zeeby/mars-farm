extends SceneTree
## Farm rules: `godot --headless -s res://tests/test_farm.gd`. Prints "N checks, M failed".
var checks := 0
var failed := 0
func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		failed += 1
		print("FAIL: ", what)

func fresh() -> Dictionary:
	return {"tilled": false, "watered": false, "crop": "", "growth": 0, "ready": false}

func _initialize() -> void:
	var p := fresh()
	ok(FarmLogic.action_for(p, FarmLogic.TOOL_TILL) == "till", "untilled can be tilled")
	ok(FarmLogic.action_for(p, FarmLogic.TOOL_REDROOT) == "", "can't plant untilled")
	ok(FarmLogic.action_for(p, FarmLogic.TOOL_WATER) == "", "can't water untilled")
	ok(FarmLogic.till(p) and p["tilled"], "till")
	ok(not FarmLogic.till(p), "till twice is a no-op")
	ok(FarmLogic.action_for(p, FarmLogic.TOOL_GLOWMELON) == "plant", "tilled empty can be planted")
	ok(FarmLogic.plant(p, "redroot") and p["crop"] == "redroot", "plant redroot")
	ok(not FarmLogic.plant(p, "glowmelon"), "can't plant over a crop")
	ok(FarmLogic.stage(p) == FarmLogic.STAGE_SPROUT, "sprout stage")

	# Unwatered crops don't grow.
	FarmLogic.grow(p)
	ok(int(p["growth"]) == 0 and not p["ready"], "unwatered does not grow")
	ok(FarmLogic.water(p) and p["watered"], "water")
	ok(not FarmLogic.water(p), "water twice is a no-op")
	ok(FarmLogic.grow(p) and p["ready"] and not p["watered"], "redroot ripe after 1 watered sol, water dries")
	ok(FarmLogic.stage(p) == FarmLogic.STAGE_RIPE, "ripe stage")
	ok(FarmLogic.action_for(p, FarmLogic.TOOL_TILL) == "harvest", "any tool harvests a ripe crop")
	ok(FarmLogic.harvest(p) == "redroot", "harvest returns the crop")
	ok(p["tilled"] and p["crop"] == "" and not p["ready"], "plot stays tilled after harvest")
	ok(FarmLogic.harvest(p) == "", "nothing to harvest twice")

	# Glowmelon takes 2 watered sols and shows a leafy stage in between.
	var g := fresh()
	FarmLogic.till(g)
	FarmLogic.plant(g, "glowmelon")
	FarmLogic.water(g)
	FarmLogic.grow(g)
	ok(not g["ready"] and FarmLogic.stage(g) == FarmLogic.STAGE_LEAFY, "glowmelon leafy after 1 sol")
	FarmLogic.grow(g)
	ok(not g["ready"], "skipped watering holds growth")
	FarmLogic.water(g)
	FarmLogic.grow(g)
	ok(g["ready"], "glowmelon ripe after 2 watered sols")

	# Economy
	var inv := {"crop_redroot": 2, "crop_glowmelon": 1, "hive_resin": 3}
	ok(FarmLogic.crop_sale_value(inv) == 2 * 14 + 40, "crop sale value")
	ok(FarmLogic.resin_sale_value(inv) == 60, "resin sale value")
	ok(FarmLogic.seed_item("redroot") == "seed_redroot" and FarmLogic.crop_for_tool(3) == "glowmelon", "item names")

	# Targeting
	var c := Vector2i(2, 1)
	var center := WorldLayout.cell_to_world(c)
	var near := center + Vector2(0, WorldLayout.TILE)
	ok(FarmLogic.target_cell(near, Vector2.DOWN, center, true, 160.0) == c, "mouse target in reach")
	ok(FarmLogic.target_cell(Vector2(100, 100), Vector2.DOWN, center, true, 160.0) == Vector2i(-1, -1), "mouse target out of reach")
	ok(FarmLogic.target_cell(center + Vector2(0, -40), Vector2.DOWN, Vector2.ZERO, false, 160.0) == c, "facing target")
	print("%d checks, %d failed" % [checks, failed])
	quit(1 if failed else 0)
