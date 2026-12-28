# Workflow

Everything needed to set up, build, test, commit, export and release Wildlands.

## 1. Setup from scratch (new machine or new contributor)

1. Install **Git** (git-scm.com) and **VS Code**.
2. Download **Godot 4.x (Standard, not .NET)** from godotengine.org. It is a portable exe, so unzip anywhere. Use the version listed in `docs/STATUS.md`.
3. In VS Code install the **godot-tools** extension. In its settings, set *Godot Tools: Editor Path* to your Godot exe.
4. Clone the repo:
   ```
   git clone https://github.com/TfxNexus/wildlands.git
   ```
5. Open Godot, click **Import**, and pick `project.godot` in the cloned folder. Wait for the first import to finish.
6. In Godot: *Editor > Editor Settings > Text Editor > External*, enable **Use External Editor**, set the Exec Path to your `Code.exe` and the Exec Flags to `{project} --goto {file}:{line}:{col}`.
7. Open the same folder in VS Code. Keep the Godot editor open while coding.
8. Press **F5** in Godot. You should see the title screen; start a game and walk with WASD.

## 2. Daily development loop

1. `git pull` (if working from more than one place).
2. Pick the task from `docs/STATUS.md` (Next up) and `docs/ROADMAP.md`.
3. Write code in VS Code and save (`Ctrl+S`). Godot reloads scripts automatically.
4. Run with **F5 in Godot**. Check the **Debugger / Errors** tab. Fix every error and warning you introduced.
5. Run the smoke test (section 3).
6. Commit and push (section 4).
7. Update `docs/STATUS.md` and `CHANGELOG.md` (and other docs if affected).

## 3a. Automated tests and art

- **Automated smoke test (no window):**
  ```
  "C:\path\to\Godot_v4.x_win64_console.exe" --headless --path . -s tests/smoke_test.gd
  ```
  (Use the `_console.exe` build that comes in the Godot zip so you can see the output.) Expect `RESULT: PASS`. Add checks to `tests/smoke_test.gd` when you add features.
- **Regenerate art** (only if you edit `tools/generate_art.py`): `pip install pillow`, then `python tools/generate_art.py`, then `python tools/import_assets.py path/to/assets.zip` for the pack sheets. Godot re-imports the PNGs automatically.

Every other file in `tests/` runs the same way; run them all before a release. The smart aim checks in `controls_test.gd` change in 2.1 (D-056).

When you fix an entry in `docs/AUDIT.md`, add a check for it where you can, then tick the entry.

**Adding an outside asset pack:** settle D-061 first, then follow "How a pack gets in" in `docs/ASSET_PLAN.md`. Never commit the downloaded zip.

**Accepting new art:** go through "Checks before new art goes in" in `docs/ART_GUIDE.md`. The owner approves it in the game, then it is ticked in `docs/ART_REPLACEMENTS.md`.

## 3. Manual smoke test (before every commit or release)

- [ ] Game launches with no red errors in the Debugger
- [ ] The world is visible (animated water with foam shores, sand, grass, trees, rocks, bushes)
- [ ] Player spawns on open grass
- [ ] WASD moves the player. Water, trees, rocks and bushes block movement. Sliding along edges works
- [ ] Camera follows the player smoothly
- [ ] Pixels look crisp (not blurry)
- [ ] Title screen: pick a slot, start a game; Esc pauses; Save, quit, Continue restores the run
- [ ] Build a wall and a door, break one by hand and get it back, open a chest
- [ ] Go down a cave or a dug hole and back up
- [ ] Dying shows the run summary and R works
- [ ] A save from the previous release still loads
- [ ] Features from the current milestone work as described in their acceptance criteria
- [ ] (Before releases) exported exe launches and plays the same way

Tip: set `world_seed` on `world.gd` to a fixed number (e.g. `12345`) to reproduce a world. Set it back to `0` for random seeds before committing.

## 4. Git

**Commit message format** ([Conventional Commits](https://www.conventionalcommits.org/); AI assistants send one with every zip, see `AGENTS.md`):
```
feat: add tree chopping with E
fix: player no longer clips through rocks
docs: update status after M2
chore: add .editorconfig
refactor: split world generation into its own class
art: add 16x16 tileset
```

**Branches:** solo work goes straight to `main` with small commits. For risky experiments use a branch:
```
git switch -c experiment/crafting-ui
```
Merge back when it works.

**Never commit:** `.godot/`, `build/`, `*.exe`, `*.zip` (all in `.gitignore`).
**Always commit:** scripts, scenes, `.uid` files, `project.godot`, `export_presets.cfg`, docs.

## 5. Versioning

Set `config/version` in `project.godot` when a milestone starts: the title screen shows it.

Semantic-ish versioning: `v0.MINOR.PATCH` until 1.0 (so `v0.10.0` follows `v0.9.0`), then `vMAJOR.MINOR.PATCH`.

| Change | Bump |
|---|---|
| A new act or a change of shape (3.0, 4.0) | MAJOR (`v3.0.0`) |
| Milestone completed (new feature set) | MINOR (`v2.1.0`) |
| Bug fix or small tweak after a release | PATCH (`v2.1.1`) |

Long milestones may release in waves (2.2 does): use PATCH numbers for them (`v2.2.1`, `v2.2.2`).

Record each version in `CHANGELOG.md`.

## 6. Exporting the Windows exe

One-time:
1. Godot: *Editor > Manage Export Templates > Download and Install* (must match your Godot version).
2. *Project > Export*: the **Windows Desktop** preset already exists (`export_presets.cfg`). Enable **Embed PCK**. If you get an rcedit error, untick *Application > Modify Resources*.

Each time:
1. Make sure the smoke test passes.
2. *Project > Export > Export Project*, save as `build/Wildlands.exe` (the `build/` folder is git-ignored).
3. Double-click the exe. Confirm it runs and plays correctly.
4. Zip it: `Wildlands-windows.zip` (contains `Wildlands.exe`).

## 7. Releasing on GitHub (manual)

1. Update `CHANGELOG.md`: move items from *Unreleased* into the new version with the date.
2. Update `docs/STATUS.md` (current version, next up).
3. Commit and push.
4. Tag and push the tag:
   ```
   git tag v0.1.0
   git push origin v0.1.0
   ```
5. GitHub: **Releases > Draft a new release** → choose the tag → title `Wildlands v0.1.0` → paste the changelog section → attach `Wildlands-windows.zip` → **Publish release**.
6. Download your own release zip and test it from a fresh folder.

## 8. Releasing automatically (optional, later)

A GitHub Actions workflow can export and attach the exe whenever a `v*` tag is pushed. This is an **untested template**. Check the `barichello/godot-ci` README for the current image tag, export template paths and your Godot version, and make sure the preset name matches exactly (`Windows Desktop`).

`.github/workflows/release.yml`:
```yaml
name: release
on:
  push:
    tags: ['v*']
permissions:
  contents: write
jobs:
  export-windows:
    runs-on: ubuntu-latest
    container:
      image: barichello/godot-ci:4.3   # change to match your Godot version
    steps:
      - uses: actions/checkout@v4
      - name: Setup export templates
        run: |
          mkdir -v -p ~/.local/share/godot/export_templates/
          mv /root/.local/share/godot/export_templates/${GODOT_VERSION}.stable ~/.local/share/godot/export_templates/${GODOT_VERSION}.stable
      - name: Export
        run: |
          mkdir -v -p build
          godot --headless --export-release "Windows Desktop" build/Wildlands.exe
      - run: cd build && zip Wildlands-windows.zip Wildlands.exe
      - uses: softprops/action-gh-release@v2
        with:
          files: build/Wildlands-windows.zip
```

## 9. Troubleshooting

| Symptom | Cause / fix |
|---|---|
| `Nonexistent function 'is_walkable' in base 'Window'`, gray screen | `player.gd` is attached to `Main`. Detach it and attach **`world.gd`** to `Main` instead |
| Blurry pixels | Check stretch mode `canvas_items`, scale mode `integer`, default texture filter `Nearest`, vertex snapping on (`view_zoom.gd` sets the sizes) |
| New PNGs/font don't show up | Click the Godot window so it re-imports. Commit the generated `.import` files |
| Keys don't move the player | Click the game window first. Check `_setup_input()` in `player.gd` |
| VS Code shows no Godot autocomplete | Keep the Godot editor open with the project loaded. Check the editor path in godot-tools settings |
| `.godot/` shows in Source Control | `.gitignore` isn't applied. Check its name/location, then run `git rm -r --cached .godot` |
| Export fails with rcedit error | Untick *Application > Modify Resources* in the export preset |
| Export says templates missing | *Editor > Manage Export Templates > Download and Install* |
| Windows warns about unknown publisher | Expected (unsigned exe). Click *More info > Run anyway* |
| Files moved in Explorer broke references | Revert, then move files in Godot's FileSystem dock instead |
| Exported exe has no items/recipes | `data/*.json` not exported. Check `include_filter="data/*.json"` in the export preset |
| Type error with `_grid.get()` | It returns a Variant. Use an untyped `var` or cast |

## 10. Documentation checklist (end of every session)

- [ ] `docs/STATUS.md`: done / in progress / next up / known issues / session log
- [ ] `CHANGELOG.md`: under *Unreleased*
- [ ] `docs/ROADMAP.md`: tick finished tasks
- [ ] `docs/ARCHITECTURE.md`: if files, scenes, or systems changed
- [ ] `docs/DECISIONS.md`: if a design choice was made, or the owner confirmed a *Proposed* one
- [ ] `docs/AUDIT.md`: tick fixed faults, add new ones
- [ ] `docs/ART_REPLACEMENTS.md`: tick approved art
- [ ] `README.md`: features and controls if they changed
