# Architecture

Describes how the code works **today** (section 1 to 4) and the **target structure** it is heading toward (section 5 onward). If you change structure, update this file.

## 1. Current file map

```
wildlands/
├─ AGENTS.md              AI/human entry point
├─ CHANGELOG.md
├─ README.md              Public-facing page
├─ project.godot          Godot project settings
├─ export_presets.cfg     Windows export preset (committed)
├─ main.tscn              Main scene: root Node2D "Main" with world.gd attached
├─ world.gd               World generation, tile queries/changes, interaction, spawns player + HUD
├─ player.gd              class_name Player: movement, facing, camera, interact signal
├─ inventory.gd           class_name Inventory: item counts + changed signal
├─ hud.gd                 class_name Hud: CanvasLayer showing inventory
├─ *.gd.uid               Godot script ids (commit these)
├─ icon.svg(.import)      Default Godot icon
└─ docs/                  Project documentation
```

## 2. Runtime scene tree

```
Main (Node2D)                 script: world.gd
├─ TileMapLayer               created in code (layer)
├─ TargetMarker (Node2D)      outline on the tile the player is facing (inner class)
├─ Player (Node2D)            created in code (Player.new())
│  └─ Camera2D                created in Player._ready()
└─ Hud (CanvasLayer)          created in code, shows inventory
```

Everything below `Main` is built in code. There is nothing else in `main.tscn`.

## 3. How the current code works

### world.gd

| Item | Details |
|---|---|
| Constants | `TILE = 16`, `MAP_W = 128`, `MAP_H = 128` |
| Enum | `T { WATER, SAND, GRASS, FOREST, ROCK }`, whose integer values are also the atlas column of each tile |
| Colors | `COLORS` array, same order as the enum |
| Export var | `world_seed: int` (`0` → random via `randi()`) |
| State | `_grid: Dictionary` mapping `Vector2i` cell → tile type; `layer: TileMapLayer`; `player: Player` |

**`_ready()`** → pick seed → build tileset → `_generate()` → add marker and player → place the player at `_find_spawn()` → connect `player.interacted` → create the HUD and give it the inventory.

**Signals/API (M2):** `signal tile_changed(cell, old_type, new_type)`, `world_to_cell(pos)`, `target_cell()` (player cell + facing), `get_tile(cell)` (outside map = WATER), `set_tile(cell, type)` (updates `_grid` and the `TileMapLayer`, emits `tile_changed`), and `inventory: Inventory`.

**Interaction:** `_on_player_interacted()` looks at the target tile: FOREST → GRASS + 2 to 4 wood; ROCK → GRASS + 1 to 3 stone (see D-006). Rocks are only ever bordered by forest tiles, so reaching them means walking through forest (forest is walkable).

**`_make_tileset()`** draws one 16×16 colored square per tile type into an `Image`, builds a `TileSetAtlasSource` from it and wraps it in a `TileSet`. This will be replaced by a real tileset image at milestone M7.

**`_generate()`** (the island algorithm):
1. `FastNoiseLite`: type `TYPE_SIMPLEX_SMOOTH`, `frequency = 0.03`, `fractal_octaves = 4`, seeded with `world_seed`.
2. For each cell: `d = distance(cell, map_center) / (MAP_W / 2)` and `h = noise(x, y) + 0.3 - d * d`. The `d * d` term is the island falloff.
3. Thresholds on `h`:

| h | Tile |
|---|---|
| < -0.15 | WATER |
| < -0.05 | SAND |
| < 0.30 | GRASS |
| < 0.50 | FOREST |
| ≥ 0.50 | ROCK |

4. Store in `_grid` and call `layer.set_cell(cell, 0, Vector2i(tile_type, 0))`.

**`is_walkable(world_pos)`** converts a world position to a cell, looks it up in `_grid` (missing → WATER) and returns `false` for WATER and ROCK.

**`_find_spawn()`** returns the world position of the GRASS cell closest to the map center.

### player.gd

| Item | Details |
|---|---|
| Class | `class_name Player extends Node2D` |
| Speed | `SPEED = 80.0` px/s |
| Input | `_setup_input()` registers `move_left/right/up/down` (A/D/W/S) and `interact` (E) in `InputMap` if missing |
| Facing | `facing: Vector2i`, updated from movement input (cardinal only). `interact` emits `signal interacted` (handled in `_unhandled_input`) |
| Movement | `_physics_process`: gets a vector from `Input.get_vector`, then tests X and Y **separately** against `get_parent().is_walkable()`, so you slide along walls |
| Camera | `Camera2D` with position smoothing, added in `_ready()` |
| Visual | Placeholder white rectangle drawn in `_draw()` |

### Project settings (pixel art)

Expected values (verify in *Project > Project Settings*):

| Setting | Value |
|---|---|
| Display > Window > Viewport Width/Height | 320 / 180 |
| Display > Window > Window Width/Height Override | 1280 / 720 |
| Display > Window > Stretch > Mode | `viewport` |
| Display > Window > Stretch > Scale Mode | `integer` |
| Rendering > Textures > Default Texture Filter | `Nearest` |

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
- Gathering is implemented as converting a tile (see D-006): FOREST → GRASS yields wood, ROCK → GRASS yields stone.

### Survival stats (M3)
`SurvivalStats` has `health`, `hunger` and constants for drain rates. It ticks in `_process`. Hunger at 0 drains health. Health at 0 emits `died`.

### Crafting (M4)
Recipes are data: `{ "id": "axe", "inputs": {"wood": 3, "stone": 2}, "output": {"axe": 1} }`. `Crafting.can_craft(recipe, inventory)` and `Crafting.craft(...)` do the work. UI lists recipes.

### Day/night (M5)
A `CanvasModulate` node whose color is interpolated from a time-of-day value. A day lasts a few real minutes (constant).

### Save/load (M6)
JSON at `user://save.json` with a top-level `"version"` field. Saves: seed, player position, inventory, stats, time, and a dictionary of **changed tiles only**. The world is regenerated from the seed and then the changes are applied.

### Infinite world (M8, stretch)
Replace the fixed 128×128 generation with chunk generation (e.g. 32×32) around the player, using the same noise with no island falloff (or a biome mask). `_grid` becomes chunk-indexed.

## 7. How-tos

**Add a tile type**
1. Add it to `enum T` in `world.gd` (append at the end to keep existing ids).
2. Add a color to `COLORS` at the same index.
3. Add a generation rule in `_generate()`.
4. Decide walkability in `is_walkable()`.
5. Update the table in section 3 of this file.

**Add an input action**: register it in `Player._setup_input()` (see D-004), and document the key in `README.md`.

**Add an item/recipe** (after M4): add an entry to `data/items.json` / `data/recipes.json`. No code change should be needed.

## 8. Performance notes
- 128×128 = 16,384 cells: trivial. Setting cells individually at startup is fine.
- Avoid per-frame full-map loops. Use dictionaries and signals.
- If a larger or infinite map is introduced, generate and free by chunk.