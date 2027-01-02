# Architecture

How the code works **today** (project version 1.7.0, with 1.4 to 1.9 and the water half of 2.0 built). If you change structure, update this file. The reasons behind choices are in `docs/DECISIONS.md`.

## 1. File map

Scripts live in the project root. `title.tscn` is the start scene and `main.tscn` is the game.

| Area | Files |
|---|---|
| Hands | `hand_controls.gd` (mouse, hotbar keys), `aim.gd` (what your hands act on, aim help), `aim_marker.gd` (the outline), `hand_effects.gd` (swing, cracks), `bag_menu.gd`, `inventory.gd` |
| Creative | `creative.gd` (cheats, travel, creatures, free camera), `creative_menu.gd` (panel, lists straight from the data), `creative_tries.gd` (the page "Try out": one line per thing to try, with its explanation), `creative_pictures.gd` (its pictures), `build_tools.gd` (mouse tools, undo), `build_bar.gd` (their buttons), `blueprint.gd` (copies and files), `showrooms.gd` (test rooms) |
| World | `world.gd` (tile data, wiring, night, combat), `world_map.gd`, `endless_generator.gd`, `heights.gd` (level of every cell, from the seed), `cliffs.gd` and `hills.gdshader` (draw them, one rectangle per chunk), `ledges.gd` (hopping down), `world_generator.gd` (old islands), `chunk_renderer.gd`, `tile_defs.gd`, `tile_art.gd`, `landmarks.gd` (big places, cut into parts by `data/places.json`), `bodies.gd` (who fits where), `contact_shadow.gd`, `minimap.gd`, `map_screen.gd`, `map_view.gd`, `waypoints.gd`, `hazards.gd`, `ambient_particles.gd`, `campfire_lights.gd`, `day_night.gd` |
| Old places | `old_places.gd` (rune stones and their puzzles, old plans, salvage, what fills up again; `landmarks.old`) |
| Places on the surface | `surface_places.gd` (24 kinds: where they are, their pictures, what each is for, guards, the merchant; `landmarks.places`), `data/surface_places.json`, `data/place_things.json` |
| Life between places | `small_life.gd` and `critter.gd` (birds, butterflies, frogs; `data/small_life.json`), `wayfarers.gd` (sends out `traveller.gd`, with a mule, and `boatman.gd`; they are `Person`s without a home in `people.gd`), herds in `animal_spawner.gd` and `animal.gd` |
| Kept animals | `keeping.gd` (`world.keeping`: houses, troughs, hives, feeding, young, taming; `GameState.kept` and `GameState.stalls`), `data/keeping.json`, `pet.gd` (the picture of one near you), `bees.gd`; tiles with "keep" show what `keeping.column()` says |
| Kitchen | `kitchen.gd` (`world.kitchen`: pot and oven open the crafting menu, drying racks in `GameState.racks`, `spoil()` at dawn if the setting `food_spoils` is on); meals are recipes on the tab "Meals" with a "shelf"; what they do is "boon" in `data/items.json`, kept in `SurvivalStats.boon` |
| Power | `power.gd` (`world.power`: what makes, carries, keeps and uses power; wires in `GameState.wires`, machines in `GameState.power`; `advance()` runs for all lines wherever you are and while you sleep; `share(cell)` is how much of its need something gets). "power" in `data/tiles.json` says what a tile does. Lamps shine through `campfire_lights.gd` |
| Machines | `machines.gd` (`world.machines`: conveyors in `GameState.belts`, machines and hoppers in `GameState.machines`; `advance()` runs in steps of 0.25 s for all of them wherever you are; `hand_to()` puts one thing into a conveyor, chest, machine or burner). "machine" and "reach" in `data/tiles.json`. Wires and conveyors are both "lines": `building.line(id)` gives who lays them (`lay`, `undo`, `place`, `line_problem`, `line_picture`, `is_node`, `use`) |
| Powered things | Doors and plates in `power.gd` (`_move_doors()` swaps the tiles ELECTRIC_DOOR and ELECTRIC_DOOR_OPEN, `_step_on_plates()`), electric rails in `carts.gd` (`electric()`, `_send_off()`), shock traps in `defence.gd`, goods in lifts in `machines.gd` (kind "lift") and `lifts.gd` (`far_end()`). `Power.def_in()` also looks at the cover of a tile, for rails under a cart; `_asks()` says what takes power now. What must go on far away reads `GameState.places`, not `get_tile()`, which would load the land (`Carts._tile()`, `_put()`). Carts on their way are saved in `GameState.rolling` |
| Help for fields | `field_things.gd` (`world.field_things`: sprinklers with their water in `GameState.sprinklers`, scarecrows, the crows they keep away, drawn as `critter.gd`). Glass is a wall and a roof (`roofs.gd`); what it does for a crop is `farm.under_glass()` |
| Settlement | `settlement.gd` (`world.settlement`: land, ranks, the border; `Settlement.at()` and `owns()` for any cell; `GameState.settlements` and `rolled_up`), `settlement_menu.gd` (its page), `data/settlement.json` (ranks, needs, names) |
| Settlers | `settlers.gd` (`world.settlers`: moving in, beds, needs, the chests of a town, time, one map for walking; `GameState.folk`), `jobs.gd` (one function per job, works on saved things only), `settler.gd` (a `Person` who goes to where the job is), `settler_card.gd` (needs and job buttons, in `settlement_menu.gd` and `talk_menu.gd`), `data/jobs.json`. `people.everyone()` is every home with someone in it, settlers included; ask that, not `homes.all`, where someone lives |
| Mood | `moods.gd` (static: `parts`, `aim`, `feel`, `face`, `has_wish`, `sum_of`; everything is in the entry in `GameState.folk`), `data/moods.json` (numbers, wishes, words), `assets/art/moods.png`. Shown by `settler_card.gd`, `settlement_menu.gd` and over heads in `settler.gd`. `favors.gd` lifts it with every gift, talk or favour |
| Stores | `store_rules.gd` (what each chest is for and what is locked: `GameState.store_rules`, `GameState.kept_items`; `kind_of(item)`), `data/stores.json` (the kinds; a new item that lands in `other` fits only in chests for anything), `rule_picker.gd` (the window in `storage_menu.gd`), `stores_page.gd` (third page of `settlement_menu.gd`). Settlers reach chests only through `settlers.gd`: `stock` (what they may use), `everything` (all there is), `places_for`, `store`, `fetch`, `tidy`, `zone`, `why_full` |
| Defence | `defence.gd` (towers and traps, by the keys `tower`, `reach` and `trap` in `data/tiles.json`; arrows in `GameState.towers`), `raids.gd` (when one comes, the map raiders walk on, the count while you are away; `GameState.raid`, `raid_next`, `raid_last`), `data/raids.json`, `raider.gd` (one of them; lives in the list of `enemy_spawner.gd` but is not saved there), `defence_page.gd` (page of the banner). Guards: `settler.gd` |
| Trade | `trade.gd` (routes in `GameState.routes`: legs, goods, prices, the lines on the map), `trade_ways.gd` (looks for the way on blocks of 4 x 4 tiles, a part each frame), `data/trade.json`, `trade_page.gd` (page of the banner), `carrier.gd` and `cargo_boat.gd` (who you meet; made by `wayfarers.gd`). Tiles with the key `trade` open the page |
| Great works | `works.gd` (`GameState.works`: what is given and how far it is; the ground, pictures and solid boxes of each, the wall round the land, the lamp, traders at the market), `data/works.json` (materials, work, what each gives), `works_page.gd` (page of the banner), `market_trader.gd`. Others ask `Works.has(town, kind)` or `Works.gift(...)` |
| What you own | `holdings.gd` (gathers settlements and outposts from `GameState.places`, tells how things are, piles up icons for a zoom), `holdings_page.gd` (the page "Yours" of the full map); `map_view.gd` draws the icons |
| Seabed | `seabed.gd` (`world.seabed`, a node in the holder of the ground, over the deep water and under all land: what lies where, from the seed; sandbanks, sunken ships, taking and growing back; `GameState.seabed` holds only what you took), `data/seabed.json`; `chunk_renderer.gd` asks `is_bank()` before it paints deep water |
| Diving | `diving.gd` (`world.diving`): going under and coming up, air, and the look under water. `GameState.diving` is true only together with `boating`, so everything that needs dry land is already off; positions stay cells of the surface (level 0). Under water the order is by `z_index`: floor 11 (covers all land, roofs and birds), things and sea creatures 12, you 13, murk 14, bubbles and the raft's shadow 15. Two shaders read one small map with a pixel per tile (water, light). `seabed.gd` `below()` says what only divers find; under water it is dark for torches; air is in `survival_stats.gd` (`breathe()`), swimming in `player.gd` (`_swim()`) |
| Boats | `boats.gd` (`world.boats`): `GameState.boats` (kind, place, health, what is built in, hold) and `GameState.boat`, the one you are on (0 on the raft); launching, boarding, going ashore, harm (`takes()` is asked first in `world._take_hit()`), repairs, sinking. `boat_picture.gd`: the layers of a picture; `boat.gd` shows it under the player, `Boats.Lying` where nobody is on it. `boat_menu.gd`: its page; `storage_menu.gd` `open_hold()`. Speed and drift are in `player.gd`, where a hull fits in `Boats.fits()` (one box for all directions, so turning never gets it stuck). Rocks in the sea come from the seed in `seabed.gd` (`rock_at()`). `boat_defs.gd` reads `data/boats.json`; it names no GameState, because `boat.gd` needs it |
| Docks, lighthouses, currents | `docks.gd` (static): the rules and the picture of the tile DOCK, a cover on WATER; `world.is_wet()` is true under one, so the depth of the sea stays as it was. `build_drag.gd` lets each board follow the one before. `beacons.gd` (`world.beacons`): old lighthouses from the seed, one at most per region, `GameState.beacons` holds the lit ones; `seabed.gd` asks it where rocks belong, and `Seabed.blocks()` is rocks and lighthouses together. `currents.gd` (`world.currents`, child of `seabed`): `flow()` from a noise, `push()` for `player.gd`. Harbours: `haven()`, `unload()` and `advance()` in `boats.gd` |
| Island chains, kraken | `island_chains.gd` (`generator.chains`, knows nothing of the game state): where chains lie, and `shaped()`, which bends the elevation before the generator picks a tile; `heights.gd` asks `lowers()` so there are no hills. What grows there: "isles" in `data/climate.json`. `isles.gd` (`world.isles`): `kind_at()` for `animal_spawner.gd` ("isle" in `data/creatures.json`), map and journal. `kraken.gd` extends `Boss`, its arms are `kraken_arm.gd`; what can be hit is `bosses.targets()`. "sea" in `data/bosses.json` marks a boss that is called from a boat |
| Fields | `farm.gd` (tilling, seeds, watering, growth, harvest; `GameState.farm`), `data/crops.json`, fruit trees on tile ORCHARD, soil from "till" in `data/tiles.json`; drawn by `chunk_renderer.gd` (`_set_crop`, and `_cover_at` for dry and wet soil) |
| Found places | `discoveries.gd` (what is found, their icons; `GameState.found`, `data/journal.json`, `data/map_icons.json`), drawn by `minimap.gd` and `map_view.gd`, listed by `journal_menu.gd` (J) |
| People | `villages.gd` (squares with homes around them), `roads.gd` (between villages, with bridges and signposts), `homes.gd` (who lives where, and their houses; planned by `landmarks.gd`), `people.gd` (brings them in while you are near), `person.gd` (one of them: day, walking, sleeping, coming with you), `favors.gd` (hearts, trade, gifts, requests, what they remember), `talk_menu.gd` (the window). Data: `data/people.json`, `data/homes.json`, `data/villages.json`, `data/talk.json` |
| Collection book | `collection.gd` (what can be found, what you found, prizes; `GameState.collected` and `GameState.prizes`, `data/collection.json`), shown by `collection_menu.gd`. Creatures, places and plans come from their own data, so new ones are in the book by themselves; **a new fish or plant has to be added to `data/collection.json`** (`collection_test.gd` reminds you) |
| Underground | `caves.gd` (going down and up), `carts.gd` (rails, and carts you ride or push), `lifts.gd` (lifts between levels), `portals.gd` (portals from any level to any other, D-168: `GameState.portals`, `go()`) and `portal_menu.gd` (their page), `cracks.gd` (where rock is cracked) and `cave_ins.gd` (how it comes down), `cave_generator.gd` (cave tiles), `deep_generator.gd` (the Deeps, level -2, and the shafts down to them), `core_generator.gd` (the Core, level -3, D-165; `magma.gdshader` draws its magma, `caves.gd` wakes the ancient forge and cools magma), `dungeon_generator.gd` (level -4, D-167: at most one dungeon in each area of 64 tiles, and the gates to them), `dungeon_plan.gd` (puts the rooms of `data/dungeons.json` together and deals out the keys; `reach(keys)` says what can be reached), `dungeons.gd` (playing one: keys, guards, traps, boss, saving) and `dungeon_keys.gd` (the keys under the map), `cave_kinds.gd` (which kind of cave is where; both generators have tables `PLANTS`, `RICH` and `RICH_GEMS` for what is own to each region, `cave_regions.gd` has its light), `cave_places.gd` (the special places from `data/cave_places.json`; both generators have their own `places`, ask `map.generator.places_of(cell)` or `caves.place_at(cell)`), `data/cave_blueprints.json` (those with rooms, made by `tools/make_cave_rooms.py`; their floors are in `WorldData.floors`, their lamps in `WorldMap._furnish`), `place_guards.gd` (who lives in them), `chasms.gd` (rivers, chasms and old bridges through both, from `world_gen` 13; drawn by `_dress_span` and `_chasm_region` in `chunk_renderer.gd`, crossed with `bridges.gd`, fallen into through `ledges.gd`), `cave_regions.gd` (the kinds of cave by the land above, and the shader that paints them; a second one, `world.deep_regions`, does the Deeps, whose regions `deep_generator.gd` decides; ask `world.regions_of(cell)`), `levels.gd` (which level a cell is on), `interior.gd`, `opened.gdshader` (tunnels in hills) and `veil.gdshader` (dims the land outside while you are in one), `bridges.gd` (rope bridges), `caves.gd` (ways down and the daylight in them), `rivers.gd` (rivers, waterfalls and river caves) |
| Player and items | `player.gd`, `boat.gd` (how the raft looks: heading, paddle, bob, wake), `impacts.gd` (chips, leaves, sparks, camera shake), `shield.gd` (off-hand blocking), `archery.gd` (drawing the bow), `gear.gd` (what sets one piece of gear apart: quality, upgrades, enchantment; sets; from `data/gear.json`), `forge.gd` and `forge_menu.gd` (the work at an anvil and its page), `families.gd` (enemy families and roles from `data/families.json`), `foe.gd` (one of them: dash, shield, healing, digging, helping the pack; slimes and spitters are still `enemy.gd` and `spitter.gd`), `weapon_defs.gd` (the kinds of weapons and their numbers, `data/weapons.json`; safe to name anywhere), `weapons.gd` (every hit on a creature: who stands in reach, stamina, stuns, shots, the special move, and its marks; `World._on_player_attacked()` goes through `strike()`), `projectile.gd` (anything that flies), `spitter.gd` (the slime that shoots), `digging.gd` (shovel and pickaxe on the ground), `ground_blocks.gd` (which block a ground gives, laying blocks, water running into pits; what lies below laid ground is in `GameState.laid`), `player_actions.gd` (eat, heal, craft), `gathering.gd`, `fishing.gd` (wait, bite, fight) with `fishing_view.gd` (float, "!" and bar), `inventory.gd`, `item_defs.gd`, `crafting.gd` |
| Survival | `survival_stats.gd` (stat rules), `survival.gd` (temperature, shelter, clothing, water, sprint), `balance.gd` |
| What is on every tile | `world_data.gd`: ground, cover and object per tile, and the save rows; `world.gd` passes on `get_tile()` (the topmost thing), `ground_type()` and `cover_at()` |
| Kinds of wood and stone | `materials.gd` (what a tree or rock gives); `Crafting.ingredient()` decides what goes in for each ingredient, for the menu and for crafting alike; `picked` and `step_kind()` hold what the player chose; `"best"` and `"also"` in a recipe give a kind its own use; `made_from()` says what one kind becomes; `"way_of"` marks another way to make the same thing |
| Building and run | `building.gd` (place, swap, break, rooms, beds), `hammer.gd` (shape and material, prices, whole houses) and `hammer_bar.gd` (its bar), `furniture.gd` (which way pieces face, turning, sitting), `hangings.gd` (what hangs on walls), `siege.gd` (slimes that gnaw through wood), `tools/draw_sets.py` (looks of thatch, timber, cobble and iron), `stores.gd` (what the hammer can use: your bag and chests nearby), `plans.gd` (whole buildings to put down, from `data/plans.json` or your own copies), `storeys.gd` (upper floors, stairs, what holds them, how they are seen; their tiles are in `Heights.decks` like bridges), `cellars.gd` (a room below a house), `rooms.gd` (what kind of room it is and what is missing), `build_drag.gd` (drag many pieces, preview, Ctrl+Z; `aim_marker.gd` draws it), `roofs.gd` (roofs over closed rooms, in `GameState.roofs`, bent over the walls from `roofs.png`), `sleeping.gd` (skip the night), `run_flow.gd` (sailing, death, respawn, hardcore autosave), `difficulty.gd` |
| Creatures | `enemy.gd`, `enemy_spawner.gd` (slimes), `animal.gd` (flees, hunts, shoots or sleeps, all from `data/creatures.json`), `animal_spawner.gd` (which one, by biome and underground by region), `water_creature.gd`, `water_life.gd` (shoals, turtles, jellyfish, sharks; `data/water_creatures.json`) |
| Saving | `game_state.gd` (autoload `GameState`), `save_system.gd`, `run_saver.gd`, `totals.gd`, `game_settings.gd` |
| Inventory and chest buttons, search, filter, tooltip | `slot_tools.gd` |
| Chest contents | `chest_slots.gd`: a list of `[id, count, quality]` slots per chest |
| Loot on the ground | `drops.gd` (saved through `run_saver.gd`) |
| Look of the menus: every frame, button, slot and bar, and the theme | `ui_style.gd` (pieces from `assets/art/ui.png`) |
| UI | `title_screen.gd`, `hud.gd`, `craft_menu.gd` (kinds on the left, recipes grouped by what is missing, search, stations), `craft_details.gd` (the chosen recipe and what to do next), `sources.gd` (where to find what can't be crafted, from `data/sources.json`), `pinned_recipe.gd` (the pinned recipe under the map), `menu_parts.gd` (buttons, chips and headings both big menus share), `storage_menu.gd`, `pause_menu.gd`, `settings_panel.gd` (tabs; its `PAGES` list every option) with `setting_row.gd` (slider, switch or choice), `screen_filter.gd` (over everything: brightness, colourblind help, frame rate; `apply_settings()`), `backdrop.gd` (blur behind menus), `menu_icons.gd`, `stats_screen.gd`, `menu_list.gd`, `audio.gd`, `view_zoom.gd` (zoom steps, interface size, camera lean; tells spawners and the chunk renderer where the view ends) |
| Data | `data/`: `tiles`, `items`, `recipes`, `creatures`, `water_creatures`, `bosses`, `drops`, `fish`, `balance`, `climate`, `biomes` (older maps) |
| Character | `character_art.gd` stacks a look (names from `data/characters.json`) and the worn items into one sheet; `player_look.gd` shows it and the held item; `data/character_poses.json` says where the head and hand are in each pose |
| Icons | `icons.gd` looks up item and status icons by name (`data/icons.json`, `pack/icon_grid.png`) |
| Art checks | `tests/scenes/look.tscn` (reference scene), `tools/check_art.py`, `tools/make_palette.py`, `tools/build_icons.py` |
| Tools and tests | `tools/generate_art.py`, `tools/import_assets.py`, `tools/generate_audio.py`, `tools/generate_underground.py`, `tools/import_art_17.py`, `tools/draw_gear.py` (with `draw_items.py`), `tools/draw_fibres.py`, `tools/import_pixel_crawler.py`, `tools/draw_walls.py`, `tools/draw_hazards.py`, `tools/draw_creatures.py`, `tools/draw_soils.py`, `tools/draw_paths.py`, `tools/draw_houses.py`, `tests/` (38 files, among them `workshop`, `view`, `water_life`, `smoke`, `controls`, `creative`, `cave`, `endless`, `endless_world`, `drops`, `impact`) |

## 2. Runtime scene tree

```
Main (Node2D, y_sort_enabled)          world.gd
├─ TileMapLayer ground   z=-2          animated water
├─ TileMapLayer shore    z=-1          coast foam
├─ Node2D holder         z=-2          deep water and one layer per land terrain
├─ TileMapLayer decor    z=-1          tufts and pebbles, hazards, laid floor
├─ Sprite2D × N                        trees, rocks, plants, walls, furniture (y-sorted)
├─ Sprite2D × N                        landmarks and chests
├─ TargetMarker          z=10
├─ Player                              sprite, attack swipe, light, Camera2D
├─ Hud, PauseMenu, CraftMenu, StorageMenu, StatsScreen, Minimap   (CanvasLayers)
├─ DayNight (CanvasModulate)
├─ EnemySpawner, AnimalSpawner, WaterLife, Hazards, Fishing, AmbientParticles, Survival, GameAudio
└─ Enemy × N, Animal × N, WaterCreature × N (z=-1), PointLight2D per campfire
```

Everything below `Main` is created in code.

## 3. How it works

### World
- Cells are 16 px, held in `world._grid` (cell → tile id). Drawing is in 16-tile chunks.
- New games (`world_gen` 4) are endless: `WorldMap` fills `_grid` from `EndlessGenerator` when a cell is first asked for, re-applies `GameState.places` (through `world_data.gd`), and drops far chunks. Older saves have a whole 192 × 192 island in memory (`world.map == null`).
- `WorldGenerator` builds it from the seed using `data/climate.json` (temperature, moisture, height). `GameState.world_gen` keeps older saves on older rules (`data/biomes.json`). Coasts are smoothed and objects are spaced out so they never touch.
- `Landmarks` places ruins, wrecks, caves and chests from the seed. They are not tiles.
- Ground is drawn on a grid shifted by half a tile, which gives round coasts and borders.
- `set_tile()` is the only way to change a cell. It records the change, redraws and emits `tile_changed`.
- `ground_type()` is the ground under anything built. Use it for terrain and biome.
- `is_walkable()` is for the player. Slimes and animals use `is_open_to_creatures()`, which also excludes doors.

### Underground
- **Levels (`levels.gd`, D-089):** 0 is the surface, -1 the caves, -2 the Deeps (D-116), -3 the Core (D-165; -4 the dungeons (D-167; no shaft, lift or chasm gets there, only `dungeons.enter(door)`; `is_dungeon()`); `Levels.is_cave()` is true for all four, `is_deep()` from the Deeps down, `is_core()` for the Core and the dungeons, `Levels.layer()` says which map a cell is on), 1 to 4 the insides of hills and the decks of bridges (D-097, D-098; `world.in_hill()` tells which: ask `heights.real(cell)` for the true cell, `world.sees()` and `world.apart()` for who meets whom). A cell carries its level inside it (cave cells are stored `Levels.DEPTH` rows further on), so dictionaries of cells never mix levels. Positions are the real ones and the same on every level; `world.level` is the level of the player and of all that moves. Convert with `world.world_to_cell()` and `world.cell_to_world()`, never with `ground.map_to_local()`. Go up or down through `creative.teleport(cell)` or by setting `world.level` before the position. Anything new with a position must stay on its level: see `_on_level_changed()` in `world.gd`.
- `CaveGenerator.EDGE` (row 16,384) is where the surface ends and cave rows begin. Real levels replace this in 2.3 (D-057).
- `Caves` moves the player between a cave mouth and its ladder, and tells the clock and slime spawner when you are under.
- Ore tiles carry a `tier` in `tiles.json`; the pickaxe must be at least that good. Furnace recipes need a furnace nearby.

### Building
- Placeable items are listed in `Building.PIECES`, and their tiles have `"built": true` in `tiles.json`.
- Placing fills the cover or object slot of the tile (`world_data.gd`); breaking empties it, shows what is below and returns the item (`Building.strike()`, hits in `Building.HITS`).
- A room is a space of at most 64 cells closed by walls and doors. Nothing spawns in one, and it counts as indoors for temperature.
- Walls choose one of 16 pictures from their neighbours. Doors draw open while you stand in them.

### Survival and difficulty
- `SurvivalStats` holds the rules that don't need the world; `Survival` works out the temperature around the player. Numbers are in `data/balance.json`.
- Difficulty level = (day − 1) + 3 × (island − 1). It sets the slime count, health and spawn rate, and the damage of slimes and animals. Level 0 matches day 1.

### Sailing, death and respawn
`RunFlow` changes `GameState`, sets `pending_load` and reloads the scene, so the next `world._ready()` builds the new situation the same way it loads a save.

### Saving
- JSON, save version 8 (rows start with x, y, level). Slots are `user://save.json` (slot 1), `save_2.json` and `save_3.json`.
- Stored: seed, map rules, clock, player, stats, clothing, inventory, changed tiles, bush and tree timers, slimes, explored map, opened chests, run totals, island, hardcore, bed, ground under buildings and chest contents.
- The world is regenerated from the seed, then the changes are applied. `SaveSystem._migrate()` upgrades saves from version 2 on.
- All-time totals are in `user://totals.json` and settings in `user://settings.cfg`. A new setting is a variable and a line in `SAVED` (`game_settings.gd`), a row in `SettingsPanel.PAGES` and a picture in `tools/draw_menu_icons.py`; `settings_test.gd` checks that none is missing.

### Input
`Player._setup_input()` registers the actions (D-004) from `keybinds.gd`, which also converts older saved keys (`upgrade()`). E on another screen closes it (`bag_menu.gd`). The keys are listed in `README.md`.

## 4. Conventions

- `snake_case` for variables, functions and files; `PascalCase` for classes and enums; `UPPER_SNAKE` for constants
- Private members start with `_`. Use static types. Tabs for indentation (`.editorconfig`)
- **Signals up, calls down.** Game data goes in `data/*.json`. Saved state lives in `GameState`
- One job per script; split a file when it passes about 300 lines (`world.gd` is over this)
- Commits and releases: `docs/WORKFLOW.md`

## 5. How-tos

**Add a tile type**
1. Add it to `data/tiles.json` with the next free id. Ids are stored in saves: never renumber them.
2. Add the art (`tools/generate_art.py`, see `docs/ART_GUIDE.md`).
3. To generate it on maps, add it to `data/climate.json` and bump `SaveSystem.WORLD_GEN` (this changes existing seeds, D-024).
4. Append it to `enum T` in `world.gd` (the smoke test checks that the two match).

**Add an item or recipe:** add it to `data/items.json` (plus `tools/icons/<id>.png`, then run `tools/build_icons.py`) and `data/recipes.json`.

**Add a placeable piece:** also add it to `Building.PIECES` and give it a tile with `"built": true`.

**Add an input action:** register it in `Player._setup_input()` and list it in `README.md`.

## 6. Performance notes
- The endless map generates one chunk per frame ahead of the player. Old islands are generated whole at startup.

## 7. Where it is heading (D-054)
Not built. Behaviour is in `docs/FEATURE_SPECS.md` and `docs/WORLD_LAYERS.md`. New file names are suggestions.

| Version | Change to the code |
|---|---|
| 2.1 | Built: `view_zoom.gd`, `aim.gd`, `bodies.gd` (body boxes), landmarks split into parts |
| 2.2 | Built: creature sheets with 4 directions and attack phases (`creature.gd`); held-item sprites |
| 2.3 | `world_data.gd` as the only door to tiles: `(cell, level)` and three slots; `data/materials.json`; save version 7; `TileDefs` split into ground, cover and object |
| 2.4 | Built: `creative_menu.gd` from the data files, `build_tools.gd`, `blueprint.gd`, `showrooms.gd`; `world.set_place()` for all layers of a tile and `world.change_together()` for many tiles at once |
| 2.5 | Built: `heights.gd`, `cliffs.gd`, `ledges.gd`, `WORLD_GEN` 11, `slope.gd` (one way up, in px: ask `heights.slope_at()` and `height_at()`; move things with `bodies.carry()`), `ground_blend.gd`, `hills.gdshader`. Ask `world.heights` about levels: `at()`, `is_slope()`, `way()` (ramp, ladder or stairs), `joined()`. To come: `level_view.gd` (one per shown level) taken out of `chunk_renderer.gd`; `cover_fade.gd` |
| 2.6 | `building.gd` becomes shapes times materials; `rooms.gd`; `station.gd` (fuel, queue) |
| 2.7 | `cave_generator.gd` replaced by regions in `data/regions.json`; places from blueprints |
| 2.8 | `person.gd`, `data/people.json`, `surface_places.gd` |
| 2.9 | Built: `farm.gd` with crops, trees, flowers and soils; `keeping.gd` with animals, bees and what they give; `kitchen.gd` with racks, spoiling and the meals' stations. `field_things.gd` with sprinklers, scarecrows and crows |
| 3.0 | Built: `settlement.gd`, `settlers.gd`, `jobs.gd`, `moods.gd`, `store_rules.gd`, `defence.gd`, `raids.gd`, `trade.gd`, `works.gd`, `holdings.gd`. No `away_work.gd`: work far away follows the same rules (D-139) |
| 3.2 | Begun: `power.gd`, `machines.gd` |
| 3.4 | World events: `world_events.gd` (`world.events`: `now()`, `value()`, `start()` for creative mode; numbers in `data/events.json`), `falling_star.gd`, `aurora.gdshader`; animals with `travels` set walk one way. Companions: `companions.gd` (`world.companions`: winning over, riding, whistle, `GameState.company` and `mounted`), `companion.gd` (one that follows), `companion_menu.gd`, `data/companions.json`; while you ride, `player.riding` is on, `player.pace` is its speed and `player.heading` where it looks. Seasons: `seasons.gd` (`world.seasons`), `season.gdshaderinc`, `data/seasons.json`. Ask `now()`, `is_feast_of("autumn")`, `value("warm")`. The shader gets the global uniform `season` (project.godot, `[shader_globals]`); plants in green lands use `ChunkRenderer._tree` or `_bush`. Weather: `weather.gd` (`world.weather`), `lightning.gd`, `weather.gdshader`, `data/weather.json`. Ask `at(cell)` for the kind, `effect(cell, "wind")` for what it does to a cell (1 under a roof), `here("slow")` for where you stand. `clock.plain` is the light without clouds: use it for warmth, `clock.color` for how things look |
| 3.6, 3.7 | `cloud_save.gd`; input separated from simulation |

### The order inside 2.3 matters
1. Write `WorldData` with today's behaviour behind it, and move every direct use of `_grid`, `get_tile` and `set_tile` to it. Tests stay green.
2. Add slots, still on one level. Upgrade saves.
3. Add levels, and move the caves from the far south to level -1.
4. Only then add new blocks and materials.

Each step can be released by itself, so there is never a half-changed game.

Rules for all new work:
- `world.gd` is already too big: each feature gets its own script.
- New content is data in `data/*.json` and appears in creative mode.
- From now on, don't add code that adds or subtracts `CaveGenerator.DEPTH`; ask `Caves` or `CaveGenerator.is_under()`, so 2.3 has fewer places to change.
- Avoid code that can only ever handle one player (D-048).
- Avoid loops over the whole map every frame. Use dictionaries and signals.

## Items and gear (1.2)
- `data/items.json`: stats per item (`damage`, `slot`, `defense`, `insulation`, `bonus`, food values, `info`).
- `data/drops.json`: drop tables (`slime`, creature ids, `chest_<biome>`) and rarities. `drop_tables.gd` rolls them.
- `item_stats.gd` turns item data into the text shown in menus.
- `Inventory.data` holds per-item quality; each chest slot (`chest_slots.gd`) carries its own; `GameState.equipment` holds the worn slots. All optional keys in the save.

## Combat (1.3)
- A swing (`HandControls.attack()`) hits creatures (`world._on_player_attacked()`), then the tile (`Building.strike()` for built pieces, otherwise `Gathering.strike()`).
- `creature.gd`: base class of `Enemy` (slime), `Animal`, `WaterCreature` and `Boss`: health, hits, health bar, elites, the picture for each pose and direction (`assets/art/creatures/<id>.png`), and attacks in three parts (wind-up, strike, pause; `attack` in `data/balance.json`). Bosses use their own charge instead.
- `water_life.gd` keeps up to six water creatures near the player (not underground), chosen by pond or sea and `world.water_depth()`. They move only on water at least their `min_depth`, and the hostile ones only hurt you on the raft (D-053). Shoals are not in `world.creatures()`; `Gathering.on_fishing_finished()` asks `WaterLife.shoal_near()` for a second fish. While `fishing.active`, clicks go to `Fishing.press()` (`hand_controls.gd`, and `Player.hooked` for the keys); `fishing.pulling` says whether a button is held. Tests set `always_catch`. Kills go through `Gathering.on_animal_killed()`, so loot is in `data/drops.json` under the id.
- `boss.gd`, `boss_manager.gd`, `data/bosses.json`: summoned bosses. `moves` lists what a boss does, in order; `begin()` starts one, `boss_strike.gd` is the ring that warns and then calls `strike_lands()`. `boss_manager.use(cell)` and `offer(id)` call one from a tile with `calls` in `data/tiles.json` or a place with the use `boss`. Neither boss script may name `GameState`. Loot is in `data/drops.json` under the boss id; the `elite` table is extra elite loot.
