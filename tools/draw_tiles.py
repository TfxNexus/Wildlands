"""Cave rock, ore veins and built walls for draw_gear.py. All original, drawn in code.

Both sheets use 24 px cells where the tile is the 16 px square at (4, 8).
"""
import random

from PIL import Image

from draw_gear import art, COLOURS


def rgb(text):
    return tuple(int(text[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


ROCK = [rgb(c) for c in ("251e31", "3b324b", "514664", "655879", "7d6f92")]  # crevice to shine
STONES = [(3, 2), (11, 1), (7, 6), (14, 7), (2, 10), (10, 11), (5, 14), (14, 14)]


def _nearest(x, y, seeds):
    """(distance, index) of the two closest stones; wraps every 16 px so tiles join."""
    found = []
    for i, (sx, sy) in enumerate(seeds):
        dx, dy = abs(x - sx), abs(y - sy)
        dx, dy = min(dx, 16 - dx), min(dy, 16 - dy)
        found.append(((dx * dx + dy * dy) ** 0.5, i))
    found.sort()
    return found[0], found[1]


def rock(variant):
    """A block of broken stone: lit boulders on top, a darker front face below."""
    rng = random.Random(70 + variant)
    seeds = [((x + rng.randrange(-1, 2)) % 16, (y + rng.randrange(-1, 2)) % 16) for x, y in STONES]
    owner = {}
    for y in range(16):
        for x in range(16):
            (d1, i), (d2, _) = _nearest(x, y, seeds)
            owner[x, y] = None if d2 - d1 < 0.9 else i
    img = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    for y in range(2, 18):
        for x in range(16):
            tx, ty = x, (y - 2) % 16
            stone = owner[tx, ty]
            if stone is None:
                colour = ROCK[1]
            else:
                lit = owner[(tx - 1) % 16, ty] != stone or owner[tx, (ty - 1) % 16] != stone
                dim = owner[(tx + 1) % 16, ty] != stone or owner[tx, (ty + 1) % 16] != stone
                colour = ROCK[3 if lit and not dim else 1 if dim and not lit else 2]
                if rng.random() < 0.06:
                    colour = ROCK[4 if lit else 3]
            img.putpixel((x + 4, y), colour)
    for y in range(18, 24):
        for x in range(16):
            joint = (x + variant * 3) % 7
            colour = ROCK[0] if y == 18 or joint == 0 else ROCK[2 if joint == 1 and y < 21 else 1]
            if y == 23:
                colour = ROCK[0]
            img.putpixel((x + 4, y), colour)
    return img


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

INK = rgb("2a170c")
WOOD = [rgb(c) for c in ("452410", "6b3c1c", "92572a", "b9783a", "dca45c")]  # deep to shine


def wall(mask):
    """A log wall. Mask bits: 1 north, 2 east, 4 south, 8 west neighbour is a wall or door.
    Same footprint as before: a capped beam on top, round upright logs on the face."""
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
        depth = next((d for d in range(1, 6) if not inside(x, y + d)), 6)
        if depth <= 5:  # the face: logs 4 px wide, rounded, with a rope band
            colour = (WOOD[0], WOOD[3], WOOD[2], WOOD[1])[x % 4]
            if depth == 5:
                colour = WOOD[4] if x % 4 else WOOD[2]  # lip of the cap
            elif depth == 2:
                colour = WOOD[1] if x % 4 else WOOD[0]  # shadow at the foot
            elif depth == 1:
                colour = WOOD[0]
        else:  # the top: a beam along the run, lit from the top left
            along_x = inside(x - 1, y) and inside(x + 1, y) and not (inside(x, y - 1) and inside(x, y + 6))
            across = (y if along_x else x)
            colour = WOOD[3]
            if not inside(x - 1, y) or not inside(x, y - 1):
                colour = WOOD[4]
            elif not inside(x + 1, y):
                colour = WOOD[2]
            elif across % 4 == 0:
                colour = WOOD[2]
            elif (x * 5 + y * 3) % 17 == 0:
                colour = WOOD[4]
            if (x if along_x else y) % 8 == 2 and inside(x - 1, y) and inside(x + 1, y):
                colour = WOOD[1]  # where two beams meet
        img.putpixel((x, y), colour)
    out = img.copy()
    for y in range(24):
        for x in range(24):
            if (x, y) not in cells and not inside(x, y) and any(
                    (x + a, y + b) in cells for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                out.putpixel((x, y), INK)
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
