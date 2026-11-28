extends Node2D
## Raid / tower defense layer on the farm map. OWNED BY Defense.
## Contract: listens to SolClock.dusk_started; on a raid sol runs the raid, then SolClock.release_hold().
func _ready() -> void:
	SolClock.dusk_started.connect(_on_dusk)
func _on_dusk(sol: int) -> void:
	if SolClock.is_raid_sol(sol):
		GameState.raid_count += 1
		EventBus.raid_started.emit(GameState.raid_count)
		SolClock.release_hold()
		EventBus.raid_ended.emit({"raid_number": GameState.raid_count, "killed": 0, "leaked": 0, "crops_lost": 0})
