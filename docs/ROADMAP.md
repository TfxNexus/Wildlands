# Roadmap: 1.0 and beyond

Latest release: `v0.9.0`. The project is at `1.0.0` in development: M10 to M14 are built, and the M11 to M14 playtests are open. History is in `CHANGELOG.md`.

**Direction (D-021, built in M14):** an open-ended survival game. The raft is the way to reach new islands.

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
| Version | Theme | Contents |
|---|---|---|
| 1.1 | Combat | Weapons, armour, durability, more enemies, bosses |
| 1.2 | Seasons and weather | Rain, storms, seasonal changes to scenery and food |
| 1.3 | Farming | Crops, watering, taming animals |
| 1.4 | Underground | Caves, ores, smelting, tool tiers |
| 1.5 | Exploration | Return to earlier islands, controllable sailing, dungeons |

## Backlog
Gamepad, key rebinding, Linux/macOS exports, automated release (GitHub Actions), itch.io page, NPCs or trading (currently a non-goal), multiplayer (non-goal).
