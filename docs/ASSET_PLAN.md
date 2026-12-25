# Asset plan (1.4 onwards)

What to draw ourselves, what to get from outside, and under which licence. Checked on 2026-12-25 from the listing pages and search results. **No pack has been downloaded or compared with our art yet**, so fit and frame size must be checked before adopting one.

## Licence rules
| Source | Commercial use | Files in a public repo |
|---|---|---|
| CraftPix free packs | Yes | **No** (redistribution not allowed, see `CREDITS.md`) |
| CC0 packs | Yes | Yes |
| "Free for non-commercial" packs | **No**, do not use (for example the free Cute Fantasy pack) | No |

**Decide before adding more CraftPix art (D-031):** make the repo private (simplest), or git-ignore `assets/art/pack/` and rebuild it on each machine. Adding packs to the public repo widens a known licence risk, and you plan to sell the game.

## Can it be drawn by script and still match?
The scenery (CraftPix trees, rocks, ruins) is soft-shaded and detailed. Script-drawn art is flatter. Honest rating:

| Asset | Script-drawn result | Plan |
|---|---|---|
| Item icons, waypoint icons, UI, chest buttons | Good | Draw |
| Torch, furnace, anvil, shovel, shields, arrows, wires, machines | Good | Draw |
| Walls, floors, doors, furniture, chest | Fair to good | Redraw with more shading; pack as reference or replacement |
| Boat in 4 directions, wake | Fair | Draw first; no matching top-down sailing pack was found |
| Crops, ores in rock | Fair | Prefer packs below |
| Cave walls and floor | Fair to poor | Prefer packs below |
| Animals, water creatures, monsters | Poor to fair | Use packs |
| NPCs and new player animations | Poor | Use packs, or commission |

## Free packs to try

### CraftPix (same maker as our scenery, so most likely to match)
| Need | Pack |
|---|---|
| Cave props, ores, mining tools | https://craftpix.net/freebies/free-top-down-pixel-art-cave-objects/ |
| Dungeon and cave walls | https://craftpix.net/freebies/free-2d-top-down-pixel-dungeon-asset-pack/ |
| Dungeon props | https://craftpix.net/freebies/free-pixel-art-dungeon-objects-asset-pack/ and https://craftpix.net/freebies/free-pixel-dungeon-props-and-objects-asset-pack/ |
| Crystals (deep ores) | https://craftpix.net/freebies/top-down-crystals-pixel-art/ |
| Rocky ground objects | https://craftpix.net/freebies/free-rocky-area-objects-pixel-art/ |
| Seabed and water scenery | https://craftpix.net/freebies/free-top-down-seabed-objects-pixel-art/ |
| Crops | https://craftpix.net/freebies/free-pixel-art-plants-for-farm/ |
| Farm and wild animals | https://craftpix.net/freebies/free-top-down-animals-farm-pixel-art-sprites/ and https://craftpix.net/freebies/free-top-down-hunt-animals-pixel-sprite-pack/ |
| NPC and player base characters | https://craftpix.net/freebies/free-base-4-direction-male-character-pixel-art/ and https://craftpix.net/freebies/free-base-4-direction-female-character-pixel-art/ |
| Slimes | https://craftpix.net/freebies/free-slime-mobs-pixel-art-top-down-sprite-pack/ |
| Homes and NPC buildings | https://craftpix.net/freebies/main-characters-home-free-top-down-pixel-art-asset/ and https://craftpix.net/freebies/free-top-down-pixel-art-guild-hall-asset-pack/ |
| Bridges and docks | https://craftpix.net/freebies/free-bridges-top-down-pixel-art-asset-pack/ |

The character packs may be larger than our 16 px player. Test one before planning around them.

### CC0 (safe in a public repo)
| Need | Pack |
|---|---|
| Monsters, NPCs, items, effects, sounds, music | Ninja Adventure: https://pixel-boy.itch.io/ninja-adventure-asset-pack |

Its ninja look and palette differ from our scenery, so expect to recolour. Best for sounds, effects and as a fallback.

## How a pack gets in
1. Owner downloads it and keeps the original zip outside the repo.
2. Add cutting rules to `tools/import_assets.py`.
3. Recolour to the palette if needed and check it next to existing art.
4. Record pack, author, link and licence in `CREDITS.md`.
