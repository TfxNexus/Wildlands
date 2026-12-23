# Project Status (handoff file)

> **Update this file at the end of every work session.**

- **Last updated:** 2026-12-23
- **Current released version:** `v0.9.0`, with a zip attached (owner confirmed)
- **Current milestone:** M11 (Texture overhaul): all build tasks done, waiting for the owner's playtest. Project version is `0.11.0`.
- **Godot version in use:** 4.8 stable

## Done
M0 to M9: island generation, gathering, pixel art, survival, crafting, day/night and slimes, save/load, audio, biomes (snow, desert), rabbits, fishing, raft ending, settings. Screenshot replaced.

## Next up (do this first)
1. Decide how to handle the CraftPix art in the public repo (D-025) **before pushing**.
2. Owner playtest of M11 (F5, **New Game** to get the roomier map): spacing, coasts, every biome, chop and attack, night by a campfire, then a test export.
3. Commit, tag `v0.10.0` on the M10 commit if not done, then tag `v0.11.0`.
4. M12: the Ruins pack in the owner's assets zip suits the landmarks.

## Known issues / watch-outs
- `world.gd` is about 300 lines: put new features in their own scripts.
- The whole map is still generated and kept in memory; only drawing is chunked.
- Saves written now (version 3) can't be opened by v0.9.0.
- Art is part procedural (D-011), part CraftPix (D-025). Balance numbers are first guesses.
- Mined rocks do not regrow. Campfires can't be picked up. Slimes drop nothing.
- Exe is unsigned (SmartScreen warning).

## Open questions for the owner
- Endless only, or keep the raft win as an optional mode?
- Stay at 16 px tiles (D-022)?
- Licence for the repo?
