extends Node
## Synthesized blips. OWNED BY UI/feel. Contract: Sfx.play(name) never errors on unknown names.
## Names in use: "till","plant","water","harvest","sell","buy","build","shoot","swing","hit","insect_die",
## "player_hurt","dodge","raid_warn","raid_start","raid_end","stairs","pickup","denied","click"
## PCM buffers are built in code (SfxSynth), cached per name, played through a small player pool.

const POOL_SIZE := 8
const VOLUME_DB := -10.0

var _cache: Dictionary = {}   # name -> AudioStreamWAV
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _enabled := true
var _last_play: Dictionary = {}   # name -> msec, to avoid stacking identical blips in one frame

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_enabled = DisplayServer.get_name() != "headless"
	if not _enabled:
		return
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.volume_db = VOLUME_DB
		add_child(p)
		_pool.append(p)

func play(sound: String) -> void:
	if not _enabled or not SfxSynth.RECIPES.has(sound):
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_play.get(sound, -1000)) < 30:
		return
	_last_play[sound] = now
	var stream := _stream(sound)
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = stream
	p.pitch_scale = randf_range(0.96, 1.04)
	p.play()

func _stream(sound: String) -> AudioStreamWAV:
	if _cache.has(sound):
		return _cache[sound]
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = SfxSynth.RATE
	w.stereo = false
	w.data = SfxSynth.build(sound)
	_cache[sound] = w
	return w
