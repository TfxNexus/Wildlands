# Project Status (handoff file)

> **v1.3.0:** tests pass on Godot 4.8 and the owner's playtest found no problems. Next: finish 1.3.x (CraftPix decision), then 1.4.

> **Update this file at the end of every work session.**

- **Last updated:** 2026-12-25
- **Current released version:** `v1.3.0` (owner is tagging it). Earlier releases: `v0.1.0`, `v0.7.0`, `v0.8.0`, `v0.9.0`, `v1.0.0`, `v1.1.0`. Not every version got a release
- **Current milestone:** 1.3.x (Stabilise). Project version is `1.3.0`. Playtests are done.
- **Godot version in use:** 4.8 stable

## Done
M0 to M9: island generation, gathering, pixel art, survival, crafting, day/night and slimes, save/load, audio, biomes (snow, desert), rabbits, fishing, raft ending, settings. M10 to M13: see `CHANGELOG.md`.

**Underground, first part** (from roadmap 1.9; code comments call it 1.4): cave mouths lead to a dark cave layer with slimes; copper, coal, iron and gold with pickaxe tiers; furnace and ingots; copper and gold tools; torches. Endless maps only. Not built: shovel, anvil, new armour, cave creatures, underground water, cave points of interest.

**Checked 2026-12-25 (Linux, Godot 4.8, virtual display):**
- `smoke`, `controls`, `creative`, `cave`, `endless` and `endless_world` tests all pass. Godot reports leaked objects when each test exits; the checks themselves pass.
- A scripted run went through the title, menus, gear, elites, both bosses, building, chest, cave, save and load, death and restart. No script errors; screenshots looked right.
- A data pack exported with the Windows preset loads its items, recipes and bosses, and the cave opens.
- Not checked: playing by hand, balance, sound, waking at a bed in that run, and the Windows `.exe` itself.

**Docs:** all Markdown files brought up to date with M14, with a new README screenshot. Later updated for the big open-world direction (D-030 to D-032).

**M14 checked 2026-12-24 (Linux, Godot 4.8):** smoke test passes (287 checks). A key-driven run went title, build, die, wake at bed, sail, new island, die, new run. House, menus, death screen and title checked in screenshots. Not checked: playing by hand, balance over a real run, and the Windows export.

## Next up (do this first)
1. **Release `v1.3.0`** (`docs/WORKFLOW.md` sections 6 and 7).
2. **Decide the CraftPix repo question** (`docs/ASSET_PLAN.md`), the last open 1.3.x item.
3. **1.4 Controls and combat feel** (`docs/FEATURE_SPECS.md`).

Seen in the code while planning (not run):
- Smart aim's dotted line is drawn by `TargetMarker` in `world.gd`.
- `HandControls.primary()` attacks **or** gathers, never both.
- Each creature has its own hit cooldown and the player has no invulnerability window.
- The raft is one still sprite.

Older items, still open:
1. Tune `difficulty` and `respawn` in `data/balance.json`, and the Build recipes, when something feels off.
2. CraftPix art stays in the public repo for now (D-031). `assets/third_party/craftpix/` is in the repo too and nothing seems to use it (`pack_art.gd` is left over), so it could be removed to reduce what is exposed.

## Known issues / watch-outs
- `world.gd` is over 400 lines, past the ~300 guideline: put new features in their own scripts.
- Walls are thinner than a tile, so lay the floor first and build walls around it; a thin strip of ground shows inside.
- Slimes can't break walls, so a closed base is completely safe.
- Hardcore saves at the start, each dawn, and on quit. Force-killing the game rewinds to the last of these.
- The whole map is still generated and kept in memory; only drawing is chunked.
- Saves written now (version 5) can't be opened by older builds.
- M12 to M14 and underground numbers are first guesses.
- Art is part procedural (D-011), part CraftPix (D-025).
- Mined rocks do not regrow.
- Exe is unsigned (SmartScreen warning).
- `export_presets.cfg` names the exe `WildlandsV1.1.exe`, but the project version is 1.3.0.

## Open questions for the owner
- What is the one thing that makes Wildlands different from Terraria or Minecraft?
- Should plain rocks stay pickaxe-only, or only ores? (The plan keeps both pickaxe-only.)
- Coordinates: is north = positive Y right? (The plan says yes.)
- Make the repo private before adding more CraftPix packs?
- Is co-op multiplayer wanted enough to do the rewrite (2.5)?
- Is half the materials the right price for waking at a bed (D-029)?
- Should slimes be able to damage walls later?
- Stay at 16 px tiles (D-022)?
- Licence for the repo?
