# Project Status (handoff file)

> **Update this file at the end of every work session.**

- **Last updated:** 2026-12-22
- **Current released version:** `v0.9.0`, with a zip attached (owner confirmed)
- **Current milestone:** M10 (Foundations), mostly done, waiting for the owner's playtest
- **Godot version in use:** 4.8 stable

## Done
M0 to M9: island generation, gathering, pixel art, survival, crafting, day/night and slimes, save/load, audio, biomes (snow, desert), rabbits, fishing, raft ending, settings. Screenshot replaced.

## Next up (do this first)
1. Playtest: walk across the island (no holes or late pop-in), chop, mine and place a campfire, walk far away and back, save and load, Continue an old v0.9.0 save.
2. Move gathering and survival out of `world.gd`.
3. Tag `v0.10.0`, then start M11 (texture overhaul).

## Known issues / watch-outs
- `world.gd` is about 540 lines (guideline 300).
- Harvest drops are still in code, so a new harvestable tile needs a change in `world.gd`.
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
