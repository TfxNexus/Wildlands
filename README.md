# Wildlands

A pixel-art survival game with an endless procedurally generated world, built with Godot 4. Gather, craft, build a home, survive the nights, and explore by land and water.

![Wildlands: a house with a campfire at the edge of the island](docs/screenshot.png)

| Build a shelter | Survive the night | Sail on |
|---|---|---|
| ![Building a house](docs/media/build.gif) | ![Fighting slimes at night](docs/media/night.gif) | ![Sailing to a new island](docs/media/sail.gif) |

## Goal
There is no win screen. Stay alive for as long as you can: every day is more dangerous than the last.

Craft a raft, point at water with the raft in hand and right click to board. Steer with WASD, then point at open land and right click to go ashore. To fish from the raft, stop, hold a rod and right click the water. (Saves from before 1.1 still use it to sail to a new island.) The raft needs:
- 40 wood
- 5 rope (3 fiber each, from cacti in the desert)
- 6 resin (from snowy trees)
- 4 hides (from animals)

## Features
- **Creative mode:** build with brush, line, fill, copy, paste, undo and blueprints, fly, and control time and creatures. Choose it for a new game, or switch it on from the Esc menu
- **Materials:** six woods, six stones, three clays, seven metals, gems, cloth and hides, each good at something; dig up any ground and lay it elsewhere
- **Raft:** build it and steer across water
- **Endless world:** walk as far as you like; every seed gives a different world, and difficulty rises with days survived
- **Hills and mountains** (new worlds): climb the slopes between the cliffs, or build ladders and stairs, and keep walking against an edge to hop down
- **Seven biomes:** grassland, forest, desert, snow, swamp, mountains and beach, each with its own resources, creatures and hazards
- **Landmarks:** ruins, shipwrecks, cave entrances and loot chests, with a minimap that fills in as you explore
- **Underground:** go down a cave mouth for ores, smelt them in a furnace into better tools, and light your way with torches
- **Building:** walls, doors, floors and paths in many materials, a bed to sleep and wake in, a storage chest, campfires and leaf shelters
- **Survival:** health, hunger, thirst, stamina and body temperature, with poison and well-fed effects
- **Crafting and cooking:** tools, camp gear, clothing, building pieces and meals, all from data files
- **Day and night:** slimes come out after dark; fight them, stay by a fire or close your door. Later they gnaw through wood, so build with stone
- **Food from the wild:** berry bushes, mushrooms, coconuts, hunting and fishing
- **Water life:** fish shoals, turtles and jellyfish, and sharks that hunt your raft in deep sea
- **Saves:** three slots, seed entry, optional hardcore mode, a run summary when you die, and a stats screen with all-time totals
- Original sound effects and day/night music, with volume and fullscreen settings

## Controls
Keys can be changed in Settings > Controls (mouse buttons, Esc and 1-9 are fixed).

Tools work from your hand: hold the axe or pickaxe to use it. Trees can be chopped by hand, slowly; rock and ore need a pickaxe. Break something you built to get it back (a chest must be empty first).

One swing hits everything in reach, so a creature and the tree behind it both take damage. After a creature hits you, you are knocked back and safe for a moment.

| Key | Action |
|---|---|
| WASD | Move |
| Shift | Sprint |
| Mouse | Aim (walking backwards keeps you facing it) |
| Left click | Swing: hits creatures and chops, mines or breaks at once (hold to repeat) |
| Right click | Use what you point at, or what you hold: open, sleep, place, eat, drink, heal, wear, fish, board. With nothing to use, hold it to block with a shield |
| Hammer in hand | Right click builds what the bar shows, straight from wood, stone or bricks. Hold and drag for a line, a room or a whole house. T and G change shape and material, V switches between house and furniture, R turns a piece, left click takes down or cancels, Ctrl+Z takes back |
| Ctrl+Z | Take back what you built last |
| Hold left click (bow) | Draw, then release to shoot at the mouse. Holding Space shoots the way you face |
| 1-9, wheel | Choose the hotbar slot in your hand |
| Q, Ctrl+Q | Drop one of what you hold, or the whole stack. In the inventory, drag an item outside the window |
| E | Inventory (click to move, right click to split, shift click to jump); closes any open screen |
| F | Use without a mouse: chop, mine or pick what you face; drink; fish; open a chest; sleep in your bed |
| Z | Aim help: Off, Light or Strong (Strong suits playing without a mouse) |
| F1 | Show or hide the controls on screen |
| C | Crafting menu (A/D tab, W/S select, F craft) |
| B | Creative tools (creative mode only). Space twice flies, Page Up and Page Down change level, Ctrl+Z undoes building |
| Space | Swing, like left click |
| M | Full map: drag to pan, wheel to zoom, right click to add a waypoint (pink ruin, orange wreck, black cave, yellow chest) |
| J | Journal: every place you found, what it is good for, and when to come back |
| K | Collection: every fish, plant, creature, place and blueprint there is to find, with prizes |
| X | Zoom the corner map (or use its + / - buttons or the wheel over it) |
| + / - | See less or more of the world (also in Settings, with the interface size) |
| Tab | Stats screen |
| Esc | Pause menu (resume, save, settings, quit to title) |
| R | After dying, wake at your bed or start over |

In a storage chest, the chest is on top and your backpack below. Click or drag to move stacks, right click to split, shift click to send a stack across, and drag outside to drop it. By keyboard: **WASD** select, **F** send one, **Shift+F** send the stack, **E** or **Esc** close.

The inventory and chest have icon buttons (mouse); rest on one to see its name. **Search** (magnifier) and the **filter** (all, tools, armour, food, materials) fade everything else. **Sort** cycles name, type and amount. Chests add **take all**, take what you carry, **deposit all** and deposit what the chest has; deposits leave the hotbar. In either screen, point at a stack and press **1-9** to swap it into that hotbar slot. In the inventory, **shift click** armour to wear or remove it.

Progress is saved when you choose **Save** in the pause menu. Hardcore runs also save themselves at the start, at each dawn and when you quit, and are deleted when you die.

## Download
Grab the latest `.zip` from the [Releases](../../releases) page, unzip, and run the `.exe` inside.
Windows may show a SmartScreen warning because the exe is unsigned. Click "More info" then "Run anyway".

The latest release is `v2.4.0`. To play from source, open the project in Godot 4.8 and press **F5**.

## Roadmap
Wildlands is a long-term project: always playable, never "finished". The idea it is growing towards is **one connected world seen from above**. The hill you climb is the hill you can dig into, the cave inside leads down into the deep, and the tower you build on top is just as real.

**Built so far:** endless world, seven biomes, survival, crafting, building, chests, elites and bosses, better controls, loot on the ground, map and waypoints, shields and bows, a cave layer with smelting, fishing and water life.

**Next**

| | Milestones |
|---|---|
| **I. Make it feel right** | Wider view and better aim (2.1), one art style for the whole game (2.2) |
| **II. A world you can shape** | Dig up and place any ground, many woods and stones (2.3), a real creative workshop (2.4), hills, cliffs and new ways into caves (2.5), proper houses with roofs and upper floors (2.6), a new underground (2.7) |
| **III. A living world** | People and villages (2.8), farming (2.9), your own town and empire (3.0), the sea (3.1), machines (3.2), deeper combat (3.3), weather, seasons and pets (3.4), the Core (3.5) |
| **IV. Share it** | Cloud saves, maybe co-op, a store release |

See [`docs/ROADMAP.md`](docs/ROADMAP.md) for the order, [`docs/WORLD_LAYERS.md`](docs/WORLD_LAYERS.md) for how height and caves will work, and [`docs/FEATURE_SPECS.md`](docs/FEATURE_SPECS.md) for details.

## Built with
Godot 4.8, GDScript. Scenery art is from free CraftPix packs; other art and all audio are made by Python scripts in `tools/`.

## Credits
See [`CREDITS.md`](CREDITS.md). Contributors and AI assistants: start with [`AGENTS.md`](AGENTS.md).
