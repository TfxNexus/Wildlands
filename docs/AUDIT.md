# Audit: what feels wrong, and why

Made on 2026-12-27 from the owner's list of problems. **Method:** the code at commit `8fa0b28` was read and the art sheets were looked at side by side. Nothing here was played or measured in the running game, so confirm each fault with F5 (or a test) before fixing it.

How to use it: fix an entry, add a test where possible, then tick it here and in `docs/ROADMAP.md`. Add new faults at the end with the next free number. Don't renumber.

## Camera

| Done | No. | What you notice | Cause | Fix in |
|---|---|---|---|---|
| [x] | A-01 | The view feels cramped | The view is 480 x 270 pixels, only 30 x 17 tiles, and there is no world zoom. The HUD covers part of that (`project.godot`, `player.gd`) | 2.1 |
| [x] | A-02 | Slimes seem to pop out of nowhere | They appear 140 to 190 px from you, but the view reaches 240 px to each side, so many appear in plain sight. Cave creatures start at 130 px, animals at 170 px (`enemy_spawner.gd`, `animal_spawner.gd`) | 2.1 |

A wider view makes A-02 worse, so fix both together: spawn just outside the view, whatever the zoom. The Far step (960 x 540) also needs one more row of loaded chunks (`ChunkRenderer.LOAD_RADIUS`).

## Aim

| Done | No. | What you notice | Cause | Fix in |
|---|---|---|---|---|
| [x] | A-03 | You click a tree and hit something else | Only the trunk's own tile counts as the tree. The picture is up to three tiles taller, so pointing at the leaves aims at the ground behind (`hand_controls.gd`, `target_cell()`) | 2.1 |
| [x] | A-04 | Smart aim picks its own target | With an axe, a pickaxe or an empty hand, it always jumps to the harvestable thing nearest the pointer, even when you point at something else (`_lock_on()`) | 2.1 |
| [x] | A-05 | You chop things you are not next to, or hit behind you | Smart aim looks 4 tiles out although your reach is 2, and nothing checks the distance before the hit counts. It also turns you towards the nearest creature, wherever the mouse is (`attack()`, `gathering.gd` `strike()`) | 2.1 |
| [x] | A-06 | Right clicking a ladder mines a rock instead | Smart aim swaps the target before the ladder, hole or loot chest is checked, so with a pickaxe in hand a nearby rock wins. Only pieces you built and water are protected (`secondary()`, `_lock_on()`) | 2.1 |
| [x] | A-32 | Swings feel stiff | Facing and swings have 4 directions, while the bow aims freely | 2.1 |

Fixed in 2.1 (D-056, `aim.gd`). The causes above describe the old code. Checked by `tests/aim_test.gd`.

## Clipping and depth

| Done | No. | What you notice | Cause | Fix in |
|---|---|---|---|---|
| [x] | A-07 | Your body overlaps walls, trees and props from the side | Walking checks one point at your feet, not your width, so half of you can be inside a solid tile (`world.can_move_to()`). Creatures do the same | 2.1 |
| [x] | A-08 | Trees and rocks overlap you unevenly | Their pictures are moved by up to 4 px at random, but the solid tile stays where it was (`chunk_renderer.gd`, `_set_object()`) | 2.1 |
| [x] | A-09 | You walk over the top of ruins and stones | A ruin is one picture 7 tiles tall, but only the lowest 3 rows are solid. Wrecks and cave mouths are 6 tiles tall with 2 solid rows. The whole picture is in front of you or behind you, never both (`landmarks.gd`, `FOOTPRINT`) | 2.1 |
| [x] | A-10 | A tree jumps sideways when first hit | The shake ends at the middle of the tile, not at the tree's own nudged place (`hand_effects.gd`, `strike()`) | 2.1 |
| [x] | A-11 | Doors look odd as you pass | Two pieces of code open the door at once: one swaps in the open picture, the other squeezes that picture to a quarter of its width (`chunk_renderer.gd` `open_doors()`, `hand_effects.gd` `_update_door()`) | 2.1 |

## Rules that don't do what you expect

| Done | No. | What you notice | Cause | Fix in |
|---|---|---|---|---|
| [x] | A-12 | Trees grow back in the yard you cleared | Every felled tree returns after 8 minutes if its tile is bare. Plan: leave a stump; a tree only returns while the stump is there | 2.1 |
| [ ] | A-13 | Digging gives nothing, and a hole is forever | The shovel changes the tile and drops no item; nothing fills a finished hole. Filling was built in 2.1; blocks you can carry come in 2.3 | 2.3 |
| [x] | A-14 | Monsters appear inside a big hall | A room larger than 64 tiles doesn't count as indoors (`Building.ROOM_LIMIT`) | 2.6 |
| [x] | A-15 | Ruins and wrecks are only scenery | Using one shows a line of text (`landmarks.gd`, `interact()`) | 2.8 |
| [x] | A-16 | Sleeping doesn't pass the night | A bed only sets where you wake after dying (`building.gd`, `interact()`) | 2.1 |
| [x] | A-17 | You can't own two different swords of a kind | Quality is stored per kind of item, and tools are limited to one | 3.3 |
| [x] | A-18 | A campfire makes you untouchable | Within 4 tiles creatures can't hurt you, but you can still hit them (`world._on_enemy_touched()`). Plan: fire keeps night creatures away; it doesn't switch off damage | 2.1 |
| [x] | A-19 | Hits feel unfair | Slimes and animals hurt by touching you, with no wind-up to react to. Only the spitter and the bosses warn you | 2.2 |
| [ ] | A-23 | Smelting and cooking are instant | The furnace and the fire are only places to stand near; there is no fuel, time or queue | 2.6 |
| [x] | A-26 | Fishing is a coin flip | After a few seconds there is a 70% chance, with nothing for you to do. Plan: react to the bite, then a short reeling game | 3.1 |
| [ ] | A-28 | Crafting is a chore | The menu was a text list (new window in 2.3, D-080). It still ignores what is in the chest beside you | 2.6 |
| [ ] | A-29 | The "endless" world ends | (Two levels no longer lie apart since D-089, but the edge remains.) Caves live in the surface's own grid, far to the south. Walk about 16,000 tiles south and the surface turns into cave (`Levels.EDGE`). Hard to reach on foot, but it also blocks showing two levels at once | 2.3 |

## Building

| Done | No. | What you notice | Cause | Fix in |
|---|---|---|---|---|
| [ ] | A-24 | Building is slow and blind | One click per piece, no preview, no rotation, no drag, no undo | 2.6 |
| [x] | A-25 | The door doesn't belong to the wall | Walls are orange logs drawn by script; the door, bed and floor are reddish CraftPix wood with a different size and outline (`pack/walls.png`, `pack/furniture.png`, `pack/floor.png`) | 2.2, 2.6 |
| [ ] | A-33 | Everything is one kind of wood | There is one wood item, one wall, one door, one floor. No windows, roofs, fences, stairs or stone building | 2.3, 2.6 |

## Art and animation

| Done | No. | What you notice | Cause | Fix in |
|---|---|---|---|---|
| [x] | A-20 | The Slime King looks blocky | It is the 16 px slime drawn three times as large, the Great Boar twice (`data/bosses.json`) | 2.2 |
| [x] | A-21 | Held tools and shields look rough | 16 px icons are shrunk to 10 and 12 px, which drops rows of pixels (`player_look.gd`, `shield.gd`) | 2.2 |
| [x] | A-22 | Creatures slide and vanish | All creatures are drawn from one side only and are mirrored. None has an attack or death animation; animals disappear at once (`animal.gd`, `_die()`) | 2.2 |
| [ ] | A-30 | Cave entrances look dropped on | A lone boulder on flat ground, only in some mountain areas. Dug holes are a round sticker on the grass | 2.5 |
| [ ] | A-31 | Every place feels the same | One wild creature per biome, and the same slimes at night everywhere | 2.8, 3.3 |

### Where the styles clash
Three sources are mixed on one screen:

| Source | Looks like | Examples |
|---|---|---|
| CraftPix | Many shades, soft light, leafy detail, sprites of 32 to 64 px | Trees, rocks, bushes, ruins, cave mouth, hare, boar, wolf |
| Script-drawn, careful | Clear shapes, 3 to 5 shades | Raft, chests, furnace, torch, most tool icons |
| Script-drawn, quick | Flat colour, thick black outline, 16 px, few frames | Player, slimes, goat, scorpion, snake, crab, bats, spiders, water creatures, shipwreck, lean-to, hazards, cave support |

The player is in the last group and always on screen, so it goes first.

## Creative mode

| Done | No. | What you notice | Cause | Fix in |
|---|---|---|---|---|
| [x] | A-27 | Things are missing from the panel | The lists are typed by hand. Travel has no forest or swamp. Build lacks swamp ground and trees, herbs, mushrooms, peaks, mountain ground, all six hazards, crystals and mine supports. Chests, mines and grottos can't be found (`creative_menu.gd`) | 2.4 |

## Smaller notes
- [ ] A-34: water depth is measured once and not refreshed when the coast changes, so sharks may treat a new shore as the old one (2.3).
- [x] A-35: `TileDefs.ground_rows()` reads a field that `tiles.json` no longer has, and nothing calls it. Removed (2.1).
- [x] A-36: `tests/drops_test.gd` failed once and passed on reruns. Cause: loot lands 6 to 12 px away in a random direction, so about one time in twenty two piles lay too far apart to merge. The game is fine; the test now puts the first pile in place (2.1).
