# Roadmap

Latest release: `v0.9.0`. The project version is `1.4.0`: M10 to M14, 1.1 to 1.3 and part of 1.9 (Underground) are built, and their playtests are open. History is in `CHANGELOG.md`.

**Direction (D-030):** a big open-world survival sandbox with no final goal.

**Rules:** one milestone at a time, in order. Each ends playable, passes the tests, is playable from creative mode where it adds content, and gets a tagged release. New ideas go to the backlog.
**[Godot]** = needs the editor. Everything else is VS Code.

Details for every 1.4+ item are in `docs/FEATURE_SPECS.md`. Art and asset sources are in `docs/ASSET_PLAN.md`.

## The plan from here

| Version | Name | Why it sits here | Size |
|---|---|---|---|
| 1.3.x | Stabilise | Untested code should not be built on | S |
| 1.4 | Controls and combat feel | Every later feature uses these controls | M |
| 1.5 | Loot on the ground and chests | Changes how items move, so it comes before new content | L |
| 1.6 | Map, coordinates, waypoints | Self-contained, and needed before caves | M |
| 1.7 | Art and animation | Sets the style before much new art is needed | L |
| 1.8 | Shields and projectiles | Needs the 1.4 controls and 1.5 drops | M |
| 1.9 | Underground | The biggest new system | XL |
| 2.0 | Water life and farming | Uses drops, tools and art from earlier | L |
| 2.1 | NPCs and places worth visiting | Needs farming, ores and fish to trade | L |
| 2.2 | Electricity and automation | Needs ores, smelting and farming to automate | XL |
| 2.3 | Accessories and upgrades | Rewards built on everything above | M |
| 2.4 | Cloud saves | Save format has settled by now | M |
| 2.5 | Multiplayer (optional) | Hardest; decide again when you get here | XXL |

Sizes are relative (S smallest), not time estimates.

## 1.3.x: Stabilise (do first)
- [x] Run all tests on Godot 4.8 (passed 2026-12-25 on Linux)
- [ ] Owner playtest of M11 to M14 and 1.1 to 1.3, in one long session **[Godot]**
- [ ] Fix what the playtest finds
- [ ] Decide the CraftPix repo question before adding more packs (`docs/ASSET_PLAN.md`, D-031)
- [ ] Commit, export, tag

**Done when:** the current game plays without errors and is tagged.

## 1.4: Controls and combat feel
- [ ] New default controls: **E** inventory (and closes any menu), **right click** uses (eat, drink, heal, wear, place, board, open, interact), **Q** drop (active from 1.5) (D-039)
- [ ] Old saved key settings upgrade cleanly
- [ ] Remove the smart aim dotted line; keep the corner marker on the target
- [ ] One swing hits **every** target in its area: creatures and the tree behind them (D-040)
- [ ] Punch with a bare hand or almost any held item: trees, plants, weak built pieces and floors. Rock and ore still need a pickaxe (D-041)
- [ ] Broken built pieces give the item back (replaces **X** take back)
- [ ] I-frames: a short invulnerable window after being hit, with blinking and knockback, so five slimes can't all hit at once (D-042)
- [ ] Update help panel, How to Play, README and tests

**Done when:** you can play with mouse, WASD and E; standing in a pile of slimes hurts once per window; a swing damages a slime and the tree it stands on.

## 1.5: Loot on the ground and chests
- [ ] Drops appear as items in the world, with a small pickup radius kept as a stat (D-043)
- [ ] **Q** drops one from your hand, **Ctrl+Q** the stack; dragging outside the inventory drops too
- [ ] Dropped items merge, survive save and load, and never vanish from a full inventory
- [ ] Chest screen: chest grid and your whole inventory together; **E** or **Esc** closes
- [ ] Chest buttons: sort (name, type, amount), search, take all, deposit all, quick stack to chest, quick stack to inventory
- [ ] Chests store slots, with a save migration (version 6)

**Done when:** every way of getting an item works through drops or the chest screen, nothing is lost or duplicated, and old chests keep their contents.

## 1.6: Map, coordinates, waypoints
- [ ] Zoom the minimap with the scroll wheel over it, with **+ / -** buttons and with a rebindable key
- [ ] Full map (**M**): zoom and drag to pan
- [ ] Coordinates relative to world spawn (spawn = 0, 0), small, under the minimap, **on by default** during play
- [ ] Toggle coordinates on the map screen and in Settings (one shared setting)
- [ ] Waypoints: add here or by clicking the map, name, icon, colour, rename, delete, hide
- [ ] Waypoint list with distance and direction; markers on both maps and at the minimap edge

**Done when:** you can mark your base, walk far away and find your way back using only the map and coordinates.

## 1.7: Art and animation
- [ ] Write the style rules and compare every script-drawn asset against them
- [ ] Redraw or replace: ore rocks, cave entrance, shipwreck, chest, walls and furniture, creatures, hazards, icons that look off
- [ ] Boat turns with the player (4 directions at least), with paddling, bobbing and a wake
- [ ] Animations for: chop, mine, punch, pick, eat, drink, heal, wear, place, break, craft, fish (cast, wait, reel), open chest and door, sleep, hurt, die, item drop and pickup
- [ ] Impact feedback: chips, leaves, sparks and a small shake
- [ ] Owner picks which outside packs to use **[owner]**

**Done when:** no asset looks like it came from a different game, the boat faces where it goes, and each action is recognisable with sound off.

## 1.8: Shields and projectiles
- [ ] Off-hand slot; wood and iron shields; hold right click to block (D-044)
- [ ] One shared projectile system
- [ ] Bow and arrows: hold to draw, release to fire; arrows drop to the ground and can be recovered
- [ ] At least one creature that shoots, so the shield matters

**Done when:** blocking, shooting and recovering arrows all work, and projectiles respect walls and i-frames.

## 1.9: Underground
- [x] A second map layer under the surface, generated from the same seed (D-045)
- [ ] **Shovel**: dig down anywhere on open ground, in stages; a ladder takes you back
- [x] Cave entrances become ready-made ways down, no shovel needed
- [ ] Darkness, **torches** (held and placed). Built: darkness and placed torches
- [x] Ores in tiers, needing a pickaxe of a high enough tier
- [ ] **Furnace** and smelting; anvil; new tool and armour tier. Built: furnace, smelting, copper and gold tools
- [ ] Cave creatures, underground water, at least two cave points of interest
- [ ] Map, coordinates and waypoints work per layer

**Done when:** a trip underground takes preparation (torches, food, gear) and pays off with things the surface lacks.

## 2.0: Water life and farming
- [ ] Fish of several kinds by biome and water size; passive and hostile water creatures
- [ ] Seabed decoration and things to collect from the boat
- [ ] Hoe, seeds, tilled soil, watering, growth stages, harvest
- [ ] At least six crops, new meals; crops keep growing while you are away

**Done when:** a farm can feed you, and the sea has reasons to visit.

## 2.1: NPCs and places worth visiting
- [ ] NPCs with talk, trade and simple requests (D-046)
- [ ] Every existing landmark gets a use
- [ ] New places: village, travelling merchant, shrine, abandoned mine, lookout tower, fishing dock, old workshop
- [ ] Found places are added to the map automatically

**Done when:** each kind of place gives something you can't get by wandering.

## 2.2: Electricity and automation
- [ ] Power sources, wires, switches and lamps
- [ ] Item pipes or conveyors, auto-miner, auto-furnace, sprinkler, auto-harvester
- [ ] Machines catch up correctly when their chunk was unloaded

**Done when:** a built machine line keeps your base supplied without breaking saves or frame rate.

## 2.3: Accessories and upgrades
- [ ] Accessory slots; pickup magnet (larger pickup radius), boots, lamps and similar
- [ ] Permanent or gear upgrades from rare finds

**Done when:** two players with different accessories play noticeably differently.

## 2.4: Cloud saves (free tier only)
- [ ] Choose the service (D-047, owner approval needed for an add-on)
- [ ] Upload and download a slot; handle offline and conflicts; local save stays the default

**Done when:** a save made on one PC continues on another, and the game still works with no internet.

## 2.5: Multiplayer (optional)
- [ ] Decide whether to do it at all
- [ ] Co-op for 2 to 4, host is in charge of the world
- [ ] LAN or direct connect first; online relay second

**Done when:** two players on two PCs can play a session without the world drifting apart.

## Where each request lives

| Request | Milestone |
|---|---|
| Minimap scroll zoom and button | 1.6 |
| Waypoints: create, name, icon, list | 1.6 |
| Coordinates (spawn 0,0; always on; toggles) | 1.6 |
| New art matching the old style | 1.7, then every milestone |
| Torches, furnaces, ores, caves | 1.9 |
| Boat turning and animation | 1.7 |
| Animations for interactions | 1.7 |
| Punching with held items; ores need pickaxe | 1.4 |
| Chest screen, sorting, search, quick stack | 1.5 |
| E for inventory, right click to use | 1.4 |
| Smart aim dotted line | 1.4 |
| Hit creature and tree together | 1.4 |
| Dropped items, pickup radius, Q to drop | 1.5 |
| Shield and blocking | 1.8 |
| I-frames | 1.4 |
| Projectiles, bow and arrows | 1.8 |
| Accessories and upgrades | 2.3 |
| Cloud saves | 2.4 |
| Multiplayer | 2.5 |
| Electricity and automation | 2.2 |
| Farming and gardening | 2.0 |
| Shovel and cave layer | 1.9 |
| Water creatures | 2.0 |
| NPCs and useful POIs | 2.1 |

## Later (unscheduled)
More biomes, seasons and weather, dungeons with bosses, taming animals.

## Before selling
- [ ] Check every asset licence, including CraftPix art in the public repo (D-031)
- [ ] Decide on hand-drawn or commissioned key art
- [ ] Write the store's AI content disclosure

## Backlog
Gamepad, Linux/macOS exports, automated release (GitHub Actions), itch.io page.

---

# Completed milestones

## M10: Foundations (v0.10.0)
- [x] Embed PCK; smoke test on Godot 4.8; split `world.gd`; data files for tiles and biomes; chunked rendering; save migration; owner playtest

## M11: Texture overhaul (v0.11.0)
- [x] Style guide, autotiling, multi-tile objects, ground decoration, particles and light, better animation
- [ ] Owner playtest **[Godot]**

## M12: Biomes and scenery (v0.12.0)
- [x] Climate biomes, per-biome resources and hazards, landmarks, explored minimap
- [ ] Owner playtest **[Godot]**

## M13: Survival stats (v0.13.0)
- [x] Stamina, thirst, temperature, status effects, clothing, cooking, stats screen, balance file
- [ ] Owner playtest **[Godot]**

## M14: Endless survival (v1.0.0)
- [x] Sailing to new islands, rising difficulty, building, chest, death screen, hardcore, save slots, seed entry
- [ ] Owner playtest **[Godot]**

## 1.1: Endless world
- [x] Chunked generation, continuous land with seas, changed cells saved, steerable boat, creative mode
- [ ] Owner playtest **[Godot]**

## 1.2: Inventory and loot
- [x] Slots, stacks, hotbar, equipment, per-item quality, drop tables
- [ ] Owner playtest **[Godot]**

## 1.3: Enemies and combat
- [x] Shared creature system, armour and swords, elites, two bosses, key rebinding
- [ ] Owner playtest **[Godot]**
