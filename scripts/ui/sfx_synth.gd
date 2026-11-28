class_name SfxSynth
## Pure PCM synthesis for Sfx (16-bit mono). Recipes: name -> list of segments
## [wave, freq_start, freq_end, seconds, volume]. wave: "sine" | "square" | "tri" | "noise".

const RATE := 22050

const RECIPES := {
	"click": [["square", 900.0, 900.0, 0.03, 0.35]],
	"till": [["noise", 300.0, 120.0, 0.09, 0.55], ["sine", 140.0, 90.0, 0.06, 0.5]],
	"plant": [["sine", 420.0, 620.0, 0.07, 0.5], ["sine", 620.0, 700.0, 0.05, 0.35]],
	"water": [["noise", 2200.0, 900.0, 0.16, 0.35], ["sine", 700.0, 1100.0, 0.06, 0.25]],
	"harvest": [["tri", 520.0, 520.0, 0.06, 0.55], ["tri", 780.0, 780.0, 0.09, 0.55]],
	"sell": [["square", 988.0, 988.0, 0.05, 0.3], ["square", 1319.0, 1319.0, 0.12, 0.3]],
	"buy": [["tri", 660.0, 660.0, 0.05, 0.5], ["tri", 880.0, 880.0, 0.08, 0.5]],
	"build": [["square", 160.0, 160.0, 0.05, 0.4], ["noise", 800.0, 300.0, 0.06, 0.4], ["square", 320.0, 480.0, 0.1, 0.35]],
	"shoot": [["square", 1400.0, 500.0, 0.08, 0.3]],
	"swing": [["noise", 1800.0, 400.0, 0.11, 0.35]],
	"hit": [["noise", 700.0, 200.0, 0.05, 0.6], ["sine", 200.0, 90.0, 0.05, 0.5]],
	"insect_die": [["square", 600.0, 150.0, 0.12, 0.3], ["noise", 500.0, 100.0, 0.06, 0.35]],
	"player_hurt": [["square", 260.0, 110.0, 0.16, 0.45]],
	"dodge": [["noise", 600.0, 2400.0, 0.12, 0.3]],
	"raid_warn": [["square", 440.0, 440.0, 0.14, 0.3], ["sine", 0.0, 0.0, 0.06, 0.0], ["square", 440.0, 440.0, 0.14, 0.3]],
	"raid_start": [["square", 220.0, 330.0, 0.25, 0.35], ["square", 330.0, 220.0, 0.3, 0.35]],
	"raid_end": [["tri", 523.0, 523.0, 0.1, 0.5], ["tri", 659.0, 659.0, 0.1, 0.5], ["tri", 784.0, 784.0, 0.22, 0.5]],
	"stairs": [["sine", 300.0, 900.0, 0.3, 0.45]],
	"pickup": [["sine", 880.0, 1320.0, 0.08, 0.45]],
	"denied": [["square", 180.0, 140.0, 0.14, 0.35]],
}

static func samples_for(seconds: float) -> int:
	return int(round(seconds * RATE))

## PCM16 bytes for one segment. Length is always samples_for(seconds) * 2 bytes.
static func tone(wave: String, f0: float, f1: float, seconds: float, volume: float, seed: int = 1) -> PackedByteArray:
	var n := samples_for(seconds)
	var out := PackedByteArray()
	out.resize(n * 2)
	var phase := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var held := 0.0
	var hold_left := 0
	var attack: int = maxi(1, int(0.004 * RATE))
	for i in n:
		var k := float(i) / float(maxi(1, n - 1))
		var f := lerpf(f0, f1, k)
		phase += f / RATE
		var s := 0.0
		match wave:
			"sine":
				s = sin(TAU * phase)
			"square":
				s = 1.0 if fmod(phase, 1.0) < 0.5 else -1.0
			"tri":
				s = 4.0 * absf(fmod(phase, 1.0) - 0.5) - 1.0
			"noise":
				# sample-and-hold noise: f sets how often a new random value is drawn (rough "colour")
				if hold_left <= 0:
					held = rng.randf_range(-1.0, 1.0)
					hold_left = maxi(1, int(RATE / maxf(f, 1.0)))
				hold_left -= 1
				s = held
		var env := minf(1.0, float(i) / attack) * pow(1.0 - k, 1.6)
		var v := int(clampf(s * env * volume, -1.0, 1.0) * 32000.0)
		out.encode_s16(i * 2, v)
	return out

static func build(name: String) -> PackedByteArray:
	var out := PackedByteArray()
	if not RECIPES.has(name):
		return out
	var segs: Array = RECIPES[name]
	var idx := 0
	for seg in segs:
		var s: Array = seg
		out.append_array(tone(str(s[0]), float(s[1]), float(s[2]), float(s[3]), float(s[4]), idx + name.length()))
		idx += 1
	return out
