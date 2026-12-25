# Wildlands

A pixel-art survival game with an endless procedurally generated world, built with Godot 4. Gather, craft, build a home, survive the nights, and explore by land and water.

![Wildlands: a house with a campfire at the edge of the island](docs/screenshot.png)

| Build a shelter | Survive the night | Sail on |
|---|---|---|
| ![Building a house](docs/media/build.gif) | ![Fighting slimes at night](docs/media/night.gif) | ![Sailing to a new island](docs/media/sail.gif) |

## Goal
There is no win screen. Stay alive for as long as you can: every day is more dangerous than the last.

Craft a raft, face water and press **Q** to board. Steer with WASD, then face open land and press **Q** to go ashore. (Saves from before 1.1 still use it to sail to a new island.) The raft needs:
- 40 wood
- 5 rope (3 fiber each, from cacti in the southern desert)
- 6 resin (from snowy trees in the north)
- 4 hides (from animals)

## Features
- **Creative mode:** choose it for a new game, or switch it on from the Esc menu
- **Raft:** build it and steer across water
- **Endless world:** walk as far as you like; every seed gives a different world, and difficulty rises with days survived
- **Seven biomes:** grassland, forest, desert, snow, swamp, mountains and beach, each with its own resources, creatures and hazards
- **Landmarks:** ruins, shipwrecks, cave entrances and loot chests, with a minimap that fills in as you explore
- **Underground:** go down a cave mouth for ores, smelt them in a furnace into better tools, and light your way with torches
- **Building:** walls, doors, floors, a bed to wake in, a storage chest, campfires and lean-tos
- **Survival:** health, hunger, thirst, stamina and body temperature, with poison and well-fed effects
- **Crafting and cooking:** tools, camp gear, clothing, building pieces and meals, all from data files
- **Day and night:** slimes come out after dark; fight them, stay by a fire or close your door
- **Food from the wild:** berry bushes, mushrooms, coconuts, hunting and fishing
- **Saves:** three slots, seed entry, optional hardcore mode, a run summary when you die, and a stats screen with all-time totals
- Original sound effects and day/night music, with volume and fullscreen settings

## Controls
These are the current controls. They change in 1.4 (E for inventory, right click to use); see the roadmap.

Tools work from your hand: hold the axe or pickaxe to use it. Trees can be chopped by hand, slowly; rocks need a pickaxe.

| Key | Action |
|---|---|
| WASD | Move |
| Shift | Sprint |
| Mouse | Aim (walking backwards keeps you facing it) |
| Left click | Hit a creature; chop or mine (hold to repeat) |
| Right click | Use what you point at, or what you hold: place, eat, drink, heal, wear, fish, board |
| 1-9, wheel | Choose the hotbar slot in your hand |
| I | Inventory (click to move, right click to split, shift click to jump) |
| Z | Smart aim on or off |
| F1 | Show or hide the controls on screen |
| E | Chop, mine or pick what you face; drink at a pond; fish; open a chest; set your bed |
| F | Eat (safe food first) |
| T | Drink from the waterskin, or a coconut |
| G | Change clothes |
| H | Use a salve |
| C | Crafting menu (A/D tab, W/S select, E craft) |
| V | Choose which piece to place |
| Q | Place it, or board and leave the raft |
| B | Creative tools (creative mode only) |
| X | Take back something you placed |
| Space | Attack |
| M | Island map (pink ruin, orange wreck, black cave, yellow chest) |
| Tab | Stats screen |
| Esc | Pause menu (resume, save, settings, quit to title) |
| R | After dying, wake at your bed or start over |

In a storage chest: **A/D** switch side, **W/S** select, **E** move one, **F** move all, **Esc** close.

Progress is saved when you choose **Save** in the pause menu. Hardcore runs also save themselves at the start, at each dawn and when you quit, and are deleted when you die.

## Download
Grab the latest `.zip` from the [Releases](../../releases) page, unzip, and run `Wildlands.exe`.
Windows may show a SmartScreen warning because the exe is unsigned. Click "More info" then "Run anyway".

The latest release is `v0.9.0`, which is older than the game described here. To play the current version, open the project in Godot 4.8 and press **F5**.

## Roadmap
- [x] Bigger, data-driven world (M10)
- [x] Texture overhaul (M11)
- [x] More biomes and scenery (M12)
- [x] More survival stats (M13)
- [x] Endless survival and shelter building (M14)
- [ ] Playtests for M11 to M14, then the 1.0 release
- [ ] Endless world, inventory and loot, elites and bosses (built, waiting for playtests)
- [ ] Better controls and combat, dropped items, a full chest screen
- [ ] Map zoom, coordinates and waypoints
- [ ] Matching art and more animation
- [ ] Shields, bows, and the rest of the underground
- [ ] Water life, farming, NPCs, automation
- [ ] Cloud saves and possibly co-op

The long-term goal is a big open-world survival game. It is a work in progress.

See [`docs/ROADMAP.md`](docs/ROADMAP.md) for the order, and [`docs/FEATURE_SPECS.md`](docs/FEATURE_SPECS.md) for details.

## Built with
Godot 4.8, GDScript. Art and audio are partly generated by Python scripts in `tools/`.

## Credits
See [`CREDITS.md`](CREDITS.md). Contributors and AI assistants: start with [`AGENTS.md`](AGENTS.md).
