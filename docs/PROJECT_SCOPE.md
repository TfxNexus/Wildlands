# Project Scope: Wildlands

## 1. Vision

A small, cozy-but-tense pixel-art survival game. You wash up on a procedurally generated island, gather and craft, build a shelter, survive hunger, weather and dangerous nights, and sail on to harder islands when you are ready.

The project is also a **portfolio piece**: a complete, playable, downloadable game with a clean repo, documentation and tagged releases.

## 2. Design pillars

1. **Finishable.** A small complete game beats a huge unfinished one. Every milestone ends in a playable build.
2. **Procedural.** Every seed gives a different island. The same seed always gives the same island.
3. **Readable pixel art.** 16 px tiles, a limited palette, crisp integer scaling.
4. **Simple systems that interlock.** Gather → craft → survive → build → move on.
5. **Easy to download and play.** One zip, one exe, no installer.

## 3. Core loop

```
Explore → Gather → Craft tools, food and gear → Build a base
   → Survive the nights (they get worse) → Build a raft → New island
```

## 4. Target platform and audience

- **Platform:** Windows 64-bit (primary). Linux and macOS exports are optional later.
- **Distribution:** GitHub Releases (zip with a single exe, embedded PCK). itch.io is optional later.
- **Audience:** casual players, and recruiters or peers viewing the GitHub profile.
- **Input:** keyboard; mouse is optional for menus.

## 5. In scope for 1.0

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

- Multiplayer or networking
- 3D or physics-heavy gameplay
- Complex building logistics
- Dialogue or quest systems, NPC trading
- Mobile or console ports
- Mod support
- Monetization

Ideas for after 1.0 are in `docs/ROADMAP.md`.

## 7. Constraints

- Solo developer who is learning. Prefer simple, readable code over clever abstractions.
- Edited in VS Code, with the Godot editor for scenes, running and export.
- No paid tools or assets. Free or self-made art only, credited in `CREDITS.md`.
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
- Style: top-down, readable silhouettes, short animations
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
| Scope creep | Follow the roadmap order; new ideas go to the backlog |
| Losing motivation | Small, playable milestones; release often |
| Godot API changes | Pin the Godot version in the docs and verify API names |
| Windows SmartScreen scares players | Documented in the README |
| Save format breaks | Versioned saves with upgrade steps |
| Art licence in a public repo | Open question, see D-025 |

## 12. Glossary

- **Tile:** one 16×16 cell of the world. **Cell:** its integer grid coordinate (`Vector2i`).
- **Seed:** the number that determines the generated world.
- **Falloff:** a gradient that lowers noise values toward the map edge so the land forms an island.
- **PCK:** Godot's packed game data, embedded into the exe on export.
- **Autoload:** a script loaded as a global singleton.
- **Milestone (M#):** a playable chunk of work in `docs/ROADMAP.md`.
