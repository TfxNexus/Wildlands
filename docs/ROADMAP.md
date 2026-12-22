# Roadmap

Milestones are **strictly ordered**. Each ends in a playable build and (usually) a tagged release. Check boxes as work completes and mirror the result in `docs/STATUS.md` and `CHANGELOG.md`.

Legend: **[Godot]** = needs the Godot editor. **[VS Code]** = code only.

---

## M0: Foundation ✅
Procedural island, walkable player, repo online.

- [x] Godot project with pixel-art settings
- [x] Seeded island generation (simplex noise + falloff)
- [x] Player movement with wall sliding and a following camera
- [x] Git repo, `.gitignore`, README, `export_presets.cfg`
- [x] Pushed to GitHub

## M1: First release (v0.1.0)
Get a downloadable exe out so the pipeline is solved early.

- [ ] Verify the game runs from the editor with no errors
- [ ] Repo About: description + topics
- [ ] Export `Wildlands.exe` with Embed PCK **[Godot]**
- [ ] Test the exe on a clean folder
- [x] Tag `v0.1.0`, create the GitHub Release with `Wildlands-windows.zip`
- [ ] Add a screenshot/GIF to the README (`docs/screenshot.png`)
- [ ] Add `docs/` files from this documentation set

**Done when:** a stranger can download the zip from Releases and walk around an island.

---

## M2: Gathering and inventory (v0.2.0)

**Goal:** the player can chop trees and mine rocks, and sees what they carry.

Tasks
- [x] Track player facing direction (`facing: Vector2i`) in `player.gd`
- [x] Register `interact` action (E) in `_setup_input()`
- [x] Add `get_tile(cell)` / `set_tile(cell, type)` and a `tile_changed` signal to `world.gd`
- [x] Create `Inventory` class (`add/remove/count/all`, `changed` signal)
- [x] Interact on FOREST → becomes GRASS, adds 2 to 4 wood. Interact on ROCK → becomes GRASS, adds 1 to 3 stone *(see D-006)*
- [x] Simple HUD (`CanvasLayer` + `Label`s, built in code) showing item counts
- [x] Visual facing indicator (small marker on the targeted cell)

Owner confirmation
- [x] Playtested in the Godot editor and confirmed working by the owner
- [ ] Committed and pushed

Acceptance criteria
- Pressing E facing a forest/rock tile changes that tile and updates the HUD
- Pressing E facing grass/sand/water does nothing
- Inventory counts never go negative
- No errors in the Debugger

Files touched: `player.gd`, `world.gd`, new `inventory.gd`, new `hud.gd`.

## M2.5: Visual overhaul ✅ (pulled forward from M7)

- [x] Generated pixel-art assets (`tools/generate_art.py`): terrain variants, animated water, foam shores, trees, boulders, bushes, player (4 directions × 4 frames), icons, UI panels
- [x] Resolution 480×270 with pixel snapping; project renamed Wildlands
- [x] Y-sorted objects, solid trees/rocks/bushes, stone floor after mining
- [x] Pixel HUD (hearts, hunger, hotbar, hints, toasts, vignette) with Press Start 2P font
- [x] `CREDITS.md`, `docs/ART_GUIDE.md`, README screenshot
- [x] Owner playtest in Godot 4.8 confirmed

## M3: Survival stats (v0.3.0)

**Goal:** the player has health and hunger and must eat.

- [x] `SurvivalStats` (health 100, hunger 100, drain rates as constants)
- [x] Food source: e.g. berries from GRASS/FOREST tiles (chance on interact) or a `berries` drop from trees
- [x] Eat action (key `F`) consumes food, restores hunger
- [x] HUD bars for health and hunger
- [x] Hunger 0 → health drains. Health 0 → game-over screen with Restart (new seed or same seed)

- [x] Owner playtest in Godot 4.8 confirmed

Acceptance: hunger decreases over time, eating restores it, starving kills, restart works without errors.

## M4: Crafting (v0.4.0)

**Goal:** turn resources into tools and items.

- [x] Data file `data/items.json` and `data/recipes.json`
- [x] `Crafting` helper (`can_craft`, `craft`)
- [x] Craft menu (toggle with `C`) listing recipes, greyed out when unaffordable
- [x] Tools: axe and pickaxe. Tools raise the yield (axe +2 wood, pickaxe +1 stone); rocks **require** a pickaxe *(see D-015, D-016)*
- [x] Campfire item (placeable with `Q`, needed for night safety later)
- [x] Owner playtest in Godot 4.8 confirmed

Acceptance: recipes load from data, crafting consumes inputs and grants outputs, adding a recipe needs no code change.

## M5: Day/night and enemies (v0.5.0)

- [x] Day/night cycle with `CanvasModulate`, visible clock/day counter in the HUD
- [x] Simple enemy (slime) that spawns at night, chases the player, deals damage on contact
- [x] Enemies despawn at dawn
- [x] Campfire creates a safe zone (no enemy damage, and slimes keep out) *(see D-018)*
- [x] Player attack (key `Space`) with a short cooldown
- [x] Owner playtest in Godot 4.8 confirmed

Acceptance: night is darker and dangerous, a campfire gives safety, enemies never stick in walls forever (basic stuck handling).

## M6: Save/load (v0.6.0)

- [x] `GameState` autoload as the single source of run state
- [x] `save_system.gd` writes/reads `user://save.json` with a `version` field
- [x] Save: seed, player position, inventory, stats, time, **changed tiles only**
- [x] Title screen: New Game / Continue / Quit
- [x] Pause menu (Esc): Resume / Save / Quit to title

- [x] Owner playtest in Godot 4.8 confirmed

Acceptance: quit and reload restores the exact situation, a corrupt or missing save is handled without a crash.

## M7: Art and audio pass (v0.7.0)

- [x] Real 16×16 tileset image replaces generated colors (done in M2.5, procedural art)
- [x] Player sprite with 4-direction walk animation (done in M2.5)
- [x] Tree/rock/food sprites (done in M2.5). [x] Enemy sprite (slime, done in M5)
- [x] UI polish (font, icons) (done in M2.5)
- [x] Sound effects (chop, mine, eat, hurt, craft) and 2 music loops *(generated, see D-020)*
- [x] `CREDITS.md` for every third-party asset and its license (created; keep updated)

- [x] Owner playtest in Godot 4.8 confirmed

Acceptance: the game looks and sounds consistent, with licenses documented.

## M8: World depth (v0.8.0, stretch)

- [x] Chunked/infinite generation or larger map
- [x] Extra biome(s) (e.g. snow, desert) via a second noise layer
- [x] Animals to hunt, fishing
- [x] Tile regrowth (trees regrow over time)

- [x] Owner playtest in Godot 4.8 confirmed

## M9: Goal and polish (v1.0.0)

- [x] Win condition: craft a **raft** from rare resources and sail away *(see D-007)*
- [x] Win screen with run stats (days survived)
- [x] Settings menu (volume, fullscreen)
- [x] Balance pass (hunger rate, enemy damage, resource amounts)
- [x] Owner playtest in Godot 4.8 confirmed
- [ ] Bug-fix pass, final README with GIFs, tagged `v0.9.0` (owner's choice, see STATUS)
- [ ] Optional: GitHub Actions auto-release, itch.io page

---

## Backlog / ideas (unscheduled)
- Gamepad support
- Weather (rain)
- Ruins/loot chests
- Seed entry box on the title screen
- Minimap
- Linux/macOS exports

## Rules for changing the roadmap
- Don't reorder milestones without the owner's approval.
- New ideas go to the backlog first.
- When a milestone completes: tick the boxes, bump the version in `CHANGELOG.md`, tag the release, and update `docs/STATUS.md`.