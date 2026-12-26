"""Cave floor, cave rock, ore veins and built walls for draw_gear.py. All original, drawn in code.

The cave and wall sheets use 24 px cells where the tile is the 16 px square at (4, 8).
The cave floor is row 9 of ground.png ("terrain": 9 in data/tiles.json).
"""
import math
import os
import random

from PIL import Image

from draw_gear import ART, COLOURS, art


def rgb(text):
    return tuple(int(text[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


def _delta(a, b):
    """Shortest step from b to a on a 16 px loop, so pictures join up."""
    return (a - b + 8) % 16 - 8


def _stones(seeds):
    """For every pixel of a 16 x 16 loop: (stone number or None in a crack, dx, dy from its centre)."""
    out = {}
    for y in range(16):
        for x in range(16):
            found = sorted((math.hypot(_delta(x, sx), _delta(y, sy)), i) for i, (sx, sy) in enumerate(seeds))
            i = found[0][1]
            crack = found[1][0] - found[0][0] < 0.85
            out[x, y] = (None if crack else i, _delta(x, seeds[i][0]), _delta(y, seeds[i][1]))
    return out


# --- Cave rock ------------------------------------------------------------------

# crevice to glint
ROCK = [rgb(c) for c in ("16111f", "2a2238", "3d3350", "524667", "6a5c80", "857598", "a796b6")]
# the first stones touch the tile border and stay put, so the three variants join
EDGE_STONES = [(1, 1), (8, 0), (0, 8), (15, 13), (7, 15)]
INNER_STONES = [(6, 5), (12, 4), (5, 11), (11, 10), (13, 8)]


def rock(variant):
    """A block of broken stone: rounded boulders lit from the top left, over a rough front face."""
    rng = random.Random(70 + variant)
    seeds = EDGE_STONES + [(x + rng.randrange(-1, 2), y + rng.randrange(-1, 2)) for x, y in INNER_STONES]
    stones = _stones(seeds)
    img = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    for y in range(2, 18):
        for x in range(16):
            tx, ty = x, (y - 2) % 16
            stone, dx, dy = stones[tx, ty]
            if stone is None:
                level = 1
                if stones[tx, (ty - 1) % 16][0] is None and stones[(tx - 1) % 16, ty][0] is None:
                    level = 0
            else:
                level = 3 + (stone % 3 == 0) - (stone % 4 == 1)
                slope = dx + dy  # negative towards the light
                level += 1 if slope < -1.5 else -1 if slope > 1.5 else 0
                if stones[tx, (ty - 1) % 16][0] != stone or stones[(tx - 1) % 16, ty][0] != stone:
                    level += 1  # bright lip
                elif stones[tx, (ty + 1) % 16][0] != stone:
                    level -= 1
                grain = rng.random()
                level += 1 if grain < 0.07 else -1 if grain > 0.9 else 0
            img.putpixel((x + 4, y), ROCK[max(0, min(6, level))])
    # front face: upright slabs with ragged tops
    x = 0
    slab = 0
    while x < 16:
        width = min(16 - x, (5, 4, 4, 3)[(slab + variant) % 4])
        drop = (slab + variant) % 2
        for i in range(width):
            for y in range(18, 24):
                level = 2 if i == 1 else 1
                if i == 0 or y == 23:
                    level = 0
                elif y == 18 + drop:
                    level = 4 if i < width - 1 else 3
                elif y < 18 + drop:
                    level = 0
                elif rng.random() < 0.14:
                    level += rng.choice((-1, 1))
                img.putpixel((x + i + 4, y), ROCK[level])
        x += width
        slab += 1
    return img


# --- Cave floor -------------------------------------------------------------------

# seam, dirt, stone shade, stone, stone light, pebble shine
FLOOR = [rgb(c) for c in ("4b4453", "58505f", "645b6b", "6e6575", "7b7282", "938a98")]
SLABS = [(2, 2), (10, 1), (6, 8), (14, 7), (1, 12), (11, 13)]


def floor(variant):
    """Flat worn slabs with grit between them. Quiet, so ores and walls stand out."""
    rng = random.Random(90 + variant)
    seeds = [(x, y) if i < 2 else (x + rng.randrange(-1, 2), y + rng.randrange(-1, 2)) for i, (x, y) in enumerate(SLABS)]
    stones = _stones(seeds)
    img = Image.new("RGBA", (16, 16))
    for (x, y), (stone, _, _) in stones.items():
        if stone is None:
            level = 1 if rng.random() < 0.6 else 0
        else:
            level = 3 - (stone % 3 == 1)
            if stones[x, (y - 1) % 16][0] is None:
                level += 1
            elif stones[x, (y + 1) % 16][0] is None:
                level -= 1
            grain = rng.random()
            level += 1 if grain < 0.06 else -1 if grain > 0.91 else 0
        img.putpixel((x, y), FLOOR[max(0, min(4, level))])
    for _ in range(2):  # loose pebbles with a shadow
        x, y = rng.randrange(1, 13), rng.randrange(1, 13)
        for dx, dy, level in ((0, 0, 5), (1, 0, 4), (0, 1, 3), (1, 1, 2), (1, 2, 0), (2, 1, 0)):
            img.putpixel((x + dx, y + dy), FLOOR[level])
    crack_x, crack_y = rng.randrange(3, 10), rng.randrange(3, 11)
    for i in range(4):
        img.putpixel((crack_x + i, crack_y + (i // 2) * (1 if variant % 2 else -1)), FLOOR[0])
    return img


def add_floor_row():
    """Puts the cave floor under the eight terrains generate_art.py makes."""
    path = os.path.join(ART, "ground.png")
    old = Image.open(path).convert("RGBA")
    sheet = Image.new("RGBA", (old.width, 9 * 16), (0, 0, 0, 0))
    sheet.paste(old.crop((0, 0, old.width, 8 * 16)), (0, 0))
    plain = [floor(v) for v in range(8)]
    # columns 1-15: corner masks (1 NW, 2 NE, 4 SW, 8 SE), 16-23: plain variants
    for mask in range(1, 16):
        for y in range(16):
            for x in range(16):
                if mask & (1 << ((x >= 8) + 2 * (y >= 8))):
                    sheet.putpixel((mask * 16 + x, 128 + y), plain[0].getpixel((x, y)))
    for v, picture in enumerate(plain):
        sheet.paste(picture, ((16 + v) * 16, 128))
    sheet.save(path)


# --- Ores -----------------------------------------------------------------------

# outline, shade, face, shine
ORES = {
    3: ("3c160a", "9a4420", "d8702e", "ffc08a"),   # copper
    4: ("050408", "232638", "46506e", "c4d4f4"),   # coal
    5: ("2c2430", "9a8478", "d0bcae", "fff6ee"),   # iron
    6: ("4a2e04", "b87c10", "f4c028", "fff6b0"),   # gold
}
# pointed crystals growing out of the rock
BIG = [
    "...O....",
    "..OLO...",
    "..OLDO..",
    "..OLDOO.",
    ".OOLDOLO",
    "OLOMDOMO",
    "OMMMDMDO",
    ".ODDDDO.",
    "..OOOO..",
]
SMALL = [
    "..O..",
    ".OLO.",
    ".OLDO",
    "OLMDO",
    "OMDDO",
    ".OOO.",
]


def ore(column):
    img = rock(column % 3)
    COLOURS.update(zip("ODML", ORES[column]))
    for rows, x, y in ((BIG, 5, 3), (SMALL, 14, 4), (SMALL, 5, 13), (BIG, 11, 10)):
        img.alpha_composite(art(rows), (x, y))
    return img


# --- Built walls ------------------------------------------------------------------

INK = rgb("241208")
# deep to shine
WOOD = [rgb(c) for c in ("38190a", "542a10", "73401c", "935628", "b27238", "cf9350", "ebbb74")]
IRON = (rgb("2e3040"), rgb("c4c8d8"))
# a sawn log end with its rings, capping every corner, end and joint
CAP = [
    ".kkkk.",
    "keeeek",
    "kennek",
    "kenwnk",
    "kennnk",
    ".kkkk.",
]


def wall(mask):
    """A log wall. Mask bits: 1 north, 2 east, 4 south, 8 west neighbour is a wall or door.
    Same footprint as before: planks on top, round upright logs on the face."""
    x0, x1, y0, y1 = 9, 14, 7, 16
    arms = [(x0, x1, 3, y1) if mask & 1 else None, (x0, 19, y0, y1) if mask & 2 else None,
            (x0, x1, y0, 23) if mask & 4 else None, (4, x1, y0, y1) if mask & 8 else None]
    cells = {(x, y) for x in range(x0, x1 + 1) for y in range(y0, y1 + 1)}
    for arm in arms:
        if arm:
            cells |= {(x, y) for x in range(arm[0], arm[1] + 1) for y in range(arm[2], arm[3] + 1)}

    def inside(x, y):  # joins with the next tile count as wall
        return ((x, y) in cells or (x < 4 and bool(mask & 8)) or (x > 19 and bool(mask & 2))
                or (y < 3 and bool(mask & 1)) or (y > 23 and bool(mask & 4)))

    img = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    for x, y in cells:
        depth = next((d for d in range(1, 7) if not inside(x, y + d)), 7)
        if depth <= 6:  # the face: round logs 4 px wide with bark streaks
            part = x % 4
            level = (0, 5, 3, 2)[part]
            if part and (x * 3 + y // 2) % 5 == 0:
                level -= 1  # streak
            if part == 2 and (x // 4 + y) % 7 == 0:
                level = 1  # knot
            if depth == 6:
                level = 6 if part else 4  # lip of the top
            elif depth == 5:
                level = max(0, level - 2)  # shade under the lip
            elif depth == 1:
                level = 0
        else:  # the top: planks running along the wall
            up_down = not (inside(x - 1, y) and inside(x + 1, y)) or (inside(x, y - 1) and inside(x, y + 7))
            across, along = (x, y) if up_down else (y, x)
            level = 4 if across % 3 else 3
            if across % 3 == 1 and (along + across * 3) % 7 < 3:
                level = 5  # grain
            if across % 3 == 2 and (along + across * 5) % 9 < 2:
                level = 2
            if (along + (across // 3) * 5) % 11 == 0:
                level = 2  # plank end
            if not inside(x - 1, y) or not inside(x, y - 1):
                level = 6
            elif not inside(x + 1, y):
                level = 2
        img.putpixel((x, y), WOOD[max(0, level)])
    out = img.copy()
    for y in range(24):
        for x in range(24):
            if (x, y) not in cells and not inside(x, y) and any(
                    (x + a, y + b) in cells for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                out.putpixel((x, y), INK)
    if mask not in (5, 10):  # straight runs stay plain
        COLOURS.update({"k": "241208", "e": "ebbb74", "n": "b27238", "w": "73401c"})
        out.alpha_composite(art(CAP), (9, 4))
    elif mask == 10:  # an iron nail in the middle of a straight run
        out.putpixel((11, 8), IRON[1])
        out.putpixel((12, 9), IRON[0])
    return out


def cave_cells():
    """{(column, row): picture} for pack/cave.png"""
    out = {(c, 0): rock(c) for c in range(3)}
    out.update({(c, 0): ore(c) for c in ORES})
    return out


def wall_cells():
    return {(mask, 0): wall(mask) for mask in range(16)}


def wall_icon():
    return wall(10).crop((4, 4, 20, 20))
