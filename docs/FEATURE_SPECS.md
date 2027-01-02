# Feature specs

How each milestone in `docs/ROADMAP.md` should behave. **From 2.1 on, only the Camera part of 2.1 is built.** Numbers are first guesses and belong in `data/balance.json`. Levels and caves have their own file: `docs/WORLD_LAYERS.md`.

Rule for all of it: new content is data in `data/*.json`, shows up in creative mode by itself, and never assumes there is only one player (D-048).

---

## What is built (1.4 to 2.0), in short
The code is the truth; this is only a guide to it.

| Area | How it works now |
|---|---|
| Controls | Left click hits, right click uses, E inventory, Q drops, F uses without a mouse. Full list in `README.md` |
| Swing | One swing hits every creature in the arc and the target tile. Stamina once per swing |
| Safe window | 0.8 s after a hit, with blink and knockback. Poison, hunger, cold and hazards ignore it |
| Drops | Loot lies on the ground, slides to you within a tile, merges, is saved. At most 200 piles; ordinary things vanish after 10 minutes, gear never |
| Chest | 27 slots; sort, search, take all, deposit all, quick stack |
| Map | Zoom, pan, coordinates from spawn (east +X, north +Y), waypoints per level, death marker |
| Shield and bow | Off-hand slot, block from the front for stamina; hold to draw, release to shoot |
| Underground | Shovel, ladder, ore tiers, furnace, anvil, torches, bats, spiders, lakes, mines and grottos |
| Water | Six fish by water and land, shoals, turtles, jellyfish, sharks that hunt the raft |

---

## 2.1 Feel and fixes

### Camera (D-055, built)
Zoom is a setting with three choices, not a slider. No boss or building asks for a step further out yet.

| Step | View | Tiles | On a 1080p screen |
|---|---|---|---|
| Close (today) | 480 x 270 | 30 x 17 | 4 screen pixels per art pixel |
| **Normal (new default)** | 640 x 360 | 40 x 22 | 3 per art pixel |
| Far | 960 x 540 | 60 x 34 | 2 per art pixel |

- All steps are whole numbers, so pixels stay square. Key: plus and minus, and a slider in Settings. The mouse wheel stays with the hotbar.
- On screens where a step isn't a whole number (1440p with Close), show a little more or less world rather than blur. In a 1440 x 810 window the steps are 3, 2 and 1 screen pixels.
- The camera leans up to 2 tiles towards the pointer (can be switched off).
- Interface has its own size setting: Small, Normal, Large.
- Bosses and big buildings may ask for one step further out.
- Creatures appear 2 to 6 tiles **outside** the current view.

### Aim (D-056, built in 2.1)
Order for every click:
1. **What the pointer is on**, using the picture and not only its tile. If the hand can act on it within reach, that is the target.
2. **Nudge (Light):** otherwise the best target for what you hold within 1 tile of the pointer and within reach.
3. **The tile you point at**, or the tile in front of you if it is out of reach.

- Reach is 2 tiles for every hand action, checked when the hit lands.
- Things you use (ladder, chest, door, bed, person) always come before things you harvest on right click.
- Outline: white works, red doesn't, with a small icon of the tool you need. Nothing is outlined if nothing can happen.
- Strong help (for playing without a mouse): the nearest useful target in the half circle you face.
- Swords swing towards the pointer in 8 directions. Fighting never turns you round by itself, except in Strong.

### Bodies and depth (built in 2.1)
- Walking checks a box 10 px wide and 6 px deep at the feet. Creatures have their own size in `creatures.json`.
- Each object in `tiles.json` may have a `solid` box (width, depth, px above the picture's bottom) smaller than its tile, so you can slip past a trunk. Things you build still fill their tile, so they work as barriers. The box moves with the picture's random nudge.
- Walking straight into a corner slides you round it (up to 6 px).
- Large places are lists of parts in `data/places.json` (`stone`, `column`, `arch top`), each with its own foot line and solid box. Walk between and under.
- Things turn see-through only when they really cover you: more than a third of your body.

### Small rule changes (built in 2.1)
| Thing | New behaviour |
|---|---|
| Felled tree or cactus | Leaves a stump you can step over and build on. The tree returns after 8 to 12 minutes only if the stump is still there. Dig the stump out for good |
| Hole | Fill it with the shovel (2.1: three free strikes). Since 2.3: lay ground blocks in it, four close it |
| Bed | Sleep from dusk: skips to dawn if no enemy is near. Hunger and thirst go down as if the night had passed |
| Campfire | Night creatures won't come within 4 tiles. If something does hit you there, it hurts |
| Door | One animation; opens for you, and for people later, never for creatures |

---

## 2.2 One look
See `docs/ART_GUIDE.md` and `docs/ASSET_PLAN.md`.

**Reference scene:** `tests/scenes/look.tscn` (built) with the player, tree, rock, bush, house corner with door, chest, furnace, slime, boar and cliff, on three grounds, with a day, night and torch switch. Every new sprite is judged there: drop its PNG on the window. The cliff is a grey block of the planned size until it is drawn.

**`tools/check_art.py`:** reports colours outside the palette, black outlines, stray single pixels, wrong sheet size and missing shadows. It warns; the owner decides.

---

## 2.3 Ground and materials (D-057)

### Ground you can take and place
| Tool | Works on | Gives |
|---|---|---|
| Shovel | Grass, dirt, sand, clay, mud, gravel, snow | The block |
| Pickaxe | Stone grounds, ice, bricks | The block |
| Hoe (built, D-133) | Grass, forest floor, swamp, dirt | Tilled soil |
| Axe or hand | Laid planks and paths | The piece back |
| Bucket | Water, lava (3.5) | A full bucket |

- One dig lowers the ground's state: grass becomes dirt, dirt becomes a pit, a pit becomes a hole to the level below. Placing a block goes back up one step.
- Water next to a pit fills it, up to 7 tiles from its source, so ponds and canals work without flooding the world.
- Grass creeps back over bare dirt slowly; not under roofs.
- Digging under a building is blocked with a clear message.

**Built so far (D-074):** the shovel digs soft ground, the pickaxe stone, rocky ground and ice (D-077). A ground is four blocks deep: its surface, then the three in `"soil"` (`data/tiles.json`); taking the last one opens the hole. Swapping open ground needs its tool in the bag. Water enters pits from the second strike on, waits while someone stands in them, and never enters a finished hole. In caves a block lies on the rock and comes up again. Grass creeps back over bare dirt (D-078). Not built: buckets.

**Paths (built, D-075):** stepping stones (1 stone for 2), boardwalk (1 wood for 2), cobbles (2 stone for 3), brick paving (2 clay of one colour and 1 wood for 4, by a furnace) and the wooden floor. They lie on any open ground, also under your feet, not over pits or water. Laying one over another gives the old one back. No walking speed bonus.

### Material families
| Family | Kinds | What differs |
|---|---|---|
| Wood | Oak, birch, pine, palm, mangrove, charred, glowcap | Colour, planks, strength. Pine gives resin, palm bends for boats, charred burns longest |
| Stone | Granite, limestone, sandstone, slate, basalt, marble | Colour, bricks, strength, how fast you mine it |
| Soil | Dirt, sand, red, white and blue clay, mud, gravel, snow, ice | Clay makes bricks and pots, sand makes glass |
| Metal | Copper, tin, bronze, iron, steel, silver, gold, deep metal (3.5) | Tool level and use: silver hurts night creatures, gold is for trade and fine gear |
| Fibre and hide | Plant fibre, cotton, wool, silk; hide, thick hide, scales | Ropes, cloth, armour |
| Gems | Quartz, amber, ruby, sapphire, emerald | Accessories, trade, lamps |

**Built so far (D-076):** six woods and six stones as items, any-kind recipes, walls, doors and floors per wood, walls per stone.

| Wood | From | Stone | From rock near |
|---|---|---|---|
| Oak (`wood`) | Most forest trees | Granite (`stone`) | Mountains, forest |
| Birch | The light tree with pale bark | Limestone | Grassland, beach |
| Pine | Snowy trees | Sandstone | Desert |
| Palm | Palms | Slate | Snow |
| Mangrove | Leafy swamp trees | Basalt | Swamp, sea; one cave patch in seven |
| Charred | Bare swamp trees | Marble | Rare patches everywhere, more in caves |

**What each wood is best at (built, D-079):** oak: bed (4 for 8) and chest (5 for 10); birch: arrows (8 for 5); pine: torches (5 for 3); palm: raft (20 for 40); mangrove: boardwalk (4 for 2); charred: iron (1 log for 2) and in place of coal. Any wood still works at the old price.

**Metals (built, D-081):**

| Metal | From | Pickaxe takes | Sword | Armour set |
|---|---|---|---|---|
| Copper | 2 ore, 1 wood | Iron, silver, marble | 7 | none |
| Bronze | 2 copper and 1 tin ingots make 3 | The same, faster | 8 | 8 |
| Iron | 2 ore, 2 wood (1 charred) | Gold too | 9 | 10 |
| Gold | 2 ore, 1 coal | Everything | 10 | 12 |
| Steel | 1 iron ingot, 2 coal | Everything, fastest | 11 | 14 |
| Silver | 2 ore, 1 coal | none | 8, and 7 more against slimes, bats, spiders | none |

**Clays (built, D-084):** all baked by a furnace, except the salve.

| Clay | Under | Best for |
|---|---|---|
| Red | Beaches (2nd block down), deserts (3rd) | Red brick walls and paving |
| White | Mountain ground, from the 2nd block | White bricks; a jug takes 2 instead of 4 |
| Blue | Swamps, from the 2nd block | Blue bricks; salve from 1 clay and 1 herb |

Brick walls: 2 clay and 1 wood for 2. The jug holds 6 sips, the waterskin 3; they add up. Glass: 3 sand and 1 wood for 3, for glass walls and roofs (D-137).

**Fibres and hides (built, D-083):** 3 of one fibre make 1 cloth, 3 cloth make a tunic, 5 hides and 2 fibre make a vest. All by hand.

| Clothes | Defence | Effect |
|---|---|---|
| Plant tunic | 1 | A little cooler |
| Cotton tunic | 1 | 40% less heat and cold |
| Wool tunic | 1 | Warmth +30 (fur coat +24, defence 2) |
| Silk tunic | 1 | Sprinting tires you 30% less |
| Hide vest | 3 | Warmth +6 |
| Thick hide vest | 4 | Warmth +12 |
| Scale vest | 4 | Halves poison |

**Gems (built, D-082):** 2 rough make 1 cut, 1 cut and 1 gold or silver ingot make a ring, all at an anvil. Quartz and amber come out with any pickaxe, the others need copper.

| Ring | Effect |
|---|---|
| Quartz | Light around you, a bit less than a torch in the hand |
| Amber | Half the cold |
| Ruby | +2 damage |
| Sapphire | Thirst 40% slower |
| Emerald | Poison lasts a third as long |

- `data/materials.json` holds colour shades, hardness, tool level, burn time and strength.
- **Items are shapes times materials.** "Plank" is one shape; each wood makes its own plank with a recoloured icon and tile. New materials then cost one data entry and one colour ramp.
- Recipes ask for a tag (`any_wood`) or a kind (`birch`). Old `wood` items become oak.
- Which trees give what follows the trees already in the game: two forest shapes for oak and birch, snowy trees for pine, beach palms, swamp trees for mangrove, dead swamp trees for charred.

---

## 2.4 Creative workshop (D-063, D-085)
Built. Not yet: weather, seasons, people and hiding roofs, which wait for the milestones that bring them. Cheats have their own page, You.

| Page | Contents |
|---|---|
| Things | Every item and block as pictures, by family, with search and favourites |
| Build | Shapes and materials, brushes, blueprints |
| Life | Creatures, people, bosses; amount, elite, frozen, friendly |
| World | Time, weather, seasons, growth, difficulty, spawning |
| Go | Biomes, places, levels, waypoints, coordinates |
| Tests | Reference scene, showrooms, speed check, reset area |

- Tools: brush (1, 3, 5, 9), line, box, fill, replace, pick, select, copy, paste, turn, mirror, undo (50 steps).
- Choose the slot (ground, cover, object) and the level you work on.
- Fly with double tap Space; level up and down on Page Up and Page Down; hide roofs with H.
- A blueprint is a small JSON file: size, levels, and slot lists with names, not ids.
- Lists come from the data files. A test compares them, so nothing can be forgotten again (A-27).

---

## 2.5 Heights and ways down
All in `docs/WORLD_LAYERS.md`.

---

## 2.6 Homes and halls (D-062)

### Building
- Hold the **hammer** and a wheel of shapes opens: wall, half wall, door, window, floor, roof, stairs, fence, gate, pillar. Pick the material from what you carry or have in chests nearby.
- A ghost shows the piece in place, green or red with the reason. Drag draws a line or a room. R turns it. Ctrl+Z takes back the last placement and returns the material.
- Hit a wall with better material in hand to upgrade it in place. Taking down returns everything.
- Placing costs material directly; there is no separate step of crafting walls. *(Built, D-105: a bar instead of a wheel, with a whole house as its first shape. Half walls came with D-113. So did materials from chests within 8 tiles, D-114. R turns furniture, D-109.)*

### Walls, roofs and floors
- A wall fills its tile: top face, front face, joins on all sides. Doors and windows sit **inside** the wall and take its frame.
- A roof covers a closed room by itself when you choose "roof", with your material and one of three shapes. From outside you see it; inside it fades. *(Built, D-104: one piece per tile inside; right click again changes the shape.)*
- An upper floor needs a wall or pillar within 4 tiles below. Stairs join the levels. *(Built, D-106, storeys.gd: "Upper floor" on the hammer's bar adds a whole one.)*
- Cellars: a room below the house with stairs. *(Built, D-107, cellars.gd: "Cellar" on the hammer's bar makes all of it.)*

### The last four sets
| Set | Made of | Good for |
|---|---|---|
| Thatch | Fiber | The cheapest, on the first day. Slimes gnaw through |
| Timber frame | Wood, and 1 red clay for each piece | Looks: beams, plaster, a tiled roof and a white fence. Slimes gnaw through |
| Cobble | Cobbles (2 stone make 3) | Strong, and cheaper than granite |
| Iron | Iron ingots | Strong, and late in the game |

All have wall, half wall, window, door, floor, fence, gate, pillar, roof and staircase. *(Built, D-115.)*

### Half walls
- 13 px high, in every wood, stone and brick, for one wood, stone or brick. You look and shoot over them, but nobody walks through. They join tall walls, fences and gates, and close no room.
- One click lowers a wall, a tall wall raises it again. *(Built, D-113.)*

### Plans
- The third page of the hammer's bar: twelve buildings in any material, and up to six copies of your own. One click builds it with roof, furniture and hangings, R turns it, Ctrl+Z takes it back. Beds, chests and other crafted things are placed if you carry them. *(Built, D-112, plans.gd.)*

### Weak walls
- From difficulty level 5 (day 6 on the first island), night slimes that a wall, window, door, fence or gate of wood stops gnaw through it. Stone and brick always hold. *(Built, D-111, siege.gd. Off in Settings, Play.)*

### Rooms
| Room | Needs | Gives |
|---|---|---|
| Bedroom | Bed, light, door | Better rest |
| Kitchen | Oven or fire, table | Meals last longer |
| Workshop | Two stations, storage | Faster work |
| Hall | 40 tiles, table, six seats, two banners | Meeting place for settlers (3.0) |
| Greenhouse | Glass roof, 4 tilled soil | Every crop loves it, soil dries half as fast, no crows (D-137). Crops in winter once there are seasons (3.4) |

*(Built, D-108, rooms.gd: bedroom, kitchen, workshop and hall, the workshop saves material. The kitchen takes a campfire, cooking pot or oven (D-136) and a table or counter, the hall 40 tiles, a table, six seats and two banners on its walls, D-109 and D-110.)*

A room is closed by walls and doors, up to 400 tiles. Beauty is counted simply from matching sets and decorations.

### Stations take time
Furnace, oven and kiln take fuel and a queue, and work while you are elsewhere. Crafting uses materials from chests within 8 tiles. (The crafting window with pictures, search and filters is built, D-080.)

---

## 2.7 Underground reborn
Regions and look: `docs/WORLD_LAYERS.md`, section 5.

**The Deeps** *(built, D-116)*: a natural shaft in most 40 by 40 tiles of cave, or a mine shaft you build (8 wood, 2 iron ingots, 2 rope). Halls with pillars and lakes, in four regions *(built, D-118)*: **glowcap forest** (glowcaps as big as trees, cut with an axe), **crystal fields** (crystal spires, more gems), **sunless sea** (water with banks; a raft helps) and **buried city** (streets with lamps, houses, squares with pillars, no ore in its walls). More silver, gold and gems, no copper or tin; slate, basalt and marble instead of the stone from above. Creatures are 3 danger levels stronger. Glowcaps give light, can be eaten, and burn in a torch as well as coal.

**Own to each region** *(built, D-120)*:

| Region | Plant, and what it does | Rich in | Gem |
|---|---|---|---|
| Granite caves | pale cap: food, stew | iron | any |
| Root caves | sweet root: food, stew | copper | amber |
| Ice caves | frost bell: drink, a little health | silver | quartz |
| Sandstone halls | stone pear: food and drink | gold | ruby |
| Fungus bogs | puffball: cures poison | coal | emerald |
| Sea caves | sea grapes: food and drink | tin | sapphire |
| Glowcap forest | glowcap: food, torches | coal | emerald |
| Crystal fields | glass lily: health | silver | any, many |
| Sunless sea | moon reed: fibre | iron | sapphire |
| Buried city | ghost orchid: health, well fed | gold | ruby |

**Creatures of each region** *(built, D-121)*. They appear only there. Stats are in `data/creatures.json`, loot in `data/drops.json`:

| Region | Harmless | Others |
|---|---|---|
| Granite caves | stone beetle | bat, rock golem (sleeps) |
| Root caves | | spider (poison), root rat, centipede (poison) |
| Ice caves | frost moth | ice hound, ice golem (sleeps) |
| Sandstone halls | scarab | sand lizard, sand worm (sleeps) |
| Fungus bogs | bog slug | toad (shoots), capling (sleeps) |
| Sea caves | cave snail | blue crab, salt jelly (poison) |
| Glowcap forest | glow beetle | sporeling (sleeps), stalker |
| Crystal fields | crystal slug | crystal crab, shard bat |
| Sunless sea | salamander | lantern jelly (poison), abyss crab |
| Buried city | | stone guard (sleeps), wisp (shoots), grave hound |

**Shapes underground** *(built, D-119; worlds from `world_gen` 13)*: rivers with banks, chasms, old rope bridges over both, and great halls in the caves. Keep walking against a chasm in the caves for about a second (`chasm` in `data/balance.json`) and you fall into the Deeps right below, for 22 health; the game warns you first. Chasms in the Deeps only stop you. A rope bridge of your own crosses chasms and water underground, up to 16 tiles, one piece per tile.

**Places** *(built, D-122)*: two for each region, in `data/cave_places.json`, each with one big thing, a chest with its own table (`<region>_chest`) and guards until the chest is open. A third for each is a house with rooms from a blueprint (`data/cave_blueprints.json`, D-123). The table below is the older wish list; its places are built.

Life and finds:

| Region | Plant | Ore or gem | Creatures | Places |
|---|---|---|---|---|
| Root caves | Lantern root | Copper, amber | Bat, root crawler, burrower | Camp, giant nest |
| Ice caves | Frost lily | Tin, sapphire | Ice slime, frozen miner, white bat | Frozen ship, ice shrine |
| Sandstone halls | Dry reed | Copper, ruby | Scorpion, sand worm, mummy | Tomb, buried market |
| Fungus bogs | Puffball | Iron, emerald | Spore slime, snake, toad | Hermit's hut, fungus ring |
| Sea caves | Kelp | Silver, pearl | Crab, eel, drowned sailor | Smugglers' den, wreck |
| Granite caves | Moss | Coal, iron | Spider, golem, bat | Collapsed mine, forge |
| Glowcap forest | Glowcap | Silver, quartz | Glow moth, shroom folk, stalker | Village of shroom folk |
| Crystal fields | Crystal bud | All gems | Crystal golem, shard bat, mimic | Library |
| Sunless sea | Pale weed | Gold, pearl | Blind fish, serpent, lantern jelly | Lighthouse |
| Buried city | Ivy | Steel scrap, gold | Guardian, rat, ghost | Great hall, vault |

- Danger follows light: creatures avoid lit places, so torches and lamps are how you claim ground.
- Cracked rock looks cracked and drops when hit nearby, with a second of warning. *(built, D-125: `cracks.gd`, `cave_ins.gd`)*
- Rails are placed like floor; a cart carries you or a chest. *(built, D-124: `carts.gd`; lifts between levels in `lifts.gd`)*

---

## 2.8 People and places
- A person has: name, look, home, work, daily routine, likes, and what they think of you (0 to 5 hearts). All in `data/people.json`. *Built (D-126, D-127). Hearts and what they like to get: `favors.gd` and `data/talk.json`.*
- Routines are simple: home at night, work by day, a meeting place at noon. When you are far away they are placed where they should be, not simulated. *Built (D-126).*
- Talk is short lines chosen by weather, place, time and hearts. No dialogue trees, no story campaign. *Built (D-127), lines about the weather since 3.4.*
- Trade is swapping at first, with coins from 3.0. Stock changes every few days and depends on the biome. *Built (D-127).*
- Requests: bring, find, build, escort, defeat. One at a time per person, none that expire while you are away. *Built (D-127).*
- Villages: a square, a well, homes around it, roads to the next. *Built (D-128).*
- Existing places get a use: ruins hold blueprints and a puzzle, wrecks give salvage and boat parts, old chests refill after many days. *Built (D-129).*
- Places are made from data: things, loot, people and creatures. *Built (D-130): 24 places in `data/surface_places.json`.*
- **Density goal:** something to notice on every screen, a small place every 60 to 100 tiles, a large one every 300 to 500.

---

## 2.9 Farming and food
**Built so far (D-133 to D-137):** hoe, tilled soil, watering can, twelve crops, six fruit trees, six flowers, four soils, hens, goats, bees, manure and compost, cooking pot, oven, drying rack, 30 meals, jam and pickles, and food that goes bad if you switch it on. Scarecrows against crows, two sprinklers you fill by hand, and a greenhouse under a glass roof. 2.9 is fully built.

| Effect | Meals |
|---|---|
| Strong: hit 2 harder | goulash, dumplings, roast dinner |
| Tough: a quarter less damage | seafood stew, fish pie |
| Swift: walk 12% faster | noodle soup, omelette, pizza, honey cake |
| Tireless: work and running cost a third less stamina | mushroom risotto, porridge, fruit pie |
| Warm inside | beetroot soup, coconut curry, pumpkin pie |
| Cool head | tomato soup, stuffed tomatoes |
| Quenched: thirst half as fast | stewed fruit, fruit salad |
| Satisfied: hunger half as fast | vegetable soup, corn chowder, quiche |
| Mending: heal faster | fish soup, chicken soup, berry tart |
| Cleansed: cures poison, resists it | mushroom soup, green salad |
| Hard worker: one hit less per tree or rock | potato gratin, meat pie, cornbread |

| Plant | Soil | Lands | Wet seconds | Again after | Harvest |
|---|---|---|---|---|---|
| Wheat | good soil | grassland, mountains | 480 | - | 2 to 3 |
| Carrot | sand | grassland, beach | 360 | - | 2 to 3 |
| Potato | good soil | mountains, snow | 600 | - | 3 to 5 |
| Pumpkin | good soil | forest, grassland | 840 | - | 1 to 2 |
| Corn | clay | grassland, desert | 660 | - | 2 to 4 |
| Tomato | good soil | beach, grassland | 540 | 200 | 2 to 4 |
| Cabbage | clay | snow, forest | 540 | - | 1 to 2 |
| Onion | sand | desert, mountains | 420 | - | 2 to 4 |
| Beetroot | clay | snow, swamp | 420 | - | 2 to 4 |
| Strawberry | good soil | forest, mountains | 540 | 200 | 2 to 4 |
| Melon | sand | desert, beach | 780 | - | 1 to 2 |
| Rice | mud | swamp, beach | 540 | - | 3 to 5 |
| Sunflower (flower) | sand | grassland, desert | 360 | 180 | 2 to 3 |
| Tulip (flower) | good soil | grassland, snow | 360 | 180 | 2 to 3 |
| Rose (flower) | clay | forest, mountains | 360 | 180 | 2 to 3 |
| Lavender (flower) | sand | mountains, beach | 360 | 180 | 2 to 3 |
| Poppy (flower) | good soil | desert, grassland | 360 | 180 | 2 to 3 |
| Iris (flower) | mud | swamp, forest | 360 | 180 | 2 to 3 |
| Apple (tree) | good soil | forest, grassland | 1440 | 480 | 3 to 5 |
| Pear (tree) | clay | grassland, mountains | 1440 | 480 | 3 to 5 |
| Cherry (tree) | good soil | snow, forest | 1440 | 480 | 5 to 8 |
| Orange (tree) | good soil | beach, grassland | 1440 | 480 | 3 to 5 |
| Plum (tree) | mud | swamp, mountains | 1440 | 480 | 3 to 6 |
| Fig (tree) | sand | desert, beach | 1440 | 480 | 3 to 6 |

- Speed: 1, and 0.25 more for the right soil, 0.25 more for the right land, 0.15 more beside a flower in bloom.
- Crops that don't bear again give 1 to 2 seeds back. Trees and plants that bear again stay.
- Good soil is grass, forest floor and dirt; sand is beach and desert; mud is swamp and mud blocks; clay is all clay blocks. You can lay the soil you want.

- Growth uses game time, so it goes on while the area is not loaded. Unwatered crops pause.
- Manure adds 0.25 to the speed, compost 0.5, until the next harvest. A beehive within 5 tiles adds 0.1. Seasons later (3.4).
- Animals need food, water and a shed; they breed slowly. Neglect stops produce, it doesn't kill.

| Animal | House, room | Gives | Young | Grown after | From |
|---|---|---|---|---|---|
| Hen | hen house, 4 | an egg a day, in the house | every 4 days | 3 days | farmers |
| Goat | goat shed, 3 | milk every 1.25 days, by hand; wool a third of the time | every 5 days | 4 days | farmers, wild goats |
| Bees | hive | honey every 4 days, every day with 6 flowers or fruit trees within 5 tiles | - | - | felled trees, farmers |

- Each animal eats one portion of feed and one of water a day; a trough holds 24 of both. What an item is worth is in `data/keeping.json` (berries 1, wheat 4, pumpkin 6). Manure: one per animal every 2.5 days.
- Meals: base plus extras decide the effect, so players can experiment. Food spoils only if the player switches that on.

---

## 3.0 Your empire
| Rank | Needs | Opens |
|---|---|---|
| Camp | Banner, fire, bed | First settler |
| Village | 4 settlers, storage, kitchen | Jobs, trader visits |
| Town | 10 settlers, wall, workshop, hall | Trade routes, guards, second settlement |
| City | 25 settlers, three districts, a great project | Titles, rare settlers, world projects |

- *Built (D-138):* the banner, its land (25, 33, 49, 65 and 81 tiles wide), the ranks and their page. A bare banner is a claim. A wall has 300 tiles or more inside. Districts: 6 bedrooms, 40 tilled soil, 2 workshops. *Not built yet:* titles, rare settlers and world projects.

- **Jobs:** farmer, woodcutter, miner, cook, smith, builder, hauler, guard, fisher, healer. A settler works from a station or zone and uses shared chests. *Built (D-139):* all but healer, from the first settler on. *Storage (D-140):* each chest has a kind, set for one chest or its whole room; "Only mine" and locked items are left alone. No zones for work: they use every field and station on your land.
- **Needs:** bed, food, safety, and something they like. Shown as one face, with the reason one click away. *Built (D-139):* bed, food and safety with the reason. *Built (D-141):* the face, and a wish: one thing near their bed.
- **Raids:** a day's warning, sized to the town's rank, with a prize. Off, normal or hard in Settings. *Built (D-142):* 5, 9 or 14 raiders for a village, town or city, camps are left alone. Away, your defence is counted against them.
- **Trade (D-143, built):** a town has 2 routes, a city 4, to its other settlements and to villages you found, up to 520 tiles away. A cart takes 20 of each of 3 kinds, a boat 40. Up to 4 settlements, one more for every town.
- **Great works (D-144, built):** a town can build a harbour, market, town wall, great hall and lighthouse, one at a time and one of each, together. One of them is the great project of a city. Since 3.1 a harbour looks after your own boats, and old lighthouses stand out at sea (D-149).
- **Everything you own (D-145, built):** the page "Yours" of the map lists settlements, outposts and trade routes with what is wrong there, and shows beds, chests, workplaces, fields, animals, defences and great works on the map.
- **Away time:** work is worked out as output over time when you return, limited by storage and supplies, the same way as machines (3.2).
- At most 25 settlers move at once in view; the rest are shown at work.

## 3.1 The sea
- **Seabed (D-146, built):** clear water shows the bottom up to 2 tiles from land, dimly at 3, and on sandbanks further out. Coral reefs lie in warm seas, kelp in cold ones. Right click takes weed, coral, shells and pearls from the raft or the shore; they grow back in 2 to 8 days. A sunken ship gives three hauls, once.
- **Diving (D-147, built):** H takes you under from the raft, or from the shore when you face the water, and up again. You swim over the same bottom you see from above. Air lasts 40 s, 25 s more with a diving mask and 80 s more with a diving helmet; a spring of bubbles in the ground refills it. Without air you lose 9 health a second. Without a raft you can only come up beside land; swimming against land walks you out. In deep water lie sponges, sea fans, chests and springs that only divers find, and two more hauls wait in every sunken ship. No eating, building, fishing or fighting tools of land down there, but you can swing at sharks. Numbers: "diving" in `data/balance.json`.
- **Boats (D-148, built):** canoe (50 health, 9 slots, 1.8 times walking pace), sailing boat (110, 18, 2.5) and cargo ship (220, 45, 1.6). They stay where you leave them. Sharks and rocks harm the boat, not you; on the raft you are still the one who is bitten. 3 wood and 1 resin mend 20. Four things can be built into each: faster, copper plates (half as much health again, half the harm from rocks), 9 more slots, a lantern. A boat that sinks lies on the bottom with its cargo until you dive for it. Rocks stick out of the sea from 4 tiles off the coast. Numbers: `data/boats.json`.
- **Docks (D-149, built):** 2 wood make 2. They begin at the shore or at another dock and go out as far as you like. Chests, torches, fences and walls can stand on them; boats and divers go round them.
- **Harbours (D-149, built):** within 16 tiles of the harbour or boat landing of your settlement, the page of a boat has "Unload", which brings the hold into the chests of the town. A harbour also mends 1 health every 2 seconds, free.
- **Old lighthouses at sea (D-149, built):** at most one in every 96 × 96 tiles, on a rock among other rocks. 6 resin and 1 torch light one for good: it gives loot once, shows 70 tiles around and where the next one stands, and no new sharks appear within 40 tiles.
- **Currents (D-149, built):** winding bands in deep water that carry a raft or boat at up to 0.7 times walking pace, a diver half as fast. None near docks, in shallow water, or with a rod in your hand.
- **Island chains (D-150, built, new worlds only):** at most one in every 384 × 384 tiles, never near the start: six flat islands in a sea of their own. By climate they are frost isles (penguins, seals), palm isles (giant tortoises, coconut crabs) or fire isles (iguanas, lava crabs; black sand, lava rock, steam and ore). These creatures live nowhere else. You find a chain on your map once you come near.
- **Bosses of the lands (D-160, built):** Slime King (grassland), Great Boar (forest), Tide Crab (beach), Bog Toad (swamp), Yeti (snow), Dune Worm (desert), Stone Giant (mountains), Spider Queen (caves). Right click its home or a calling stone: first it says what it wants, then it comes. Below half its health it is faster, and most call help. The Tide Crab takes 30% from the front and 15% in its shell. Under the ground or in the air a boss can't be hit. Each leaves one prize for sure, a trophy and materials.
- **The kraken (D-150, built):** called with a bait (2 shark meat, 2 crab meat, 4 seaweed, 1 rope) from a boat on the deep sea. Foam shows where an arm comes up; a second later it slams down and harms the boat. Arms stay up about 3 seconds and can be hit, which hurts the kraken. After three arms the head comes up further off for 6 seconds and spits ink. Below half its health arms come in pairs. It leaves if you spend 4 seconds in shallow water, ashore or diving. It leaves the Kraken's eye (+3 damage, boats take 40% less harm), pearls, gold and a trophy. As with every boss the bait is only used up when it dies.
- **Fishing (D-151, built):** the float lands up to three tiles out. It twitches once (no bite yet: a click pulls it in), then goes under with a "!" and a sound. You have 1 second to click. Miss it and the next bite comes by itself. In the fight, holding any of the click, use or swing buttons pulls the line tight and letting go gives line; stay in the green part, which the fish moves. In the green the fish comes closer, outside it gets away again. How hard it pulls is "pull" in `data/fish.json`. An iron rod has more green and 0.4 seconds more to click. At a shoal they bite soon, and two come up. An open menu pauses the fight; walking away ends it. Numbers: "fishing" in `data/balance.json`.

## 3.2 Power and automation
- Networks have supply and demand; too little power slows machines rather than stopping them.
- While an area is not loaded, everything goes on as usual: power, conveyors, machines, doors and carts are always worked out, step by step (D-155, built).
- **Sources (D-152, built):** water wheel 8 (on running water beside the bank; in caves any water runs), windmill 4 and 2 more per level of height (4 tiles apart), solar panel 4 in daylight, burner up to 8. Windmill and panel need open sky.
- **Lines (D-152, built):** wires and machines that touch are one line. Free power goes first, then batteries (600 each), then burners; what is left over fills the batteries. With too little, everything gets the same share: lamps dim, and later machines slow down.
- **Conveyors (D-153, built):** 2 tiles a second, one thing on each, no power. They lead into chests, machines, burners and each other, not over slopes. What lies on them rides along; they carry you at 26 px a second.
- **Hoppers (D-153, built):** one thing a second, no power. They take from what lies behind them (a chest, a machine, the ground) and give to what lies ahead. They can let only one kind of thing through.
- **Machines (D-153, built):** auto-miner (3 power, 2 tiles, one ore or coal in 8 s), sawmill (2 power, 3 tiles, one log in 8 s), both at full speed from 4 rocks or trees on, which are never used up, and no gems; auto-furnace (4 power, 6 s, every furnace recipe but jugs); harvester (2 power, 3 tiles, one field in 2 s, sows again); electric sprinkler (1 power, 3 tiles). Six things wait inside, then a machine stops.
- **Electric door (D-154, built):** 1 power all the time. Open with power, shut without, or turned round with a right click. It never shuts on someone. **Pressure plate:** a switch that is on while anyone stands on it and 3 s longer.
- **Electric rails (D-154, built):** 2 power while a cart is on them. They speed up what rolls over them to 190 px a second; one every 8 tiles keeps a cart going. A cart that stands on one leaves after 4 s without loading, 20 s at most. Without power they stop a cart, but not the one you ride.
- **Shock trap (D-154, built):** 8 damage and 1.5 s of standing still for all within 24 px, then 3 s of charging at 3 power.
- **Lift (D-154, built):** 2 power while it moves goods, two a second. From the top to the bottom, from anywhere else to the top. It joins the lines of its levels.
- **Burner (D-152, built):** a tank of 1200. Wood 60, charred log 120, coal 240. It uses only what it delivers.
- **Lamps (D-152, built):** electric lamp 1 power, 5 tiles; street lamp 2 power, 8 tiles. They use power only when it is dark around them.
- **Wires (D-152, built):** they lie beside the map's tiles, so under walls and machines too, but not on water, chasms or holes, or in other people's homes. A wire joins the one right above or below it.

## 3.3 Fighting and gear
- Each weapon has reach, arc, speed, stamina cost and one special move on a held click (built, D-156: numbers in `data/weapons.json`).
- Enemy families share a role system, so a biome's enemies work together (built, D-157: numbers in `data/families.json`).
- Every piece of gear is its own object with its own stats, so you may own several swords, four of a kind at most (A-17, built, D-159).
- Upgrades (built, D-159): +1 to +3 at an anvil, for 2, 4 and 6 of the bars it is made of, plus 4 coal for the second and a cut gem for the third. A weapon gains a tenth of its damage each time (at least 1), armour 1 defence, a tool 1 power, a shield 4% and 1 stamina.
- Enchantments (built, D-159): one on each piece; a new one takes the place of the old. Numbers and costs in `data/gear.json`. Rare and epic finds have one in 35% of cases.
- Gear sets (built, D-159): head, body and feet. Two worn give the first bonus, three both.
- Accessories: three slots that take any accessory (built, D-158). Each is one number in `data/items.json` that `Survival.worn_value()` adds up.

## 3.4 Weather, seasons, companions
- **Weather (D-161, built):** clear about 55% of the time, rain or snow 20%, clouds 10%, storms of all kinds 6%, fog in the morning (in swamps all day) 5%, heat by day 3%. One kind stays about 45 seconds at a place on average (a day is 240). Lightning every 5 to 12 seconds in a storm, 1.1 seconds of warning, 22 damage to you and 14 to creatures. A storm takes 3 health from a boat on open sea every 4 seconds. Numbers: `data/weather.json`.
- **Seasons (D-162, built):** 10 days each. A crop out of season grows at half speed, in winter not at all where snow falls. Warmth: summer +4, autumn -4, winter -14 (half in mild lands). Picked plants: 1.5 times as fast in spring, 0.3 in winter. Special day: the 6th. Numbers: `data/seasons.json`, seasons of crops in `data/crops.json`.
- **World events (D-164, built):** one day in three, from day 3. Star: 22 to 38 tiles away, 3 or 4 star iron, copper pickaxe. Lights: crops ×3, stamina ×2, rare fish as with a good rod, three times as likely in winter. Herds: 5 to 8 animals every 22 to 38 seconds, from 6:43 to 17:17. Slimes: 2.5 times as fast, 1.6 times as many, double loot, from day 6. Numbers: `data/events.json`.
- **Companions (D-163, built):** 3 or 4 meals with 6 seconds of chewing after each. Horse 1.6 times your speed, camel 1.35; galloping costs half the stamina. Donkey 18 slots, camel 9. The wolf warns from 150 px, goes for what is within 76 px of you and bites for 4 every 1.1 seconds. The fox fetches from 150 px. Numbers: `data/companions.json`, "companion" in `data/balance.json`.

## 3.5 The Core
- **The level (D-165, built):** reached by shafts in the Deeps, your own mine shaft, a lift or a chasm. Heat replaces cold as the danger. Magma fields, obsidian halls, silent foundry; adamant and nightsteel, melted only in an ancient forge woken with a machine heart.
- Planned, not built: a way straight down through the volcano.
- **Dungeons (D-167, built):** built from the room blueprints in `data/dungeons.json`, always with a way back out. Thirteen rooms: entry, three with a key, one with treasure, the rest fights and traps, and the hall of the boss. Keys: copper, silver, great, each behind the door of the one before. Strength on top of the day: crypt +4, temple +5, vault +7. Spikes: 16 damage, out 0.7 of every 2.6 seconds, with 0.3 seconds of warning. Statues: 12 damage, every 2.2 seconds. A beaten one rests 20 days. Numbers: "dungeons" in `data/balance.json`.

- **Portals (D-168, built):** 20 stone, 6 obsidian, 2 gold ingots, 4 crystal each; no cost to travel. 1.2 seconds of standing still ("portals" in `data/balance.json`); more than 5 px away, or a hit, stops it. Names up to 20 letters, six colours. Not in dungeons, in hills, upstairs or on docks. Not with a boss awake, not from a boat. Mounts and animals that follow come along as they do through any way down.

- **Collection book (D-169, built):** key K, or the button in the journal. A fish counts once caught, a plant or thing of the sea floor once in your bag, a creature within 7 tiles on your level, a place once it is in the journal (lands and regions once you stand in them), a blueprint once built with the hammer or, for the old ones, learned in a ruin. Three prizes a page (`data/collection.json`).

## 3.6 Cloud saves
Free options checked on 2026-12-25 (check again before building):

| Option | For | Against |
|---|---|---|
| Epic Online Services, Player Data Storage | Free; the same service can link players online | Needs an add-on and a developer account; size limit per player |
| Talo (open source, has a Godot plugin with saves) | Simpler to set up | Free limits not checked |
| Supabase | Full database | Free projects are reported to pause after about a week unused |

Upload on manual save and quit; ask which to keep on a conflict; never delete the local file.

## 3.7 Co-op
- Godot's built-in multiplayer is free (LAN or direct address). The host owns and saves the world; others send what they press.
- No free dedicated servers are planned.
