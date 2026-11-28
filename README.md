# Mars Farm (web tech demo)

Original game by Ryan van Zeben. Farm under a dome on Mars, hold it against insect raids at dusk, and fight your way *up* into their hive.

**Play:** https://aria-zeeby.github.io/mars-farm/ (desktop Chrome / Firefox)

- Engine: Godot 4.6.2, GDScript, 2D, Compatibility renderer, single-threaded web export.
- Checks: `tools/check.sh` (headless import, `tests/test_*.gd`, `--smoke`).
- Web build: `tools/export_web.sh` → `build/web/`; publish: `tools/publish_pages.sh`; check hosting: `tools/verify_url.sh`.
- Code: `scripts/core` (autoloads + shared layout/data contracts), `scripts/farm`, `scripts/raid`, `scripts/hive`, `scripts/player`, `scripts/ui`. Decisions: `docs/DECISIONS.md`. Crew: `docs/STUDIO.md`.
