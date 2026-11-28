extends Node
## Global signal bus. Systems talk through these; nobody holds node paths into another system.

# Flow
signal scene_change_requested(scene_name: String)   # "title" | "farm" | "hive"
signal toast(text: String)                           # short on-screen message (HUD shows it)

# Economy
signal credits_changed(value: int)
signal inventory_changed()

# Farm
signal plot_changed(cell: Vector2i)                  # any change to GameState.plots[cell]
signal crop_harvested(crop_id: String, cell: Vector2i)
signal crop_eaten(cell: Vector2i)                    # a raid insect destroyed this crop

# Clock (SolClock also emits its own signals; these mirror the big beats for convenience)
signal sol_started(sol: int)
signal dusk_started(sol: int)

# Raid
signal raid_forecast(sol: int, lanes: Array, strength: float)  # telegraph, sent at the start of a raid sol
signal raid_started(raid_number: int)
signal raid_ended(result: Dictionary)                # {raid_number, killed, leaked, crops_lost}
signal tower_built(pad_index: int, tower_type: String)
signal insect_killed(kind: String, pos: Vector2)

# Player / hive
signal player_hp_changed(hp: int, max_hp: int)
signal player_died(where: String)                    # "farm" | "hive"
signal hive_floor_entered(floor_num: int)
signal hive_floor_cleared(floor_num: int)
signal loot_picked(item_id: String, amount: int)
