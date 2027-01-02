# Art Guide

All art lives in `assets/art/`. This file has two halves: how the sheets are laid out **today**, and the look that all art must reach from 2.2 on ("The Wildlands look").

Every file can be replaced with hand-drawn art (Pixelorama, LibreSprite, Piskel) as long as the **layout and cell size** stay the same. The tile size is **16×16**. Export PNGs with transparency, no antialiasing, no scaling.

- `assets/art/*.png` is drawn by `tools/generate_art.py`.
- `assets/art/pack/*.png` is built by `tools/import_assets.py` from the CraftPix packs (see `CREDITS.md`). Run `generate_art.py` first.

## Generated sheets

| File | Size | Layout |
|---|---|---|
| `water.png` | 64×272 | 4 animation frames across. Row 0: shallow. Rows 1-16: deep water for corner masks 0-15 |
| `ground.png` | 896×256 | 16 terrain rows (sand, stone, desert, forest floor, grass, snow, swamp, mountain, cave floor, then dirt, clay, mud, gravel, ice, white clay, blue clay from `draw_soils.py`). Which lies over which is `TileArt.ORDER`. Columns 0-15 masks, 16-23 plain, 24-39 and 40-55 the masks again with other ragged edges. Versions must be the same along the sides of a tile. Rows 1-8 from `generate_art.py` (`build_ground`), row 9 from `import_pixel_crawler.py` |
| `foam.png` | 256×64 | 16 masks across, 4 animation steps down |
| `pack/stations.png` | 15 × 48 px | Bed, built chest, treasure chest (shut, open), cave chest (shut, open), furnace × 4, anvil, campfire × 4. Stands on the bottom of the cell. What you place is at most 16 to 18 px wide, so it stays in its own tile. `pack/floor.png` is 64 × 64 and repeats every four tiles. Both made by `tools/draw_stations.py` |
| `creatures/<id>.png` | 15 × 3 cells | One sheet per creature, square cells (32 to 120 px). Rows: down, side (right), up. Columns: 2 idle, 6 walk, 2 wind-up, 1 strike, 1 hurt, 3 die. Feet at three quarters of the cell. Made by `tools/draw_creatures.py`, those of the caves and the Deeps by `tools/draw_cave_creatures.py`. One that sleeps looks like its last picture of dying. Creatures underground take the colours of their region, which may be off the shared palette |
| `objects.png` | 64×96 | No longer drawn by the game since 2.2 |
| `camp.png` | 48×48 | Leaf shelter, item `leanto` (`draw_shelter.py`, which also makes its icon) |
| `stones.png` | 192×384 | 32 px cells, six pictures each. Rows 1-6: rocks in granite, limestone, sandstone, slate, basalt, marble; rows 7-12: peaks in the same order (`draw_houses.py`) |
| `deep_rock.png` | 1536×768 | Same layout as `cave_rock.png`, in the violet of the Deeps (`draw_deeps.py`) |
| `region_rock.png` | 1536×3840 | Five times the layout of `cave_rock.png`: root, ice, sandstone, fungus, sea (`draw_regions.py`). All must keep the same outline |
| `deep_region_rock.png`, `../deep_region_floor.png` | 1536×2304, 896×48 | The same for the Deeps: crystal, sunless, city (`draw_regions.py`). The glowcap forest uses `deep_rock.png` |
| `../chasm.png` | 1024×1536 | 16 px cells, laid out as `cave_rock.png` (which neighbours are chasm too, pattern of 4×2 tiles), three times: first tile below the northern rim, second, further down (`draw_chasms.py`). Grey; the game tints it like the rock around |
| `../crops.png` | 320×576 | 32 px cells, the tile at (8, 16). A row per crop as in `data/crops.json`; five stages (sown, sprout, young, grown, ripe) with two pictures each (`draw_crops.py`, which also draws the tilled soil in `paths.png`: ridges run east to west, wet is darker, and the icons) |
| `../orchard.png` | 640×384 | Fruit trees. 64 px cells, the tile at the bottom in the middle. A row per tree as in `data/crops.json`; five stages (sapling, small, young, blossom, fruit) with two pictures each (`draw_orchard.py`, which also makes the fruit and sapling icons). The trees are those of `pack/trees.png` in other greens; the fruit on them is the item icon, made smaller |
| `../keeping.png` | 288×160 | 32 px cells, the tile at the bottom in the middle. Hen house and goat shed (empty, somebody in), trough (feed by water, 3 × 3), hive (honey none, some, much), manure and compost in the soil (`draw_keeping.py`, which also makes the icons; run it after `draw_creatures.py` and `draw_crops.py`). The shadow is painted in |
| `../kitchen.png` | 1056×96 | 32 px cells, the tile at the bottom in the middle. Cooking pot (4 pictures), oven (4 pictures), drying rack: empty, then meat, fish, fruit and seaweed, each 1 to 4 pieces fresh and 1 to 4 dry (`draw_kitchen.py`, run it after `draw_keeping.py`; the food itself is drawn by `draw_meals.py`). The shadow is painted in |
| `../field_things.png` | 240×144 | 48 px cells, the tile at the bottom in the middle. Scarecrow (3 looks), sprinkler and large sprinkler (4 pictures of the turning head, then one with an empty tank). `draw_greenhouse.py`, which also adds the row of glass to `walls.png`, `low_walls.png` and `roofs.png` |
| `../settlement.png` | 288×432 | 48 x 72 px cells, the tile at the bottom in the middle. The settlement banner: a row for each of six colours, six pictures of the flag in the wind. `draw_settlement.py` |
| `../guard_tower.png` | 96×96 | 48 x 96 px cells, the tile at the bottom in the middle: loaded, without arrows. `tools/draw_defence.py` |
| `../defence.png` | 72×48 | 24 px cells, the tile at the bottom in the middle. Rows: spike trap (in, half out, out), sticky trap (3 looks). `tools/draw_defence.py` |
| `../trade.png` | 96×64 | 48 x 64 px cells, the tile at the bottom in the middle: trading post, boat landing. `tools/draw_trade.py` |
| `../works.png` | 800×640 | 160 x 160 px cells, the foot in the middle and 6 px from the bottom. Rows: harbour, market, great hall, lighthouse. Columns: marked ground, walls, roof, finished, and for the market only its ground. `tools/draw_works.py` |
| `../cargo_boat.png` | 192×88 | 96 x 88 px cells, the bow to the right: the whole boat, then only its near side, which hides the feet of who steers. `tools/draw_trade.py` |
| `../power_big.png`, `../power_small.png` | 384×192, 160×288 | 64×96 and 32×48 px cells, the tile at the bottom in the middle. Water wheel, windmill (6 steps of turning each); burner (cold, 4 burning), solar panel, battery (empty to full in 5), switch (off, on), lamp and street lamp (dark, lit) |
| `../wires.png` | 256×32 | 16 px cells, a column for each way to join up (1 north, 2 east, 4 south, 8 west); a row without and one with power |
| `../machines.png` | 240×320 | 48×64 px cells, the tile at the bottom in the middle. Auto-miner, sawmill, auto-furnace, harvester (still, 4 at work), hopper (giving north, east, south, west) |
| `../electric_sprinkler.png` | 240×48 | 48 px cells: 4 steps of the turning head, then without power |
| `../conveyor.png` | 192×64 | 16 px cells. A row for each way it runs (north, east, south, west); straight, fed from its left, fed from its right, 4 steps of moving each |
| `../signals.png` | 72×48 | 24 px cells. Rows: pressure plate (up, down), shock trap (dark, charged, flash). `tools/draw_signals.py` |
| `../electric_door.png` | 96×34 | 24×34 px cells as in `doors.png`: shut, open, and the same in a wall that runs north-south |
| `../seabed.png` | 128×736 | 32 x 32 px cells, a row for each thing on the bottom, 4 steps of swaying across; the foot 23 px from the top. Everything under water is drawn as usual, then mixed with the blue of the water, without black lines (`wet()`). `tools/draw_seabed.py` |
| `../sunken.png` | 288×80 | 96 x 80 px cells: three sunken ships. `tools/draw_seabed.py` |
| `../sea_floor.png` | 256×128 | The ground under water, two pieces that repeat without a seam: pale sand, dark silt. `diving.gd` mixes them by how much light gets down. `tools/draw_diving.py` (also the icons of the gear) |
| `../boat_<kind>.png` | 5 × 7 cells of 56, 88 or 120 px | A boat from five sides (right, down right, down, up right, up; the rest are mirrored), a row for each layer: foam, hull, near side, both with copper plates, sail up, sail rolled up. The middle of the water line lies `seat` px above the lower edge (`data/boats.json`). `tools/draw_boats.py` |
| `../sea_rocks.png` | 192×112 | 48 x 56 px cells: four rocks in the sea, two steps of foam. `tools/draw_boats.py` |
| `../docks.png` | 256×160 | Cells of 16×40: a column for each set of sides that go on (1 up, 2 right, 4 down, 8 left), four looks. The boards are rows 8 to 23; above stand mooring posts, below are the beam, posts and shade. `tools/draw_docks.py` |
| `../sea_lighthouse.png` | 224×336 | Cells of 112×168: lamp out, lamp lit; two steps of foam. `tools/draw_docks.py` |
| `../isle_things.png` | 128×32 | Four rocks of cooled lava. `tools/draw_isles.py`, which also adds row 18 (black sand) to `ground.png` |
| `../creatures/<family>_<role>.png` | 15×3 cells of 56 px (slimes 48) | As other creatures. One small figure per family in its own skin, and one outline per role: club, pipe, big claws, shield, staff with a light. Keep those outlines when you add a family. `tools/draw_families.py` |
| `mound.png` | 4×3 cells of 32 px | A digger on its way: 4 steps; rows earth, snow, sand. Same script |
| `../fallen_star.png` | 2 cells of 48 × 64 | A fallen star in its crater, the tile at (16, 46). `tools/draw_events.py` |
| `../events.png` | 4 cells of 13 | Pictures of the world events beside the clock: star, lights, herds, slimes |
| `../season_finds.png` | 3 × 4 cells of 32 | The plant of each season. `tools/draw_seasons.py` |
| `../seasons.png` | 4 × 2 cells of 13 | The season beside the clock; below with a star for the special day |
| `../weather.png` | 9 cells of 13 | The weather beside the clock, in the order of `data/weather.json`. `tools/draw_weather.py` |
| `../creatures/<animal>_tame.png`, `_ready.png` | 15×3 cells | An animal of yours with collar or halter, and with saddle or bags. `tools/draw_companions.py` |
| `../<mount>_front.png` | 15 cells in one row | Head and neck of a mount that looks at you, drawn over the rider |
| `../creatures/<boss>.png` | 15×3 cells of 104 to 136 | Yeti, dune worm, bog toad, stone giant, tide crab, spider queen: `tools/draw_bosses.py` |
| `../boss_things.png` | 4×3 cells of 48 | Icicle, boulder (falling, then three steps of breaking), moving sand (4 steps). Foot at three quarters of the cell. `tools/draw_bosses.py` |
| `../portal.png` | 288×448 | 48×64 cells: six frames in a row, a row for each of the six colours, the last asleep (`tools/draw_portal.py`; same order as `Portals.COLOURS`) |
| `../calling_stone.png` | 48×64 | `tools/draw_boss_prizes.py`, with the icons of the prizes |
| `../creatures/kraken.png`, `kraken_arm.png` | 15×3 cells | As other creatures; "die" is sinking, and played backwards it is coming up. `tools/draw_isle_creatures.py` |
| `../shoal.png` | 64×272 | Pale sand under water, laid out like `water.png` (run it again when the deep patches there change). `tools/draw_seabed.py` |
| `core_rock.png`, `core_region_rock.png`, `../core_region_floor.png` | as `cave_rock.png`, one or two times | The Core: magma fields, then obsidian and foundry (`draw_core.py`, which also adds row 19 of `ground.png` and rows 11 and 12 of `veins.png`: adamant, nightsteel) |
| `../core_things.png` | 432×64 | 48×64 cells, the tile at the bottom in the middle: two glowing rocks, two obsidian spires, engine, press, lamp, scrap, shaft (`draw_core.py`) |
| `dungeon_rock.png`, `dungeon_region_rock.png`, `../dungeon_region_floor.png` | as `cave_rock.png`, one or two times | Dungeons: the crypt, then temple and vault (`draw_dungeons.py`, which also adds row 20 of `ground.png`) |
| `../dungeon_things.png` | 624×64 | 48×64 cells, the tile at the bottom in the middle: two gates, stairs out, three locked doors, statue, key chest shut and open, tomb, candles, idol, lamp (`draw_dungeons.py`) |
| `../spikes.png`, `../keys.png` | 64×24, 48×16 | Spikes: 16×24, holes, points, half out, out. Keys: 16×16, copper, silver, great (`draw_dungeons.py`) |
| `../magma.png` | 256×256 | Not a picture: 16 px tiles for `magma.gdshader`. Red is the distance to the shore, green marks a shore above. Column: magma to the N, E, S, W; row: to the NE, SE, SW, NW (`draw_core.py`) |
| `../cave_plants.png` | 96×384 | 32 px cells, the tile at (8, 16). Three pictures across, a row per plant (`draw_cave_plants.py`, which also makes their icons) |
| `../prison.png` | 32×32 | 16×32 px cells: a piece of prison bars that joins its neighbours, an open cell door (`draw_prison.py`) |
| `../carts.png` | 128×64 | 32 px cells. Rows: mine cart, chest cart. Columns: across, up and down, then their near sides that go over the rider (`draw_mine_things.py`) |
| `../lift.png` | 48×72 | a station of the lift, its tile at the bottom in the middle (`draw_mine_things.py`) |
| `../signpost.png` | 32×40 | one signpost, its foot at the bottom in the middle (`draw_signpost.py`) |
| `../rune_stones.png` | 192×216 | 24×36 px cells. A row for each land in the order of `landmarks.png`; four runes dark, then awake (`draw_old_places.py`) |
| `../surface_places.png` | 1024 wide | Things of the places on the surface, each with its own size: `data/place_things.json` says where, both made by `draw_surface_places.py`. Pictures of one thing that moves lie side by side |
| `../small_life.png` | 6 × 12 cells of 24 px | A row for each kind in `data/small_life.json`, facing right: birds stand, peck and fly (4), butterflies flutter (4), frogs sit, croak, jump and land (`draw_small_life.py`) |
| `../fishing_boat.png` | 4 × 2 cells of 64×32 px | Above what is behind the fisher, below what is in front; at rest, then three strokes of the oar (`draw_small_life.py`) |
| `../sail.png` | 96×48 | the sail of the raft going down, up and right; the mast stands 4 px above the lower edge |
| `../cracks.png` | 96×96 | 24 px cells over `cave_rock.png`: one see-through crack network, 4 across and 2 down; rows 0-1 solid rock, 2-3 a face (`draw_cracks.py`) |
| `../rubble.png` | 128×416 | 32 px cells: 3 heaps and a falling stone, a row for each kind of cave, then each region of the Deeps and the Core (`draw_cracks.py`) |
| `../cave_places.png` | 1920×96 | 96×96 px cells, the tile at the bottom in the middle: the big thing of each special place underground, in the order of `PLACES` in `draw_places.py`, which sculpts them with `sculpt_big.py` (boxes, tubes, balls, crystals; light from the top left, six colours per material) |
| `../deep_things.png` | 480×64 | 48×64 px cells, the tile at the bottom in the middle: crystals ×3, crystal spires ×2, giant glowcaps ×2, old pillars ×2, city lamp (`draw_deep_things.py`). Crystals are clean prisms with three faces and one bright ridge, soft blue and lilac, standing in rock; nothing floats |
| `../region_floor.png` | 896×80 | Rows like those of `ground.png`, same order |
| `../region_decor.png` | 128×144 | 16 px, eight things that lie on the floor of each, same order, then forest, crystal, sunless, city |
| `../deeps.png` | 240×48 | 48 px cells, the tile at the bottom in the middle: natural shaft, mine shaft, three groups of glowcaps (`draw_deeps.py`, which also adds row 17 of `ground.png`: the floor of the Deeps) |
| `walls.png` | 384×680 | One row per material: oak, birch, pine, palm, mangrove, charred, granite, limestone, sandstone, slate, basalt, marble, red, white and blue brick (`draw_houses.py`), then thatch, timber frame, cobble and iron (`draw_pieces.py`; their colours and patterns are in `draw_sets.py`). Cells of 24×34 px, one per neighbour mask (1 north, 2 east, 4 south, 8 west). As high as the door; `draw_walls.py` |
| `../roofs.png` | 160×640 | One row of 32 px per material, in the order of `walls.png`: the slope to the south, north, west and east (they repeat), then the colours of ridge, edge and outline (`draw_roofs.py`). `roofs.gd` bends them over a house |
| `windows.png` (24×34 cells), `fences.png` (24×24), both in `assets/art/` | 384×646, 384×456 | Rows and neighbour masks as in `walls.png` (`draw_pieces.py`). Stone windows have an oak frame in cut stone |
| `halfwalls.png` (in `assets/art/`) | 384×646 | 24×34 cells. Rows and columns as in `walls.png`, 13 px high (`draw_pieces.py`, `half_wall` in `draw_walls.py`) |
| `gates.png` (in `assets/art/`) | 96×456 | Rows as in `walls.png`: east-west shut and open, north-south shut and open (`draw_pieces.py`) |
| `low_walls.png` (in `assets/art/`) | 144×480 | Rows as in `walls.png`: walls between you and the room you are in, knee high (joined to nothing, east, west, both), then the door shut and open (`draw_pieces.py`) |
| `steps.png` (in `assets/art/`) | 72×646 | 24×34 cells. Rows as in `walls.png`: stairs from below, the railing upstairs, the opening in the floor (`draw_steps.py`) |
| `joinery.png` (in `assets/art/`) | 1608×204 | 24×34 cells, a row per wood. 16 pictures each for table, counter and bench (which sides go on, as in `fences.png`), four ways (towards you, left, away, right) for chair, bookshelf and cupboard, then stool, barrel, planter and four frames of the lamp (`draw_joinery.py`) |
| `hangings.png` (in `assets/art/`) | 168×306 | 24×34 cells that lie exactly over a wall. Row 0 the torch (4 frames), 1 banners (6 colours), 2-7 shelves (a row per wood, 4 fillings), 8 trophies (`draw_hangings.py`; faces are drawn as half a picture and mirrored) |
| `pillars.png` (in `assets/art/`) | 24×646 | 24×34 cells. Rows as in `walls.png` (`draw_pieces.py`) |
| `doors.png` (in `assets/art/`; `furniture.png` is only a step on the way) | 96×646 | 24×34 cells. One row per material, as in `walls.png` (`floor.png` has the woods, the stones and the last four sets, 64 px each; those of stone and brick come from `draw_pieces.py`). 24 px cells: door east-west shut and open, door north-south shut and open. The bed and chest in it are no longer used |
| `props.png` | 64×16 | Mushrooms ×2. The chests in it are no longer used |
| `structures.png` | 192×96 | No longer used by the game |
| `wreck.png` | 112×112 | The shipwreck (`draw_wreck.py`) |
| `rock_foot.png` | 20×8 | The shadow a cave wall throws on the floor (`draw_rock.py`) |
| `climbs.png` | 48×48, 5 across | Ladder, and the wooden edges of the stairs (the stone is drawn by `hills.gdshader`), down to the south over one row of rock, east, west, north, and south over two rows (`draw_climbs.py`) |
| `climbs_tall.png` | 80×80, 2 across | The same down the side of a tall cliff, east and west: the ladder one tile long, the stairs two (`draw_climbs.py`) |
| `cliffs.png` | 64×64 per land | Rock that repeats every way, in grey steps that stand for the colours in `cliff_colours.png`. `hills.gdshader` shapes and lights it (`draw_cliffs.py`) |
| `ways.png` | 112×112 | Ways down: mine head, sinkhole in grass, sinkhole in sand, hollow tree, crevasse, well (`draw_ways.py`; the holes are in `draw_holes.py`, the mine head, the well and the steps in `draw_shafts.py`; also `cave_stairs.png`, `daylight.png`, `hanging.png`) |
| `bridges.png` | 48×48 | Rope bridge: end, two middles, end, single; rows east-west, its front rope, north-south, shadows (`draw_bridges.py`) |
| `mouths.png` | 32×32, a row per land | Mouths of tunnels: front alone, left end, middle, right end, east, west, back (`draw_mouths.py`, after `draw_cliffs.py`) |
| `cliff_colours.png` | 12×1 per land | Colours of the rock, the edge on top, the light and the plants at the foot |
| `hill_sites.png` | 32×32 | Hill and peak for the creative menu |
| `slopes.png` | 48×32 per land | Small ledges and stones on a slope, see-through (`draw_cliffs.py`) |
| `hazards.png` | 96×96 | Columns: bramble, thin ice, quicksand, bog, vent, urchins. Rows 0-2: three versions. Rows 3-5: the vent, 4 frames across (`draw_hazards.py`) |
| `icons.png` | 976×16 | 61 icons (below). The longer `pack/icons.png` (1440×16, 90 icons) is where `tools/build_icons.py` starts from; the game loads `pack/icon_grid.png` |
| `waterfall.png` | 192×72 | Four frames of 48×72 side by side: a fall two tiles wide and two high, edge at y 14, foam at y 47 (`draw_waterfall.py`) |
| `river_in.png` | 128×160 | River in a cave mouth, 32×40 cells laid over `mouths.png`: 4 frames across; rows: no bank, left, right, both. Cut from `water.png` and `foam.png`, so run `draw_waterfall.py` again when those change |
| `digging.png` | 64×144 | Columns: three dig stages and the hole. One row per natural terrain (1 to 9), so the soil fits the ground |
| `paths.png` | 256×960 | Fifteen covers (stepping stones, boardwalk, cobbles, bricks, white and blue bricks, rails (plain, electric without and with power, plain again), tilled soil dry and wet for good soil, sand, mud and clay), 4 rows each: the quarters of a pattern of 2 × 2 tiles. Columns: the sides where the path goes on (1 north, 2 east, 4 south, 8 west). `draw_paths.py`, which also makes the icons |
| `raft.png` | 192×96 | 32 px cells, loaded by `boat.gd`. Columns: raft, 4 paddle frames, paddle laid on deck. Rows: down, up, side facing right (mirrored for left) |
| `bobber.png` | 8×8 | Fishing float |
| `leaf.png`, `snowflake.png`, `sand_grain.png` | tiny | Particles |
| `ui.png` | 24×24, 6 across | Frames, buttons, slots and bars of every menu, from `tools/draw_ui.py`. Only the edges keep their detail; the middle is stretched. Order and edge widths are in `ui_style.gd` |
| `moods.png` | 11×11, 4 across | Faces of settlers: happy, content, unhappy, about to leave, from `tools/draw_moods.py` |

In the 24 px cells, the tile is the 16 px square at (4, 8), in those of 24×34 px at (4, 18); anything above it overlaps the tile behind.

**Icon columns:** 0-2 wood, stone, berries; 3-8 heart and hunger (full, half, empty); 9-19 axe, pickaxe, campfire, meat, fish, rod, fiber, resin, hide, rope, raft; 20-26 mushroom, coconut, herb, salve, ore, iron axe, iron pickaxe; 27-35 cooked meat, cooked fish, stew, tea, waterskin, water, coat, sun wrap, lean-to; 36-38 thirst; 39 stamina; 40-42 cold, mild, hot; 43-47 wall, door, floor, bed, chest; then by item: 48 wood sword; 49 stone sword; 50 iron sword; 51 hide cap; 52 hide boots; 53 iron helmet; 54 iron chestplate; 55 iron boots; 56 gel; 57 slime crown; 58 boar bait; 59 king blade; 60 tusk armor; 61 copper ore; 62 coal; 63 gold ore; 64 copper ingot; 65 iron ingot; 66 gold ingot; 67 copper pickaxe; 68 copper axe; 69 copper sword; 70 gold pickaxe; 71 gold sword; 72 furnace; 73 torch; 74 wood shield; 75 iron shield; 76 bow; 77 arrow; 78 shovel; 79 anvil; 80 gold helmet; 81 gold chestplate; 82 gold boots; 83 crystal; 84 sardine; 85 trout; 86 catfish; 87 cave fish; 88 tuna; 89 iron rod. `data/icons.json` is the full list, in this order.

## Pack sheets (`assets/art/pack/`)

**People** (2.8) are stacked from the same parts as the player. Hats, scarves, beards and the apron are typed in `tools/character_parts.py`; `tools/draw_character.py` without the pack redraws only `heads.png` and `chests.png`. Which parts go together is in `data/people.json`. A hat needs hair that ends below it (`short_under`, `long_under`).

**The character** (`assets/art/character/`) comes from `tools/draw_character.py path/to/the/pack.zip`, with the hand-drawn parts typed in `tools/character_parts.py`:

| File | Layout |
|---|---|
| `body.png` | 48 px cells, 40 poses × 3 rows (down, side, up). Not a picture: red says which part a pixel is (skin, shirt, legs, boots, belt), green the same with a skirt, blue the place on the chest |
| `heads.png` | 21×26 cells: faces, hair, helmets. Three directions; two rows each, in front of the body and behind it |
| `chests.png` | Collars, buttons and belts |
| `shields.png` | 14 px cells, one row per shield (wood, iron): front, side, back. Made from the icons by `draw_held.py`; where it sits in each pose is in `data/character_poses.json` |
| `bow.png` | 32 px cells: the bow while drawing, the string further back in each. Aims right; the game turns it |
| `pack/torch.png` | 96×24, four 24 px cells: the steps of the flame. Used for placed torches and for the one in your hand (`tools/draw_torch.py`, which also makes the icon) |
| `weapons.png` | 48 px cells, one row per weapon (`art` in `data/items.json`), turned in 16 steps clockwise from pointing right, the fist in the middle. Lit from the top left at every angle. `tools/draw_weapons.py`, which also makes the icons |
| `held.png` | 32 px cells, one per icon in the order of `icon_grid.png`: the item in a hand. The fist closes around the middle of the cell. Made from the icons by `tools/draw_held.py`, after `build_icons.py` |
| `tools.png` | 64 px cells: axe, pickaxe and sword in the 12 swinging poses, in 6 materials |
| `character/shovel.png` | 4 × 3 cells of 64 px | Digging: raise, push in, press, lift. Rows down, side, up. The pixels under the hands are left out. Made by `tools/draw_character.py` |

- **New hair, face or helmet:** type three small pictures in `HEADS`, run the script, add its name to a look or to `worn` in `data/characters.json`. It follows the head in all 40 poses by itself.
- **New colour:** one line in `data/characters.json`. **New armour:** colours and a chest style under `worn` there.

**Most icons that need more than an outline** are typed or drawn by `tools/draw_item_icons.py` (writes `tools/icons/`).

Script order: `generate_art.py`, `import_assets.py`, `draw_fibres.py` (cotton plant in `plants.png`, and the icons of cotton, wool and silk), `generate_underground.py`, `import_art_17.py`, then `draw_gear.py` (campfire, torch, furnace, ladder, chests, armour, wood, fiber and tool icons, partly through `draw_items.py`; it also repaints row 3 of `objects.png`), `draw_forge.py`, `draw_caves.py`, `draw_fish.py`, `draw_walls.py`, `import_pixel_crawler.py path/to/the/pack.zip` (the underground, and the cave floor as row 9 of `ground.png`: without it the game cannot build the ground), `draw_soils.py` (dirt, clay, mud, gravel and ice as rows 10 to 14, and the icons of the natural ground blocks; needed too), `draw_paths.py`, `draw_item_icons.py`, `draw_houses.py` (after `draw_walls.py`; also turns one tree in `trees.png` into a birch), `draw_character.py path/to/the/pack.zip`, `draw_shelter.py`, `clear_ground.py` (takes the painted ground from under trees, plants, ruins and the cave mouth), `draw_depth.py` (doors, iron ore, bed, chests, anvil, raft, mushrooms, crystal), `draw_ruins.py`, `draw_rock.py`, `draw_furniture.py`, `draw_pieces.py`, then `draw_joinery.py` (furniture; any time before the icons), `draw_hangings.py` (after `draw_torch.py` and `draw_joinery.py`), `build_icons.py` and last `draw_held.py`.

Since 1.7 the game loads these from `pack/`, not the script-drawn versions above (some of which are still the source for shapes, or for cells that did not change):

| File | Layout |
|---|---|
| `walls.png`, `furniture.png`, `floor.png`, `props.png`, `structures.png` | Same layout as the script-drawn sheet of the same name |
| `cave_rock.png` | 768×384, 24 px cells: cave rock for every set of rock neighbours. The set is a number (1 N, 2 E, 4 S, 8 W, 16 NE, 32 SE, 64 SW, 128 NW; a corner only counts when both sides beside it do). Column = number % 16, row = number / 16; the right half is the same for odd columns of the map. 47 are used |
| `veins.png` | 24 px cells drawn over the rock. Rows: copper, coal, iron, gold, tin, silver, quartz, amber, ruby, sapphire, emerald, adamant, nightsteel. Columns: two for the face of a wall, four for the top of the rock (`draw_rock.py`) |
| `ore_glow.png` | 80 px cells, one per ore: the rock around it, faintly lit. Laid over the 25 tiles around the ore, only on solid rock |
| `cave.png` | 24 px cells: columns 0-6 no longer used, then ladder, furnace ×2, torch ×2, anvil, cave chest closed and open, mine support, crystal (no longer used, see `deep_things.png`) |

`trees.png` (64 px cells), `rocks.png` (32 px), `plants.png` (48 px), `landmarks.png` (112 px, six ruins), `decor.png` (16 px, row 8 is the cave floor), `icons.png` (same columns as above, some replaced by pack icons), `title_bg.png` (480×270). The game loads these versions of the icons, decoration and title picture.

`edges.png`, `shore.png`, `terrain.png`, `objects_large.png` and `assets/art/title_bg.png` are not loaded by the game.

## The Wildlands look (D-060)
The reference is the CraftPix scenery in `assets/art/pack/`: trees, rocks, bushes and ruins. New art is brought up to it, never the other way round.

| Rule | Value |
|---|---|
| View | Three-quarter from above: you see the top and the south face of everything |
| Light | From the top left, always |
| Tile | 16 x 16. Things that stand are taller than their tile |
| Outline | 1 px, a dark version of the thing's own colour. Never pure black |
| Shades | 4 to 6 per material, shifted in hue: shadows cooler, lights warmer |
| Texture | Small clusters that show what it is made of. No flat fills, no single stray pixels |
| Shadow | A soft oval on the ground under everything that stands or walks |
| Pixels | One art pixel is one game pixel. **No enlarging, shrinking or free turning in the game.** Need another size or angle? Draw it |
| Palette | `tools/palette.gpl`: 248 colours from the CraftPix scenery, our creatures, the camp set, the cave rock, our ground and our water. Opens in Pixelorama and LibreSprite |

![Examples and colours](media/art_style.png)

*Our style in one picture: put new art beside it (`python tools/draw_style_sheet.py` draws it again).*

### The style in words (D-093)
Say this to an artist, an AI or a search box: **"16x16 top-down three-quarter pixel art for a survival game, warm and natural, medium detail, light from the top left, one-pixel dark outline in the object's own colour, 4 to 7 shades with cool shadows and warm lights, soft see-through ground shadow."**

What makes it ours:
1. **Big shape first.** One to five large, clear parts per thing. At 1x you know what it is by its outline alone.
2. **Top light, front darker, right side darkest.** The top of a thing takes the two lightest shades, the side that faces you the middle ones, the right side and everything under an overhang the darkest.
3. **Light edge, dark gap.** Where a top meets a front there is a 1 px line in the lightest shade, and right below it 1 px of deep shade. That pair is what gives depth.
4. **Outline around the whole, not around every part.** Parts inside are separated by the second darkest shade.
5. **Texture is quiet.** A few short marks of one shade up or down. If the texture is the first thing you see, remove half of it.
6. **Natural things are uneven, built things are straight.** Leaves, rock and ground have no straight lines or repeats; planks and bricks do.
7. **No ground in the picture.** Grass, sand, snow and mud come from the tile below. A thing only brings a see-through shadow.

### Seasons

Draw every plant and ground for **summer**. `season.gdshaderinc` turns green pixels (more green than red and blue) red and gold in autumn and white in winter, and leaves all other colours alone (D-162). So: make leaves clearly green, and keep green out of anything that must not change on the same picture. Light green becomes snow first, dark green stays as shade.

### Colours per material
Dark to light. The first is the outline. Take these first, then the rest of `tools/palette.gpl`.

| Material | Colours |
|---|---|
| Leaves | `193926` `2d603d` `357137` `4d843b` `68963d` `87ab3e` `97ba3a` |
| Leaves, swamp | `142515` `244321` `315421` `426625` `567829` `718e37` `a1af42` |
| Leaves, palm and cactus | `0d2924` `1b473e` `226043` `2c7c44` `348b40` `4ab734` |
| Bark | `3d1d1a` `4b2925` `5c3434` `6d423a` `97593e` `b2854c` |
| Wood that is built with (oak) | `2e1a18` `452c20` `5d3731` `82503f` `94614a` `c8966c` `deb588` |
| Other woods | same roles, from `data/materials.json` |
| Granite | `2c252b` `61535c` `7c6c74` `a8979a` `cabcb9` `dccfca` |
| Sandstone | `492c15` `956131` `b57c41` `d9a866` `edca90` `f6dca8` |
| Slate | `121921` `3c4e65` `5e738c` `8298ad` `98aec0` |
| Iron | `1b1c27` `2a2c39` `4d5362` `7b8591` `a9b3bb` |
| Snow lying on things | `748b97` `8ba1ab` `acc2c8` `d3e7e8` `f2ffff` |
| Rope | `a08250` `d8c08a` |
| Ground shadow | `0d0a1f`, see-through: 33% in the middle, 16% at the rim |

Ground, dark to light: grass `567c30` `74963c` `8aab48` `a6c456`; desert `c4924c` `dcae62` `eec880`; sand `bfa264` `d6bd7e` `e9d59c`; snow `c4d4e6` `e6eef6` `ffffff`; swamp `4a5234` `5a6440` `6e7a4c`; rock `766e66` `8c8478` `a39b8e`. Ground has less contrast than things that stand on it, so they stay easy to see.

### How to draw each material
| Material | How |
|---|---|
| Leaves | Round clumps. Yellow-green light at the upper middle, blue-green shade at the foot. Short strokes that follow the clump, ragged outline |
| Built wood | Boards 3 to 5 px wide. Lying tops: light with a few short grain marks. Fronts: middle shades, one dark line between boards, few joints |
| Rock | Big flat planes with corners. Light plane on top, middle one in front, dark one to the right, a few cracks. Never round pebbles all over |
| Metal | Sharp jumps from dark to light, one bright line at the top left |
| Cloth | Soft folds, 4 shades, no texture |
| Snow | White on top of a thing, blue-grey under it. No outline of its own inside |
| Ground | Almost flat, small marks, no outline, repeats without a seam |

### Shadows on the ground
- Trees, plants, creatures: an oval as wide as the foot, a little to the lower right.
- Built things: their own outline, 2 to 3 px to the lower right.
- Always see-through, so one picture fits grass, sand, snow, rock and night. In code: `contact_shadow.gd`; in a sheet: `SHADOW` in `draw_climbs.py`.

### Good and bad: the stairs
The first three versions of our stairs were turned down: they were good or bad boards, but they lay on the hill as something put down there. What we learned:

| Wrong | Right |
|---|---|
| Thin sticks with gaps, reads as a fence | Closed boards: big light tops, dark front |
| Every part had its own dark outline | One outline around the whole |
| All browns nearly the same, gone at night | Tops two shades lighter than the side, a light edge on each step |
| Colours of its own | The oak of the walls and the door |
| Squeezed into one tile | Two tiles long, so every step is 8 px wide |
| A thing that lies on the hill | Part of the hill: `hills.gdshader` cuts the steps out of its rock, in its colours and light. The picture only adds a wooden edge to each step |
| Rails on both sides of the front stairs: reads as a ladder | No rails. Broad stone, a thin wooden edge, a dark line below |

### Depth: what every object needs
An object that looks flat misses one of these (examples in `tools/draw_depth.py`):
1. A **top** you look down on, lighter than the **front**.
2. A lit left edge and a dark right edge or underside.
3. Parts that overlap: a door is set back behind its posts, under a beam that stands out.
4. Small things that catch light: nails, a band of iron, a ring.
5. A shadow to the lower right, or a wet dark side and foam in water.
6. **Ore is part of the rock**, never lumps that stick out of it (they looked like pimples). It runs through the stone in seams with ragged edges, in the light and shade of the rock itself: dark along the top, where the stone hangs over it, lighter along the bottom, with two or three glints. No outline around it. Gems are crystals and may stand out.
7. **Middle means middle:** a lock, handle or window in the middle of something with an even width is an even number of pixels wide.

### Edges and ridges: how every part is built (D-103)
The mine head and the well set this look; the wreck, ruins, houses, furniture, cliffs and caves follow it. `Layer` in `tools/draw_shafts.py` does most of it.
1. **Build from parts, back to front.** Every beam, stone and board is laid down on its own, with a dark line around it and a shadow on what lies behind (`Layer.onto`).
2. **Wood is round:** light along the upper left, dark below, with grain, a knot now and then, and rings on sawn ends. Boards have a lit upper edge and a dark seam.
3. **Stones are single stones:** a lit edge, two or three flat faces, a dark lower right, a deep crack between them. No two the same.
4. **Walls** show their top (a round log or slabs), a shadow below it, then the face.
5. **Cave rock** has a dark top, a light lip, a face and a shadow on the floor. While you are inside a hill the land outside goes dim (`veil.gdshader`), so you look at the cave.
6. **Ground** gets small things pressed into it (`tools/ground_detail.py`): tufts, ripples, slabs, clods, cracks. Keep them quieter than anything that stands on the ground, and never across the border of a tile: that makes a grid you can see.
7. What takes one tile stays within its own 16 px, outline included.

### Making new art, step by step
**Drawn by a script:** copy the shape of `tools/draw_climbs.py`. Pick colours from the table, draw the big parts as boxes, add the light edge and dark gap, then a little texture, and let `finish()` add the outline and the shadow.

**Taken from the internet:**
1. Check the licence (`docs/ASSET_PLAN.md`): while the repository is public its terms must allow sharing the files. Record it in `CREDITS.md`.
2. It must be made for 16x16 tiles, seen from the same angle, with a thin outline. Never resize a pack to make it fit.
3. In an import script: move each colour to the nearest one in the table, flip it if the light comes from the right, replace a black outline by the dark shade of its material.
4. Take out painted ground and shadows. `tools/clear_ground.py` does it: add the colours of the patch to `GROUNDS`.

**Both:** look at it at 1x beside the reference picture, on grass, desert and snow, by day and at night. Then run the checks below.

### Sizes
| Thing | Height in pixels |
|---|---|
| Player and people | 30, about 16 wide |
| Small creature (slime, crab, hare) | 14 to 20 |
| Large creature (boar, wolf, goat) | 24 to 32 |
| Boss | 48 to 136, drawn at that size |
| Wall | 16 for the top plus 16 for the face |
| Door | Same height and frame as its wall |
| Tree | 40 to 64 |
| Cliff face | 16 for each level (`docs/WORLD_LAYERS.md`) |

The player is 30 pixels tall since 2.2, the size of the Pixel Crawler people, so its poses are used as drawn.

### Animation (D-064)
| Who | Directions | Must have |
|---|---|---|
| Player | 4 | Idle 4 frames, walk 6, run 6, each tool action 5 or more, hurt 2, die 5 |
| People | 4 | Idle, walk, one action for their work |
| Creatures | 4 (left mirrors right) | Idle, walk 4 or more, attack with a visible wind-up, hurt, die |
| Things | 1 | Open and close, break, sway or flicker where it fits |

- Every attack has three parts: **wind-up** (slow, you can react), **strike** (fast), **recover**.
- The tool is part of the drawn frame, or has a drawn picture for each angle.
- Timing sits in data, so it can be tuned without redrawing.

### Building sets (2.6)
Wall, door, window, floor, roof, stairs, fence and gate of one material are drawn on **one sheet, in one sitting, from one palette**. A set is not accepted piece by piece.

### Checks before new art goes in
1. **Reference scene** (`tests/scenes/look.tscn`, F6 in Godot, drop the PNG on the window): it stands beside a tree, a rock, the player and a house corner at 1x and looks like it belongs.
2. **Reading:** you can tell what it is at 1x without its name, by day, at night and by torchlight.
3. **Depth:** it shows a top and a front, and has its shadow.
4. **Pixels:** no half-size or double-size pixels, no blur.
5. **Tool:** `python tools/check_art.py new.png --cell 16` passes (palette, outline, pixel size, blur, shadow, sheet size). It only warns: a glowing or see-through thing may break a rule on purpose.
6. **Ground:** it stands on grass, desert and snow without bringing its own ground, and its shadow is see-through.
7. **[owner]** approves it. Then tick `docs/ART_REPLACEMENTS.md`.

### What each source is for
Script-drawn art is good at ground, water, icons, interface, particles and simple objects. It is weak at people: use a pack or a hand drawing for those (`docs/ASSET_PLAN.md`). Creatures work when they are sculpted from 3D shapes and printed as pixels (`tools/draw_creatures.py`, D-072).

## Adding an item icon
Rules: 16x16, fills 13 to 16 px, light from the top left, 3 to 5 shades per material. The closed 1 px outline is always `#1d1626` (icons only; things in the world keep an outline in their own colour). `build_icons.py` puts it on, and `smoke_test.gd` checks it. Kinds of one thing differ in shape or clearly in colour. The easiest way is to type the icon as text in `tools/draw_item_icons.py`: digits 1 to 5 are the material, so one shape can be made in many materials.

1. Save it as a 16x16 PNG named after the item: `tools/icons/<item id>.png`.
2. Run `python tools/build_icons.py`. It rebuilds `pack/icon_grid.png` (16 across) and the list of names, `data/icons.json`.
3. Add the item to `data/items.json`. Its icon is found by its id.

A picture in `tools/icons/` also replaces an older icon with the same name.

### The same thing in many materials
`tools/recolour.py` paints a grey master icon in each material's five shades. `build_icons.py` runs it for you.
- **New material:** add a line with five colours, dark to light, to its family in `data/materials.json`.
- **New shape:** save a 16x16 PNG as `tools/masters/<shape>.png` and add its name to the family's `shapes`. Pure greys 40, 90, 140, 190 and 240 are the material; other colours stay as they are. The masters we have come from `tools/draw_masters.py`: most are small 3D shapes that `tools/sculpt.py` prints as pixels, so they have a top, a front and a dark side. Keep to one to three big pieces; more turns to mud at 16 px.
- **One material needs its own surface** (birch bark, gravel): save `tools/masters/<shape>_<material>.png`.
- Icons are named `<material>_<shape>`, such as `oak_plank`. A hand-made icon with the same name wins.
- See them all in one picture: `python tools/recolour.py preview.png`.

### Food
Draw only the raw picture, in `tools/draw_food.py`. `cook()` browns that same picture, so the cooked one always matches. In `data/items.json`, `"group": "meat"` lets recipes take it and `"cooked"` names what it becomes.

## Changing a sheet
Changing a sheet's layout means updating `tile_art.gd` (or the script that loads it) and the tables above together.

### Plants that stand close together (owner, 2026-12-30)

Small plants in a field turn into one green carpet when every leaf has its own dark line. So:

- **Two or three plants to a tile, not four.** Tall ones stand in one line, so the furrow with bare soil stays open between the lines.
- **One dark line round the whole plant**, none round each leaf. Where one leaf lies on another, the lower one is darkened a little along the edge.
- **Every leaf has two sides:** the half that faces up is light, the other in shade, a pale rib between them on broad leaves. Leaves at the back are darker than those in front.
- **A plant throws a shadow** on the soil and on the plant behind it.
- The helpers for this are `blade`, `lay` and `stand` in `tools/draw_crops.py`.
- **For big things look first for art the game already has.** The fruit trees were drawn from scratch and looked poor beside the others; made from the existing trees they fit at once.
