# Decision Log

Lightweight record of design and technical decisions, so nobody (human or AI) undoes them by accident. **Add a new entry whenever you make a meaningful choice.** Don't delete old entries. Mark them *Superseded by D-xxx* instead.

Status values: **Accepted**, **Proposed** (awaiting owner confirmation), **Superseded**.

---

## D-001: Engine and language: Godot 4 + GDScript
- **Status:** Accepted
- **Context:** Needed a free tool that exports a small Windows exe, has strong 2D/pixel-art support and a built-in noise generator.
- **Decision:** Godot 4 (standard build) with GDScript.
- **Consequences:** The Godot editor is needed for scenes, running and export. Code is written in VS Code. Godot API names can change between 4.x versions, so verify against the version in use.

## D-002: VS Code as the external script editor
- **Status:** Accepted
- **Decision:** Use `godot-tools` and Godot's external editor setting. Keep the scene and export work in the Godot editor.
- **Consequences:** Setup steps live in `docs/WORKFLOW.md`.

## D-003: Pixel-art rendering setup
- **Status:** Accepted
- **Decision:** 320×180 internal viewport, 1280×720 window, stretch mode `viewport`, integer scaling, Nearest texture filter, 16 px tiles.
- **Consequences:** All art must be authored at 16 px tile scale. Don't use fractional scaling.

## D-004: Input actions are registered in code
- **Status:** Accepted (revisit if the action count grows)
- **Context:** Keeps the project self-contained, with no manual InputMap setup needed in the editor.
- **Decision:** `Player._setup_input()` adds actions to `InputMap` at runtime if they're missing.
- **Consequences:** Add new actions there and document keys in the README. If this grows unwieldy, move all actions to Project Settings or a dedicated `input_setup.gd`, and record a new decision.

## D-005: Placeholder art until milestone M7
- **Status:** Accepted
- **Decision:** Tiles are generated colored squares (`_make_tileset`), the player is a white rectangle.
- **Consequences:** Gameplay systems come first. Do not spend time on art before M7 unless the owner provides it.

## D-006: Gathering converts tiles
- **Status:** Proposed
- **Context:** The map is a grid of tile types with no separate objects. The simplest thing that works is to modify tiles.
- **Decision:** Harvesting a FOREST tile turns it into GRASS (yields wood). Harvesting a ROCK tile turns it into GRASS (yields stone, requires a pickaxe from M4). Regrowth can be added in M8.
- **Consequences:** The save system only needs to store changed tiles. Walkability changes when rocks are removed. If the owner prefers individual resource objects (trees as nodes with HP), supersede this decision before M2.

## D-007: Win condition is escaping on a raft
- **Status:** Proposed
- **Decision:** v1.0 ends when the player crafts a raft from rare or late-game resources and leaves the island.
- **Consequences:** Needs a recipe, a win screen, and enough resource sinks to make the game last about 20 to 30 minutes.

## D-008: Distribution via GitHub Releases
- **Status:** Accepted
- **Decision:** Ship a zip containing a single exe (**Embed PCK** on). Binaries are never committed to git. Tags look like `v0.2.0`.
- **Consequences:** The exe is unsigned, so the README explains the SmartScreen warning. itch.io may be added later.

## D-009: World generation from a seed with island falloff
- **Status:** Accepted
- **Decision:** `FastNoiseLite` simplex noise, plus `0.3 - d²` radial falloff, thresholded into 5 tile types. Same seed gives the same world.
- **Consequences:** Save files only need the seed and changed tiles. Changing noise parameters or thresholds changes every existing seed's world, so bump the save `version` if that happens after saves exist.

## D-010: Docs are the handoff mechanism
- **Status:** Accepted
- **Decision:** `AGENTS.md` and `docs/` are the single source of truth for continuing the project. Every session ends with a docs update (`STATUS.md`, `CHANGELOG.md`).
- **Consequences:** Stale docs are treated as bugs.

---

## Template

```
## D-0XX: Title
- **Status:** Proposed | Accepted | Superseded by D-0YY
- **Context:** Why this came up
- **Decision:** What we chose
- **Consequences:** What it implies / trade-offs
```
