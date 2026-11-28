# Manual playtest checklist (title → farm → raid → hive → back)

Automated version: `tests/test_flow.gd` (run by `./tools/check.sh`). Open https://aria-zeeby.github.io/mars-farm in Chrome/Firefox.

1. [ ] Title loads with no console errors; click **Play** → farm appears, HUD shows credits and sol.
2. [ ] Move with WASD/arrows, dodge with Space; camera follows and stops at the map edges.
3. [ ] Till, plant, water (1-4 tools, J / left click); a crop grows over the next sol (Z skips).
4. [ ] Press Z until sol 3: a "Raid at dusk" toast names the lanes at the start of the sol.
5. [ ] At dusk the sky goes blue, the clock stops, insects come down the forecast lanes.
6. [ ] Insects flash before biting; towers fire; you can fight them; Z does nothing mid-raid.
7. [ ] Raid ends with a "Raid over" toast; clock resumes into night (not stuck at dusk).
8. [ ] Walk to the hive entrance, E → hive (dark violet, cyan glow); the sol clock is paused.
9. [ ] Press E in the hive → back on the farm: towers, crops and credits are still there.
10. [ ] Bonus: enter the hive *during* a raid, come back; the clock must not be stuck on hold.
