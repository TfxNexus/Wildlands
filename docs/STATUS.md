# Project Status (handoff file)

> **Update this file at the end of every work session.** It is the first thing the next person or AI assistant reads after `AGENTS.md`.

- **Last updated:** 2026-12-22
- **Updated by:** M6 (save/load) implementation pass
- **Current released version:** none yet (target: `v0.1.0`, or `v0.3.0` if you skip straight to this build)
- **Current milestone:** M6 done in code. **M4, M5 and M6 are all untested in Godot** (no Godot binary was available; scripts were only syntax-checked). M3 playtest and M1 release steps still open.
- **Godot version in use:** 4.8 stable (standard). Code was tested headless on 4.3.

## Done

- Seeded procedural island, walkable player, repo online (M0)
- Gathering + inventory (M2): chop trees, mine rocks, pick bushes
- Visual overhaul (M2.5): generated pixel art, animated water, foam shores, y-sorted objects, pixel HUD, Press Start 2P font, 480x270 resolution
- Survival (M3): health, hunger, starvation, regen, eating berries (F), bush regrowth, death screen + restart (R)
- Automated smoke test: `tests/smoke_test.gd` (34 checks passed on Godot 4.3 headless before M4; the M4, M5 and M6 additions have not been run)
- Docs set, README screenshot, CREDITS, ART_GUIDE
- Day/night + enemies (M5): `DayNight` tint and clock, night slimes, campfire safe zone and light, Space attack, HUD clock. New smoke-test sections.
- Crafting (M4): `data/items.json` + `data/recipes.json`, `Crafting`, craft menu (C), axe/pickaxe (rocks need a pickaxe), placeable campfire (Q). New smoke-test sections.

- Save/load (M6): `GameState`, `SaveSystem`, title screen, pause menu. New smoke-test sections, not yet run.

## In progress

- **Owner playtest of M2.5 + M3 + M4 + M5 in Godot 4.8** (new PNGs import on first open; Godot will also create `.uid` files for `crafting.gd`, `craft_menu.gd`, `day_night.gd`, `enemy.gd`, `enemy_spawner.gd`: commit them)
- M1 release steps (export exe, tag, GitHub Release)

## Next up (do this first)

1. Open the project in Godot, let it import, press F5, and play (see checklist in `docs/WORKFLOW.md`). Report anything odd.
2. Run the tests: `godot --headless --path . -s tests/smoke_test.gd` should print `RESULT: PASS`.
3. Commit the new files **including the generated `.import` files** and push.
4. Export `Wildlands.exe` (Windows preset, Embed PCK), test it, tag a release (`v0.3.0` suggested), attach `Wildlands-windows.zip`.
5. Playtest M4: chop 6 wood, press **C**, craft a pickaxe, mine rocks, craft an axe and a campfire, place the campfire with **Q**. Report anything odd.
6. Playtest M5: wait for night (about 3 minutes in, or temporarily set `START_TIME` in `day_night.gd` to `0.7`), check the screen darkens and slimes appear, fight with **Space**, place a campfire and stand next to it: slimes should stop at its edge and not hurt you. At dawn they fade out.
7. Playtest M6: gather, place a campfire, **Esc** > Save, close the game, reopen, **Continue**. Everything should be as you left it.
8. Then M7 (audio), only when the owner says so.

## Known issues / watch-outs

- Art is procedurally generated, not hand-drawn. It reads well but is simpler than hand-made pixel art (see D-011, `docs/ART_GUIDE.md`).
- Trees, rocks and bushes block movement, so reaching rocks means chopping through forest (D-012). Harvested tiles don't regrow, except bushes.
- Tools only add yield (no durability, no speed change). Gathering is still one press per tile.
- The craft menu does not pause the game (hunger keeps draining while it is open).
- Campfires can't be picked back up and have no effect yet (safe zone arrives in M5). The flame is a static frame.
- Recipe costs (pickaxe 6 wood, axe 3 wood + 3 stone, campfire 5 wood + 3 stone) are a first guess for M9 balancing.
- Slimes drop nothing and there is no weapon crafting yet (bare-hand attack, 1 damage).
- Night/enemy numbers are first guesses (D-018). If night is too hard or too easy, tune the constants at the top of `enemy.gd`, `enemy_spawner.gd`, `day_night.gd`.
- The M4 and M5 code and tests were **not run** (see above). Run `tests/smoke_test.gd` first and fix any failure before anything else.
- `world.gd` is about 480 lines (guideline is 300); a split is suggested in ARCHITECTURE section 8.
- The HUD clock/ocean tint were built without seeing them run; check the sea and map edges look right at night.
- Player depends on `get_parent().is_walkable()` (tight coupling, accepted for now).
- ~1,400 object Sprite2Ds exist at startup. Fine on desktop, revisit if the map grows (M8).
- Exported exe is unsigned, so Windows SmartScreen warns (documented in README).
- Window: 1440x810 needs a screen taller than ~850 px; on smaller screens Godot scales down or the player can resize.

## Open questions for the owner

- Happy with the generated art direction, or should we look for a free hand-made tileset (e.g. Kenney, CC0) to swap in later?
- Confirm the win condition (D-007: build a raft).
- Name/branding ("Wildlands") and a license for the repo (MIT?). Not chosen yet.

## Session log (newest first)

| Date | Summary |
|---|---|
| 2026-12-22 | M6 save/load, title screen, pause menu, tests, docs. Not run in Godot. |
| 2026-12-22 | M5 day/night, slimes, campfire safe zone, attack, HUD clock, art, tests, docs. Not run in Godot. |
| 2026-12-22 | M4 crafting: data files, Crafting, CraftMenu, tools, campfire, art, tests, docs. Not run in Godot. |
| 2026-12-21 | Visual overhaul (generated art, HUD, font) + M3 survival. Added tests/smoke_test.gd. Docs updated. |
| 2026-12-20 | M2 gathering + inventory + HUD (text). Docs set created. Repo reviewed. |
