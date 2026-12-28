# Art to replace

What needs better art and how far it is. **Read this before any art task.** Rules for the look: `docs/ART_GUIDE.md`. Sources: `docs/ASSET_PLAN.md`.

**Changed 2026-12-27:** the owner now wants one consistent style across the whole game, so this list covers everything, not only the items first named on 2026-12-26.

## Rules
- Tick an item (`[x]`) only when the owner has approved it in the game. For items with an icon and a world sprite, both must be done.
- **Settled, don't replace without asking:** the raft, and the CraftPix trees, rocks (not ore rocks), bushes, cacti and ruins.
- Art drawn in 1.7 to 2.0 and still unchecked is not wasted: judge it in the 2.2 reference scene first. What passes stays.

## Wave 2: people and creatures

| Done | Item | Where it is | Problem |
|---|---|---|---|
| [x] | Player, with every armour layer | `player.png`, `player_*.png` | Flat, thick outline; two frames for every tool action |
| [x] | Held tools and shields | drawn from icons in code | Shrunk icons lose pixels (A-21). Needs proper hand-held sprites |
| [x] | Slime, spitter | `creatures/` | Plain balls, no attack frames |
| [x] | Slime King, Great Boar | enlarged sprites | Blocky (A-20). Need their own art |
| [x] | Goat, scorpion, snake, crab | `creatures/` | 16 px, flat, hard to read beside the 32 px boar |
| [x] | Bat, spider | `creatures/` | Tiny, dark on dark |
| [x] | Shoal, turtle, jellyfish, shark | `creatures/` | Reads well for water shapes, but flat. Check in the reference scene |
| [x] | Hare, boar, wolf | `creatures/` | Replaced 2026-12-28 |

## Wave 3: things you build and find

| Done | Item | Where it is | Problem or state |
|---|---|---|---|
| [ ] | Wall, door, floor, bed as one set | `pack/walls.png`, `pack/furniture.png`, `pack/floor.png`, `pack/stations.png` | Bed and floor redrawn 2026-12-28 in the door's wood, awaiting owner check |
| [ ] | Chests (built, found, cave) | `pack/stations.png` | Redrawn 2026-12-28, awaiting owner check |
| [ ] | Campfire | `pack/stations.png` | Redrawn 2026-12-28, awaiting owner check |
| [ ] | Torch, furnace, anvil, ladder | `pack/cave.png`, `pack/stations.png` | Furnace and anvil redrawn 2026-12-28, awaiting owner check. Torch and ladder unchanged since 1.7 |
| [x] | Lean-to (now Leaf shelter) | `camp.png` | Flat, thick outline |
| [x] | Shipwreck | `pack/structures.png` | Flat side view of a whole boat; should be tilted and broken |
| [ ] | Cave mouth | `pack/structures.png` | Good picture, wrong idea: becomes part of a cliff in 2.5 |
| [ ] | Ore rocks on the surface | `pack/rocks.png` row 1 | Redrawn 2026-12-28 as boulders with iron, awaiting owner check |
| [ ] | Hazards | `hazards.png` | Redrawn 2026-12-28, awaiting owner check |
| [ ] | Dug earth and hole | `digging.png` | Redrawn 2026-12-28 with its own soil per ground, awaiting owner check |
| [ ] | Mine support | `pack/cave.png` column 15 | Redrawn 2026-12-28, awaiting owner check |

## Wave 4: icons
Numbers are places in `data/icons.json`. To replace one, save `tools/icons/<name>.png` and run `tools/build_icons.py`. Redrawn in 1.7 by script and awaiting the owner's check:

- [ ] Wood (0), fiber (15), hide (17), rope (18)
- [ ] Campfire (11), torch (73), furnace (72)
- [ ] Hide cap (51), hide boots (52), iron helmet (53), iron chestplate (54), iron boots (55), tusk armour (60)
- [ ] Swords (48, 49, 50, 59, 69, 71), axes (9, 25, 68), pickaxes (10, 26, 67, 70)
- [ ] Ingots (64, 65, 66), chest (47), wall (43)
- [x] Raft (19), approved 2026-12-26

- [ ] The whole sheet, brought to one style 2026-12-28 (same outline everywhere, 36 redrawn), awaiting owner check. Judge it at once, not one icon at a time.

## Milestone 2.7: caves
- [ ] Cave walls, floor and ore veins (`pack/cave_rock.png`, `pack/veins.png`, `ground.png` row 9). New design 2026-12-28, pulled forward to 2.2 at the owner's request, awaiting owner check. Other regions get their own colours in 2.7.
- [ ] Crystal: redrawn 2026-12-28, awaiting owner check
- [ ] Cave plants, cave places
