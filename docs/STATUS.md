# Project Status (handoff file)

> **Update this file at the end of every work session.**

- **Last updated:** 2026-12-24
- **Current released version:** `v0.9.0`, with a zip attached (owner confirmed)
- **Current milestone:** M13 (Survival stats): build tasks done, waiting for the owner's playtest. Project version is `0.13.0`. M11 and M12 playtests are also still open.
- **Godot version in use:** 4.8 stable

## Done
M0 to M9: island generation, gathering, pixel art, survival, crafting, day/night and slimes, save/load, audio, biomes (snow, desert), rabbits, fishing, raft ending, settings. Screenshot replaced.

**Checked 2026-12-24 (Linux, Godot 4.8):** smoke test passes (178 checks). Rebuilding the pack art from `assets.zip` gives identical pixels. Screenshot pass over every landmark and creature showed no missing sprites. Added a raft and a fishing bobber texture, and chests now show through tree canopies. Not checked: playing by hand, and the Windows export.

**M13 checked 2026-12-24 (Linux, Godot 4.8):** smoke test passes (228 checks). HUD, crafting tabs, stats screen and lean-to checked in screenshots. Not checked: playing by hand, balance over a real run, and the Windows export.

## Next up (do this first)
1. Owner playtest (F5, **New Game**). M13 checklist:
   - Shift + move sprints; the yellow bar drains and refills.
   - E at a pond drinks; E at the sea does not. Craft a waterskin (1 hide), E at a pond, then T.
   - Stay out at night in the north (snow): you get cold. A campfire, lean-to or coat helps.
   - Desert by day: thirst drains faster. The sun wrap helps, the fur coat makes it worse.
   - Cook on the COOK tab next to a campfire. Eat raw meat until it makes you ill; salve or tea cures it.
   - Tab shows the stats screen. Save, quit, Continue: thirst, clothes and totals are kept.
2. Tune `data/balance.json` from the playtest.
3. Decide how to handle the CraftPix art in the public repo (D-025). Then commit and tag `v0.12.0` and `v0.13.0`.
4. Test export (the new `data/balance.json` is covered by the `data/*.json` filter).

## Known issues / watch-outs
- `world.gd` is about 300 lines: put new features in their own scripts.
- The whole map is still generated and kept in memory; only drawing is chunked.
- Saves written now (version 4) can't be opened by older builds.
- M13 numbers in `data/balance.json` and `data/items.json` are first guesses.
- Sea and pond water look the same; the game tells you when you try to drink salt water.
- M12 balance (creature damage, hazard damage, loot, iron costs) is a first guess. Caves cannot be entered (planned 1.4).
- Art is part procedural (D-011), part CraftPix (D-025). Balance numbers are first guesses.
- Mined rocks do not regrow. Campfires can't be picked up. Slimes drop nothing.
- Exe is unsigned (SmartScreen warning).

## Open questions for the owner
- Endless only, or keep the raft win as an optional mode?
- Stay at 16 px tiles (D-022)?
- Licence for the repo?
