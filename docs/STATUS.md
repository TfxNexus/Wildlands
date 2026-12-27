# Project Status (handoff file)

> **1.6, all 6 tasks built** and passing the tests (Linux). Next: owner check, then release.

> **Update this file at the end of every work session.**

- **Last updated:** 2026-12-27
- **Now (2026-12-27):** water creatures (2.0) are built: shoals, turtles, jellyfish and sharks, `tests/water_life_test.gd` passes on Linux, **owner check** needed. Before that, kinds of fish and the iron rod are built, **owner check** needed. maps per layer built; drinking and bat fixes, **owner check** needed. cave creatures, lakes and two places are built, **owner check** needed. World gen is now 5. anvil and gold armour are built, **owner check** needed. held torches are built, **owner check** needed. 1.9 started: the shovel is built, tests pass on Linux, **owner check** needed. all four 1.8 tasks are built, including the spitter slime, **owner check** needed. the projectile system, bow and arrows are built, tests pass on Linux, **owner check** needed.
- **1.8 shields (2026-12-26):** off-hand slot, wood and iron shields and blocking are built, tests pass on Linux, **owner check** needed. 1.7 art checks below are still unconfirmed.
- **1.7 notes:** New character (16 x 20) with visible armour and held item, in the world and inventory: **owner check** needed. Animations batches 1 (punch, chop, mine) 2 (eat, drink, heal, wear) 3 (place, break, craft, chests, doors) and 4 (pick, fish, sleep, hurt, die, item drop and pickup) are built. The animation task is ticked in the roadmap, but **do not move on** until the owner has checked all four and given the green light; **owner check** needed. Cave walls and floor are **parked**: not approved, redo later. Newest: campfire, torch, furnace, ladder, chests and armour icons redrawn (`tools/draw_gear.py`), **owner check** needed. Everything on the owner's art list now has new art awaiting a check. Cave rock, cave floor (now terrain 9) and built walls got a second, more detailed pass. `tests/drops_test.gd` failed 6 checks on one first run and passed on reruns (Linux), so it may be flaky.
- **Before that:** The raft is done and approved. Latest: chips, leaves and sparks on hits (`impacts.gd`), a gentler shake with a Settings slider, and new rope, hide and ingot icons. All nine tests pass (Linux, Godot 4.8); **owner check** needed
- **Current released version:** `v1.3.0` (owner is tagging it). Earlier releases: `v0.1.0`, `v0.7.0`, `v0.8.0`, `v0.9.0`, `v1.0.0`, `v1.1.0`. Not every version got a release
- **Current milestone:** 1.6 (Map, coordinates, waypoints), 6 of 6 tasks. 1.4 is checked by hand by the owner; 1.5 and 1.6 are not confirmed yet. Project version is `1.7.0`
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
- **Owner check of water creatures** (F5): stand on a shore and fish near a shoal (dark fish shapes); paddle the raft out to sea, find turtles and jellyfish, then deep water for a shark (grey fin). Let a shark and a jellyfish hit the raft, hit them back, and check you are safe on land and in the shallows. Creative B > Spawn has all four. Next task: 2.0 seabed decoration and things to collect from the boat (`docs/ROADMAP.md`).
- **Owner check of fishing** (F5): fish a pond, the sea, deep water from the boat and a cave lake.
- **Owner check:** drinking from a lake, bats at walls, the map layer button. That completes 1.9.
- **Owner check of life underground** (F5, new world). Next task: 1.9 map, coordinates and waypoints per layer, the last 1.9 item.
- **Owner check of the anvil and gold armour** (F5). Next task: 1.9 cave creatures, underground water and points of interest.
- **Owner check of torches** (F5): hold one underground and at night, place one, craft from gel. Next task: 1.9 anvil and the rest of the furnace line (`docs/ROADMAP.md`).
- **Owner check of the shovel** (F5): craft it, dig on grass, sand and snow, climb down and back. Next task: 1.9 held torches (`docs/ROADMAP.md`).
- **Owner check of the spitter** (F5): at night, find an orange slime, dodge, use cover and block its shot. 1.8 is then complete. Do not start 1.9 until the owner has checked shields, bow and spitter.
- **Owner check of the bow** (F5): craft a bow and arrows, shoot a slime, a tree and a wall, pick arrows up. Next task: a creature that shoots, the last 1.8 item (set `from_player = false` on a `Projectile`).
0. **Owner check of shields** (F5): craft or give yourself both, wear one, hold right click next to a slime and take hits from the front and from behind. Check stamina, speed and the look. Next task after that: 1.8 projectiles (`docs/ROADMAP.md`).
1. **Owner check** of 1.5 and 1.6 (F5): zoom the corner map, drag the full map, make, edit and delete a waypoint, walk away and find it again, die and check the death marker, turn coordinates off and on.
1b. **Owner check of the new gear art** (F5, or give yourself the items in creative): campfire, torch, furnace, cave ladder, both chests and the six armour icons; also wood, fiber, swords, axes, pickaxes, walls (build a small house), cave rock, ores and the new cave floor. Tick the ones you like in `docs/ART_REPLACEMENTS.md`.
2. **Owner check of impact feedback** (F5): chop a tree, mine rock and ore, break a wall, hit a slime, get hit. Is the shake comfortable at 50%? Do the new rope, hide and ingot icons pass? If so, tick them in `docs/ART_REPLACEMENTS.md`.
2b. **Release:** test the Windows export, then tag `v1.6.0` (`docs/WORKFLOW.md`).
3. **Art:** work from `docs/ART_REPLACEMENTS.md` (owner's list). It overrides the "Left" list below where they differ.
4. **1.7** (in progress): script-drawn art that the owner's packs cover is replaced (`tools/import_art_17.py`); **owner check** in game. Left: shipwreck, surface ore rocks (CraftPix, but they read poorly), packs for the player, slime, goat, scorpion, snake and crab, then the animations. Decide the CraftPix repo question (D-031): this adds more pack art.

**Checked for 1.6 (Linux, Godot 4.8):** all eight test files pass, including the new `tests/map_test.gd`. HUD, map, waypoint box, settings, controls list and How to Play checked in screenshots. Not checked: playing by hand, dragging with a real mouse, and the Windows export.

Seen in the code while planning (not run):
- The raft's picture overlaps the shore when you are right against it (movement checks one point). The old raft did too.

Older items, still open:
1. Tune `difficulty` and `respawn` in `data/balance.json`, and the Build recipes, when something feels off.
2. The unused CraftPix folder and `pack_art.gd` were removed (still in git history). The CraftPix art the game uses stays in the public repo (D-031).

## Known issues / watch-outs
- Water depth (`world.water_depth()`) is measured once per cell and not refreshed when water is painted or land changes, so sharks may treat changed coasts as they were. Not seen in normal play.
- Water creatures are not saved and have no elites (D-053).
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
