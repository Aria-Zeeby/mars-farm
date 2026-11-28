# Mars Farm studio crew

Lead: **thr_b589dbn4d2** (Mars Farm · Web tech demo, delivery lead). Assigns work, gates merges, reports to Aria (thr_hk59s5t6rb). Roles talk to the lead, never to Ryan.

Each role has one input, one output and one done condition. Later work for a role goes to the same thread (`bb thread tell`), not a new one.

**Thread linking:** `bb thread spawn --parent-self` fails from the lead ("Parent thread is invalid", one nesting level). Role threads are spawned with `--lifecycle-owner-thread thr_b589dbn4d2` and report with `bb thread tell thr_b589dbn4d2`.

| Role | Thread | Model | Input | Output | Done when |
|---|---|---|---|---|---|
| Engineering · Farm | thr_dwf26kycj6 | Sonnet 5.5 high | builder-common.md + farm brief, `scripts/core` contracts | PR: `scripts/farm`, `scenes/farm`, `tests/test_farm.gd` | check.sh green; lead merged (PR #4 ✅) |
| Engineering · Defense | thr_6aasv563nv | Sonnet 5.5 high | builder-common.md + defense brief | PR: `scripts/raid`, `scenes/raid`, `tests/test_raid.gd` | check.sh green; lead merged (PR #3 ✅) |
| Engineering · Hive + player | thr_w3syh7hywc | Sonnet 5.5 high | builder-common.md + hive brief | PR: `scripts/hive`, `scripts/player`, scenes, `tests/test_hive.gd` | check.sh green; lead merged |
| UI / feel | thr_mnwkij4u9j | Sonnet 5.5 high | builder-common.md + UI brief | PR: `scripts/ui`, `scenes/ui` (title, HUD, Sfx, Fx, daylight) | check.sh green; lead merged |
| QA | thr_iq7pv7a66e | Haiku 5.5 low | main branch | PR: `tests/test_flow.gd`, `docs/QA.md`; bug list to lead | check.sh + web export + hosted URL checks pass |
| Design | not staffed yet | Sonnet 5.5 high | vault `research/Design.md`, Ryan's M1 playtest notes | design doc v1 + data tables (`Defs` → `.tres`) | lead accepts; numbers land in data |
| Art | not staffed yet | Sonnet 5.5 high | vault `research/Art.md` | 2D art bible v0 + 6-asset sprite pilot | Ryan approves the look |
| Audio | not staffed yet | Sonnet 5.5 high | vault `research/Audio.md` | SFX set + 3-state music stems | in-game, Ryan's ear test |

Design, Art and Audio get staffed when M0 starts (after Ryan plays the demo). Briefs live in bb thread storage `mars-farm/*.md`.
