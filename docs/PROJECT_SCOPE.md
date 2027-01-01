# Project Scope: Wildlands

Rewritten 2026-12-27 for the long-term plan. Order of work: `docs/ROADMAP.md`.

## 1. Vision

A big, beautiful pixel-art survival sandbox seen from above. You wash up in an endless wild land, survive it, learn it, and slowly make it yours: first a fire, then a house, then a town with people in it, then an empire of roads, harbours and mines.

There is no goal to beat. It is a long-term project that is always playable and never has to be "finished". It is meant to be sold at some point, and is also a portfolio piece.

**What makes it different (proposed, D-054):** one connected world with real height and depth in a top-down view. The mountain you climb is the mountain you dig into; the cave inside it leads down to a sunless sea; the tower on top is yours, and so is the cellar under it.

## 2. Design pillars

1. **One look.** Every picture could be by the same artist. Consistent beats plentiful.
2. **One connected world.** Peaks, ground, caves and buildings are one place, not separate screens.
3. **You can change everything.** Dig it up, carry it home, build with it.
4. **Building is the reward.** Making a place you are proud of matters as much as fighting.
5. **The world is alive.** People, animals and weather go about their day whether you watch or not.
6. **It does what you meant.** Controls hit what you point at. If something can't be done, the game says why.
7. **Always playable.** Every milestone ends in a working build.
8. **Data-driven.** New items, creatures, materials and places mostly mean editing `data/*.json`. The same seed always gives the same world.

When two wishes conflict, the higher one wins.

## 3. Core loops

```
Minutes:  explore -> gather -> craft or build -> survive the night
Hours:    find a new region or level -> new materials -> better home and gear -> reach further
Weeks:    camp -> village -> town -> empire, and down from the caves to the Core
```

## 4. Platform and audience

- **Platform:** Windows 64-bit first. Linux and macOS exports are in the backlog.
- **Distribution:** GitHub Releases now; a store at 4.0.
- **Audience:** people who like Terraria, Stardew Valley, Core Keeper and Necesse; until then, friends, recruiters and peers.
- **Input:** keyboard and mouse. Keyboard-only play stays possible. Controller at 4.0.

## 5. Where it stands

Built: endless seeded world with seven biomes, survival stats, crafting, simple building, chests, creatures, elites, a boss for every land, shields, bow, raft, fishing, water life, one cave level with ores and smelting, map with waypoints, creative mode, three save slots.

Not good enough yet, in the owner's words: the art style is inconsistent, building is unsatisfying, the view is cramped, aiming is unintuitive, animations are uneven, and there is little to find underground. `docs/AUDIT.md` lists the causes.

## 6. In scope, by act

| Act | Contents |
|---|---|
| I. Make it feel right | Camera, aim, clipping, fixes, one art style |
| II. A world you can shape | Ground and materials, creative workshop, hills and levels, real building, new underground |
| III. A living world | People and places, farming, empire, sea, automation, combat depth, weather and seasons, the Core |
| IV. Share it | Cloud saves, optional co-op, store release |

## 7. Out of scope

- 3D, a rotating camera, or physics-heavy play
- Dialogue trees or a story campaign
- Free building height: seven levels, not hundreds
- Mobile or console versions
- Mod support beyond sharing blueprints
- Paid servers or services

## 8. Constraints

- Solo developer who is learning. Simple, readable code over clever code.
- VS Code for scripts; the Godot editor for scenes, running and export.
- Free tools, free assets and free tiers only for now. Third-party art must allow commercial use and is credited in `CREDITS.md`.
- Before selling: check every licence, and disclose AI-made content where the store asks (D-032).
- The exported game stays well under 200 MB.
- Speed target: 60 frames a second on an ordinary laptop with a town of 50 houses in view.

## 9. Technical stack

| Layer | Choice |
|---|---|
| Engine | Godot 4.8 (standard build) |
| Language | GDScript, statically typed where practical |
| Editor | VS Code with `godot-tools` |
| Version control | Git and GitHub |
| Release | GitHub Releases by hand; GitHub Actions later |
| Art and audio | Free packs, drawings, and Python scripts in `tools/` |

## 10. Art and audio direction

- 16 x 16 tiles, whole-number scaling, 640 x 360 view by default, with 480 x 270 and 960 x 540 as zoom steps.
- The CraftPix scenery sets the standard; everything else is brought up to it (`docs/ART_GUIDE.md`).
- Height is shown by faces, rims, shade and see-through cover, never by shifting the grid (`docs/WORLD_LAYERS.md`).
- Audio: short effects now; music and background sound per biome and level later.

## 11. How we know it works

- A new player understands what to do within 2 minutes, and has goals of their own by day 10.
- Someone shown three random screenshots believes they are from one game.
- Players know which level they are on without reading it.
- Players show others what they built.
- No crashes in normal play, and old saves still open.
- The docs let a new contributor or AI assistant continue without basic questions.

## 12. Risks

| Risk | Plan |
|---|---|
| The scope is enormous | Follow the order; every milestone is a game worth playing on its own; stopping at any point still leaves a whole game |
| Losing motivation in the long art milestone | 2.2 is split into four waves, each with a visible win and a release |
| Styles drift apart again | Reference scene, `check_art.py`, one source per category, owner approval |
| Art licences in a public repo | Decide D-061 before adding any pack; settle for good before selling |
| The change to levels breaks things | One planned save change (2.3), moved behind one script, with tests and an upgrade path, before any hill exists |
| Building and settlers slow the game down | Speed test scene early (2.4), a cap on active settlers, work done as output over time |
| Looks like every other survival game | Lean on the connected levels; show them in the first hour |
| Multiplayer forces a late rewrite | New systems never assume one player (D-048) |
| Godot changes | Pin the version; check API names |
| AI-made art may have little copyright protection | Use it as sketches, not final key art; commission key art before selling |

## 13. Glossary

- **Tile:** one 16 x 16 square of the world. **Cell:** its grid position.
- **Level:** height, from -3 (the Core) to 3 (peaks). Not a player level.
- **Slot:** one of the three things a tile holds: ground, cover, object.
- **Face:** the visible front of a cliff or wall.
- **Region:** a kind of underground area, like a biome.
- **Set:** all building pieces of one material, drawn together.
- **Blueprint:** a saved piece of building or place.
- **Seed:** the number that decides the generated world.
- **Milestone:** a playable chunk of work in `docs/ROADMAP.md`. **Act:** a group of milestones.
- **PCK:** Godot's packed game data inside the exe. **Autoload:** a script loaded for the whole game.
