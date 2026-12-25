# Project Status (handoff file)

> **1.3 build tasks done (shared creatures, elites, two bosses). Untested in Godot.** **1.2 build tasks done (stats, swords, armour, drop tables). Untested in Godot.** Next: run the tests and play 1.2 and 1.3, then 1.4.

> UI rework, key rebinding, smart aim, health bars and tool icons added. **Untested in Godot**: run it and the tests.

> **Update this file at the end of every work session.**

- **Last updated:** 2026-12-24
- **Current released version:** `v0.9.0`, with a zip attached (owner confirmed)
- **Current milestone:** M14 (Endless survival): build tasks done, waiting for the owner's playtest. Project version is `1.0.0`. M11, M12 and M13 playtests are also still open.
- **Godot version in use:** 4.8 stable

## Done
M0 to M9: island generation, gathering, pixel art, survival, crafting, day/night and slimes, save/load, audio, biomes (snow, desert), rabbits, fishing, raft ending, settings. M10 to M13: see `CHANGELOG.md`.

**Docs:** all Markdown files brought up to date with M14, with a new README screenshot. Later updated for the big open-world direction (D-030 to D-032).

**M14 checked 2026-12-24 (Linux, Godot 4.8):** smoke test passes (287 checks). A key-driven run went title, build, die, wake at bed, sail, new island, die, new run. House, menus, death screen and title checked in screenshots. Not checked: playing by hand, balance over a real run, and the Windows export.

## Next up (do this first)
**1.1 Endless world, started at the owner's request** (M11 to M14 playtests still open).
- Batch 1 done: `endless_generator.gd`, `tests/endless_test.gd`, `tools/preview_map.gd`. The game does not use it yet.
- Batch 2 done: new games use the endless map (`world_map.gd`). Saves, landmarks, minimap and water depth work with it. Older saves keep their island. Tested headless and in screenshots, not played by hand.
- Batch 3 done: the raft is a steerable boat on the endless map (D-034).
- Creative mode added (D-035): `creative.gd`, `creative_menu.gd`, `tests/creative_test.gd`.
- Hotbar, mouse controls, held tools, block breaking and a smaller HUD added (D-036). Start of 1.2; item data and drop tables still open.
- Next: owner plays it (stutter, saving, the boat). Then start 1.2 (inventory and loot).

Older items, still open:
1. Owner playtest (F5, **New Game**). M14 checklist:
   - Title: pick a slot, type a seed, start. The same seed gives the same island.
   - C, BUILD tab: craft walls, a door, floor, bed, chest. V picks, Q places, X takes back.
   - Close a room with walls and a door. At night it is warmer and slimes can't get in.
   - E on the chest; move things both ways. Save, quit, Continue: base and chest are there.
   - Die with a bed: R wakes you next to it, materials halved. Die without one: new run.
   - Craft a raft, face the sea, Q twice: island 2.
   - Hardcore: die, and the slot is empty again.
2. Tune `difficulty` and `respawn` in `data/balance.json`, and the Build recipes.
3. CraftPix art stays in the public repo for now (D-031). `assets/third_party/craftpix/` is in the repo too and nothing seems to use it (`pack_art.gd` is left over), so it could be removed to reduce what is exposed.
4. Commit, test export, then tag (`v0.12.0`, `v0.13.0`, `v1.0.0`) once each playtest is done.
5. Then start 1.1 (endless world) in `docs/ROADMAP.md`.

## Known issues / watch-outs
- `world.gd` is over 400 lines, past the ~300 guideline: put new features in their own scripts.
- Walls are thinner than a tile, so lay the floor first and build walls around it; a thin strip of ground shows inside.
- Slimes can't break walls, so a closed base is completely safe.
- Hardcore saves at the start, each dawn, and on quit. Force-killing the game rewinds to the last of these.
- The whole map is still generated and kept in memory; only drawing is chunked.
- Saves written now (version 5) can't be opened by older builds.
- M12 to M14 numbers are first guesses. Caves cannot be entered (planned 1.4).
- Art is part procedural (D-011), part CraftPix (D-025).
- Mined rocks do not regrow. Slimes drop nothing.
- Exe is unsigned (SmartScreen warning).

## Open questions for the owner
- What is the one thing that makes Wildlands different from Terraria or Minecraft?
- Endless world: one continuous land, or many islands on an endless sea? What is the raft for then?
- Is half the materials the right price for waking at a bed (D-029)?
- Should slimes be able to damage walls later?
- Stay at 16 px tiles (D-022)?
- Licence for the repo?
