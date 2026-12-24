# Wildlands

A pixel-art survival game with procedurally generated islands, built with Godot 4.

![Screenshot](docs/screenshot.png)

| Build a shelter | Survive the night | Sail on |
|---|---|---|
| ![Building a house](docs/media/build.gif) | ![Fighting slimes at night](docs/media/night.gif) | ![Sailing to a new island](docs/media/sail.gif) |

## Goal
Stay alive for as long as you can. Every day is more dangerous than the last.

When you are ready, move on: craft a raft, face the sea and press **Q** twice to reach a new island. You need:
- 40 wood
- 5 rope (3 fiber each, from cacti in the southern desert)
- 6 resin (from snowy trees in the north)
- 4 hides (from animals)

What you carry comes with you. Your base stays behind.

## Features
- Endless survival across island after island, with rising difficulty
- Build a home: walls, doors, floors, a bed to wake in and a storage chest
- Three save slots, seed entry, optional hardcore mode, and a run summary when you die
- Volume and fullscreen settings
- Seeded procedural island generation (simplex noise) with animated water and foamy shorelines
- Pixel-art world: layered trees, boulders, berry bushes, flowers, a walking character
- Chop trees for wood, mine rocks for stone, pick berries from bushes (they regrow)
- Health, hunger, thirst, stamina and body temperature, with poison and well-fed effects
- Cooking, warm and cool clothing, and a lean-to for shelter
- A stats screen with this run and all-time totals
- Seven biomes with their own resources, creatures and hazards, plus ruins, wrecks, caves and loot chests
- Crafting: make a pickaxe, an axe and a campfire from a data-driven recipe list
- Day/night cycle: slimes come out at night, so fight them or stay near a campfire
- Sound effects and day/night music
- Snow and desert regions, regrowing trees, rabbits and fishing
- Save and continue from the title screen
- Pixel-art HUD with hearts, hunger, thirst, stamina and temperature bars, and an item hotbar

## Controls
- **WASD**: move
- **Shift**: sprint
- **E**: chop the tree / mine the rock / pick the bush you're facing, drink at a pond, or fish (with a rod)
- **F**: eat (safe food first)
- **T**: drink from the waterskin, or a coconut
- **G**: change clothes
- **C**: open/close the crafting menu (**A/D** tab, **W/S** select, **E** craft)
- **V**: choose which piece to place
- **Q**: place it on the tile you're facing, or (twice) sail away on the raft
- **X**: take back something you placed
- **H**: use a salve (crafted from swamp herbs)
- **Tab**: stats screen
- **M**: show the island map (pink ruin, orange wreck, black cave, yellow chest)
- **Space**: attack
- **Esc**: pause menu (resume, save, quit to title)
- **R**: after dying, wake at your bed or start over

Progress is only saved when you choose **Save** in the pause menu. Hardcore runs also save on their own.

## Download
Grab the latest `.zip` from the [Releases](../../releases) page, unzip, and run `Wildlands.exe`.
Windows may show a SmartScreen warning because the exe is unsigned. Click "More info" then "Run anyway".

## Roadmap
`v0.9.0` is the latest release; 1.0 (endless survival and shelter building) is in testing. See [`docs/ROADMAP.md`](docs/ROADMAP.md).

## Built with
Godot 4, GDScript

## Credits
See [`CREDITS.md`](CREDITS.md). Contributors and AI assistants: start with [`AGENTS.md`](AGENTS.md).
