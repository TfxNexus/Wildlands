# Project Scope: Wildlands

## 1. Vision

A big pixel-art survival sandbox: a nearly endless world (Minecraft-like in size) filled with a deep pool of items and enemies (Terraria-like). There is no goal to beat. You explore, gather, craft, build, fight and keep getting stronger.

This is a long-term project. It is fine for it to be unfinished for a long time; development keeps going. It is meant to be sold at some point, and is also a portfolio piece.

Today's game (seeded islands you sail between) is the starting point, not the final shape (D-030).

## 2. Design pillars

1. **Always playable.** The whole game may stay unfinished, but every milestone ends in a working build.
2. **Big and deep.** More biomes, items, enemies and progression are welcome, added in roadmap order.
3. **Procedural.** The same seed always gives the same world, whatever order you explore it in.
4. **Data-driven.** New items, enemies, drops and biomes should mostly mean editing `data/*.json`.
5. **Readable pixel art.** 16 px tiles, a limited palette, crisp integer scaling.
6. **Simple systems that interlock.** Gather → craft → survive → build → explore further.

## 3. Core loop

```
Explore → Gather → Craft tools, food and gear → Build a base
   → Survive the nights (they get worse) → Explore further, find better loot, repeat
   (today: build a raft and sail to a new island)
```

## 4. Target platform and audience

- **Platform:** Windows 64-bit (primary). Linux and macOS exports are optional later.
- **Distribution:** GitHub Releases (zip with a single exe, embedded PCK). itch.io is optional later.
- **Audience:** friends following progress, recruiters or peers, and later paying players.
- **Input:** keyboard and mouse (keyboard-only play should stay possible).

## 5. In scope for 1.0 (built)

| Area | Included |
|---|---|
| World | Seeded 192×192 islands, seven biomes, landmarks, minimap, chunked drawing |
| Survival | Health, hunger, thirst, stamina, temperature, status effects, clothing, cooking |
| Crafting and building | Data-driven recipes; walls, doors, floor, bed, chest, campfire, lean-to |
| Danger | Night slimes, wild creatures, hazards, difficulty that rises over time |
| Progress | Sailing to new islands, run summary, all-time totals, hardcore mode |
| Persistence | Three save slots, seed entry, upgrades from older saves |
| Art and audio | Pixel art (generated and CraftPix), generated sound effects and music |
| Release | Tagged GitHub Releases with a Windows exe |

## 6. Out of scope (non-goals)

- 3D or physics-heavy gameplay
- Dialogue trees or a story campaign
- Mobile or console ports
- Mod support
- Paid servers or services

Monetization is no longer a non-goal (D-032). Trading, simple requests, automation and possibly multiplayer moved into scope (D-046, D-048, D-050).

## 6b. Long-term scope (after 1.0)

Already built (untested by the owner): the endless chunked world, inventory and equipment, drop tables, elites and bosses.

Planned, in this order (`docs/ROADMAP.md`):

- Better controls and combat feel, items on the ground, a full chest screen
- Minimap zoom, coordinates, waypoints
- Consistent art and much more animation
- Shields and projectiles
- A cave layer with ores, smelting and torches
- Water life, farming and gardening
- NPCs and useful points of interest
- Electricity and automation
- Accessories and upgrades
- Optional cloud saves, and possibly co-op multiplayer

Weather, seasons, dungeons and taming are unscheduled.

## 7. Constraints

- Solo developer who is learning. Prefer simple, readable code over clever abstractions.
- Edited in VS Code, with the Godot editor for scenes, running and export.
- No paid tools, assets or hosting for now. Online features use free tiers only. Third-party art must allow commercial use and is credited in `CREDITS.md`.
- Before selling: check every asset licence, and disclose AI-generated content where the store requires it (D-032).
- Keep the exported exe small (aim well under 100 MB).

## 8. Technical stack

| Layer | Choice |
|---|---|
| Engine | Godot 4.8 (standard build) |
| Language | GDScript, statically typed where practical |
| Editor | VS Code + `godot-tools` |
| Version control | Git + GitHub |
| Release | GitHub Releases (manual first, GitHub Actions later) |
| Art and audio | Python scripts in `tools/` (Pillow for art), CraftPix free packs |

## 9. Art and audio direction

- Resolution: 480×270 internal, integer-scaled
- Tile size: 16×16, with larger sprites for trees, rocks and ruins
- Style: top-down, soft-shaded to match the CraftPix scenery (D-049), readable silhouettes, clear animations
- Audio: short effects; a calm daytime loop and a tense night loop

## 10. Success criteria for 1.0

- A new player can download the zip, run the exe and understand what to do within 2 minutes
- A player has goals of their own after day 10
- No crashes in normal play
- The docs let a new contributor or AI assistant continue without asking basic questions
- The README has a screenshot, GIFs, a download link and controls

## 11. Risks and mitigations

| Risk | Mitigation |
|---|---|
| A very large scope | Follow the roadmap order; foundations before content; every milestone playable |
| Looking like any other survival game | Find one thing that sets Wildlands apart (open question in `docs/STATUS.md`) |
| Losing motivation | Small, playable milestones; release often |
| Godot API changes | Pin the Godot version in the docs and verify API names |
| Windows SmartScreen scares players | Documented in the README |
| Save format breaks | Versioned saves with upgrade steps |
| CraftPix art in a public repo | Accepted for now by the owner (D-031); revisit before release for sale |
| Multiplayer forces a late rewrite | Don't assume one player in new systems; decide at 2.5 (D-048) |
| A free online service changes its terms | Local saves stay the default; cloud is optional |
| AI-made art may have little copyright protection | Consider hand-drawn or commissioned key art before selling |

## 12. Glossary

- **Tile:** one 16×16 cell of the world. **Cell:** its integer grid coordinate (`Vector2i`).
- **Seed:** the number that determines the generated world.
- **Falloff:** a gradient that lowers noise values toward the map edge so the land forms an island.
- **PCK:** Godot's packed game data, embedded into the exe on export.
- **Autoload:** a script loaded as a global singleton.
- **Milestone (M#):** a playable chunk of work in `docs/ROADMAP.md`.
