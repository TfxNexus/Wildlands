# Project Status (handoff file)

> **Update this file at the end of every work session.** It is the first thing the next person or AI assistant reads after `AGENTS.md`.

- **Last updated:** 2026-12-21
- **Updated by:** M2.5 (visual overhaul) + M3 (survival) implementation pass
- **Current released version:** none yet (target: `v0.1.0`, or `v0.3.0` if you skip straight to this build)
- **Current milestone:** M3 done in code, awaiting owner playtest. M1 release steps still open.
- **Godot version in use:** 4.8 stable (standard). Code was tested headless on 4.3.

## Done

- Seeded procedural island, walkable player, repo online (M0)
- Gathering + inventory (M2): chop trees, mine rocks, pick bushes
- Visual overhaul (M2.5): generated pixel art, animated water, foam shores, y-sorted objects, pixel HUD, Press Start 2P font, 480x270 resolution
- Survival (M3): health, hunger, starvation, regen, eating berries (F), bush regrowth, death screen + restart (R)
- Automated smoke test: `tests/smoke_test.gd` (34 checks, all passing on Godot 4.3 headless)
- Docs set, README screenshot, CREDITS, ART_GUIDE

## In progress

- **Owner playtest of M2.5 + M3 in Godot 4.8** (new PNGs and font will import on first open)
- M1 release steps (export exe, tag, GitHub Release)

## Next up (do this first)

1. Open the project in Godot, let it import, press F5, and play (see checklist in `docs/WORKFLOW.md`). Report anything odd.
2. Run the tests: `godot --headless --path . -s tests/smoke_test.gd` should print `RESULT: PASS`.
3. Commit the new files **including the generated `.import` files** and push.
4. Export `Wildlands.exe` (Windows preset, Embed PCK), test it, tag a release (`v0.3.0` suggested), attach `Wildlands-windows.zip`.
5. Then start **M4: Crafting** (data-driven recipes, axe/pickaxe, campfire).

## Known issues / watch-outs

- Art is procedurally generated, not hand-drawn. It reads well but is simpler than hand-made pixel art (see D-011, `docs/ART_GUIDE.md`).
- Trees, rocks and bushes block movement, so reaching rocks means chopping through forest (D-012). Harvested tiles don't regrow, except bushes.
- Gathering ignores tools. A pickaxe requirement for rocks arrives with M4.
- Player depends on `get_parent().is_walkable()` (tight coupling, accepted for now).
- ~1,400 object Sprite2Ds exist at startup. Fine on desktop, revisit if the map grows (M8).
- Exported exe is unsigned, so Windows SmartScreen warns (documented in README).
- Window: 1440x810 needs a screen taller than ~850 px; on smaller screens Godot scales down or the player can resize.

## Open questions for the owner

- Happy with the generated art direction, or should we look for a free hand-made tileset (e.g. Kenney, CC0) to swap in later?
- Confirm the win condition (D-007: build a raft).
- Name/branding ("Wildlands") and a license for the repo (MIT?). Not chosen yet.

## Session log (newest first)

| Date | Summary |
|---|---|
| 2026-12-21 | Visual overhaul (generated art, HUD, font) + M3 survival. Added tests/smoke_test.gd. Docs updated. |
| 2026-12-20 | M2 gathering + inventory + HUD (text). Docs set created. Repo reviewed. |
