# Roadmap

Rewritten 2026-12-27 for a long-term game. Latest release: `v2.4.0`. Some of it still waits for the owner's check (`docs/STATUS.md`). Older milestones are at the bottom, history is in `CHANGELOG.md`.

**Direction (D-030, D-054):** a big open-world survival sandbox with no final goal, where you can cut into the land, build upwards and downwards, and grow a camp into an empire.

**What makes Wildlands its own game (proposed, D-054):** one connected world seen from above. The hill you walk over is the hill you can dig into, the cave you find in it leads down into the deep, and the tower you build on top is just as real.

## Rules
1. One milestone at a time, in order. **Each one ends playable**, passes the tests, and gets a tagged release.
2. Everything new is reachable from creative mode in the same milestone.
3. **No new content in an old style.** From 2.2 on, art that fails the checks in `docs/ART_GUIDE.md` does not ship.
4. New ideas go to the backlog, not into the current milestone.
5. Changes that break saves are grouped, so players are asked to accept a big change rarely (2.3 is the big one).

Sizes are relative (S smallest), not time estimates. **[owner]** = needs the owner's choice or hands. **[Godot]** = needs the editor.

Behaviour is in `docs/FEATURE_SPECS.md`, height and depth in `docs/WORLD_LAYERS.md`, art in `docs/ART_GUIDE.md` and `docs/ASSET_PLAN.md`, known faults in `docs/AUDIT.md`.

## The plan at a glance

| Version | Name | Why it sits here | Size |
|---|---|---|---|
| **Act I** | **Make it feel right** | | |
| 2.0 | Water life | Nearly done. Close it and release | S |
| 2.1 | Feel and fixes | Camera, aim and clipping spoil everything built on top of them | M |
| 2.2 | One look | Every later milestone adds art, so the style comes first | XL |
| **Act II** | **A world you can shape** | | |
| 2.3 | Ground and materials | The one big change to world data. Heights, homes and caves need it | L |
| 2.4 | Creative workshop | Makes building and checking the next milestones much faster | M |
| 2.5 | Heights and ways down | Hills, cliffs, bridges, and caves that start in hillsides | XL |
| 2.6 | Homes and halls | Real building needs materials (2.3) and levels (2.5) | XL |
| 2.7 | Underground reborn | Needs levels and the new art | XL |
| **Act III** | **A living world** | | |
| 2.8 | People and places | Characters need homes, roads and places to live in | L |
| 2.9 | Farming and food | Needs ground you can work, and people who want food | L |
| 3.0 | Your empire | Settlers, jobs, defence and trade on top of 2.6, 2.8 and 2.9 | XL |
| 3.1 | The sea | Boats, seabed and islands | L |
| 3.2 | Power and automation | Needs ores, farms and towns to supply | XL |
| 3.3 | Fighting and gear | Uses heights, levels and every biome | L |
| 3.4 | Weather, seasons, companions | Makes the finished world change over time | L |
| 3.5 | The Core | The deepest level, dungeons and late game | L |
| **Act IV** | **Share it** | | |
| 3.6 | Cloud saves | The save format has settled | M |
| 3.7 | Co-op (optional) | Hardest. Decide again when you get here | XXL |
| 4.0 | Store release | Licences, polish, languages, controller | L |

---

# Act I: Make it feel right

## 2.0: Water life (finish)
- [x] Fish of several kinds by biome and water size
- [x] Passive and hostile water creatures: shoals, turtles, jellyfish, sharks (D-053)
- [ ] **[owner]** Work through the check list in `docs/STATUS.md` (1.5 to 2.0)
- [ ] Fix what the checks find, test the Windows export, tag a release

Farming moves to 2.9. Seabed decoration and collecting from the boat move to 3.1, where the sea gets proper depth.

**Done when:** the current game is checked by hand and released, so 2.1 starts from a known good build.

## 2.1: Feel and fixes
No new content. Numbers in brackets are entries in `docs/AUDIT.md`.

**Camera**
- [x] Wider default view: 640 x 360 (40 x 22 tiles, today 30 x 17) (A-01, D-055)
- [x] Three zoom steps on a key and in Settings: Close (480 x 270), Normal, Far (960 x 540), all pixel-perfect on a 1080p screen
- [x] Menus and HUD keep a readable size of their own, separate from the world zoom
- [x] Creatures appear outside the view at every zoom step (A-02)

**Aim (D-056)**
- [x] What you point at always wins. You can point at any part of a tree, not only its trunk tile (A-03)
- [x] Help only nudges: nearest useful target within one tile of the pointer, never beyond your reach, never behind you (A-04, A-05)
- [x] Ladders, holes and loot chests can never lose to a rock or tree nearby (A-06)
- [x] The real object is outlined: white when it works, red with the reason when it doesn't
- [x] Settings: aim help Off, Light (default), Strong (for keyboard play). Swings in 8 directions

**Clipping**
- [x] The player and creatures get a body width instead of a single point (A-07)
- [x] An object's solid area follows its picture, including its random nudge (A-08)
- [x] Ruins, wrecks and cave mouths are cut into parts that sort on their own, so you walk between the stones (A-09)
- [x] Soft contact shadow under everything that stands or walks

**Odd mechanics**
- [x] Fix every other entry marked 2.1 in `docs/AUDIT.md` (trees that jump when hit, doubled door movement, trees growing back in your yard, holes that can't be filled, sleep that doesn't pass the night, and so on)
- [x] A test for each fixed fault

**Done when:** you can walk round every object without overlapping it, hit exactly what you point at, see trouble coming, and no audit entry marked 2.1 is open.

## 2.2: One look
The biggest complaint about the game today, so it comes before new content. Released in waves, each one playable. Direction and sources: `docs/ASSET_PLAN.md`. Checks: `docs/ART_GUIDE.md`.

**Wave 1: decide and prepare**
- [x] **[owner]** Read the Pixel Crawler terms and settle the source (D-060)
- [x] **[owner]** Choose where art that can't be shared lives (D-061)
- [x] One test scene: player, tree, rock, house corner, chest, slime and wolf side by side (`tests/scenes/look.tscn`)
- [ ] **[owner]** approves the test scene as the reference picture, and the player's new size (30 px)
- [x] One shared palette and `tools/check_art.py` (palette, outline, pixel size, shadow)
- [x] Icons looked up by name instead of column number, in a grid sheet

**Wave 2: people and creatures**
- [x] Player with real 4-direction frames for walk, run, chop, mine, punch, stab, pick, eat, fish, hurt, die
- [x] Poses for blocking, drawing the bow, eating, drinking and healing
- [x] The poses that were still borrowed: digging, filling the waterskin, carrying (watering plants gets its pose with farming, 2.9)
- [x] Two characters to choose from, built from parts so a character maker can follow (D-070)
- [x] Every creature: 4 directions, walk, attack with a wind-up, hurt, die (D-064)
- [x] Bosses drawn at their own size, not enlarged sprites (A-20)

**Wave 3: things you build and find**
- [x] Walls that match the door (A-25)
- [x] Matching floor, bed, chest and stations (the full building system is 2.6)
- [x] New underground: rock, floor, ores, crystals, mine supports (pulled forward from 2.7)
- [x] Hazards and surface ore rocks
- [x] Shipwreck
- [x] Chests, campfire, dug earth, raft check
- [x] Water, coast and ground edges reviewed beside the new art

**Wave 4: icons and interface**
- [x] Every icon redrawn or replaced to one set of rules (`docs/ART_GUIDE.md`)
- [x] The first 150 new icons, made with the recolour tool below (their items come in 2.3 and later)
- [x] Recolour tool: one grey master icon, many materials
- [x] Panels, buttons and slots in the same style

**Done when:** any screenshot could come from one artist, every action is readable with sound off, and `check_art.py` passes on every sheet.

---

# Act II: A world you can shape

## 2.3: Ground and materials
Save version 7, with an automatic upgrade for old saves. D-057, D-075.

- [x] Every tile has three slots: **ground**, **cover** (floor, path, rug) and **object**. `docs/WORLD_LAYERS.md`, section 6. (Levels come with the hills in 2.5, D-075)
- [x] Break any ground with a shovel, pick up the block, and put it down somewhere else: grass, dirt, sand, clay, mud, gravel, snow, ice, stone ground (D-074; the named stone kinds come with their line below)
- [x] Fill water and holes; dig ponds and channels
- [x] Ground blocks in caves too; grass creeps back over bare dirt
- [x] Paths, planks, cobbles and bricks as covers you lay and lift
- [x] Wood kinds from the trees already in the game: oak, birch, pine, palm, mangrove, charred, later glowcap: each with its own log, walls, doors and floors (D-076)
- [x] A use of its own for each wood: palm for boats, charred as fuel and so on (D-079)
- [x] New crafting window: mouse, All tab, search, filters, choose the kind for each ingredient (D-080)
- [x] Stone kinds: granite, limestone, sandstone, slate, basalt, marble
- [x] More metals: tin and bronze, silver, steel (D-081)
- [x] Gems: five kinds, cut at an anvil, and a ring with its own use for each (D-082)
- [x] Fibres and hides: cotton, wool, silk, thick hide, scales; cloth, tunics and vests (D-083)
- [x] Clays: red, white and blue, with brick walls and paving, a jug and a salve (D-084). Full table in `docs/FEATURE_SPECS.md`
- [x] Recipes take "any wood" or a named one
- [x] Tool rules by material: hardness, best tool, level needed

**Done when:** you can dig up a beach, carry it home and lay it as a path, a birch house looks different from a pine one, and an old save opens with nothing lost.

## 2.4: Creative workshop
- [x] The panel is built from the game's data files, so a new item, tile, creature, place or biome appears by itself (D-063)
- [x] Picture grid with search, categories and favourites, instead of text buttons
- [x] Build tools: brush sizes, line, rectangle, fill, replace, pick from the world, copy and paste, undo and redo
- [x] Save a selection as a blueprint file; the same format is used for places in 2.7 and 2.8
- [x] Fly mode, free camera, level up and down keys (hiding roofs moves to 2.6, when there are roofs)
- [x] World controls: time, day length, (weather when there is weather), spawning on or off, growth speed, difficulty
- [x] Creature tools: spawn any kind with options, freeze, follow, clear by kind
- [x] Test rooms: art reference scene, all items, all buildings, all creatures

**Done when:** a small village can be built in creative mode without typing a command or placing tiles one by one, and a test proves that every item, tile and creature in the data files is listed. *Both hold: `tests/workshop_test.gd` (D-085).*

## 2.5: Heights and ways down
The new shape of the overworld. Design: `docs/WORLD_LAYERS.md`.

> Order changed (D-086): hills came first, because nothing needs places on a level of their own until you can go inside a hill.

- [x] A place is x, y and level: caves move from the far south to level -1, with a save upgrade (D-057, D-075, D-089)
- [x] Hills and mountains with up to three levels above the ground, with cliff faces, ramps and ledges you can drop from
- [x] New worlds only: old worlds stay flat but can be dug and built up
- [x] Cliffs can be mined into anywhere; hill interiors open up as you enter (D-097)
- [x] Ladders and stairs on any edge of a hill, and natural ramps on every side (D-087)
- [x] Rope and bridges; walk under and over a bridge (D-098)
- [x] New ways down: hillside caves, sinkholes with daylight falling in, wells, crevasses, hollow trees, mine heads, dug shafts (replaces the lone boulder entrance; D-099)
- [x] Waterfalls and rivers that follow the slope; rivers that run into caves (D-100)
- [x] High ground matters: see further, shoot further, colder peaks
- [x] Map shows height with shading; the level you are on is shown beside the coordinates

**Done when:** you can climb a mountain, enter a cave in its side, come out through a sinkhole, and always know which level you are on without reading any text.

## 2.6: Homes and halls
Replaces today's single wall, door and floor. D-062 (accepted), D-101 (the sets), D-105 (the hammer).

- [x] Matching sets for the materials there are (6 woods, 6 stones, 3 bricks): window, fence, gate and pillar for all, doors for stone and brick, floors for stone. They join up, close rooms and are made in the crafting menu (D-101)

- [x] Hammer: shapes times materials, paid with raw wood, stone and bricks; a whole house from one drag; taller walls that drop while you are inside (D-062, D-105)
- [x] Half walls in all 15 materials: you look and shoot over them (D-113)
- [x] Build with materials from chests, cupboards and barrels nearby (D-114)
- [x] Material sets, the rest: thatch, timber frame, cobble and iron; **drawn together so they match** (D-115). Log is what the six woods are: their walls are round logs
- [x] See a ghost of the piece before placing; drag for a line or a rectangle; undo the last placement; upgrade a wall in place (D-102)
- [x] Rotate a piece: R turns chairs, bookshelves and cupboards; everything else turns or joins up by itself (D-109)
- [x] Roofs for all 15 materials in three shapes, that appear outside and fade when you walk in, and H to hide them in creative mode (D-104)
- [x] Upper floors, stairs in every material, balconies and towers of up to four storeys (D-106)
- [x] Cellars: a room below the house with stairs down from inside it (D-107)
- [x] Rooms are recognised by what is in them (bedroom, kitchen, workshop, hall) and give small bonuses. No 64-tile limit (A-14, D-108)
- [x] Furniture: 60 pieces to start, ten in each of the six woods (D-109)
- [x] Hang things on walls: torches, banners, shelves, trophies (D-110)
- [x] Creatures can damage weak walls at higher difficulty, so stone matters (can be switched off). Night slimes, from day 6 (D-111)
- [x] Twelve starter blueprints, and your own (D-112)

**Done when:** you can build a two-storey stone house with a cellar and a matching door in a few minutes, and want to show it to someone.

## 2.7: Underground reborn
Design: `docs/WORLD_LAYERS.md`, section 5.

- [x] Two full levels down: **Caves** (-1) and **Deeps** (-2) (D-116). The third, the Core, comes in 3.5
- [x] New rock: a different look per region (D-117; dark inside, lit face and rounded edges came in 2.2)
- [x] Caves follow the land above (their look, D-117; plants, ore, creatures and places per region are the task further down): root caves under forest, ice caves under snow, sandstone halls under desert, fungus bogs under swamp, sea caves under coasts
- [x] Deeps regions: glowcap forest, crystal fields, sunless sea, buried city (D-118)
- [x] Shapes worth exploring: halls, winding passages, chasms, underground rivers, bridges (D-119)
- [x] Every region has its own plant, ore and light colour (D-120)
- [x] Every region has its own three creatures (D-121)
- [x] Every region has its own two places (D-122)
- [x] Ten new underground places built from blueprints: houses with rooms, one for each region (D-123). The camp, collapsed mine, shrine, nest, library and forge came with D-122
- [x] Mine carts and rails; lifts between levels (D-124)
- [x] Cave-ins only where the rock looks cracked, never at random (D-125)

**Done when:** two trips in different regions look and play differently, and there is always something to see within two screens.

---

# Act III: A living world

## 2.8: People and places
- [x] Characters with names, looks, a home and a daily routine: farmer, fisher, smith, healer, trader, explorer, hermit, guard (D-046, D-126)
- [x] Talk, trade and simple requests; they remember what you did for them. No dialogue trees (D-127)
- [x] Villages that fit their biome, with roads between them (D-128)
- [x] Every existing landmark gets a use (A-15, D-129)
- [x] At least 20 new surface places: travelling merchant, shrine, watchtower, abandoned farm, fishing dock, standing stones, windmill, bandit camp, giant skeleton, hot spring, old workshop, graveyard and more (D-130)
- [x] Life between places: birds, butterflies, frogs, deer herds, travelling traders, fishing boats (D-131)
- [x] Found places go on the map by themselves, and in a journal (D-132)

**Done when:** walking in any direction brings you to something new within a couple of minutes, and one village feels lived in.

## 2.9: Farming and food
- [x] Hoe, tilled soil, watering, seeds, growth stages, harvest (D-133)
- [x] Twelve crops, six fruit trees, flowers; best soil and biome for each (D-134)
- [x] Crops keep growing while you are away; unwatered crops pause, they don't die (D-133)
- [x] Animals to keep: hens, goats, bees; feed, shelter, produce; manure and compost (D-135)
- [x] Kitchen: cooking pot, oven, 30 meals, preserving (D-136)
- [x] Scarecrows, sprinklers (hand-filled until 3.2), greenhouse (D-137)

**Done when:** a farm can feed you and still leaves something to sell.

## 3.0: Your empire
- [x] Plant a banner to claim land; the settlement grows from camp to village, town and city (D-138)
- [x] Invite settlers from 2.8. They need a bed, food and safety, and choose or are given a job: farm, chop, mine, fish, cook, craft, guard, haul (D-139)
- [x] Shared storage zones: settlers use every chest and station on your land (D-139), and you say what goes where and what they may not touch (D-140)
- [x] Needs and mood kept simple: happy settlers work better, unhappy ones leave (D-141)
- [x] Defence: gates, towers, traps, guards. Raids announced a day ahead, and optional (D-142)
- [x] Trade routes and second settlements, with roads or boats between them (D-143)
- [x] Town projects that change the world: harbour, market, wall, great hall, lighthouse (D-144)
- [x] A map view of everything you own (D-145)

**Done when:** your town runs for several days with you away exploring, and coming home feels like coming home.

## 3.1: The sea
- [x] Seabed you can see through clear water: sand, weed, coral, wrecks; things to collect from the boat (D-146)
- [x] Diving down to the seabed, with air to manage (D-147)
- [x] Boats: canoe, sailing boat, cargo ship; each can be upgraded and has health (D-148)
- [x] Docks, harbours, lighthouses, currents (D-149)
- [x] Island chains with their own creatures; a sea boss (D-150)
- [x] Fishing: react to the bite, then keep the line in the green (D-151)

**Done when:** a sea journey is something you prepare for, and coming back with a full hold pays off.

## 3.2: Power and automation
- [x] Water wheel, windmill, burner, solar, battery; wires, switches, lamps (D-152)
- [x] Conveyors, hoppers, auto-miner, sawmill, auto-furnace, sprinkler, harvester (D-153)
- [x] Doors, lifts, carts and traps run on the same power (D-154)
- [x] Machines catch up correctly when their area was not loaded (D-050, D-155)

**Done when:** a machine line keeps a town supplied without breaking saves or frame rate.

## 3.3: Fighting and gear
- [x] Weapon kinds that play differently: sword, spear, hammer, dagger, bow, crossbow, staff, throwing (D-156)
- [x] Enemy families per biome with roles (rusher, guard, shooter, healer, digger), all with clear wind-ups (D-157)
- [x] More accessory slots: any three of rings, charms, belts, lamp and quiver, and swift boots (D-158)
- [x] Upgrades, enchantments, gear sets; several of the same tool with different stats (A-17, D-159)
- [x] A boss per biome, each with a home you find or build (D-160)

**Done when:** two players with different gear play noticeably differently.

## 3.4: Weather, seasons, companions
- [x] Rain, fog, storms, snowfall, sandstorms, heat; effects on farming, fire, travel and sailing (D-161)
- [x] Four seasons with their own colours, crops and events (can be switched off) (D-162)
- [x] Tame animals: pets that help, mounts, pack animals (D-163)
- [x] World events: meteor, aurora, migration, night of slimes (D-164)

**Done when:** the same valley is worth visiting in every season.

## 3.5: The Core
- [x] Level -3: magma, obsidian, ancient machines, its own metals and creatures (D-165)
- [x] Dungeons made of rooms, with keys, traps and a boss (D-167)
- [x] Portals between places you have built (D-168)
- [x] A collection book: fish, plants, creatures, places, blueprints (D-169)

**Done when:** a player with the best surface gear still has somewhere to be afraid of.

---

# Act IV: Share it

## 3.6: Cloud saves (free tier only)
- [ ] Choose the service (D-047, owner approval needed for an add-on)
- [ ] Upload and download a slot; handle offline and conflicts; the local save stays the default

**Done when:** a save made on one PC continues on another, and the game still works with no internet.

## 3.7: Co-op (optional)
- [ ] **[owner]** Decide whether to do it at all (D-048)
- [ ] 2 to 4 players, the host is in charge of the world; LAN or direct connect first, online relay second

**Done when:** two players on two PCs can play a session without the worlds drifting apart.

## 4.0: Store release
- [ ] Check every asset licence once more; settle the CraftPix question for good (D-031, D-061)
- [ ] Write the store's AI content disclosure; decide on hand-drawn or commissioned key art
- [ ] First hour: gentle guidance, difficulty options, good defaults
- [ ] Controller support, text size, colour-blind options, Vietnamese and other languages
- [ ] Sound and music per biome and per level
- [ ] Trailer, store page, demo

**Done when:** a stranger can buy it, start it and still be playing an hour later without help.

---

## Where each request lives
From the owner's message of 2026-12-27.

| Request | Where |
|---|---|
| Inconsistent art style | 2.2, D-060, `docs/ART_GUIDE.md`, `docs/ASSET_PLAN.md` |
| Clipping when standing over props | 2.1 (A-07 to A-09) |
| House building unsatisfying, few options for an empire | 2.6, then 3.0 |
| Door doesn't match the wall | 2.2 wave 3, then full sets in 2.6 |
| Game feels too zoomed in | 2.1, D-055 |
| Mechanics wired oddly | `docs/AUDIT.md`, mostly 2.1 |
| Large amount of icons | 2.2 wave 4, then a batch in every milestone |
| Creative mode overhaul | 2.4, D-063 |
| Sloppy animations | 2.2 wave 2, D-064 |
| Smart aim | 2.1, D-056 |
| New places and characters other than mobs | 2.8, then 3.0 |
| Cave and underground rework | 2.5 (ways in), 2.7 (what is there), 3.5 |
| More types of everything, more than one wood | 2.3, then every milestone |
| Ground you can break, pick up and place | 2.3 |
| How overworld and caves connect | 2.5, `docs/WORLD_LAYERS.md` section 4 |
| More height than one surface | 2.5 and 2.6, `docs/WORLD_LAYERS.md` |

Earlier requests that are still to come: farming 2.9, NPCs 2.8, electricity 3.2, accessories 3.3, cloud saves 3.6, multiplayer 3.7.

## Backlog (not scheduled)
Linux and macOS exports, automated releases (GitHub Actions), itch.io page, photo mode, custom world settings, player-made blueprints to share, museum, minigames at festivals, data packs.

---

# Completed milestones

## 1.4 to 1.9 (all in the 2.2.0 release)
Boxes marked done passed the tests on Linux. The owner's hand checks are listed in `docs/STATUS.md`.

- **1.4 Controls and combat feel** (checked by the owner): E inventory, right click uses, one swing hits everything, punching, safe window after a hit (D-039 to D-042)
- **1.5 Loot and chests:** drops in the world, Q to drop, chest screen with sort, search and quick stack (D-043)
- **1.6 Map:** zoom, pan, coordinates, waypoints (D-051)
- **1.7 Art and animation:** new raft (approved), character, action animations, impact feedback, many redrawn icons. Its goal of one consistent style was **not** reached and moves to 2.2
- **1.8 Shields and projectiles:** off-hand shields, bow and arrows, spitter slime (D-044)
- **1.9 Underground:** shovel, torches, ores, furnace, anvil, gold gear, bats and spiders, lakes, mines and grottos, map per layer (D-045). Reworked in 2.5 and 2.7

## Released

| Milestone | Contents |
|---|---|
| M10 Foundations (0.10) | Data files for tiles and biomes, chunked drawing, save upgrades |
| M11 Texture overhaul (0.11) | Autotiling, large objects, decoration, particles, light |
| M12 Biomes and scenery (0.12) | Climate biomes, resources, hazards, landmarks, minimap |
| M13 Survival stats (0.13) | Stamina, thirst, temperature, effects, clothing, cooking |
| M14 Endless survival (1.0) | Difficulty, building, chest, death screen, hardcore, slots |
| 1.1 Endless world | Chunked generation, seas, steerable raft, creative mode |
| 1.2 Inventory and loot | Slots, stacks, hotbar, equipment, quality, drop tables |
| 1.3 Enemies and combat | Shared creature system, armour, elites, two bosses, key rebinding |
| 1.3.x Stabilise | Tests on Godot 4.8, owner playtest of M11 to 1.3 |
