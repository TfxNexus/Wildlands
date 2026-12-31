# Asset plan

Where the art comes from, under which licence, and what the owner has to decide. Rewritten 2026-12-27 for milestone 2.2 (One look). Rules for how art must look are in `docs/ART_GUIDE.md`; the list of what to replace is in `docs/ART_REPLACEMENTS.md`.

**How this was checked:** listing pages and licence pages were read on 2026-12-27, and three packs were looked at on their pages. **No pack was downloaded, tried in the game or measured.** Licences can change: read the one inside the download before using it.

## 1. The problem

Three styles share one screen (`docs/AUDIT.md`, "Where the styles clash"): detailed CraftPix scenery, careful script-drawn items, and quick script-drawn characters and creatures. Adding a fourth pack without a rule would make it worse.

## 2. The direction (D-060)

**The CraftPix trees, rocks and ruins set the standard. Everything else is brought up to them.** They are the part of the game the owner likes best, and they cover the scenery already.

One main source per category, never two sources for the same kind of thing:

| Category | Main source | Backup |
|---|---|---|
| Trees, rocks, bushes, ruins | CraftPix (in the game now) | Pixel Crawler trees |
| Player, people, tool animations | **Pixel Crawler Free**, if its terms allow | CraftPix base characters |
| Buildings, roofs, interiors, stations | **Pixel Crawler Free**, if its terms allow | Script-drawn sets, shaded to the same rules |
| Cliffs, hills, mine entrances | **Pixel Crawler Free**, if its terms allow | Script-drawn from one cliff set |
| Animals | CraftPix (hare, boar, wolf are in) | Hand-made from those as a guide |
| Slimes and monsters | CraftPix slime pack | AI tool plus hand clean-up |
| Caves | **Pixel Crawler Free**, recoloured (in the game since 2.2) | Script-drawn |
| Icons | Script-drawn masters recoloured per material | PixelQuest and Kyrise as reference or filler |
| Interface, particles, light | Script-drawn | |
| Ground, water, coast | Script-drawn (fits well already) | |

### Why Pixel Crawler Free
Of the packs looked at, it is the only one with the same rich, dark-outlined, leafy look at 16 px **and** most of what is missing. Its page lists or shows:
- a base character in 4 directions with walk, run, hit, collect, fishing, watering, slice, crush, pierce, carry and death, which is almost exactly the game's list of actions
- modular wooden walls, windows, doors and roofs, house interiors and a kitchen
- raised ground with rocky edges, a mine entrance with rails, snow and forest scenery, trees in several kinds and seasons
- workbench, furnace, anvil, alchemy table and sawmill

**Its terms** (read 2026-12-28, both `Terms.txt` in the download and the document linked on its page): any project, also commercial; the art may be changed; credit is optional; the art itself may not be sold, changed or not. They say nothing about public repositories. The pack was downloaded and its caves are in the game since 2.2.

**Limits:** its people and enemies are drawn from the side only, apart from the base character.

### If the terms don't fit
Use the public domain route: **Ninja Adventure** and **Puny World**, both CC0. That is a flatter, brighter, cartoon look. It is safe everywhere and covers characters, monsters, towns, effects and music, but it means replacing the CraftPix trees and ruins too, or the clash stays. A mix of the two looks is the one option to avoid.

## 3. Two choices for the owner

### 3a. Read the Pixel Crawler terms (done, they fit)
Look for: may be used in a game that is sold; may be changed; may the files sit in a public repository (most likely not). Save a copy of the terms beside the original download, outside the repo.

### 3b. Where art that can't be shared lives (D-061)
**Decided 2026-12-28:** the repository stays public until the game is nearly finished, then goes private, with a separate public showcase repository. Until then, no new packs that forbid sharing their files.

The CraftPix licence says source files may not be distributed. This repository is public (D-031), so every added pack widens a known risk, and the game is meant to be sold.

| Choice | Good | Cost |
|---|---|---|
| **1. Private art repository beside the public one** (suggested) | The public page stays up with code, screenshots and history. Art is harder to take. New packs can be added freely | A small setup step on each computer; the public copy runs with plain stand-in art |
| 2. Make the whole repository private | Simplest | Nobody can see the project |
| 3. Only public domain and own art | Nothing to hide | Gives up the look the owner likes |

Whichever is chosen, CraftPix files stay in the public history until that history is rewritten. That is a separate step to decide on before selling.

## 4. Packs checked

| Pack | Covers | Size | Licence as read | Sell the game? | Public repo? |
|---|---|---|---|---|---|
| [CraftPix freebies](https://craftpix.net/file-licenses/) | Scenery, animals, cave objects, dungeon, crops, homes, slimes | 16 to 64 px sprites | Own licence. Unlimited games, changes allowed, **no distributing source files**, **not for training or testing AI** | Yes | **No** |
| [Pixel Crawler Free](https://anokolisa.itch.io/free-pixel-art-asset-pack-topdown-tileset-rpg-16x16-sprites) | See above | 16 px | Own terms: use and change freely, never sell the art itself | Yes | Not mentioned |
| [Ninja Adventure](https://pixel-boy.itch.io/ninja-adventure-asset-pack) | 50+ characters, 30+ monsters, 9 bosses, tilesets, 100+ items, effects, 100+ sounds, 37 music tracks | 16 px | CC0 | Yes | Yes |
| [Puny World](https://merchant-shade.itch.io/16x16-puny-world) | Overworld with raised ground, rivers, sea, buildings | 16 px | CC0 | Yes | Yes |
| [Kenney Tiny Town](https://kenney.nl/assets/tiny-town) | Town tiles | 16 px | CC0 | Yes | Yes |
| [PixelQuest Icons](https://happytoonsstudio.itch.io/pixelquest-icons-cc0) | 167 icons: weapons, armour, tools, food, gems, potions | 16 px | CC0 | Yes | Yes |
| [Pixel Gear Icons](https://arslaneren-dev.itch.io/free-pixel-gear-icon-pack) | 1,000 gear icons (20 kinds, 10 materials, 5 rarities), made by code | 16 px | CC0 | Yes | Yes |
| [Kyrise's RPG icons](https://kyrise.itch.io/kyrises-free-16x16-rpg-icon-pack) | 350+ icons | 16 px | CC BY 4.0: credit needed | Yes | Yes, with credit |
| [Cainos Top Down Basic](https://cainos.itch.io/pixel-art-top-down-basic) | Ruins, grass, stone walls | 32 px | Free to use, no redistribution | Yes | No |
| [LPC walls](https://opengameart.org/content/lpc-walls) and [roofs](https://opengameart.org/content/lpc-roofs) | 300+ walls, many roofs | 32 px (roofs) | CC BY-SA 3.0: credit everyone, share changed art alike | Yes, with care | Yes, with credit |

Looked at for the underground on 2026-12-28 and not used: [Cave Tileset by FOX](https://gtkampos.itch.io/cave-tileset) (CC0) and [Pixel Valley Cave](https://kauzz.itch.io/kpc) are drawn from the side, for platform games. [Pixel Crawler - Cave](https://anokolisa.itch.io/pixel-crawler-cave) ($5, same maker) has giant mushrooms and spikes in the same style: a good fit for the fungus caves in 2.7. [Puny Dungeon](https://merchant-shade.itch.io/16x16-puny-dungeon) has traps, but its page names two different licences.

Not usable: packs marked "free for non-commercial use" (for example the free Cute Fantasy pack).

32 px art has to be halved for this game and loses its detail, so 16 px packs come first.

### CraftPix packs worth trying next
Same maker as the scenery, so the best chance of a match. All follow the CraftPix licence. Do 3b first.

| Need | Pack |
|---|---|
| Slimes | https://craftpix.net/freebies/free-slime-mobs-pixel-art-top-down-sprite-pack/ |
| Wild animals | https://craftpix.net/freebies/free-top-down-hunt-animals-pixel-sprite-pack/ |
| Farm animals | https://craftpix.net/freebies/free-top-down-animals-farm-pixel-art-sprites/ |
| Cave props, ores | https://craftpix.net/freebies/free-top-down-pixel-art-cave-objects/ |
| Crystals | https://craftpix.net/freebies/top-down-crystals-pixel-art/ |
| Dungeon walls | https://craftpix.net/freebies/free-2d-top-down-pixel-dungeon-asset-pack/ |
| Seabed | https://craftpix.net/freebies/free-top-down-seabed-objects-pixel-art/ |
| Seabed (built) | Not used: the pack above forbids sharing its files in a public repository. Drawn by `tools/draw_seabed.py` instead |
| Crops | https://craftpix.net/freebies/free-pixel-art-plants-for-farm/ |
| Homes and halls | https://craftpix.net/freebies/main-characters-home-free-top-down-pixel-art-asset/ and https://craftpix.net/freebies/free-top-down-pixel-art-guild-hall-asset-pack/ |
| Bridges | https://craftpix.net/freebies/free-bridges-top-down-pixel-art-asset-pack/ |
| Base characters | https://craftpix.net/freebies/free-base-4-direction-male-character-pixel-art/ and https://craftpix.net/freebies/free-base-4-direction-female-character-pixel-art/ |

These links are carried over from the plan of 2026-12-25 and were not opened again.

## 5. Free tools for making art

### Drawing by hand
| Tool | Cost | Good for |
|---|---|---|
| [Pixelorama](https://github.com/orama-interactive/pixelorama) | Free, open source | First choice. Animation and tile tools |
| [LibreSprite](https://sourceforge.net/mirror/libresprite/) | Free, open source | Simple sprite work, close to Aseprite |
| Piskel | Free, in the browser | Quick small animations |

### Making art with AI (D-065, proposed)
Free amounts change often and were read from reviews as well as the makers' own pages.

| Tool | Free amount | May the result be sold? | Use it for |
|---|---|---|---|
| [PixelLab](https://www.pixellab.ai/) | A small trial; one [review](https://starterloot.com/tools/pixellab/) says 40 fast images, then about 5 a day | Yes: its [terms](https://www.pixellab.ai/termsofservice) say you own what you make. You may not train AI on it | Best fit. Characters in 4 or 8 directions, simple animation, top-down tiles |
| Retro Diffusion | A one-time $0.50 balance, about 10 images ([comparison](https://dupple.com/learn/best-free-ai-pixel-art-generators)) | Yes, according to that comparison | Single sprites from 16 px up |
| Leonardo | 150 tokens a day (same source) | Allowed, but the company owns images made with free tokens | Ideas and mood pictures only |
| Scenario | 50 credits a day (same source) | **No** on the free plan | Don't use |

**Rules for AI art**
1. Never upload CraftPix art, or any pack that forbids it, as a reference. Use our own drawings or CC0 art.
2. Treat the result as a sketch: clean it up by hand, put it on the shared palette, and run it through `check_art.py`.
3. Note the tool, date and prompt in `CREDITS.md`. Steam asks about AI content (D-032).
4. Don't ask for a living artist's or another game's style.
5. Good uses: odd creatures, plants, statues, food. Poor uses: tiles that must join up, and anything needing many matching frames.

## 6. Icons
The game has 90 icon pictures for 77 items and the HUD. The plan needs far more. Rough estimate, to size the work:

| Batch | Milestone | New icons |
|---|---|---|
| Redraw to one style, map and interface symbols | 2.2 | 150 |
| Ground blocks, woods, stones, metals, tools per material | 2.3 | 120 |
| Building pieces and furniture | 2.6 | 130 |
| Cave plants, ores, gems, drops | 2.7 | 60 |
| Crops, seeds, meals, animals | 2.9 | 90 |
| Gear, accessories, boats, machines, status effects | 3.x | 150 |
| **Total** | | **about 700** |

That is only possible if most are made by rule: draw one grey master (sword, plank, ingot, chair) and recolour it with each material's own shades. Twenty masters and eight materials give 160 icons that match by design.

## 7. How a pack gets in
1. **[owner]** downloads it, and keeps the original file and its licence outside the repo.
2. Check the licence against the table in section 4, and correct the table if it differs.
3. Put one sprite in the reference scene beside a tree, a rock and the player. **[owner]** says yes or no.
4. Add cutting rules to `tools/import_assets.py`; map its colours to the shared palette.
5. Run `tools/check_art.py`.
6. Record pack, author, link and licence in `CREDITS.md`, and tick the item in `docs/ART_REPLACEMENTS.md`.
