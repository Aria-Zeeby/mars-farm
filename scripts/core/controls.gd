extends Node
## Registers every input action in code (keeps project.godot readable).
## Contract (all systems use these names):
##   move_up/down/left/right  WASD + arrows
##   primary    LMB  / J   farm: use current tool on target tile · hive: melee swing
##   secondary  RMB  / K   ranged suit shot (farm + hive)
##   dodge      Space / Shift
##   interact   E           trader, tower pads, hive entrance, stairs, bed
##   tool_1..tool_4  1-4    farm tools: 1 till, 2 plant redroot, 3 plant glowmelon, 4 water
##   pause      Esc

const KEYS := {
	"move_up": [KEY_W, KEY_UP],
	"move_down": [KEY_S, KEY_DOWN],
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"primary": [KEY_J],
	"secondary": [KEY_K],
	"dodge": [KEY_SPACE, KEY_SHIFT],
	"interact": [KEY_E],
	"tool_1": [KEY_1],
	"tool_2": [KEY_2],
	"tool_3": [KEY_3],
	"tool_4": [KEY_4],
	"pause": [KEY_ESCAPE],
	"skip_sol": [KEY_Z],
}
const MOUSE := {"primary": MOUSE_BUTTON_LEFT, "secondary": MOUSE_BUTTON_RIGHT}

func _init() -> void:
	for action in KEYS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		for k in KEYS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
	for action in MOUSE:
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE[action]
		InputMap.action_add_event(action, mb)
