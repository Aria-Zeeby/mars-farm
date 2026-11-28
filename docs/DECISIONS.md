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
