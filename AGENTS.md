# AGENTS.md: Start here (humans and AI assistants)

> If you are an AI chatbot or coding assistant: **read this file fully, then follow the read order below before suggesting or writing any code.** This repo is designed so you can pick up the project at any point and continue.

## 1. What this project is

**Wildlands** is a top-down, pixel-art survival game with procedurally generated islands.
The long-term goal is a big open-world survival sandbox that may later be sold: one connected world with hills, caves and buildings on several levels, one art style, and a camp that can grow into an empire (`docs/PROJECT_SCOPE.md`, D-030, D-054).
Built with **Godot 4 (GDScript)**, edited in **VS Code**, distributed as a **Windows .exe via GitHub Releases**.

- Owner: TfxNexus (solo developer, learning; explain steps clearly, don't assume Godot expertise)
- Repo: https://github.com/TfxNexus/Wildlands
- Raw URL of this file (for chatbots that can't browse the repo): https://raw.githubusercontent.com/TfxNexus/Wildlands/main/AGENTS.md

## 2. Read order

| # | File | Why |
|---|------|-----|
| 1 | `AGENTS.md` (this file) | Rules, gotchas, how to work |
| 2 | `docs/STATUS.md` | **What is done, what is in progress, what to do next** |
| 3 | `docs/ROADMAP.md` | Milestones with tasks and acceptance criteria |
| 4 | `docs/ARCHITECTURE.md` | How the code works today and where it is heading |
| 5 | `docs/PROJECT_SCOPE.md` | Vision, scope, non-goals |
| 6 | `docs/DECISIONS.md` | Why things are the way they are (don't undo without reason) |
| 7 | `docs/WORKFLOW.md` | Setup, git, export and release procedures |
| 8 | `CHANGELOG.md` | History of changes by version |
| 9 | `docs/FEATURE_SPECS.md` | How each planned feature should behave. Read the section for your milestone |
| 10 | `docs/AUDIT.md` | Known faults, their causes in the code, and where they get fixed. Read before 2.1 work or any bug fix |
| 11 | `docs/WORLD_LAYERS.md` | How height, caves and upper floors will work and look. Read before 2.3, 2.5, 2.6 and 2.7 |
| 12 | `docs/ART_GUIDE.md` | **The art style, defined:** rules, colours per material, how to draw or import new art, and sheet layouts. Read before any art task |
| 13 | `docs/ASSET_PLAN.md` | Where art comes from, with licences and tools. Read before any art task |
| 14 | `docs/ART_REPLACEMENTS.md` | What to replace, what is done, and what to leave alone. Read before any art task |

If the repo contents and these docs disagree, **the code is the truth**. Tell the owner and fix the docs.

## 3. Environment

- OS: Windows. Editor: VS Code with the `godot-tools` extension. Godot editor is used for scenes, running (F5) and exporting.
- Godot version: 4.x (the owner runs **4.8 stable**, standard build, not .NET). Check `config/features` in `project.godot` for the exact version before using version-specific APIs.
- Git is used through VS Code Source Control. Remote: `origin` on GitHub, branch `main`.
- No external dependencies or plugins. Scenery art comes from free CraftPix packs (D-025, `CREDITS.md`).

## 4. Hard rules

1. **Never commit** `.godot/`, `build/`, `*.exe`, `*.zip`. They are in `.gitignore`. Binaries go on GitHub Releases, not in git.
2. **Do commit** `.uid` files and `export_presets.cfg`. Godot 4.4+ needs the `.uid` files to keep script references stable.
3. **Move or rename files inside Godot's FileSystem dock**, not in VS Code or Explorer, so references and `.uid` files update. Mention this to the user whenever a restructure is needed.
4. **Do not add third-party addons or dependencies** without asking the owner and recording a decision in `docs/DECISIONS.md`.
5. **Art:** PNGs in `assets/art/` come from `tools/generate_art.py`; PNGs in `assets/art/pack/` come from `tools/import_assets.py`, then `draw_fibres.py` (cotton), then `generate_underground.py`, then `import_art_17.py`, then `draw_gear.py`, `draw_forge.py`, `draw_caves.py`, `draw_fish.py`, `draw_walls.py`, `import_pixel_crawler.py`, `draw_soils.py`, `draw_paths.py`, `draw_item_icons.py`, `draw_hammer.py`, `draw_plan_icons.py`, `draw_houses.py`, `draw_character.py`, `draw_shelter.py`, `draw_stations.py`, `draw_torch.py`, `draw_climbs.py` (ladder, stairs and rope), `draw_bridges.py`, `draw_food.py` (run `generate_art.py` first), then `clear_ground.py` (no painted ground under plants, D-093), `draw_depth.py` (doors, ore, bed, chests, anvil, raft: they need a top, a front and a shadow), then `draw_ruins.py`, `draw_rock.py` (cave rock, ore), `draw_deeps.py` (rock, floor, shafts and glowcaps of the Deeps; after `draw_soils.py`), `draw_regions.py` (rock, floor and small things of the kinds of cave and the regions of the Deeps), `draw_deep_things.py` (crystals, giant glowcaps, pillars and lamps), `draw_places.py` (the big thing of each special place underground, sculpted with `sculpt_big.py`), `draw_prison.py` (bars and cell door), `draw_cave_plants.py` (a plant for each region), `draw_crops.py` (`crops.png`, seeds, harvest, hoe and can; `draw_paths.py` takes the tilled soil from it), `draw_orchard.py` (`orchard.png`, fruit and saplings; after `draw_crops.py`), `draw_keeping.py` (`keeping.png`, eggs, milk, honey; after `draw_creatures.py` and `draw_crops.py`), `draw_kitchen.py` (`kitchen.png`; after `draw_keeping.py`), `draw_meals.py` (every meal, bread, jars, milk, egg, cheese and corn; after `draw_kitchen.py`), `draw_seasons.py` (`season_finds.png`, `seasons.png`, `petal.png`, `leaf_dry.png`, the finds of each season and their dishes), `draw_furniture.py` (bed, chests, furnace, anvil, campfire), `draw_pieces.py` (with the looks of thatch, timber, cobble and iron from `draw_sets.py`: windows, fences, gates, pillars, stone doors, all floors), `draw_steps.py` (stairs inside houses), `draw_joinery.py` (furniture in every wood), `draw_hangings.py` (what hangs on walls), `draw_roofs.py`, `draw_greenhouse.py` (`field_things.png`, and the row of glass in walls, low walls and roofs), `draw_settlement.py` (`settlement.png`, the banner of a settlement), `draw_defence.py` (`guard_tower.png`, `defence.png`; after `draw_greenhouse.py` and `draw_places.py`), `draw_trade.py` (`trade.png`, `cargo_boat.png`; after `draw_greenhouse.py` and `draw_places.py`), `draw_works.py` (`works.png`, the great works of a town; after `draw_trade.py`), `draw_seabed.py` (`seabed.png`, `sunken.png`, `shoal.png`; after `generate_art.py` and `draw_trade.py`), `draw_diving.py` (`sea_floor.png` and icons; after `draw_seabed.py`), `draw_boats.py` (`boat_*.png`, `sea_rocks.png` and icons; after `draw_trade.py`), `draw_docks.py` (`docks.png`, `sea_lighthouse.png` and an icon; after `draw_boats.py`), `draw_isles.py` (`isle_things.png`, icons and the black sand in `ground.png`; after `draw_deeps.py`), `draw_core.py` (rock, floor, magma, machines and ore of the Core; after `draw_regions.py`, before `draw_cracks.py`), `draw_dungeons.py` (rock, floor, gates, locks, traps and keys of the dungeons, those who live there and the three bosses; after `draw_core.py` and `draw_surface_places.py`, before `draw_cracks.py`), `draw_power.py` (`power_big.png`, `power_small.png`, `wires.png` and icons; after `draw_trade.py`), `draw_machines.py` (`machines.png`, `electric_sprinkler.png`, `conveyor.png` and icons; after `draw_power.py`), `draw_signals.py` (`signals.png`, `electric_door.png` and icons; after `draw_power.py`), then `build_icons.py`, which makes the icon sheet the game loads, `draw_weapons.py` (`character/weapons.png` and icons), `draw_accessories.py` (icons; after `draw_seabed.py`) and `draw_boss_prizes.py` (`calling_stone.png` and icons; after `draw_surface_places.py`) and `draw_events.py` (`fallen_star.png`, `events.png` and icons) and `draw_portal.py` (`portal.png` and an icon; after `draw_seabed.py`), then `build_icons.py` once more, and last `draw_held.py`, which makes the pictures for the hand. `tools/draw_creatures.py`, `tools/draw_cave_creatures.py`, `tools/draw_isle_creatures.py`, `tools/draw_bosses.py` (also `boss_things.png`) `tools/draw_families.py` (also `mound.png`) and `tools/draw_companions.py` (also `*_front.png` and icons; after `draw_creatures.py`, before `build_icons.py`) make `assets/art/creatures/`. `tools/draw_dig.py`, `draw_stumps.py`, `draw_hazards.py`, `draw_cliffs.py`, `draw_mouths.py`, `draw_wreck.py` and `draw_ways.py` (after `draw_cliffs.py`; it uses `draw_holes.py`), `draw_waterfall.py`, `draw_chasms.py` (`chasm.png`, after `draw_rock.py`), `draw_cracks.py` (`cracks.png`, `rubble.png`; after `draw_regions.py`), `draw_mine_things.py` (`carts.png`, `lift.png`; `draw_paths.py` takes the rails from it), `draw_signpost.py` (`signpost.png`), `draw_old_places.py` (`rune_stones.png`, `sail.png`), `draw_surface_places.py` (`surface_places.png` and `data/place_things.json`), `draw_small_life.py` (`small_life.png`, `fishing_boat.png`), `draw_menu_icons.py`, `draw_map_icons.py`, `draw_moods.py`, `draw_weather.py` and `draw_ui.py` make sheets in `assets/art/` on their own (`digging.png`, `stumps.png`, `hazards.png`, `cliffs.png`, `cliff_colours.png`, `slopes.png` and `hill_sites.png`, `mouths.png`, `wreck.png`, `ways.png`, `waterfall.png` and `river_in.png`, `menu_icons.png`, `map_icons.png`, `moods.png`, `weather.png`, `ui.png`). To change art, edit the script and re-run it (or overwrite a PNG with hand-made art of the same layout, see `docs/ART_GUIDE.md`). Don't add third-party art without recording the license in `CREDITS.md`, and **while the repository is public, add only packs whose terms don't forbid sharing the files (D-061): no new CraftPix packs**. New art must pass the checks in `docs/ART_GUIDE.md` and be approved by the owner next to existing art.
6. **Use static typing** in GDScript wherever practical, and follow the conventions in `docs/ARCHITECTURE.md`.
7. **Keep creative mode complete:** anything new must be testable from the B panel (`creative_menu.gd`), without commands.
8. **One feature at a time.** Finish, test, commit, then start the next. A big scope is intended (D-030, D-054); follow the roadmap order, and don't pull later milestones forward.
9. **Planned is not built.** `docs/FEATURE_SPECS.md` and decisions marked *planned* describe the future; check the code before relying on them. Don't assume there is only ever one player (D-048). Decisions marked *Proposed* still need the owner's yes before you build on them.
9b. **Don't rewrite working code** to match personal style. Make the smallest change that meets the task.
10. **Never claim something runs** unless you verified it or clearly label it untested. Godot API names change between versions; if unsure, say so.

## 5. Gotchas (real mistakes already made, so avoid them)

1. **`player.gd` must NOT be attached to any node in the editor.** `world.gd` creates the player in code with `Player.new()`. Only `world.gd` is attached (to the root `Main` node in `main.tscn`).
   Symptom of getting this wrong: `Invalid call. Nonexistent function 'is_walkable' in base 'Window'` plus an empty gray screen.
2. **Player depends on its parent.** `player.gd` calls `get_parent().can_move_to(pos)`, which asks `bodies.gd` (body width, solid boxes). `is_walkable(pos)` only looks at the tile and is for spawning and placing. If you reparent the player or rename that method, update both files.
3. **Input actions are registered in code** in `Player._setup_input()` (`move_left/right/up/down` on WASD), not in Project Settings. Add new actions the same way until a decision says otherwise (see D-004).
4. **Tilesets are built in code from PNGs** (`tile_art.gd`). Adding a tile type means updating `data/tiles.json`, `enum T`, the art and (if generated) `data/climate.json` together (see `docs/ARCHITECTURE.md`).
5. **Tile coordinates are not world coordinates.** Use `layer.local_to_map()` and `layer.map_to_local()` to convert.
6. **Pixel-art project settings matter**: stretch `canvas_items`, fractional scale mode (`view_zoom.gd` keeps the world in whole pixels), Nearest filter, vertex snapping (transform snapping off). `view_zoom.gd` sets the interface size and the camera zoom (D-055). Never assume a view of 480×270: ask `ViewZoom`. Menus must fit 480×270.
6b. **Don't change the `z_index` of the ground** (-2; the foam `shore` lies in the same holder, D-128) or `y_sort_enabled` on `Main`: they keep trees and the player depth-sorted correctly. Trees, rocks, bushes, walls and furniture are Sprite2Ds.
6c. **Run the tests** after changes: `godot --headless --path . -s tests/smoke_test.gd` (needs `Godot.exe` on PATH or its full path). Expect `RESULT: PASS`.
6d. **A cell has a level, a position does not** (D-089). Use `world.world_to_cell()` and `world.cell_to_world()`, not `ground.map_to_local()`, and keep anything new that has a position (light, loot, creature, picture) on its own level.
7. **`_grid.get()` returns a Variant**, so assign it to an untyped `var` or cast it explicitly to avoid type errors.
8. **Unsigned Windows exes show a SmartScreen warning.** This is expected and is already explained in the README.
9. **Click inside the running game window** before testing keyboard input.
9b. **Never renumber tile ids** in `data/tiles.json`: saves store them.
10. **Exports skip `data/*.json` unless the preset includes them.** `export_presets.cfg` has `include_filter="data/*.json"`. If items or recipes are empty in the exe, check that filter.

## 6. How to work on a task (the loop)

1. Read `docs/STATUS.md` and pick the **Next up** task (or the task the owner names).
2. Open the matching milestone in `docs/ROADMAP.md` and read its acceptance criteria.
3. Tell the owner the plan in a few sentences. Say which files change and whether any step is done in the **Godot editor** (scenes, project settings, export) versus **VS Code** (scripts).
4. Provide **complete file contents** for new files, and clear before/after edits for existing ones. Give exact file paths.
5. Give a short manual test checklist (what to press, what should happen).
6. Give a conventional commit message with every zip or push (below). The owner commits once it works, unless they ask you to push to `main` yourself.
7. **Handoff update (required):** update `docs/STATUS.md` and `CHANGELOG.md`. Update `docs/ARCHITECTURE.md` if structure changed, `docs/ROADMAP.md` checkboxes, and `docs/DECISIONS.md` if a design choice was made.


### Commit message with every zip (required)

Every time you send the owner a zip (or any set of changed files), include a [Conventional Commits](https://www.conventionalcommits.org/) message for it in the same reply, in a code block so it can be copied:

```
type(scope): short imperative summary

- what changed and why, a few lines
```

Types: `feat`, `fix`, `docs`, `refactor`, `test`, `perf`, `chore`, `art`. Mark a change that breaks old saves with `!` and a `BREAKING CHANGE:` line. One zip, one message.

### Status line (required at the start of every response that does project work)

Begin each such reply with one line so the owner always knows where they are:

```
📍 Milestone 2.1 (Feel and fixes) · Task 1: wider view · Files: player.gd, project.godot · Docs: STATUS.md
```

Use the milestone and task names from `docs/ROADMAP.md`. If the work isn't on the roadmap, say so (`Off-roadmap: bugfix`). If you're unsure which task applies, check `docs/STATUS.md` and ask.

## 7. How to talk to the owner

- Beginner-friendly, step by step, no unexplained jargon. Short explanations of *why*, not only *what*.
- Prefer VS Code for code, but be upfront when the Godot editor is unavoidable.
- When something errors, ask for the exact error text from the Debugger/Errors tab and the file/line.
- Keep scope small. Suggest the next milestone, but don't start it unasked.

## 8. Definition of done (every task)

- [ ] Game runs from the Godot editor (F5) with **no errors** in the Debugger
- [ ] Acceptance criteria in `docs/ROADMAP.md` are met
- [ ] Windows export still works (do a test export before each release tag)
- [ ] `docs/STATUS.md`, `CHANGELOG.md` (and other docs if affected) updated
- [ ] Committed with a clear message and pushed

## 9. Quick facts

| Thing | Value |
|---|---|
| Start scene | `title.tscn`; the game is `main.tscn` (root `Node2D` named `Main`, script `world.gd`) |
| Audio | `audio.gd`; WAVs from `tools/generate_audio.py` |
| Save | `game_state.gd` (autoload `GameState`), `save_system.gd`, three slots: `user://save.json`, `save_2.json`, `save_3.json` |
| Scripts | All in the project root; the full map is in `docs/ARCHITECTURE.md` section 1. Data is in `data/*.json` |
| Map | Endless, loaded in 16-tile chunks (`world_gen` 21, with dungeons, shafts to the Core, homes of bosses, island chains, places on the surface, rune stones around ruins, villages, roads, people and their homes, hills, ways down, rivers, shafts to the Deeps, and chasms and rivers in the caves; 5 is flat). Caves are level -1, right below the surface, the Deeps are -2, the Core is -3, the dungeons are -4 (reached only through their doors); insides of hills, bridge decks and upper floors are levels 1 to 4 (`levels.gd`). Older saves keep their 192 × 192 island. 16 px per tile |
| Internal resolution | Drawn at screen resolution. The view is 640 × 360 by default, 480 × 270 or 960 × 540 with + and - (D-055); the window starts at 1440 × 810 |
| Controls | WASD move, Shift sprint, left click hit / break, right click use, E inventory / close, F use, C craft, Space attack, M map, J journal, K collection book, H dive / come up, get on and off a mount, X map zoom, Z aim help, + / - view zoom, Tab stats, Esc pause, R after death (D-039) |
| Tile types | WATER, SAND, GRASS, FOREST, ROCK, BUSH, BUSH_PICKED, STONE_FLOOR, CAMPFIRE, SNOW, SNOW_FOREST, DESERT, CACTUS, FOREST_FLOOR, and more: the full list is in `data/tiles.json` |
| Seed | `world_seed` export var on `world.gd`; `0` means random |

## 10. Starter prompt for a new AI chat

Paste this into any chatbot to resume work:

```
I'm building a Godot 4 game called Wildlands. The repo is https://github.com/TfxNexus/Wildlands
Please read AGENTS.md first (https://raw.githubusercontent.com/TfxNexus/Wildlands/main/AGENTS.md),
then docs/STATUS.md and docs/ROADMAP.md, and follow the rules and workflow described there.
Then tell me what the next task is and walk me through it step by step.
If you can't open links, tell me which files to paste and I'll paste them.
```