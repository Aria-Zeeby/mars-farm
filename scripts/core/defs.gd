class_name Defs
## Static game data for the demo (kept as consts for speed; becomes .tres later).

const CROPS := {
	"redroot": {"name": "Redroot", "seed_cost": 5, "sell": 14, "sols": 1, "color": Color(0.85, 0.25, 0.22)},
	"glowmelon": {"name": "Glowmelon", "seed_cost": 12, "sell": 40, "sols": 2, "color": Color(0.45, 0.95, 0.7)},
}
const TOWERS := {
	"needler": {"name": "Needler", "cost": 40, "range": 230.0, "damage": 6, "fire_rate": 3.0, "desc": "fast single-target"},
	"mortar": {"name": "Spore Mortar", "cost": 70, "range": 300.0, "damage": 14, "fire_rate": 0.7, "splash": 70.0, "slow": 0.5, "desc": "splash + slow"},
}
const INSECTS := {
	"skitter": {"name": "Skitter", "hp": 18, "speed": 95.0, "damage": 6, "color": Color(0.95, 0.75, 0.2)},
	"carapace": {"name": "Carapace Beetle", "hp": 70, "speed": 50.0, "damage": 14, "color": Color(0.55, 0.3, 0.75)},
	"spitter": {"name": "Spitter", "hp": 30, "speed": 70.0, "damage": 8, "color": Color(0.3, 0.9, 0.95)},  # hive-only, ranged
}
const ITEMS := {
	"hive_resin": {"name": "Hive Resin", "sell": 20},
}
const START_CREDITS := 60
const START_SEEDS := {"seed_redroot": 6, "seed_glowmelon": 2}
const PLAYER_MAX_HP := 100
const HIVE_FLOORS := 3
