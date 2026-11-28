extends SceneTree
## `godot --headless -s res://tests/test_ui.gd`. Pure UI helpers: raid countdown text, synth buffers, daylight tint.
var checks := 0
var failed := 0
func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		failed += 1
		print("FAIL: ", what)
func _initialize() -> void:
	ok(UiUtil.raid_text(1, 3, false, false, 0.3) == "Raid in 2 sols", "raid in 2 sols")
	ok(UiUtil.raid_text(2, 3, false, false, 0.3) == "Raid in 1 sol", "singular sol")
	ok(UiUtil.raid_text(3, 3, true, false, 0.3) == "RAID AT DUSK", "raid today")
	ok(UiUtil.raid_text(3, 3, true, true, 0.72) == "RAID: HOLD THE DOME", "raid in progress")
	ok(UiUtil.raid_text(3, 6, true, false, 0.9) == "Raid in 3 sols", "after raid night")
	ok(UiUtil.lane_names([0, 1]) == "North-west, South-east", "lane names")
	ok(SfxSynth.tone("sine", 440.0, 440.0, 0.1, 0.5).size() == SfxSynth.samples_for(0.1) * 2, "tone length")
	ok(SfxSynth.tone("noise", 400.0, 100.0, 0.05, 0.5).size() == SfxSynth.samples_for(0.05) * 2, "noise length")
	var names := ["till","plant","water","harvest","sell","buy","build","shoot","swing","hit","insect_die",
		"player_hurt","dodge","raid_warn","raid_start","raid_end","stairs","pickup","denied","click"]
	for n in names:
		ok(SfxSynth.build(n).size() > 0, "sfx " + n)
	ok(SfxSynth.build("nope").size() == 0, "unknown sfx silent")
	var lo := 1.0
	for i in 101:
		var c := UiUtil.daylight_color(i / 100.0, false)
		lo = minf(lo, c.v)
	ok(lo >= 0.34, "daylight never too dark (%.2f)" % lo)
	ok(UiUtil.daylight_color(0.72, true) == UiUtil.DUSK_BLUE, "raid hold = dusk blue")
	print("%d checks, %d failed" % [checks, failed])
	quit(1 if failed else 0)
