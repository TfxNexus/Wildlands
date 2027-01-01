"""Checks art against docs/ART_GUIDE.md. It only warns: the owner decides.

  python tools/check_art.py                     every sheet the game uses
  python tools/check_art.py new.png             one picture, also from outside the project
  python tools/check_art.py new.png --cell 32   a sheet of 32 px cells

What it looks for: colours that are not on the shared palette (tools/palette.gpl), black
outlines, stray single pixels, enlarged pixels, blur, a size that is not whole cells, and
things that stand on the ground without a shadow. It can't see whether art looks good."""
import argparse
import functools
import json
import math
import os

from PIL import Image

ART = "assets/art/"
PALETTE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "palette.gpl")
CLOSE = 7.0       # colours nearer than this (CIELAB distance) count as the same
BLACK = 20        # an outline pixel with no channel above this is black
MAX_OFF = 5.0     # % of pixels off the palette before it is a warning
MAX_BLACK = 5.0   # % of outline pixels
MAX_STRAY = 5.0   # % of pixels with no similar pixel around them
MAX_BLUR = 5.0    # % of see-through pixels that are not a dark shadow

# sheet: (cell, has an outline, cell height if it is not square)
SHEETS = {
    "character/tools": (64, True),
    "camp": (48, True), "raft": (32, True), "stumps": (32, True), "digging": (16, False),
    "hazards": (16, False), "ground": (16, False), "water": (16, False),
    "pack/trees": (64, True), "pack/rocks": (32, True), "pack/stones": (32, True), "pack/plants": (48, True),
    "pack/landmarks": (112, True), "pack/structures": (96, True), "pack/walls": (24, False),
    "pack/furniture": (24, True), "pack/cave": (24, True), "pack/cave_rock": (24, False), "pack/veins": (24, True), "pack/props": (16, True),
    "pack/decor": (16, False), "pack/floor": (16, False), "pack/icon_grid": (16, True), "pack/stations": (48, True),
    "creatures/slime": (32, True), "creatures/spitter": (32, True), "creatures/rabbit": (48, True), "creatures/boar": (56, True),
    "creatures/wolf": (64, True), "creatures/goat": (72, True), "creatures/scorpion": (48, True), "creatures/snake": (48, True),
    "creatures/crab": (40, True), "creatures/bat": (40, True), "creatures/spider": (40, True), "creatures/slime_king": (96, True),
    "creatures/yeti": (120, True), "creatures/dune_worm": (120, True), "creatures/bog_toad": (104, True), "creatures/stone_giant": (136, True),
    "creatures/tide_crab": (112, True), "creatures/spider_queen": (112, True),
    "creatures/great_boar": (104, True), "creatures/shark": (80, False), "creatures/turtle": (48, False),
    "creatures/jellyfish": (64, False), "creatures/shoal": (40, False),
    "creatures/stone_beetle": (48, True), "creatures/rock_golem": (56, True), "creatures/root_rat": (48, True), "creatures/centipede": (56, True),
    "creatures/ice_hound": (64, True), "creatures/ice_golem": (56, True), "creatures/frost_moth": (48, True), "creatures/sand_lizard": (64, True),
    "creatures/scarab": (40, True), "creatures/sand_worm": (56, True), "creatures/toad": (48, True), "creatures/capling": (48, True),
    "creatures/bog_slug": (40, True), "creatures/blue_crab": (40, True), "creatures/cave_snail": (48, True), "creatures/salt_jelly": (48, True),
    "creatures/glow_beetle": (40, True), "creatures/sporeling": (48, True), "creatures/stalker": (64, True), "creatures/crystal_crab": (48, True),
    "creatures/shard_bat": (40, True), "creatures/crystal_slug": (48, True), "creatures/salamander": (64, True), "creatures/lantern_jelly": (48, True),
    "creatures/abyss_crab": (64, True), "creatures/stone_guard": (64, True), "creatures/wisp": (48, True), "creatures/grave_hound": (64, True),
}
GLASS = ["water", "creatures/shark", "creatures/turtle", "creatures/jellyfish", "creatures/shoal"]  # see-through on purpose
OWN_SHADOW = ["trees", "rocks", "stones", "plants", "walls", "stumps", "cave_rock", *(name.split("/")[1] for name in SHEETS if name.startswith("creatures/"))]  # drawn in the picture, or not needed


@functools.lru_cache(maxsize=None)
def lab(colour):
    """RGB to CIELAB, where distance is close to how different two colours look."""
    r, g, b = (v / 3294.6 if v <= 10 else ((v / 255 + 0.055) / 1.055) ** 2.4 for v in colour)
    x, y, z = (t ** (1 / 3) if t > 0.008856 else 7.787 * t + 16 / 116 for t in (
        (0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.9505, 0.2126 * r + 0.7152 * g + 0.0722 * b,
        (0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.089))
    return 116 * y - 16, 500 * (x - y), 200 * (y - z)


@functools.lru_cache(maxsize=None)
def palette():
    with open(PALETTE) as f:
        rows = [line.split() for line in f if line[:3].strip().isdigit()]
    return [lab(tuple(int(v) for v in row[:3])) for row in rows]


@functools.lru_cache(maxsize=None)
def on_palette(colour):
    return any(math.dist(lab(colour), other) < CLOSE for other in palette())


def check(image, cell=0, outlined=True, tall=0):
    """A list of warnings for one sheet. cell 0: the whole picture is one drawing."""
    image = image.convert("RGBA")
    width, height = image.size
    found = []
    wide, tall = cell or width, tall or cell or height
    if width % wide or height % tall:
        found.append("size %dx%d is not whole cells of %dx%d" % (width, height, wide, tall))
    px = image.load()
    solid = edge = black = off = stray = soft = 0
    for y in range(height):
        for x in range(width):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            if a < 200:
                soft += max(r, g, b) > 70
                continue
            solid += 1
            off += not on_palette((r, g, b))
            near = [px[i, j] if 0 <= i < width and 0 <= j < height
                    and i // wide == x // wide and j // tall == y // tall else (0, 0, 0, 0)
                    for i in (x - 1, x, x + 1) for j in (y - 1, y, y + 1) if (i, j) != (x, y)]
            if any(p[3] < 200 for p in near):
                edge += 1
                black += max(r, g, b) <= BLACK
            stray += not any(p[3] >= 200 and math.dist(lab(p[:3]), lab((r, g, b))) < 2 * CLOSE for p in near)
    if solid == 0:
        return found + ["nothing drawn"]
    for count, total, most, text in [(off, solid, MAX_OFF, "of its pixels are off the palette"),
            (black if outlined else 0, max(edge, 1), MAX_BLACK, "of its outline is black"),
            (stray, solid, MAX_STRAY, "of its pixels stand alone"),
            (soft, solid + soft, MAX_BLUR, "is see-through (blur?)")]:
        if 100.0 * count / total > most:
            found.append("%d%% %s" % (round(100.0 * count / total), text))
    if width % 2 == 0 and height % 2 == 0 and all(
            px[x, y] == px[x + 1, y] == px[x, y + 1] == px[x + 1, y + 1]
            for x in range(0, width, 2) for y in range(0, height, 2)):
        found.append("enlarged: every pixel is drawn double")
    return found


def without_shadow():
    """Standing tiles that have no shadow, in the picture or from the game."""
    with open("data/tiles.json", encoding="utf-8") as f:
        tiles = json.load(f)
    if isinstance(tiles, dict):
        tiles = tiles["tiles"]
    return [t["name"] for t in tiles if "object" in t and not t["object"].get("flat")
            and "shadow" not in t["object"] and t["object"].get("sheet") not in OWN_SHADOW]


def main():
    args = argparse.ArgumentParser(description="Checks art against docs/ART_GUIDE.md")
    args.add_argument("pictures", nargs="*")
    args.add_argument("--cell", type=int, default=0)
    given = args.parse_args()
    if given.pictures:
        jobs = [(path, Image.open(path), given.cell, True, 0) for path in given.pictures]
    else:
        jobs = [(name, Image.open(ART + name + ".png"), *(rule + (0,))[:3]) for name, rule in SHEETS.items()]
    clean = 0
    for name, *job in jobs:
        found = [w for w in check(*job) if name not in GLASS or "see-through" not in w]
        clean += not found
        print("%-18s %s" % (name, "ok" if not found else "; ".join(found)))
    print("%d of %d fine" % (clean, len(jobs)))
    if not given.pictures:
        print("No shadow: " + (", ".join(without_shadow()) or "none"))


if __name__ == "__main__":
    main()
