# Decisions (web tech demo)

Lead decisions for the M1 grey-box web demo. Reversible unless noted.

- 2026-11-28 · **Repo lives at `Aria-Zeeby/mars-farm`**, not `vanZeben/mars-farm`: the Aria-Zeeby token cannot create repos in Ryan's account. Ryan can transfer it any time (Settings → Transfer).
- 2026-11-28 · **Public repo + GitHub Pages** (gh-pages branch): the single-threaded web export needs no COOP/COEP headers, and Pages serves `.wasm` as `application/wasm`.
- 2026-11-28 · **Web build on the bb host, not CI**: no ARC runner label exists for this repo yet. `tools/publish_pages.sh` exports and force-pushes gh-pages.
- 2026-11-28 · Export templates: only `web_nothreads_{release,debug}.zip` pulled from the official 4.6.2 tpz with HTTP range reads (~20 MB, not the 1.2 GB archive).
- 2026-11-28 · **Code-built scenes**: `.tscn` files are one-node shells and children are built in `_ready()`. Faster for agents, fewer merge conflicts.
- 2026-11-28 · Input actions are registered in code (`scripts/core/controls.gd`), not in project.godot.
- 2026-11-28 · **Sol = 70 s**, raid every 3 sols at dusk (sols 3, 6, 9…). The clock holds at dusk until the raid ends, and **pauses in the hive** (simple and readable for a demo).
- 2026-11-28 · Hive → raid link: each floor cleared since the last raid cuts the next raid's size by 25% (min 40%).
- 2026-11-28 · Death never ends the run.
- 2026-11-28 · Placeholder art = Godot draw calls + soft PointLight2D, "Terracotta Diorama" palette (terracotta ground, blue Mars dusk, violet/cyan hive). No pixel art, nothing copied.
- 2026-11-28 · Role threads can't be bb children of the lead (one nesting level); they're owner-linked instead. See docs/STUDIO.md.

## Hive + player (hive builder, 2026-11-28)
- Player: accel/friction movement (260 px/s), dodge 0.22 s dash at 640 px/s with afterimages, 0.6 s cooldown. Melee (`primary`) only in the hive; plasma bolt (`secondary`) on farm and hive. Holding a button auto-repeats at its cooldown.
- `is_dodging()` returns true for dash i-frames AND the 0.5 s post-hurt i-frames, so enemy code needs one check before `GameState.damage_player()`.
- Bolts live in a packed-array manager (`scripts/player/projectiles.gd`) added to the player's parent; they stop on physics layer 1 (walls) and on the first `damageable_swarm` hit.
- Hive chamber = one organic blob (wobbled ellipse, 1600x1100 space) + pillars from 4 hand-made room pieces (ring, twin rows, scatter, pocket), seeded by `floor*7919 + raid_count*104729`. Spawn/hatch at the bottom, stairs at the top: you climb UP.
- Enemies are dictionaries in one Swarm node (≤ 20). Every bite: squash crouch + eye flare + closing red ring, then a 0.14 s lunge. Floor 1 bites wind up 25% slower and hit for 0.7x; floor 3 hits for 1.2x with a bigger aggro radius. Spitters keep 250-380 px, swell and glow 0.85 s, then lob a slow glob (190 px/s); hitting a spitter during its wind-up cancels it.
- Eyes, globs, resin, stairs and prompts are drawn on a follow-viewport CanvasLayer so the hive CanvasModulate (0.74, 0.68, 0.86) dims the world but never the telegraphs.
- Drops: skitter 30%, carapace 80%, spitter 50%, seeded per kill. Climbing auto-collects leftover resin. Breach loses floor(half) of resin picked this trip, heals to 50%, goes home.
- Hive kills add to `stats.insects_killed` (same counter Defense uses) and to `stats.hive_kills`; `stats.hive_breaches` counts deaths in the hive.
