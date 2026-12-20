# Project Status (handoff file)

> **Update this file at the end of every work session.** It is the first thing the next person or AI assistant reads after `AGENTS.md`.

- **Last updated:** 2026-12-20
- **Updated by:** initial documentation pass
- **Current released version:** none yet (target: `v0.1.0`)
- **Current milestone:** M1: First release
- **Godot version in use:** 4.8 stable (standard)

## Done

- Godot project created with pixel-art settings (see `docs/ARCHITECTURE.md`; verify values in Project Settings)
- Seeded procedural island generation (`world.gd`)
- Player movement, wall sliding, smoothed camera (`player.gd`)
- Git repo initialized and published to GitHub (4 commits at last check)
- `.gitignore`, `.gitattributes`, `.editorconfig`, README, `export_presets.cfg` committed
- Documentation set added (`AGENTS.md`, `docs/*`, `CHANGELOG.md`)

## In progress

- M1 release steps (see checklist in `docs/ROADMAP.md`)

## Next up (do this first)

1. Run the game with F5 and confirm there are no errors and the island and movement work.
2. Add the repo **About** description and topics on GitHub.
3. Export `Wildlands.exe` (Windows preset, Embed PCK on), then run it by double-click.
4. Zip it as `Wildlands-windows.zip`, tag `v0.1.0`, create the GitHub Release.
5. Add a screenshot to `docs/screenshot.png` and reference it in the README.
6. Then start **M2: Gathering and inventory**.

## Known issues / watch-outs

- No automated tests. Verification is a manual smoke test (see `docs/WORKFLOW.md`).
- Player is a placeholder white rectangle. Tiles are generated colored squares (planned until M7).
- Player depends on `get_parent().is_walkable()` (tight coupling, accepted for now).
- Exported exe is unsigned, so Windows SmartScreen warns (documented in README).
- It is not yet verified whether the exported exe works on a clean machine.

## Open questions for the owner

- Confirm the win condition (D-007: build a raft). Change it if you prefer something else.
- Confirm the gathering approach (D-006: tiles convert to grass when harvested), or switch to separate resource nodes.
- Preferred name/branding for the game (currently "Wildlands").
- Should itch.io be used in addition to GitHub Releases?

## Session log (newest first)

| Date | Summary |
|---|---|
| 2026-12-20 | Created docs set. Repo reviewed: structure matches plan; no releases/topics yet. |
