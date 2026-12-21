# Changelog

All notable changes to Wildlands are documented here. Format based on [Keep a Changelog](https://keepachangelog.com/). Versions follow `docs/WORKFLOW.md` section 5.

## [Unreleased]

### Added
- **Pixel-art overhaul:** generated 16px art (`tools/generate_art.py` → `assets/art/`): detailed terrain tiles with variants and flowers, animated shallow/deep water, foam shorelines, layered trees (4 types), shaded boulders, berry bushes, a 4-direction walking character, item/heart/hunger icons
- Y-sorted world objects so the player walks behind and in front of trees
- Pixel-art HUD: hearts and hunger icons, item hotbar with counts, hint panel, pickup toasts, vignette, death screen (Press Start 2P font, SIL OFL)
- **M3 survival:** health and hunger (`SurvivalStats`), starvation damage, regeneration when well fed, eating berries with **F**, berry bushes that regrow, death + restart with **R**
- `ItemDefs` (item data), `TileArt` (builds tilesets from the PNGs)
- `tests/smoke_test.gd` automated headless test (34 checks)
- `docs/ART_GUIDE.md`, `CREDITS.md`, README screenshot
- Gathering: press **E** facing a forest tile to chop it (2 to 4 wood) or a rock tile to mine it (1 to 3 stone). Harvested tiles become grass
- `Inventory` class with a `changed` signal
- On-screen HUD listing inventory counts
- White outline marker showing which tile the player is facing
- `world.gd`: `get_tile`, `set_tile`, `world_to_cell`, `target_cell`, `tile_changed` signal
- Project documentation set: `AGENTS.md`, `docs/PROJECT_SCOPE.md`, `docs/ARCHITECTURE.md`, `docs/ROADMAP.md`, `docs/STATUS.md`, `docs/WORKFLOW.md`, `docs/DECISIONS.md`
- Seeded procedural island generation (simplex noise with radial falloff)
- Player movement (WASD) with wall sliding and a smoothed follow camera
- Pixel-art project settings (320×180 viewport, integer scaling, Nearest filtering)
- Windows export preset
- Repository setup: `.gitignore`, `.gitattributes`, `.editorconfig`, README

### Changed
- Resolution is now 480×270 (window 1440×810) with pixel snapping; project renamed to Wildlands
- Trees, rocks and bushes now block movement (chop or mine to get through). Mined rocks leave walkable stone floor
- HUD rewritten (replaces the plain text label)

### Notes
- First release (`v0.1.0`) is pending: see M1 in `docs/ROADMAP.md`.

<!--
Template for a new release:

## [0.2.0] - YYYY-MM-DD
### Added
### Changed
### Fixed
### Removed
-->