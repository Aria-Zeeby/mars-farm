class_name WorldLayout
## Shared farm-map coordinates (pixels). Farm, Defense and UI all read this so their pieces line up.
## Origin is the top-left of the farm map. Y grows down. Nothing else may hard-code these.

const TILE := 64
const WORLD_RECT := Rect2(0, 0, 1920, 1280)

# Dome
const DOME_CENTER := Vector2(960, 672)
const DOME_RADIUS := 440.0

# Farm grid: cells are Vector2i in grid space (0,0)..(FARM_SIZE-1); cell_to_world gives the cell centre.
const FARM_ORIGIN := Vector2(704, 512)      # top-left pixel of cell (0,0)
const FARM_SIZE := Vector2i(8, 5)

# Points of interest
const PLAYER_SPAWN := Vector2(960, 930)
const TRADER_POS := Vector2(470, 760)
const BED_POS := Vector2(1330, 610)          # sleep = skip to next sol
const HIVE_ENTRANCE_POS := Vector2(1780, 260)
const INTERACT_RADIUS := 90.0

# Raid lanes: insects spawn at the first point and walk to the last (the edge of the crop grid).
const LANES := [
	[Vector2(160, -40), Vector2(260, 240), Vector2(640, 300), Vector2(820, 470)],
	[Vector2(1560, 1320), Vector2(1520, 1060), Vector2(1180, 1010), Vector2(1080, 860)],
]
const LANE_NAMES := ["North-west", "South-east"]

# Tower pads (index = pad id). Kept clear of the lanes, the trader and the hive entrance.
const TOWER_PADS := [Vector2(430, 390), Vector2(780, 230), Vector2(1380, 1170), Vector2(1310, 900)]

static func cell_to_world(cell: Vector2i) -> Vector2:
	return FARM_ORIGIN + Vector2(cell) * TILE + Vector2(TILE, TILE) * 0.5

static func world_to_cell(p: Vector2) -> Vector2i:
	var c := ((p - FARM_ORIGIN) / TILE).floor()
	return Vector2i(int(c.x), int(c.y))

static func is_farm_cell(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < FARM_SIZE.x and cell.y < FARM_SIZE.y

static func farm_rect() -> Rect2:
	return Rect2(FARM_ORIGIN, Vector2(FARM_SIZE) * TILE)
