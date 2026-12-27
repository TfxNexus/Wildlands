# M12 asset list: borrowed and original

> A record of M12, kept because it lists which files came from which pack. Art added since is in `CREDITS.md`. What gets replaced next is in `docs/ART_REPLACEMENTS.md`, and sources are in `docs/ASSET_PLAN.md`.

**Borrowed** = from the CraftPix free packs in `assets.zip` (cut out by `tools/import_assets.py`).
**Original** = drawn in code by `tools/generate_art.py` for this project.

Licence for borrowed art: https://craftpix.net/file-licenses/ . Use in the game is allowed, redistributing the art files is not (see D-025).

## Borrowed (CraftPix)

| Used for | Pack | Source files |
|---|---|---|
| Grassland ruin | Ruins | White_ruins1 |
| Forest ruin | Ruins | Brown_ruins1 |
| Desert ruin | Ruins | Sand_ruins1 |
| Snow ruin | Ruins | Snow_ruins1 |
| Swamp ruin | Ruins | Yellow_ruins1 |
| Mountain ruin | Ruins | Brown-gray_ruins1 |
| Beach palms | Trees | Palm_tree1_2, Palm_tree2_2, Palm_tree2_3 |
| Swamp trees | Trees | Moss_tree2, Moss_tree3, Burned_tree2, Burned_tree3 |
| Ore rocks | Rocks | Rock8_3, Rock8_4 |
| Mountain boulders | Rocks | Rock5_3, Rock5_4 |
| Swamp herb plant | Bushes | Bush_pink_flowers1, Bush_pink_flowers2 |
| Swamp and mountain ground decoration | Bushes, Rocks | Fern1_3, Fern2_3, Rock5_5 |
| Herb icon | Icons | Icon99_1 |
| Salve icon | Icons | Icon48_1 |
| Iron pickaxe icon | Icons | Icon53_1 |

Already borrowed before M12: forest and snow trees, rocks, bushes, cacti, some decoration and icons, title picture.

## Original (made up because the packs have nothing suitable)

| Asset | File in `assets/art/` |
|---|---|
| Boar, wolf, scorpion, snake, goat, crab (4 frames each) | `creatures.png` |
| Cave entrance, shipwreck | `structures.png` |
| Loot chest (closed, open), mushrooms | `props.png` |
| Bramble, thin ice, quicksand, poison bog, steam vent, sea urchins | `hazards.png` |
| Swamp and mountain ground | rows 7 and 8 of `ground.png` |
| Icons: mushroom, coconut, ore, iron axe | `icons.png` columns 20, 21, 24, 25 |
| Minimap and its landmark dots | drawn by `minimap.gd` |
| Launched raft, fishing bobber | `raft.png`, `bobber.png` |

Possible pack replacements, not used yet: `Brown-gray_ruins3` (Ruins pack, a stone arch) for the cave entrance, and `Icon119_1` (Icons pack) for the coconut.

`icons.png` also holds plain original versions of the herb, salve and iron pickaxe icons; the game shows the borrowed ones from `pack/icons.png`.

## Assets you may want to find or commission

The game works with the original art above. These are the simplest drawings, so replace them first if you find better ones (keep the same sheet layout):

1. Creatures: six side-view animals with a walk cycle.
2. Shipwreck.
3. Cave entrance.
4. Hazard tiles.
5. Treasure chest.

Sound: there are no new sounds. Chests, creatures and hazards reuse the existing effects, and the new biomes have no music of their own.
