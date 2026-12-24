# Project Status (handoff file)

> **Update this file at the end of every work session.**

- **Last updated:** 2026-12-24
- **Current released version:** `v0.9.0`, with a zip attached (owner confirmed)
- **Current milestone:** M12 (Biomes and scenery): build tasks done, waiting for the owner's playtest. Project version is `0.12.0`. M11 playtest is also still open.
- **Godot version in use:** 4.8 stable

## Done
M0 to M9: island generation, gathering, pixel art, survival, crafting, day/night and slimes, save/load, audio, biomes (snow, desert), rabbits, fishing, raft ending, settings. Screenshot replaced.

**Checked 2026-12-24 (Linux, Godot 4.8):** smoke test passes (178 checks). Rebuilding the pack art from `assets.zip` gives identical pixels. Screenshot pass over every landmark and creature showed no missing sprites. Added a raft and a fishing bobber texture, and chests now show through tree canopies. Not checked: playing by hand, and the Windows export.

## Next up (do this first)
1. Decide how to handle the CraftPix art in the public repo (D-025). `assets/art/pack/` and `assets/third_party/` hold pack art and appear to be in the repository already. `assets/third_party/` is not used by the game (`pack_art.gd` is referenced nowhere).
2. Owner playtest (F5, **New Game**): every biome, creature and hazard, a chest, the map (M), salve (H), then a test export.
3. Commit, then tag `v0.12.0` (and earlier tags if not done).
4. Asset list: `docs/M12_ASSETS.md`.

## Known issues / watch-outs
- `world.gd` is about 300 lines: put new features in their own scripts.
- The whole map is still generated and kept in memory; only drawing is chunked.
- Saves written now (version 3) can't be opened by v0.9.0.
- M12 balance (creature damage, hazard damage, loot, iron costs) is a first guess. Caves cannot be entered (planned 1.4).
- Art is part procedural (D-011), part CraftPix (D-025). Balance numbers are first guesses.
- Mined rocks do not regrow. Campfires can't be picked up. Slimes drop nothing.
- Exe is unsigned (SmartScreen warning).

## Open questions for the owner
- Endless only, or keep the raft win as an optional mode?
- Stay at 16 px tiles (D-022)?
- Licence for the repo?
