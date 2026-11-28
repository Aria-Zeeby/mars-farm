class_name FarmLogic
## Pure farm rules (no nodes, no signals). OWNED BY Farm. Tested in tests/test_farm.gd.
## Works on one plot Dictionary from GameState.plots:
##   {"tilled": bool, "watered": bool, "crop": String, "growth": int, "ready": bool}
## Tools: 1 till · 2 plant redroot · 3 plant glowmelon · 4 water. A ready crop is harvested with any tool.

const TOOL_TILL := 1
const TOOL_REDROOT := 2
const TOOL_GLOWMELON := 3
const TOOL_WATER := 4
const TOOL_NAMES := {1: "Till", 2: "Plant redroot", 3: "Plant glowmelon", 4: "Water"}

## Crop growth stages for drawing.
const STAGE_NONE := 0
const STAGE_SPROUT := 1
const STAGE_LEAFY := 2
const STAGE_RIPE := 3

static func seed_item(crop_id: String) -> String:
	return "seed_" + crop_id

static func crop_item(crop_id: String) -> String:
	return "crop_" + crop_id

## The crop a planting tool plants, or "" for till/water.
static func crop_for_tool(tool: int) -> String:
	if tool == TOOL_REDROOT:
		return "redroot"
	if tool == TOOL_GLOWMELON:
		return "glowmelon"
	return ""

## What `primary` with `tool` would do on plot p: "harvest" | "till" | "plant" | "water" | "".
## Ignores seed stock (see needs_seed / has_seed checks in the caller).
static func action_for(p: Dictionary, tool: int) -> String:
	if bool(p.get("ready", false)):
		return "harvest"
	var tilled: bool = bool(p.get("tilled", false))
	var crop: String = String(p.get("crop", ""))
	match tool:
		TOOL_TILL:
			return "till" if not tilled else ""
		TOOL_REDROOT, TOOL_GLOWMELON:
			return "plant" if tilled and crop == "" else ""
		TOOL_WATER:
			return "water" if tilled and not bool(p.get("watered", false)) else ""
	return ""

static func till(p: Dictionary) -> bool:
	if bool(p.get("tilled", false)):
		return false
	p["tilled"] = true
	return true

static func plant(p: Dictionary, crop_id: String) -> bool:
	if not Defs.CROPS.has(crop_id) or not bool(p.get("tilled", false)) or String(p.get("crop", "")) != "":
		return false
	p["crop"] = crop_id
	p["growth"] = 0
	p["ready"] = false
	return true

static func water(p: Dictionary) -> bool:
	if not bool(p.get("tilled", false)) or bool(p.get("watered", false)):
		return false
	p["watered"] = true
	return true

## Takes the ripe crop. Returns its id, or "" if nothing was ready. The plot stays tilled.
static func harvest(p: Dictionary) -> String:
	if not bool(p.get("ready", false)):
		return ""
	var crop: String = String(p.get("crop", ""))
	p["crop"] = ""
	p["growth"] = 0
	p["ready"] = false
	p["watered"] = false
	return crop

## New sol: a watered, unripe crop grows one step; watering always dries out. Returns true if p changed.
static func grow(p: Dictionary) -> bool:
	var changed := false
	var crop: String = String(p.get("crop", ""))
	if crop != "" and bool(p.get("watered", false)) and not bool(p.get("ready", false)):
		p["growth"] = int(p.get("growth", 0)) + 1
		var sols: int = int(Defs.CROPS[crop]["sols"])
		if int(p["growth"]) >= sols:
			p["ready"] = true
		changed = true
	if bool(p.get("watered", false)):
		p["watered"] = false
		changed = true
	return changed

static func stage(p: Dictionary) -> int:
	if String(p.get("crop", "")) == "":
		return STAGE_NONE
	if bool(p.get("ready", false)):
		return STAGE_RIPE
	return STAGE_SPROUT if int(p.get("growth", 0)) == 0 else STAGE_LEAFY

## Credits the trader pays for every crop in inv (item_id -> int).
static func crop_sale_value(inv: Dictionary) -> int:
	var total := 0
	for id in Defs.CROPS:
		total += int(inv.get(crop_item(id), 0)) * int(Defs.CROPS[id]["sell"])
	return total

static func resin_sale_value(inv: Dictionary) -> int:
	return int(inv.get("hive_resin", 0)) * int(Defs.ITEMS["hive_resin"]["sell"])

## Which farm cell the player is working: the one under the mouse if it is within reach,
## otherwise the one in front of the player. Returns Vector2i(-1, -1) when there is none.
static func target_cell(player_pos: Vector2, facing: Vector2, mouse_pos: Vector2, use_mouse: bool, reach: float) -> Vector2i:
	if use_mouse:
		var mc := WorldLayout.world_to_cell(mouse_pos)
		if WorldLayout.is_farm_cell(mc) and WorldLayout.cell_to_world(mc).distance_to(player_pos) <= reach:
			return mc
	var f := facing.normalized() if facing != Vector2.ZERO else Vector2.DOWN
	var fc := WorldLayout.world_to_cell(player_pos + f * WorldLayout.TILE * 0.7)
	if WorldLayout.is_farm_cell(fc):
		return fc
	# Standing on the grid edge facing in: the cell underfoot counts too.
	var under := WorldLayout.world_to_cell(player_pos)
	if WorldLayout.is_farm_cell(under):
		return under
	return Vector2i(-1, -1)
