# Project Scope: Wildlands

## 1. Vision

A small, cozy-but-tense pixel-art survival game. You wash up on a procedurally generated island, gather resources, craft tools, survive hunger and the dangerous nights, and eventually build your way off the island.

The project is also a **portfolio piece**: a complete, playable, downloadable game with a clean repo, documentation and tagged releases.

> **1.0 update (proposed, see D-021):** the game moves to open-ended survival across detailed biomes. Where this file conflicts with `docs/ROADMAP.md`, the roadmap is the newer plan. In scope for 1.0: chunked world, richer art, more biomes and stats, shelter building, new islands.

## 2. Design pillars

1. **Finishable.** A small complete game beats a huge unfinished one. Every milestone ends in a playable build.
2. **Procedural.** Every seed gives a different island. The same seed always gives the same island.
3. **Readable pixel art.** 16 px tiles, a limited palette, crisp integer scaling.
4. **Simple systems that interlock.** Gather → craft → survive → expand.
5. **Easy to download and play.** One zip, one exe, no installer.

## 3. Core loop

```
Explore the island → Gather resources (wood, stone, food)
      → Craft tools / items → Survive hunger and the night
      → Unlock better tools → Reach the goal (build a raft and escape)
```

## 4. Target platform and audience

- **Platform:** Windows 64-bit (primary). Linux/macOS exports are optional later.
- **Distribution:** GitHub Releases (zip with a single exe, embedded PCK). itch.io is optional later.
- **Audience:** Casual players, and recruiters or peers viewing the GitHub profile.
- **Input:** Keyboard (WASD plus a few keys). Mouse is optional for menus.

## 5. In scope for v1.0

| Area | Included |
|---|---|
| World | Seeded island generation, 5 tile types, spawn on grass, bounded map (128×128 at first) |
| Player | 4/8-direction movement, collision with water and rock, interaction with tiles |
| Gathering | Chop trees, mine rocks, collect food |
| Inventory | Item stacks, on-screen HUD |
| Survival | Health, hunger, eating, death and restart |
| Crafting | Data-driven recipes: tools, campfire, raft parts |
| Time | Day/night cycle with darkness at night |
| Enemies | A small number of simple night enemies |
| Goal | Craft a raft and escape (win screen) |
| Persistence | Save and load of the seed, player state, inventory and changed tiles |
| Art/Audio | Real pixel tileset and sprites, basic sound effects and music |
| UI | Title screen, pause menu, game-over and win screens |
| Release | Tagged GitHub Releases with a Windows exe |

## 6. Out of scope (non-goals)

- Multiplayer or networking
- 3D, physics-heavy gameplay
- Complex building logistics (simple shelter building is planned, M14)
- Dialogue/quest systems, NPC trading
- Mobile or console ports
- Mod support
- Monetization

*Stretch ideas (only after v1.0):* infinite chunked world, biomes, animals to hunt or farm, fishing, multiple islands, gamepad support, Steam page.

## 7. Constraints

- Solo developer who is learning. Prefer simple, readable code over clever abstractions.
- Edited in VS Code, with the Godot editor for scenes, running and export.
- No paid tools or assets. Free or self-made art only (credit all third-party assets in `CREDITS.md`).
- Keep the exported exe small (aim well under 100 MB).

## 8. Technical stack

| Layer | Choice |
|---|---|
| Engine | Godot 4.x (standard build) |
| Language | GDScript, statically typed where practical |
| Editor | VS Code + `godot-tools` |
| Version control | Git + GitHub |
| Release | GitHub Releases (manual first, GitHub Actions later) |
| Art tools (later) | Piskel, LibreSprite or Aseprite |

## 9. Art and audio direction

- Resolution: 320×180 internal, integer-scaled
- Tile size: 16×16
- Palette: small and cohesive (suggest 16 to 32 colors)
- Style: top-down, readable silhouettes, minimal animation (2 to 4 frame walk cycle)
- Audio: short, simple effects; one calm daytime loop and one tense night loop (all CC0 or self-made)

## 10. Success criteria for v1.0

- A new player can download the zip, run the exe and understand what to do within 2 minutes
- A full playthrough (spawn → escape) takes roughly 20 to 30 minutes
- No crashes in a normal playthrough
- Repo docs let a new contributor or AI assistant continue without asking basic questions
- The README has screenshots/GIF, a download link and controls

## 11. Risks and mitigations

| Risk | Mitigation |
|---|---|
| Scope creep | Roadmap order is strict. New ideas go to the "Stretch" list. |
| Losing motivation | Every milestone is small and playable. Release often. |
| Godot API changes between versions | Pin the Godot version in docs, verify API names, note the version in the changelog |
| Windows SmartScreen scares players | Documented in the README. Consider itch.io for trust |
| Save format breaks between versions | Include a `version` field in save files from the start |
| Art takes too long | Placeholder art until M7, then use free packs (e.g. CC0) |

## 12. Glossary

- **Tile**: one 16×16 grid cell of the world. **Cell** = its integer grid coordinate (`Vector2i`).
- **Seed**: integer that determines the generated world.
- **Falloff**: a gradient that forces noise values down toward the map edge so the land forms an island.
- **PCK**: Godot's packed game data. Embedded into the exe on export.
- **Autoload**: a Godot script that is loaded as a global singleton.
- **Milestone (M#)**: a playable chunk of work in `docs/ROADMAP.md`.
