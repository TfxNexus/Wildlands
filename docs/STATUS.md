# Project Status (handoff file)

> **Update this file at the end of every work session.** It is the first thing the next person or AI assistant reads after `AGENTS.md`.

- **Last updated:** 2026-12-22
- **Updated by:** M9 (goal and polish) implementation pass
- **Current released version:** `v0.1.0` (GitHub pre-release). Milestones since then are tagged but have no release. Next release: `v0.9.0`.
- **Current milestone:** M9 done in code, **not yet run**. The owner confirmed everything up to M8 works.
- **Godot version in use:** 4.8 stable (standard). Code was tested headless on 4.3.

## Done

- Seeded procedural island, walkable player, repo online (M0)
- Gathering + inventory (M2): chop trees, mine rocks, pick bushes
- Visual overhaul (M2.5): generated pixel art, animated water, foam shores, y-sorted objects, pixel HUD, Press Start 2P font, 480x270 resolution
- Survival (M3): health, hunger, starvation, regen, eating berries (F), bush regrowth, death screen + restart (R)
- Automated smoke test: `tests/smoke_test.gd` (34 checks passed on Godot 4.3 headless before M4; results for the newer checks are not recorded here)
- Docs set, README screenshot, CREDITS, ART_GUIDE
- Day/night + enemies (M5): `DayNight` tint and clock, night slimes, campfire safe zone and light, Space attack, HUD clock. New smoke-test sections.
- Crafting (M4): `data/items.json` + `data/recipes.json`, `Crafting`, craft menu (C), axe/pickaxe (rocks need a pickaxe), placeable campfire (Q). New smoke-test sections.

- Save/load (M6): `GameState`, `SaveSystem`, title screen, pause menu. New smoke-test sections. Confirmed working by the owner.

## In progress

- M9 playtest

## Next up (do this first)

1. Run `tests/smoke_test.gd`, then play a full run to the raft and note how long it takes and what feels unfair.
2. Try Settings from the title and pause menus.
3. Replace `docs/screenshot.png` (and add GIFs to the README if wanted).
4. Export, then release `v0.9.0` (`docs/WORKFLOW.md` sections 6 and 7).

## Known issues / watch-outs

- Art is procedurally generated, not hand-drawn. It reads well but is simpler than hand-made pixel art (see D-011, `docs/ART_GUIDE.md`).
- Trees, rocks and bushes block movement, so reaching rocks means chopping through forest (D-012). Trees, cacti and bushes regrow; mined rocks do not.
- Tools only add yield (no durability, no speed change). Gathering is still one press per tile.
- The craft menu does not pause the game (hunger keeps draining while it is open).
- Campfires can't be picked back up.
- Recipe costs (pickaxe 6 wood, axe 3 wood + 3 stone, campfire 5 wood + 3 stone) are a first guess for M9 balancing.
- Slimes drop nothing and there is no weapon crafting yet (bare-hand attack, 1 damage).
- Night/enemy numbers are first guesses (D-018). If night is too hard or too easy, tune the constants at the top of `enemy.gd`, `enemy_spawner.gd`, `day_night.gd`.
- `world.gd` is about 550 lines (guideline is 300); a split is suggested in ARCHITECTURE section 8.
- Player depends on `get_parent().is_walkable()` (tight coupling, accepted for now).
- A few thousand object Sprite2Ds exist at startup (192×192 map). Fine on desktop, revisit if the map grows (M8).
- Exported exe is unsigned, so Windows SmartScreen warns (documented in README).
- Window: 1440x810 needs a screen taller than ~850 px; on smaller screens Godot scales down or the player can resize.

## Open questions for the owner

- Happy with the generated art direction, or should we look for a free hand-made tileset (e.g. Kenney, CC0) to swap in later?
- Name/branding ("Wildlands") and a license for the repo (MIT?). Not chosen yet.

## Session log (newest first)

| Date | Summary |
|---|---|
| 2026-12-22 | M9 raft ending, settings, balance. Not run in Godot. |
| 2026-12-22 | M8 world depth, quieter audio. Not run in Godot. |
| 2026-12-22 | M7 audio. Not run in Godot. Owner confirmed M6 works. |
| 2026-12-22 | M6 save/load, title screen, pause menu, tests, docs. Not run in Godot. |
| 2026-12-22 | M5 day/night, slimes, campfire safe zone, attack, HUD clock, art, tests, docs. Not run in Godot. |
| 2026-12-22 | M4 crafting: data files, Crafting, CraftMenu, tools, campfire, art, tests, docs. Not run in Godot. |
| 2026-12-21 | Visual overhaul (generated art, HUD, font) + M3 survival. Added tests/smoke_test.gd. Docs updated. |
| 2026-12-20 | M2 gathering + inventory + HUD (text). Docs set created. Repo reviewed. |
