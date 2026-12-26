# Art Guide

All art lives in `assets/art/`. Every file can be replaced with hand-drawn art (Aseprite, LibreSprite, Piskel) as long as the **layout and cell size** stay the same. The tile size is **16×16**. Export PNGs with transparency, no antialiasing, no scaling.

- `assets/art/*.png` is drawn by `tools/generate_art.py`.
- `assets/art/pack/*.png` is built by `tools/import_assets.py` from the CraftPix packs (see `CREDITS.md`). Run `generate_art.py` first.

## Generated sheets

| File | Size | Layout |
|---|---|---|
| `water.png` | 64×272 | 4 animation frames across. Row 0: shallow. Rows 1-16: deep water for corner masks 0-15 |
| `ground.png` | 384×144 | 9 terrain rows (sand, stone, desert, forest floor, grass, snow, swamp, mountain, cave floor from `draw_gear.py`): columns 0-15 corner masks, 16-23 plain variants |
| `foam.png` | 256×16 | 16 corner masks of coast foam |
| `player.png` | 176×60 | 11 columns (idle ×3, walk ×6, raise arm, strike) × 3 rows (down, up, side facing right) |
| `enemy.png` | 96×16 | Slime: rest, crouch, spring, air, fall, splat |
| `animals.png` | 96×16 | Rabbit: sit, ear twitch, crouch, leap, top, land |
| `creatures.png` | 64×96 | 4 frames × boar, wolf, scorpion, snake, goat, crab (facing right) |
| `objects.png` | 64×96 | Only row 3 (campfire, 2 frames) is used |
| `camp.png` | 32×32 | Lean-to |
| `walls.png` | 384×24 | 24 px cells, one per neighbour mask (1 north, 2 east, 4 south, 8 west) |
| `furniture.png` | 144×24 | 24 px cells: door east-west shut and open, door north-south shut and open, bed, chest |
| `floor.png` | 16×16 | Laid floor |
| `props.png` | 64×16 | Mushrooms ×2, loot chest closed and open |
| `structures.png` | 192×96 | 96 px cells: cave entrance, shipwreck |
| `hazards.png` | 96×16 | Bramble, thin ice, quicksand, bog, vent, urchins |
| `icons.png` | 976×16 | 61 icons (below) |
| `raft.png` | 192×96 | 32 px cells, loaded by `boat.gd`. Columns: raft, 4 paddle frames, paddle laid on deck. Rows: down, up, side facing right (mirrored for left) |
| `bobber.png` | 8×8 | Fishing float |
| `leaf.png`, `snowflake.png`, `sand_grain.png` | tiny | Particles |
| `ui_panel.png`, `ui_button*.png` | 24×24 | 9-slice with 6 px margins |
| `ui_slot.png` | 22×22 | Hotbar slot |

In the 24 px cells, the tile is the 16 px square at (4, 8); anything above it overlaps the tile behind.

**Icon columns:** 0-2 wood, stone, berries; 3-8 heart and hunger (full, half, empty); 9-19 axe, pickaxe, campfire, meat, fish, rod, fiber, resin, hide, rope, raft; 20-26 mushroom, coconut, herb, salve, ore, iron axe, iron pickaxe; 27-35 cooked meat, cooked fish, stew, tea, waterskin, water, coat, sun wrap, lean-to; 36-38 thirst; 39 stamina; 40-42 cold, mild, hot; 43-47 wall, door, floor, bed, chest; 48-60 swords, armour and 1.3 items (ids in `data/items.json`).

## Pack sheets (`assets/art/pack/`)

The character (`player.png`) and one layer per armour piece (`player_<item id>.png`) come from `tools/draw_player.py`: 16 x 20 frames, 11 poses, rows down, up, side. Run it after changing them; a new armour item needs a layer there.

Script order: `generate_art.py`, `import_assets.py`, `generate_underground.py`, `import_art_17.py`, then `draw_gear.py` (campfire, torch, furnace, ladder, chests, armour, wood, fiber and tool icons, and through `draw_items.py` and `draw_tiles.py` the cave rock, ores walls, and the cave floor added as row 9 of `ground.png`, so run it after `generate_art.py` or the game cannot build the ground; it also repaints row 3 of `objects.png`).

Since 1.7 the game loads these from `pack/`, not the script-drawn versions above (some of which are still the source for shapes, or for cells that did not change):

| File | Layout |
|---|---|
| `hare.png`, `boar.png`, `wolf.png` | 32 px cells, one row facing right: idle, idle (look), 6 walk frames. Named per creature in `data/creatures.json` |
| `cave.png`, `walls.png`, `furniture.png`, `floor.png`, `props.png`, `structures.png` | Same layout as the script-drawn sheet of the same name |

`trees.png` (64 px cells), `rocks.png` (32 px), `plants.png` (48 px), `landmarks.png` (112 px, six ruins), `decor.png` (16 px), `icons.png` (same columns as above, some replaced by pack icons), `title_bg.png` (480×270). The game loads these versions of the icons, decoration and title picture.

`edges.png`, `shore.png`, `terrain.png`, `objects_large.png` and `assets/art/title_bg.png` are not loaded by the game.

## Matching the scenery (D-049, for new and redrawn art)
The reference is `assets/art/pack/` (trees, rocks, bushes).
- Three-quarter top-down view, light from the top left.
- A thin dark outline in a darkened local colour.
- Three to five shades per material, with texture clusters, not flat fills.
- A soft ground shadow under anything standing.
- Check each new sprite in game beside a tree and a rock before accepting it.

### Checks for a new or redrawn sprite
1. **Shading:** at least three shades per material, lit from the top left, with small clusters that show what it is made of.
2. **Outline:** dark local colour (dark brown on wood, dark grey-blue on stone), not one black for everything.
3. **Shape:** uneven, natural edges on natural things. Avoid perfect circles and rectangles.
4. **Depth:** show a top and a front face, and a soft shadow if it stands on the ground.
5. **Reading:** you can tell what it is at 1x, without its name, beside a tree and a rock.

### Audit (1.7 task 1, 2026-12-26)
Compared (script-drawn art and the ore rocks) on a flat green sheet at 3x against `pack/trees`, `pack/rocks` and `pack/plants`. Not yet judged in game, on each biome or at night.

| Priority | Asset | Problem | Plan |
|---|---|---|---|
| 1 | Ore rocks (row 1 of `pack/rocks.png`, CraftPix sprites) | Read as burrows, not rock with ore | Build them in `tools/import_assets.py` from the pack’s plain rocks plus ore flecks |
| 1 | `structures.png` cave entrance | Round identical blobs, flat grey | Redraw with angular stone and more shades |
| 1 | `structures.png` shipwreck | Symmetrical flat hull, reads as a whole boat | Redraw tilted and broken, with shaded planks |
| 2 | `creatures.png`, `animals.png`, `enemy.png` | Small, two or three flat shades, little movement | Outside pack (owner picks) |
| 2 | `player.png` | Flat shading; few poses for the planned actions | Outside pack or commission; test its size first |
| 2 | `walls.png`, `furniture.png`, `floor.png` | Flat planks; thin doors are hard to read | Redraw with grain, top face and shadow |
| 3 | `hazards.png` | Tiny and faint; vent and urchins are unclear | Redraw larger with stronger shapes |
| 3 | `cave.png` | Flat squares for walls; furnace is a plain box | Pack for walls, redraw furnace |
| Done | `raft.png` | Was one view | Redrawn in three views with paddle frames |
| 3 | `camp.png`, `props.png` | Slightly flat | Add shading when walls are redrawn |
| Keep | Item icons, UI, torch, ladder | Read well | No change |

`objects.png` rows other than the campfire are not used, so they were not judged.

### After the 1.7 pack swap
Still script-drawn, because the packs on hand have nothing suitable: player, slime, goat, scorpion, snake, crab, shipwreck, chests, lean-to, campfire, placed torch, ladder, raft, bobber, hazards, ground, water, particles, the UI, and the icons for items like these, rope, hide, hats, boots and ingots.

**What to replace next is the owner's list in `docs/ART_REPLACEMENTS.md`.** Anything not on it stays.

## Planned art (not drawn yet)
Extra player frames; torch, furnace, anvil, shovel, shields, bow and arrows; cave tiles; ore tiers and bars; water creatures; crops; NPCs; wires and machines; waypoint icons; chest screen buttons. Sources and ratings are in `docs/ASSET_PLAN.md`.

## Adding an item icon
1. Add the icon to `build_icons()` in `tools/generate_art.py`, widen the sheet, and run both art scripts.
2. Add the item to `data/items.json` with `"icon": <column>`.

## Style
- Palette: defined at the top of `tools/generate_art.py`.
- One light direction (top left), a dark 1 px outline, and y-sorted objects anchored at their base.
- Changing a sheet layout means updating `tile_art.gd` (or the script that loads it) and this table together.
