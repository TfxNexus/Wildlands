# World levels: underground, ground, and above

Design for milestones 2.3 (data), 2.5 (hills and ways down), 2.6 (upper floors), 2.7 (caves) and 3.5 (the Core). **Built so far (D-086 to D-089): caves on level -1, hills, cliffs, ramps, ladders, stairs, hopping down, tints, the map, upper floors (D-106) and cellars (D-107)** (`heights.gd`, `cliffs.gd`, `ledges.gd`). The rest is planned. Decisions D-057 to D-059.

Before 2.5 the world was flat: one surface, and one cave layer hidden far to the south in the same grid (D-045).

## 1. The idea in one paragraph

The world has seven levels, from -3 to 3. A hill is solid ground up to its top. Dig into its side and you are inside it (built, D-097). Dig down from there and you reach the caves. Put a floor on a wall and you have a second storey, and if a hill stands beside your house, a bridge can join the two, because both are level 1. One rule covers hills, caves, cellars, towers and bridges.

```
 level
   3   peaks, tower tops                 /\
   2   high shelves, second upper floor /  \___        ______
   1   hills, first upper floor     ___/       \======|house|   <- bridge at level 1
   0   ground, sea, inside of hills /  [cave]    \_____|house|_____ ~~~~ sea ~~~~ (you dive to its bottom, D-147)
  -1   Caves, cellars                  [ | hall ]      |cellar|
  -2   Deeps                             [ | sunless sea ]
  -3   the Core                             [ magma ]
  -4   dungeons, each on its own, reached only through its door (D-167)
```

| Level | Natural | Built |
|---|---|---|
| 3 | Mountain peaks | Towers |
| 2 | High shelves | Second upper floor |
| 1 | Hills, plateaus | First upper floor, bridges, wall walks, treehouses |
| 0 | Ground, water surface, inside of hills | Houses, roads |
| -1 | Caves, also under the sea (the seabed you dive to belongs to level 0, D-147) | Cellars, mines |
| -2 | Deeps | Deep bases, lifts |
| -3 | The Core | Late game (built, D-165) |
| -4 | Dungeons | Nothing, only torches. Not below the Core in any way you can walk: a door on the surface, in the caves or in the Deeps leads there (D-167) |

## 2. How you move between levels

- **Walk** freely between neighbouring tiles of the same level.
- **Up or down one level:** ramp, stairs, ladder, rope, lift.
- **Drop** off an edge: one level is a small hop, two hurts, three hurts a lot. Railings stop it. You can't walk up a cliff.
- Most creatures follow the same rules. Flyers ignore edges, climbers (spiders, goats) go up cliffs.
- Sounds, light and creatures stay on their own level, except through an opening.
- From higher ground arrows fly further, and you uncover more of the map.

## 3. How height is shown from above

The hard part of a top-down game: the player must know the level without reading a number. Seven rules, used everywhere.

1. **The grid never shifts.** A tile on level 2 is drawn at the same place on screen as the tile below it. So the mouse always points at the tile it seems to point at, and building stays exact. (The other way, sliding high ground up the screen, looks taller but breaks aiming and hides tiles.)
2. **A hill is one solid shape (D-090).** Rock shows on every side: two full tiles to the south, taller than the player, a band of 11 px to the east and west, and a thin one to the north. The light comes from the north-west: western rock is bright, eastern rock dark, and the hill throws its shadow to the south-east. The southern face takes the place of the hill's two southern rows: you can't stand on it from above, and from below it is what you mine to break in. Edges are at least six tiles apart, and nothing smaller than two tiles sticks out or in.
3. **Lower means cooler and darker, higher means lighter.** Each level away from yours is tinted by about a sixth. High ground throws a soft shadow on the ground below it.
4. **What covers you opens up.** Walk under a roof, a bridge, an upper floor or into a hill, and only the connected cover above you fades out, leaving a thin outline. Everything else stays.
5. **Front walls lower themselves.** Inside a house, walls between you and the camera drop to a knee-high stub.
6. **Openings show what is below.** Through a stair hole, a sinkhole or over a cliff edge you see the next level down in its real place, darkened. One level only.
7. **Every way up or down has one clear shape,** the same everywhere: natural slopes as ridges that you really climb, also up the screen (D-091), ladders with a lit top, holes with a rim. They pulse gently when you point at them.

A small sign beside the coordinates gives the level and its name, as a backup.

```
 Top view, plateau at level 1          Same place, you walk into the hill

 . . . . . . . . . .                   . . . . . . . . . .
 . r r r r r r r . .   r rim           . : : : : : : : . .   : outline only
 . r 1 1 1 1 1 r . .   1 high ground   . : _ _ _ # # : . .   _ floor inside
 . r 1 1 1 1 1 r . .                   . : _ @ _ _ # : . .   @ you
 . F F F D F F F . .   F cliff face    . F F F D F F F . .   # rock
 . . . . | . . . . .   D cave mouth    . . . . | . . . . .
```

## 4. How the surface and the caves connect

Built in 2.5 (D-099): hillside cave, sinkhole, hollow tree, crevasse, well, mine head and your own shaft. The rest is still to come. Ways in, each visible from a distance and each telling you what is below:

| Way in | Where | What you see |
|---|---|---|
| **Hillside cave** | Any cliff face | A dark mouth with roots or icicles; you simply walk in at level 0, and slopes inside lead down |
| **Sinkhole** | Grassland, desert | A wide pit; you see the cave floor below, and from below a shaft of daylight |
| **Hollow tree** | Forest, swamp | A giant trunk with a ladder of roots inside |
| **Crevasse** | Snow | A blue crack; drop in, climb out by rope |
| **River cave** (built, D-100) | Rivers | Walk in along the bank; the boat stays outside for now |
| **Sea cave** | Rocky coasts | Entrance at the waterline |
| **Well, cellar, ruin stairs** | Villages, ruins | Man-made, leads to a built place |
| **Mine head** | Mountains | Wooden frame with a lift, rails coming out |
| **Your own shaft** | Anywhere you can dig | Ground block by block, then a ladder you place. Filled in again with the same blocks |
| **Volcano** | One rare region | Straight to -3, if you can stand the heat |

**The land shapes what is under it.** Forest above means roots and mushrooms below; a lake above means dripping and pools below; snow above means ice. So you can guess what a hill holds, and you always feel where you are.

**No loading moment.** Going down a hole, the camera sinks: the surface fades and grows slightly while the cave comes up to full light, in about half a second. Walking into a hillside has no transition at all.

## 5. What is down there

| Level | Regions | Feeling |
|---|---|---|
| -1 Caves | Root caves, ice caves, sandstone halls, fungus bogs, sea caves, granite caves | Close, damp, first ores. A torch is enough |
| -2 Deeps | Glowcap forest, crystal fields, sunless sea, buried city | Huge and strange, lit by its own plants. Needs a base camp |
| -3 the Core | Magma fields, obsidian halls, ancient machines | Hostile. Needs prepared gear. Built (D-165) |

Each region needs, before it counts as finished: floor and wall set, two decorations, one plant, one ore, three creatures, two places, a light colour and a sound.

**Making rock beautiful:** rock you haven't reached is almost black, with only a faint texture near the edge. Rock beside open space has a lighter top, a full tile of lit front face, rounded corners and a dark line where it meets the floor. Ore sits in the face as a cluster that catches your light. The current cave tiles are square blocks with one flat pattern, which is why they read as a wall of noise.

## 6. How it is stored

- A place is `(x, y, level)`. Each level is its own set of chunks, so two levels can be shown at once. This replaces the trick of placing caves 32,768 tiles to the south (A-29).
- Every tile has three slots instead of one id:

| Slot | Holds | Example |
|---|---|---|
| `ground` | What you stand on, and can dig up | Grass, clay, plank floor of an upper storey, water |
| `cover` | Something flat on top | Path, rug, snow layer, crop soil, rails |
| `object` | Something standing | Tree, wall, chest, ladder, rock |

- The generator gives each surface tile a natural height from 0 to 3. Everything under that height is solid until dug. Only changes are saved, as today.
- `WorldData` is the only script that reads or writes tiles: `get_tile(cell, level)`, `set_slot(cell, level, slot, id)`, `height(cell)`.

**Built in 2.7 (D-116):** level -2, the Deeps, in `deep_generator.gd`: halls, pillars, lakes, glowcaps, and shafts from the caves. **D-118:** its four regions, from a map of patches about 70 tiles across: glowcap forest, crystal fields, sunless sea and buried city. **D-119:** chasms, rivers and old bridges on both levels (`chasms.gd`); a chasm in the caves drops you into the Deeps.

**Built in 2.7 (D-117):** the six regions of level -1, in `cave_regions.gd`: floor, wall and what lies on the floor. Plants, ore, creatures, places, light colour and sound are still to come.

**Built in 2.3 (D-075):** the three slots, in `world_data.gd`, and save version 7. Trees, ore and pits stay part of their ground for now. **Built in 2.5 (D-089):** levels 0 and -1 in `levels.gd`, and save version 8. One level is drawn at a time for now; seeing the level below through an opening comes with the new ways down.

**Old saves (the plan as a whole):** cave tiles move to level -1; the `under` list becomes `ground` and `cover`; the visible tile becomes `object`. Old worlds keep their flat land and can be built and dug in. New worlds get hills (`WORLD_GEN` 6).

## 7. How it is drawn (Godot)

- One `LevelView` node per shown level, holding its ground layers, cover layer and its own y-sorted objects. At most three are alive: yours, the one below through openings, and the cover above.
- `z_index` separates levels in steps of 10; y-sorting only ever happens within one level. The player moves to the other view when changing level.
- Lights are limited to their level with the light's z range.
- Cover above you: fill outwards from your tile to find the connected roof, then fade that group (a `CanvasGroup`). Work it out when you change tile, not every frame.
- Check speed early: build a test world with a town of 50 two-storey houses before drawing final art.

These are Godot features by name; confirm the exact properties in 4.8 when building.

## 8. What other games do (design input only)

| Game | What it shows us | What we take |
|---|---|---|
| Classic top-down Zelda games | Cliffs with a one-tile face, ledges you hop down, bridges you walk over and under | Faces, ledges, bridges, no shifting grid |
| Stardew Valley | Buildings you go behind, roofs hidden in separate indoor maps | Going behind things; but we keep indoors in the same world |
| [Necesse](https://necessewiki.com/Caves) | Top-down survival with a cave layer and a harder deep cave layer, reached by ladders | Depth as difficulty; but our layers are connected by the land, not only by a ladder item |
| [Core Keeper](https://en.wikipedia.org/wiki/Core_Keeper) | A whole game underground that stays interesting through distinct regions and light | Regions with their own light, plants and creatures |
| Dwarf Fortress | Many levels cut like slices, seen one at a time | One clear current level; but we always show some of what is around it |
| [Project Zomboid](https://projectzomboid.com/blog/?p=6220) | Hides only the floors of the building you are in or right beside | Open up only the connected cover, not every roof |

Rules 1 and 4 match what Godot users suggest for this: give each floor its own z-index and move the player between them ([forum thread](https://forum.godotengine.org/t/working-with-2d-top-down-games-with-different-floor-heights/76001)).

## 9. Risks

| Risk | Plan |
|---|---|
| Players lose track of the level | Rules 2, 3 and 7 first; watch someone new play before adding more |
| Cliffs make walking tiresome | At least one ramp or gap every 20 tiles; ramps are cheap to build |
| Every system assumes one flat map | 2.3 moves them all to `WorldData` before any hill exists |
| Too much art | Start with one cliff set recoloured per biome |
| Slow drawing | Three views at most, tested with a full town first |
