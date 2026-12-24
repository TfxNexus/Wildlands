#!/usr/bin/env python3
"""
Builds the sheets in assets/art/pack/ from the free CraftPix packs.

Usage (from the repo root):   python tools/import_assets.py path/to/assets.zip
(or a folder that holds the five pack zips). Requires Pillow.

The original packs are NOT part of the repo (see CREDITS.md for the licence).
Run tools/generate_art.py first: icons and decoration start from its sheets,
and only the pictures the packs actually have are replaced.
"""
import io
import os
import sys
import zipfile

from PIL import Image

import generate_art as ga

OUT = os.path.join(ga.OUT, "pack")

TREES = "Trees_texture_shadow"
ROCKS = "Objects_separately"
BUSHES = "Assets_texture_shadow"
ICONS = "Separately"

# (folder, file name without .png)
TREE_ROWS = [
    ["Tree3", "Christmas_tree2", "Moss_tree3", "Tree2"],                        # temperate
    ["Snow_christmass_tree2", "Snow_tree2", "Snow_christmass_tree3", "Snow_tree3"],          # snow
    ["Palm_tree1_2", "Palm_tree2_2", "Palm_tree1_2", "Palm_tree2_3"],          # beach
    ["Moss_tree2", "Burned_tree2", "Moss_tree3", "Burned_tree3"],              # swamp
]
ROCK_ROW = ["Rock1_3", "Rock5_3", "Rock1_4", "Rock4_4", "Rock5_4", "Rock6_4"]  # large and small
ORE_ROW = ["Rock8_3", "Rock8_4", "Rock8_3", "Rock8_4", "Rock8_3", "Rock8_4"]
PEAK_ROW = ["Rock5_3", "Rock5_4", "Rock5_3", "Rock5_4", "Rock5_3", "Rock5_4"]
HERB_ROW = ["Bush_pink_flowers1", "Bush_pink_flowers2"]
# columns of landmarks.png (order matches RUIN_COLUMNS in landmarks.gd)
RUINS = "Assets_texture_shadow"
RUIN_ROW = ["White_ruins1", "Brown_ruins1", "Sand_ruins1", "Snow_ruins1", "Yellow_ruins1", "Brown-gray_ruins1"]
RUIN_CELL = 112
BUSH_ROW = ["Bush_simple1_2", "Bush_simple2_2"]
CACTUS_ROW = ["Cactus1_1", "Cactus1_2", "Cactus2_2", "Cactus2_1"]
# column in icons.png -> pack icon (everything else stays hand drawn)
ICON_MAP = {0: "Icon75_1", 10: "Icon58_1", 12: "Icon72_1", 13: "Icon97_1", 15: "Icon73_1", 22: "Icon99_1", 23: "Icon48_1", 26: "Icon53_1",
            27: "Icon71_1", 29: "Icon112_1", 30: "Icon100_1", 31: "Icon63_1", 32: "Icon49_1", 33: "Icon39_1",
            34: "Icon37_1", 39: "Icon8_1", 40: "Icon5_1", 41: "Icon41_1", 42: "Icon3_1"}
HUNGER_ICON = "Icon70_1"
# (column, row) in decor.png -> (folder, name); rows: sand, stone, desert, forest, grass, snow
DECOR_MAP = {
    (0, 1): (ROCKS, "Rock1_5"),  # only one stone: more would look like obstacles
    (3, 4): (BUSHES, "Fern1_3"), (5, 4): (BUSHES, "Bush_blue_flowers3"),
    (6, 4): (BUSHES, "Fern2_3"),
    (5, 3): (BUSHES, "Fern1_3"), (6, 3): (BUSHES, "Fern2_3"), (7, 3): (TREES, "Broken_tree6"),
    (1, 5): (BUSHES, "Snow_bush3"),
    (1, 6): (BUSHES, "Fern1_3"), (4, 6): (BUSHES, "Fern2_3"), (2, 7): (ROCKS, "Rock5_5"),
}


def read_packs(source):
    """{(folder, name): image} for every PNG in every pack. The bushes and ruins packs both
    use "Assets_texture_shadow"; their file names differ, so nothing collides."""
    found = {}

    def scan(archive):
        for path in archive.namelist():
            parts = path.split("/")
            if parts[0] == "__MACOSX" or parts[-1].startswith("._"):
                continue
            if path.lower().endswith(".zip"):
                scan(zipfile.ZipFile(io.BytesIO(archive.read(path))))
            elif path.lower().endswith(".png") and len(parts) > 1:
                image = Image.open(io.BytesIO(archive.read(path))).convert("RGBA")
                found[(parts[-2], parts[-1][:-4])] = image

    if os.path.isdir(source):
        for name in sorted(os.listdir(source)):
            if name.lower().endswith(".zip"):
                scan(zipfile.ZipFile(os.path.join(source, name)))
    else:
        scan(zipfile.ZipFile(source))
    return found


def trimmed(image):
    return image.crop(image.getbbox())


def stand(art, cell):
    """Centres the art in a square cell with its foot on the bottom edge."""
    art = trimmed(art)
    if art.width > cell or art.height > cell:
        raise ValueError("art %s is bigger than the %d px cell" % (art.size, cell))
    out = ga.new(cell, cell)
    out.alpha_composite(art, ((cell - art.width) // 2, cell - art.height))
    return out


def with_berries(bush):
    """The packs have no berry bush, so berries are drawn onto a plain one."""
    out = bush.copy()
    left, top, right, bottom = out.getbbox()
    w, h = right - left, bottom - top
    for fx, fy in ((0.25, 0.35), (0.6, 0.18), (0.72, 0.52), (0.42, 0.58), (0.18, 0.68), (0.5, 0.34)):
        x, y = left + int(fx * w), top + int(fy * h)
        ga.rect(out, x - 1, y, x + 2, y + 1, ga.OUTLINE)
        ga.rect(out, x, y - 1, x + 1, y + 2, ga.OUTLINE)
        ga.rect(out, x, y, x + 1, y + 1, ga.BERRY[0])
        ga.put(out, x, y, ga.BERRY[2])
    return out


def build_sheets(art):
    trees = ga.sheet(4, len(TREE_ROWS), 64)
    for row, names in enumerate(TREE_ROWS):
        for col, name in enumerate(names):
            ga.paste(trees, stand(art[(TREES, name)], 64), col, row, 64)
    trees.save(os.path.join(OUT, "trees.png"))

    rocks = ga.sheet(len(ROCK_ROW), 3, 32)
    for row, names in enumerate((ROCK_ROW, ORE_ROW, PEAK_ROW)):
        for col, name in enumerate(names):
            ga.paste(rocks, stand(art[(ROCKS, name)], 32), col, row, 32)
    rocks.save(os.path.join(OUT, "rocks.png"))

    # row 0: ripe bush x2, picked bush x2 (same shapes); row 1: cactus x4
    plants = ga.sheet(4, 3, 48)
    for col, name in enumerate(BUSH_ROW):
        picked = stand(art[(BUSHES, name)], 48)
        ga.paste(plants, with_berries(picked), col, 0, 48)
        ga.paste(plants, picked, col + 2, 0, 48)
    for col, name in enumerate(CACTUS_ROW):
        ga.paste(plants, stand(art[(BUSHES, name)], 48), col, 1, 48)
    for col, name in enumerate(HERB_ROW):
        ga.paste(plants, stand(art[(BUSHES, name)], 48), col, 2, 48)
    plants.save(os.path.join(OUT, "plants.png"))

    ruins = ga.sheet(len(RUIN_ROW), 1, RUIN_CELL)
    for col, name in enumerate(RUIN_ROW):
        ga.paste(ruins, stand(art[(RUINS, name)], RUIN_CELL), col, 0, RUIN_CELL)
    ruins.save(os.path.join(OUT, "landmarks.png"))


def build_icons(art):
    icons = Image.open(os.path.join(ga.OUT, "icons.png")).convert("RGBA")
    blank = ga.new(16, 16)
    for col, name in ICON_MAP.items():
        icons.paste(blank, (col * 16, 0))
        ga.paste(icons, art[(ICONS, name)], col, 0)
    # hunger: full, half and empty from one drumstick (columns 6, 7, 8)
    full = art[(ICONS, HUNGER_ICON)]
    for col, keep in ((6, 16), (7, 8), (8, 0)):
        icon = full.copy()
        for y in range(16):
            for x in range(keep, 16):
                r, g, b, a = icon.getpixel((x, y))
                if a and r + g + b > 120:  # leave the dark outline alone
                    icon.putpixel((x, y), ga.hexc("4a3a56" if r + g + b > 300 else "3a2c46", a))
        icons.paste(blank, (col * 16, 0))
        ga.paste(icons, icon, col, 0)
    # cooked fish: the raw one, browned
    icons.paste(blank, (28 * 16, 0))
    ga.paste(icons, ga.tinted(art[(ICONS, ICON_MAP[13])], (1.25, 0.72, 0.42)), 28, 0)
    icons.save(os.path.join(OUT, "icons.png"))


def build_decor(art):
    decor = Image.open(os.path.join(ga.OUT, "decor.png")).convert("RGBA")
    for (col, row), key in DECOR_MAP.items():
        decor.paste(ga.new(16, 16), (col * 16, row * 16))
        ga.paste(decor, stand(art[key], 16), col, row)
    decor.save(os.path.join(OUT, "decor.png"))


def build_title(art):
    def picture(rng, r):
        if r < 0.08:
            return trimmed(art[(ROCKS, rng.choice(ROCK_ROW))])
        if r < 0.22:
            bush = stand(art[(BUSHES, rng.choice(BUSH_ROW))], 48)
            return trimmed(with_berries(bush) if r < 0.14 else bush)
        return trimmed(art[(TREES, rng.choice(TREE_ROWS[0] + ["Tree2", "Christmas_tree2"]))])

    ga.build_title(picture, os.path.join(OUT, "title_bg.png"))


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    art = read_packs(sys.argv[1])
    os.makedirs(OUT, exist_ok=True)
    build_sheets(art)
    build_icons(art)
    build_decor(art)
    build_title(art)
    print("Pack art written to", os.path.abspath(OUT))


if __name__ == "__main__":
    main()
