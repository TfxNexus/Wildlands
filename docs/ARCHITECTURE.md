# Architecture

Describes how the code works **today** (section 1 to 4) and the **target structure** it is heading toward (section 5 onward). If you change structure, update this file.

## 1. Current file map

```
wildlands/
├─ AGENTS.md              AI/human entry point
├─ CHANGELOG.md  CREDITS.md  README.md
├─ project.godot          480x270 viewport, pixel snapping
├─ export_presets.cfg     Windows export preset (committed)
├─ title.tscn             Start scene (title_screen.gd): New Game / Continue / Quit
├─ game_state.gd          Autoload GameState: the run's state, save/load conversion
├─ save_system.gd         class_name SaveSystem: reads/writes and checks user://save.json
├─ pause_menu.gd          class_name PauseMenu: Esc menu, pauses the tree
├─ animal.gd, animal_spawner.gd   rabbits
├─ fishing.gd             class_name Fishing: one timed cast
├─ game_settings.gd       class_name GameSettings: volume, fullscreen (user://settings.cfg)
├─ settings_panel.gd      class_name SettingsPanel: the options list
├─ audio.gd               class_name GameAudio: sound effects and music
├─ assets/audio/          generated WAVs (tools/generate_audio.py)
├─ menu_list.gd           class_name MenuList: keyboard/mouse button column
├─ main.tscn              Game scene: root Node2D "Main" with world.gd attached
├─ world.gd               Tile data and changes, scene wiring, night/combat/death
├─ gathering.gd           class_name Gathering: harvest, fishing, regrowth
├─ player_actions.gd      class_name PlayerActions: eat, place, craft, raft
├─ run_saver.gd           class_name RunSaver: world <-> GameState
├─ world_generator.gd     class_name WorldGenerator: seed + biomes.json -> map
├─ chunk_renderer.gd      class_name ChunkRenderer: draws chunks near the player
├─ tile_defs.gd           class_name TileDefs: reads data/tiles.json
├─ campfire_lights.gd     class_name CampfireLights: glow and safe zones
├─ player.gd              class_name Player: movement, facing, animation, camera, signals
├─ inventory.gd           class_name Inventory: item counts + changed signal
├─ survival_stats.gd      class_name SurvivalStats: health/hunger rules
├─ item_defs.gd           class_name ItemDefs: reads data/items.json (names, icons, food, tools)
├─ crafting.gd            class_name Crafting: reads data/recipes.json, can_craft / craft
├─ craft_menu.gd          class_name CraftMenu: crafting window (C), UI only
├─ day_night.gd           class_name DayNight (CanvasModulate): clock, day counter, night/dawn signals
├─ enemy.gd               class_name Enemy: night slime (chase, contact damage, stuck handling)
├─ enemy_spawner.gd       class_name EnemySpawner: spawns at night, tracks slimes, resolves attacks
├─ data/                  items, recipes, tiles, biomes .json (exported via include_filter)
├─ tile_art.gd            class_name TileArt: builds TileSets from the PNGs
├─ hud.gd                 class_name Hud: whole pixel-art HUD, built in code
├─ assets/art/            terrain, shore, objects, player, icons, ui_panel, ui_slot (.png)
├─ assets/fonts/          Press Start 2P + OFL license
├─ ambient_particles.gd   class_name AmbientParticles: leaves, snow, sand
├─ tools/generate_art.py  Regenerates the hand-made PNGs (Pillow)
├─ tools/import_assets.py Builds assets/art/pack/ from the CraftPix packs
├─ tests/smoke_test.gd    Headless automated test
├─ *.gd.uid               Godot script ids (commit these)
└─ docs/                  Project documentation
```

**M14 files:** `building.gd` (place, take back, rooms, beds), `storage_menu.gd` (chest window), `run_flow.gd` (sailing, death, respawn, hardcore autosave), `difficulty.gd`. Art: `walls.png` (16 neighbour masks), `furniture.png`, `floor.png`. Placeable items are `Building.PIECES` (this replaces `player_actions.gd::PLACE_TILE` mentioned below). Sailing and respawning change `GameState`, set `pending_load` and reload the scene. `GameState.under` holds the ground beneath buildings, so use `world.ground_type()` for terrain and biome. Slimes and animals use `is_open_to_creatures()` (no doors). Save version is 5; slots are `save.json`, `save_2.json`, `save_3.json`.

**M13 files:** `survival_stats.gd` (all stat rules), `survival.gd` (temperature, shelter, clothing, water, sprint), `balance.gd` + `data/balance.json`, `totals.gd` (all-time totals), `stats_screen.gd` (Tab). Recipes have a `tab` and optional `"near": "fire"`. Items may have `drink`, `risk`, `poison`, `well_fed`, `warm`, `cures`. Save version is 4.

**M12 files:** `landmarks.gd` (ruins, wrecks, caves, chests), `minimap.gd`, `hazards.gd`, `data/climate.json` (map rules 3), `data/creatures.json`. `animal.gd` now covers all wild creatures.

## 2. Runtime scene tree

```
Main (Node2D, y_sort_enabled)           script: world.gd
├─ TileMapLayer "ground"  z=-2          water (animated), sand, grass, forest floor, stone floor
├─ TileMapLayer "shore"   z=-1          foam overlay on water cells next to land (pulses via tween)
├─ Sprite2D × N                         one per tree / boulder / bush cell (y-sorted)
├─ TargetMarker (Node2D)  z=10          outline on the facing tile
├─ Player (Node2D)                      created in code; y-sorted with the sprites
│  ├─ AnimatedSprite2D                  frames built from player.png
│  ├─ Swipe (Node2D)                    attack arc, shown for 0.12 s
│  ├─ PointLight2D                      small light around the player
│  └─ Camera2D
├─ DayNight (CanvasModulate)            tints the world; world.gd reads its colour for the sea
├─ EnemySpawner (Node)                  owns the Enemy nodes it adds under Main
├─ Enemy × N (Node2D, y-sorted)         slimes at night
├─ PointLight2D × campfires             one per placed campfire (safe zone + glow)
├─ Hud (CanvasLayer, layer 10)          created in code
└─ CraftMenu (CanvasLayer, layer 11)    created in code, hidden until C
```

## 3. How the current code works

### world.gd

> **Since M11:** `ground` is now only water and `shore` is coast foam. `ChunkRenderer` draws the land on a half-tile-shifted corner grid (a deep-water layer plus one layer per terrain, from `terrain` in `tiles.json`), then a decoration layer (z=-1) and sprites from `assets/art/pack/`. `object` in `tiles.json` sets `sheet`, `sway` and `frames`. Big sprites turn see-through over the player, campfires and creatures. `ambient_particles.gd` drifts leaves, snow or sand. `CampfireLights.update()` makes glows grow at night and campfires flicker.
>
> **Map rules:** `WorldGenerator` smooths coastlines and then spaces objects out (`spacing` in `data/biomes.json`). Saves record `world_gen`; runs saved with rules 1 keep their old map.

> **Since M10:** the `world.gd` notes below are partly historical. Gathering, actions and saving now live in `gathering.gd`, `player_actions.gd` and `run_saver.gd`. Where they mention `_generate`, `_render_*`, `_set_object`, `_objects` or campfire lights, that code now lives in `world_generator.gd`, `chunk_renderer.gd` and `campfire_lights.gd`. Sprites exist only for loaded chunks. Save version is 3, with upgrades in `SaveSystem._migrate()`.

| Item | Details |
|---|---|
| Constants | `TILE = 16`, `MAP_W = MAP_H = 192`, `BUSH_CHANCE_PERCENT = 3`, `BUSH_REGROW_SECONDS = 45` |
| Enum | `T { WATER, SAND, GRASS, FOREST, ROCK, BUSH, BUSH_PICKED, STONE_FLOOR, CAMPFIRE, SNOW, SNOW_FOREST, DESERT, CACTUS }` (append only) |
| Export var | `world_seed: int` (`0` means random via `randi()`) |
| State | `_grid` (cell → T), `_depth` (water cell → distance to land, 1..3), `_objects` (cell → Sprite2D), `_regrow` (cell → seconds), `inventory`, `stats`, `player` |

**`_ready()`**: clear color = ocean → pick seed → build ground/shore layers from `TileArt` → `_generate()` → `_compute_water_depth()` → `_render_all()` → add marker, player, HUD → connect signals → start shore pulse tween.

**`_generate()`**: `FastNoiseLite` simplex smooth, `frequency 0.03`, `4 octaves`, `h = noise + 0.3 - d²` (island falloff, `d` = distance from center / half map). Thresholds: `< -0.15` WATER, `< -0.05` SAND, `< 0.3` GRASS, `< 0.5` FOREST, otherwise ROCK. 3% of GRASS cells become BUSH.

**Rendering:** `_render_cell(cell)` picks a ground tile (variant from `_cell_rand`, so the same seed always looks the same; water is shallow when `depth <= 2`, else deep) and calls `_set_object` (adds/removes the Sprite2D for trees, boulders, bushes). Sprites are positioned at the cell center + (0, 6) with `offset (0,-6)` so the y-sort point is the object's base. `_shore_mask(cell)` builds the 8-bit foam mask (bits 0-3 land N/E/S/W, bits 4-7 land only on the NE/SE/SW/NW diagonal) used as the index into `shore.png`.

**API:** `world_to_cell`, `target_cell` (player cell + facing), `get_tile` (outside map = WATER), `set_tile` (updates data + visuals, emits `tile_changed`), `is_walkable` (tiles marked `walkable` in `data/tiles.json`: SAND, GRASS, STONE_FLOOR, SNOW, DESERT, FOREST_FLOOR).

**Interaction (E):** FOREST → FOREST_FLOOR + 2-4 wood (+2 with an axe); ROCK → STONE_FLOOR + 1-3 stone (+1 with a pickaxe), **only with a pickaxe**; BUSH → BUSH_PICKED + 2-4 berries (regrows after 45 s). **Night (M5):** `DayNight` emits `night_started` / `dawn_started`; the world switches `EnemySpawner.active` and shows toasts. Enemies reach the world through `is_walkable()`, `in_safe_zone()` and `player` (same coupling as the player). Campfire lights and the safe-zone list (`_campfires`) follow `tile_changed`. **Attack (Space):** `player.attacked` → `EnemySpawner.attack()`. **Place (Q):** puts the first placeable item owned (`PLACE_TILE`, currently the campfire) on the faced SAND/GRASS/STONE_FLOOR tile. **Craft (C):** `CraftMenu` emits `craft_requested`, `world.gd` calls `Crafting.craft` and toasts the result; the player is `locked` while the menu is open. **Eat (F):** consumes the first food item in `ItemDefs.order()` order if hunger < max. **Death:** `stats.died` → `_dead = true`, player lies down, HUD shows the death screen, **R** reloads the scene (new random seed when `world_seed == 0`).

### player.gd

| Item | Details |
|---|---|
| Signals | `interacted`, `ate`, `placed`, `attacked` |
| Input | `_setup_input()` registers WASD, `interact` (E), `eat` (F), `place` (Q), `craft` (C), `attack` (Space), `restart` (R) in `InputMap` if missing |
| Locking | `locked` (set while the craft menu is open) blocks movement and actions |
| Facing | `facing: Vector2i` (cardinal), drives animation (`idle_/walk_` + `down/up/side`, `flip_h` for left) |
| Movement | `Input.get_vector`, X and Y tested separately against `get_parent().is_walkable()` so you slide along walls |
| Death | `set_dead()` stops input/physics and lays the sprite down |

### survival_stats.gd
`health`, `hunger`, `tick(delta)`, `damage`, `heal`, `eat`, signals `changed` and `died`. Constants at the top (see D-014).

### hud.gd
Builds a vignette, a top-left panel (10 hearts, 10 hunger icons), a top-right hint panel, a bottom hotbar (one slot per `ItemDefs.order()` item, dimmed at 0), a toast label and a death overlay. `setup(inventory, stats)` connects `changed` signals. Icons come from `icons.png` (columns: 0 wood, 1 stone, 2 berries, 3-5 heart full/half/empty, 6-8 hunger full/half/empty).

### Project settings (pixel art)

| Setting | Value |
|---|---|
| Display > Window > Viewport Width/Height | 480 / 270 |
| Display > Window > Window Width/Height Override | 1440 / 810 |
| Display > Window > Stretch > Mode / Scale Mode | `viewport` / `integer` |
| Rendering > Textures > Default Texture Filter | `Nearest` |
| Rendering > 2D > Snap 2D Transforms/Vertices to Pixel | on |

## 4. Conventions

**GDScript style**
- `snake_case` for variables/functions/files, `PascalCase` for classes and enums, `UPPER_SNAKE` for constants
- Private members start with `_`
- Use static types (`var hp: int = 10`, `func f(x: float) -> bool`)
- Use `class_name` for scripts that other scripts reference by type
- Tabs for indentation (Godot default; see `.editorconfig`)

**Design rules**
- **Signals up, calls down:** parents call methods on children. Children emit signals for parents/UI to react to.
- Game *data* (items, recipes, tile properties) lives in data structures/files, not scattered through logic.
- Game *state* that must be saved lives in one place (see `GameState` below) so save/load is easy.
- No magic numbers: put tunables in constants at the top of the file.
- Keep each script focused on one job. Split a file when it grows past about 300 lines.

**Commits/Docs**: see `docs/WORKFLOW.md`.

## 5. Target structure (move toward it as milestones need it)

Do the move **inside Godot's FileSystem dock**. Don't move the files before M2 unless asked.

```
res://
├─ main.tscn
├─ scripts/
│  ├─ world/        world.gd, world_generator.gd, tile_defs.gd
│  ├─ player/       player.gd, inventory.gd
│  ├─ systems/      survival_stats.gd, crafting.gd, day_night.gd, save_system.gd
│  ├─ enemies/      enemy.gd
│  └─ ui/           hud.gd, menus
├─ data/            items.json, recipes.json (or .tres Resources)
├─ assets/
│  ├─ art/          tileset.png, sprites
│  └─ audio/        sfx, music
├─ scenes/          reusable scenes (enemy, menus, HUD)
└─ docs/
```

## 6. Target systems design

### Autoloads (globals), added when first needed
| Name | Purpose |
|---|---|
| `GameState` | Holds the run's state: seed, inventory, stats, day/time, modified tiles. Single source for save/load. Emits signals when things change. |
| `Items` (optional) | Loads `data/items.json` and answers "what is item X" |

### Inventory (M2)
`Inventory` is a plain class (`RefCounted`) with `add(item_id, amount)`, `remove(item_id, amount) -> bool`, `count(item_id) -> int`, `all() -> Dictionary` and a `changed` signal. The HUD listens to `changed`.

### Interaction (M2)
- The player tracks `facing: Vector2i`. Pressing `interact` (E) targets the cell `player_cell + facing`.
- `world.gd` exposes `get_tile(cell)`, `set_tile(cell, type)` (updates both `_grid` and the `TileMapLayer`) and a `tile_changed(cell, old, new)` signal.
- Gathering is implemented as converting a tile (see D-006): FOREST → GRASS yields wood, ROCK → STONE_FLOOR yields stone, needs a pickaxe (D-016).

### Survival stats (M3, implemented)
`SurvivalStats` has `health`, `hunger` and constants for drain rates. It ticks in `_process`. Hunger at 0 drains health. Health at 0 emits `died`.

### Crafting (M4, implemented)
Recipes are data (`data/recipes.json`): `{ "id": "axe", "inputs": {"wood": 3, "stone": 2}, "output": {"axe": 1} }`. `Crafting.can_craft(recipe, inventory)` and `Crafting.craft(...)` do the work. UI lists recipes.

### Day/night (M5, implemented)
A `CanvasModulate` node whose color is interpolated from a time-of-day value. A day lasts a few real minutes (constant).

### Save/load (M6, implemented)
`GameState` holds inventory, stats, changed tiles and bush timers during play; `world.gd::save_game()` copies in the clock, player and slimes first. Loading sets `GameState.pending_load`, and the next `world.gd::_ready()` restores instead of starting a new run. JSON at `user://save.json` with a top-level `"version"` field. Saves: seed, player position, inventory, stats, time, and a dictionary of **changed tiles only**. The world is regenerated from the seed and then the changes are applied.

### Larger worlds (M10+)
The map is currently a fixed 192×192. Drawing is chunked (M10); more islands are planned for M14.

### Planned for later
- Stats as data so thirst, temperature and stamina plug into one system

## 7. How-tos

**Add a tile type**
1. Add an entry to `data/tiles.json` with the next free id (walkable, `terrain` 0-6, optional object and `harvest` rule).
2. Add the art (`tools/generate_art.py`, see `docs/ART_GUIDE.md`).
3. Place it in the world through `data/biomes.json` (this changes existing seeds: see D-024).
4. Only add it to `enum T` if code needs to refer to it by name.

**Add an input action**: register it in `Player._setup_input()` (see D-004), and document the key in `README.md`.

**Add an item/recipe:** add an entry to `data/items.json` (plus an icon column) and `data/recipes.json`. No code change is needed, except for placeable items (add to `building.gd::PIECES` and a tile type with `"built": true`).

## 8. Performance notes
- `world.gd` is about 300 lines; keep new features in their own scripts.
- 192×192 = 36,864 cells, built at startup. Chunk before adding dense scenery.
- Avoid per-frame full-map loops. Use dictionaries and signals.
- If a larger or infinite map is introduced, generate and free by chunk.