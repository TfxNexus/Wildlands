"""Builds the icon sheet the game uses: assets/art/pack/icon_grid.png and data/icons.json.
The first icons come from the long row the older scripts draw (assets/art/pack/icons.png).
To add or change one, save a 16x16 PNG as tools/icons/<item id>.png and run this again.
Never reorder data/icons.json by hand: a name's place in the list is its place in the sheet.
Run from the project folder, after every other art script: python tools/build_icons.py"""
import glob
import json
import os

from PIL import Image

SIZE, COLUMNS = 16, 16
ROW, GRID, NAMES = "assets/art/pack/icons.png", "assets/art/pack/icon_grid.png", "data/icons.json"

row = Image.open(ROW).convert("RGBA")
with open(NAMES, encoding="utf-8") as f:
    names = json.load(f)
loose = {os.path.splitext(os.path.basename(p))[0]: p for p in sorted(glob.glob("tools/icons/*.png"))}
names += [name for name in loose if name not in names]
grid = Image.new("RGBA", (COLUMNS * SIZE, -(-len(names) // COLUMNS) * SIZE))
for i, name in enumerate(names):
    if name in loose:
        icon = Image.open(loose[name]).convert("RGBA")
        if icon.size != (SIZE, SIZE):
            raise SystemExit("%s must be 16x16, it is %dx%d" % (loose[name], *icon.size))
    elif (i + 1) * SIZE <= row.width:
        icon = row.crop((i * SIZE, 0, (i + 1) * SIZE, SIZE))
    else:
        raise SystemExit("No picture for '%s': add tools/icons/%s.png" % (name, name))
    grid.paste(icon, (i % COLUMNS * SIZE, i // COLUMNS * SIZE))
grid.save(GRID)
with open(NAMES, "w", encoding="utf-8", newline="\n") as f:
    json.dump(names, f, indent="\t")
    f.write("\n")
print("%d icons, %d of them from tools/icons" % (len(names), len(loose)))
