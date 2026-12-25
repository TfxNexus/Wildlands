# Roadmap: 1.0 and beyond

Latest release: `v0.9.0`. The project is at `1.0.0` in development: M10 to M14 are built, and the M11 to M14 playtests are open. History is in `CHANGELOG.md`.

**Direction (D-030):** a big open-world survival sandbox with no final goal: a nearly endless map, many items and enemies, long progression. M14 (built) made survival endless across islands; the milestones after 1.0 grow it into that.

Rules: one milestone at a time, in order. Each ends playable, passes the smoke test and gets a tagged release. New ideas go to the backlog.
**[Godot]** = needs the editor. Everything else is VS Code.

## M10: Foundations (v0.10.0)
Do this first: every big feature below depends on it.
- [x] Embed PCK is on for the release (confirmed by the owner)
- [x] Run the smoke test on Godot 4.8 and record the result (122 checks pass on 4.8, Linux headless)
- [x] Split `world.gd` (generator, renderer, lights, gathering, player actions, saving)
- [x] Owner playtest in the Godot editor **[Godot]**
- [x] Data files for tiles and biomes (`tiles.json`, `biomes.json`; add both to the export filter if not under `data/`)
- [x] Chunked rendering: only build what is near the player
- [x] Save migration: convert older save versions instead of rejecting them

**Done when:** the game plays as before, old saves load, and adding a tile needs no change to core logic.

## M11: Texture overhaul (v0.11.0)
- [x] Style guide: palette, outlines, light direction
- [x] Terrain transitions (autotiling) between ground types
- [x] Multi-tile trees and rocks, several variants each
- [x] Ground decoration: grass tufts, pebbles, logs, shells, reeds
- [x] Wind sway, particles (leaves, snow, sand), softer lighting
- [x] Better player, slime and rabbit animation
- [ ] Owner playtest **[Godot]**

**Done when:** every biome is recognisable from a screenshot with the HUD hidden.

## M12: Biomes and scenery (v0.12.0)
- [x] Temperature and moisture noise choose the biome
- [x] Upgrade forest, snow and desert; add swamp, mountains, beach
- [x] Each biome gets its own resource, creature and hazard
- [x] Landmarks: ruins, shipwrecks, caves (entrance only), loot chests
- [x] Minimap that reveals as you explore
- [ ] Owner playtest **[Godot]**

**Done when:** each biome gives a reason to visit it.

## M13: Survival stats (v0.13.0)
- [x] Stamina (sprint, gathering), thirst, body temperature
- [x] Clothing, shelter and campfire affect temperature
- [x] Status effects (poison, cold, well fed)
- [x] Cooking
- [x] Stats screen: current values and lifetime totals
- [x] Balance values in a data file

- [ ] Owner playtest **[Godot]**

**Done when:** each stat forces a real choice and none is just a chore.

## M14: Endless survival (v1.0.0)
- [x] Remove the forced win; the raft travels to a new island
- [x] Difficulty grows with days survived
- [x] Shelter building: walls, doors, floor, bed (sets respawn)
- [x] Storage chest
- [x] Death screen with run summary; optional hardcore mode
- [x] Three save slots, seed entry, README GIFs
- [ ] Owner playtest **[Godot]**

**Done when:** a player has goals of their own after day 10.

## After 1.0
Foundations come first: each one below makes the later content much cheaper.

### 1.1: Endless world
- [x] Generate, keep and draw the map chunk by chunk
- [x] Replace the island falloff (one endless land, or many islands on an endless sea; to decide)
- [x] Coast smoothing and object spacing that give the same result in any load order (`endless_generator.gd`, not in the game yet)
- [x] Save only changed cells, grouped by chunk; rework the minimap, landmarks and water depth
- [x] The raft is a boat you steer (D-034)
- [x] Creative mode for testing and building (D-035)
- [ ] Owner playtest **[Godot]**

**Done when:** you can walk in one direction for a long time without a border or a long load, and returning shows the same place.

### 1.2: Inventory and loot
- [x] Slots and stacks, inventory screen, hotbar (D-036)
- [x] Equipment slots (head, body, feet)
- [x] Items that can carry their own data (stats and quality; no durability, D-037)
- [x] Drop tables with chances and rarities for creatures, slimes and chests
- [ ] Owner playtest **[Godot]**

**Done when:** adding a new item or drop is a data change.

### 1.3: Enemies and combat
- [x] One shared system for slimes and creatures (`creature.gd`)
- [x] Weapons, armour (swords and armour arrived in 1.2; no durability, D-037)
- [x] Elite variants with better drops, then bosses
- [ ] Owner playtest **[Godot]**

**Done when:** fighting something harder is worth it for what it drops.

### 1.4 onwards: biomes and progression
| Theme | Contents |
|---|---|
| Underground | Caves, ores, smelting, tool tiers |
| More biomes | New biomes with their own enemies and loot |
| Farming | Crops, watering, taming animals |
| Seasons and weather | Rain, storms, seasonal changes |
| Dungeons | Structures with bosses and rare loot |

### Before selling
- [ ] Check every asset licence and the CraftPix art in the public repo (D-031)
- [ ] Decide on hand-drawn or commissioned key art (player, main enemies, logo)
- [ ] Write the store's AI content disclosure

## Backlog
Gamepad, key rebinding, Linux/macOS exports, automated release (GitHub Actions), itch.io page, NPCs or trading (currently a non-goal), multiplayer (non-goal).
