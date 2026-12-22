# Project Status (handoff file)

> **Update this file at the end of every work session.**

- **Last updated:** 2026-12-22
- **Current released version:** `v0.9.0`, with a zip attached (owner confirmed)
- **Current milestone:** M11 (Texture overhaul), first half done. M10 playtested by the owner. Project version is `0.11.0`.
- **Godot version in use:** 4.8 stable

## Done
M0 to M9: island generation, gathering, pixel art, survival, crafting, day/night and slimes, save/load, audio, biomes (snow, desert), rabbits, fishing, raft ending, settings. Screenshot replaced.

## Next up (do this first)
0. Art packs, batch 1 (CraftPix trees and boulders, D-025): owner to playtest. Next batches: bushes, icons, ruins as scenery.
1. Playtest the new art (edges, trees, rocks, decoration, see-through trees), then commit.
2. Finish M11: particles, softer lighting, character and creature animation (detailed trees, rocks, UI, title art and tree sway are done; owner to playtest).
3. Tag `v0.10.0` on the M10 commit if not done; tag `v0.11.0` when M11 is complete.

## Known issues / watch-outs
- `world.gd` is about 300 lines: put new features in their own scripts.
- The whole map is still generated and kept in memory; only drawing is chunked.
- Saves written now (version 3) can't be opened by v0.9.0.
- Art is procedural (D-011). Balance numbers are first guesses.
- Mined rocks do not regrow. Campfires can't be picked up. Slimes drop nothing.
- Exe is unsigned (SmartScreen warning).

## Open questions for the owner
- Endless only, or keep the raft win as an optional mode?
- Stay at 16 px tiles (D-022)?
- Procedural art, hand-drawn, or a CC0 pack?
- Licence for the repo?
