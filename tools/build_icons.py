"""Builds the icon sheet the game uses: assets/art/pack/icon_grid.png and data/icons.json.
The first icons come from the long row the older scripts draw (assets/art/pack/icons.png).
Then come the recoloured ones (tools/recolour.py), made from grey masters and data/materials.json.
To add or change one by hand, save a 16x16 PNG as tools/icons/<item id>.png and run this again.
Never reorder data/icons.json by hand: a name's place in the list is its place in the sheet.
Run from the project folder, after every other art script: python tools/build_icons.py"""
import glob
import json
import os

from PIL import Image

import recolour

SIZE, COLUMNS = 16, 16
INK = (29, 22, 38, 255)            # every icon has this outline
REMADE = ["iron_ingot", "ore", "copper_ore", "gold_ore"]   # recoloured although an older picture exists
SAME = {"wood": "oak_log", "stone": "granite_chunk"}   # items that borrow the picture of another name
FILLS_SLOT = ("wall", "floor")     # square pieces: the outline goes inside, along the edge
ROW, GRID, NAMES = "assets/art/pack/icons.png", "assets/art/pack/icon_grid.png", "data/icons.json"


def outlined(icon, square):
    """The same icon with a closed outline in INK: dark edges are recoloured, bright ones get one around them."""
    out = icon.copy()
    for y in range(SIZE):
        for x in range(SIZE):
            r, g, b, a = icon.getpixel((x, y))
            if square:
                if x in (0, SIZE - 1) or y in (0, SIZE - 1):
                    out.putpixel((x, y), INK)
                continue
            if a < 200:
                continue
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                inside = 0 <= nx < SIZE and 0 <= ny < SIZE
                if inside and icon.getpixel((nx, ny))[3] >= 60:
                    continue
                if (r * 3 + g * 6 + b) / 10 < 75:
                    out.putpixel((x, y), INK)
                elif inside:
                    out.putpixel((nx, ny), INK)
    return out


row = Image.open(ROW).convert("RGBA")
with open(NAMES, encoding="utf-8") as f:
    names = json.load(f)
loose = {os.path.splitext(os.path.basename(p))[0]: p for p in sorted(glob.glob("tools/icons/*.png"))}
names += [name for name in loose if name not in names]
made = recolour.icons()
names += [name for name in made if name not in names]
grid = Image.new("RGBA", (COLUMNS * SIZE, -(-len(names) // COLUMNS) * SIZE))
for i, name in enumerate(names):
    if name in SAME:
        icon = made[SAME[name]]
    elif name in loose:
        icon = Image.open(loose[name]).convert("RGBA")
        if icon.size != (SIZE, SIZE):
            raise SystemExit("%s must be 16x16, it is %dx%d" % (loose[name], *icon.size))
    elif name in REMADE:
        icon = made[name]
    elif (i + 1) * SIZE <= row.width:
        icon = row.crop((i * SIZE, 0, (i + 1) * SIZE, SIZE))
    elif name in made:
        icon = made[name]
    else:
        raise SystemExit("No picture for '%s': add tools/icons/%s.png" % (name, name))
    grid.paste(outlined(icon, name.endswith(FILLS_SLOT) and not name.endswith(("halfwall", "town_wall"))), (i % COLUMNS * SIZE, i // COLUMNS * SIZE))
grid.save(GRID)
with open(NAMES, "w", encoding="utf-8", newline="\n") as f:
    json.dump(names, f, indent="\t")
    f.write("\n")
print("%d icons, %d of them from tools/icons" % (len(names), len(loose)))
