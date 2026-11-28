extends Node
## Sol (day) clock. One sol = SOL_SECONDS of real time while running.
## t in [0,1): 0.00 dawn · 0.08 day · 0.72 dusk · 0.85 night → next sol.
## Raid sols: every RAID_EVERY sols (3, 6, 9 ...). On a raid sol the clock HOLDS at dusk
## until Defense calls release_hold() (raid finished).
## The clock only runs while GameState.phase == "farm" (it pauses in the hive and on the title).

signal sol_started(sol: int)
signal phase_changed(phase: String)   # "dawn" | "day" | "dusk" | "night"
signal dusk_started(sol: int)

const SOL_SECONDS := 70.0
const RAID_EVERY := 3
const DUSK_T := 0.72
const NIGHT_T := 0.85
const DAY_T := 0.08

var sol: int = 1
var t: float = 0.1
var phase: String = "day"
var hold: bool = false        # set by Defense during a raid
var speed: float = 1.0

func reset() -> void:
	sol = 1
	t = 0.1
	phase = "day"
	hold = false

func is_raid_sol(s: int = -1) -> bool:
	if s < 0:
		s = sol
	return s % RAID_EVERY == 0

func next_raid_sol() -> int:
	var s := sol
	if t >= DUSK_T and is_raid_sol(s) and not hold:
		s += 1
	while not is_raid_sol(s):
		s += 1
	return s

func running() -> bool:
	return GameState.phase == "farm" and not hold

func _process(delta: float) -> void:
	if not running():
		return
	var prev := t
	t += delta * speed / SOL_SECONDS
	if prev < DAY_T and t >= DAY_T:
		_set_phase("day")
	if prev < DUSK_T and t >= DUSK_T:
		_set_phase("dusk")
		var raid := is_raid_sol()
		if raid:
			hold = true   # Defense starts the raid on dusk_started and calls release_hold() at the end
			t = DUSK_T
		dusk_started.emit(sol)
		EventBus.dusk_started.emit(sol)
		if raid:
			return
	if prev < NIGHT_T and t >= NIGHT_T:
		_set_phase("night")
	if t >= 1.0:
		advance_sol()

## Skip straight to the next morning (bed / skip_sol). Not allowed during a raid.
func advance_sol() -> void:
	if hold:
		return
	sol += 1
	t = 0.0
	_set_phase("dawn")
	sol_started.emit(sol)
	EventBus.sol_started.emit(sol)

func release_hold() -> void:
	hold = false
	t = NIGHT_T
	_set_phase("night")

## 0 = full day light, 1 = darkest night. Handy for lighting.
func darkness() -> float:
	if t < DAY_T:
		return 1.0 - t / DAY_T
	if t < DUSK_T:
		return 0.0
	if t < NIGHT_T:
		return (t - DUSK_T) / (NIGHT_T - DUSK_T) * 0.6
	return 0.6 + (t - NIGHT_T) / (1.0 - NIGHT_T) * 0.4

func _set_phase(p: String) -> void:
	if p != phase:
		phase = p
		phase_changed.emit(p)

