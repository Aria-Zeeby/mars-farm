
## Hive + player (hive builder, 2026-11-28)
- Player: accel/friction movement (260 px/s), dodge 0.22 s dash at 640 px/s with afterimages, 0.6 s cooldown. Melee (`primary`) only in the hive; plasma bolt (`secondary`) on farm and hive. Holding a button auto-repeats at its cooldown.
- `is_dodging()` returns true for dash i-frames AND the 0.5 s post-hurt i-frames, so enemy code needs one check before `GameState.damage_player()`.
- Bolts live in a packed-array manager (`scripts/player/projectiles.gd`) added to the player's parent; they stop on physics layer 1 (walls) and on the first `damageable_swarm` hit.
- Hive chamber = one organic blob (wobbled ellipse, 1600x1100 space) + pillars from 4 hand-made room pieces (ring, twin rows, scatter, pocket), seeded by `floor*7919 + raid_count*104729`. Spawn/hatch at the bottom, stairs at the top: you climb UP.
- Enemies are dictionaries in one Swarm node (≤ 20). Every bite: squash crouch + eye flare + closing red ring, then a 0.14 s lunge. Floor 1 bites wind up 25% slower and hit for 0.7x; floor 3 hits for 1.2x with a bigger aggro radius. Spitters keep 250-380 px, swell and glow 0.85 s, then lob a slow glob (190 px/s); hitting a spitter during its wind-up cancels it.
- Eyes, globs, resin, stairs and prompts are drawn on a follow-viewport CanvasLayer so the hive CanvasModulate (0.74, 0.68, 0.86) dims the world but never the telegraphs.
- Drops: skitter 30%, carapace 80%, spitter 50%, seeded per kill. Climbing auto-collects leftover resin. Breach loses floor(half) of resin picked this trip, heals to 50%, goes home.
- Hive kills add to `stats.insects_killed` (same counter Defense uses) and to `stats.hive_kills`; `stats.hive_breaches` counts deaths in the hive.
