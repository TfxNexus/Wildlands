"""Draws the ladder and the stairs you build on the edge of a hill: assets/art/climbs.png and
their icons. All original, in the browns of the door.

Usage (from the project folder):   python tools/draw_climbs.py      Requires Pillow.
Run it before build_icons.py.

48 px cells where the tile is the 16 px square at (16, 24). Rows: ladder, stairs, rope. Columns: down
to the south over one row of rock, to the east, to the west, to the north, to the south over
two rows of rock (the tile is the lower one).
assets/art/climbs_tall.png: 80 px cells for the sides of a tall cliff, east and west. The tile is
the 16 px square at (16, 16), mirrored for the west.
"""
import os

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "art", "climbs.png")
CELL = 48
TALL = 80


def rgb(text):
    return tuple(int(text[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


# the oak of walls.png and the door
INK, DEEP, DARK, FACE, WOOD, LIGHT, SHINE = (rgb(c) for c in ("2e1a18", "452c20", "5d3731", "82503f", "94614a", "c8966c", "deb588"))
ROPE, ROPE_DARK = rgb("d8c08a"), rgb("a08250")
SHADOW = (13, 10, 31, 84)


def dot(img, x, y, colour):
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), colour)


def box(img, x0, y0, x1, y1, colour):
    for x in range(x0, x1 + 1):
        for y in range(y0, y1 + 1):
            dot(img, x, y, colour)


def finish(img, dx, dy):
    """One dark line around the whole thing, never between its parts, and its shadow to the
    lower right."""
    out = img.copy()
    for x in range(img.width):
        for y in range(img.height):
            if not img.getpixel((x, y))[3] and any(0 <= n[0] < img.width and 0 <= n[1] < img.height and img.getpixel(n)[3]
                    for n in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1))):
                out.putpixel((x, y), INK)
    under = Image.new("RGBA", img.size)
    for x in range(img.width):
        for y in range(img.height):
            if out.getpixel((x, y))[3]:
                for i in range(1, max(dx, dy) + 1):
                    dot(under, x + min(i, dx), y + min(i, dy), SHADOW)
    under.alpha_composite(out)
    return under


# --- Ladder ------------------------------------------------------------------------------

def ladder_front(top, bottom):
    """Leans against the rock: a little narrower at the top, which sticks out over the edge."""
    img = Image.new("RGBA", (CELL, CELL))
    slim = lambda y: 1 if y < (top + bottom) / 2 else 0
    for y in range(top + 4, bottom - 2, 5):
        x0, x1 = 18 + slim(y), 29 - slim(y)
        box(img, x0, y, x1, y, SHINE)
        box(img, x0, y + 1, x1, y + 1, LIGHT)
        box(img, x0, y + 2, x1, y + 2, DARK)
    for y in range(top, bottom + 1):
        for x in (16 + slim(y), 29 - slim(y)):
            box(img, x, y, x + 2, y, WOOD)
            dot(img, x, y, LIGHT)
            dot(img, x + 2, y, DARK)
    for x in (17, 28):
        box(img, x, top, x + 2, top, SHINE)
        box(img, x, top + 7, x + 2, top + 7, ROPE)       # tied to the edge
        box(img, x, top + 8, x + 2, top + 8, ROPE_DARK)
    return img


def ladder_back():
    """On the far side you only see its two ends and the first rung over the edge."""
    img = Image.new("RGBA", (CELL, CELL))
    for y in (17, 21):
        box(img, 19, y, 28, y, LIGHT)
        box(img, 19, y + 1, 28, y + 1, DARK)
    for x in (17, 28):
        box(img, x, 13, x + 2, 25, WOOD)
        box(img, x, 13, x, 25, LIGHT)
        box(img, x + 2, 13, x + 2, 25, DARK)
        box(img, x, 13, x + 2, 13, SHINE)
        box(img, x, 23, x + 2, 23, ROPE)
        box(img, x, 24, x + 2, 24, ROPE_DARK)
    return img


def ladder_side(size, x0, x1, y0, fall, wide):
    """Leans from the edge at the left down to the right. `wide` px between its two rails."""
    img = Image.new("RGBA", (size, size))
    long = x1 - x0
    at = lambda x: y0 + round(fall * (x - x0) / long)
    count = max(4, round((fall ** 2 + long ** 2) ** 0.5 / 7))
    for i in range(count):                           # rungs lie across, seen from above
        x = x0 + round(long * (i + 0.6) / count)
        box(img, x, at(x) + 2, x + 1, at(x) + wide, LIGHT)
        box(img, x, at(x) + 2, x, at(x) + wide, SHINE)
        box(img, x + 2, at(x) + 3, x + 2, at(x) + wide, DARK)
    for down in (0, wide):
        for x in range(x0, x1 + 1):
            y, low = at(x) + down, at(min(x1, x + 1)) + down
            box(img, x, y, x, low + 2, WOOD)
            box(img, x, y, x, max(y, low - 1), SHINE if x == x0 else LIGHT)
            box(img, x, low + 2, x, low + 2, DARK)
        for x in (x0 + 3, x1 - 4):
            box(img, x, at(x) + down, x + 1, at(x) + down + 3, ROPE)
            dot(img, x + 1, at(x) + down + 3, ROPE_DARK)
    return img


# --- Rope --------------------------------------------------------------------------------

def stake(img, x, y):
    """A short post beside the edge that holds the rope."""
    box(img, x, y, x + 3, y + 6, WOOD)
    box(img, x, y, x, y + 6, LIGHT)
    box(img, x + 3, y, x + 3, y + 6, DARK)
    box(img, x, y, x + 3, y, SHINE)
    box(img, x, y + 3, x + 3, y + 3, ROPE)
    box(img, x, y + 4, x + 3, y + 4, ROPE_DARK)


def strand(img, points):
    """A rope through these places, with a knot for your feet now and then."""
    for i, (x, y) in enumerate(points):
        box(img, x, y, x + 1, y + 1, ROPE)
        if i % 3 == 2:
            dot(img, x + 1, y + 1, ROPE_DARK)
    for x, y in points[7::7]:
        box(img, x - 1, y, x + 2, y + 1, ROPE)
        box(img, x - 1, y + 2, x + 2, y + 2, ROPE_DARK)


def rope_front(top, bottom):
    img = Image.new("RGBA", (CELL, CELL))
    strand(img, [(23, y) for y in range(top + 5, bottom - 1)])
    for i in range(6):                               # the end lies on the ground
        dot(img, 21 + i, bottom, ROPE)
        dot(img, 22 + i, bottom + 1, ROPE_DARK)
    stake(img, 22, top)
    return img


def rope_back():
    img = Image.new("RGBA", (CELL, CELL))
    strand(img, [(23, y) for y in range(13, 24)])
    stake(img, 22, 21)
    return img


def rope_side(size, x0, x1, y0, fall):
    img = Image.new("RGBA", (size, size))
    long = x1 - x0
    points = []
    for i in range(41):                              # hangs steeper near the bottom
        t = i / 40
        spot = (x0 + round(long * t ** 0.8), y0 + round(fall * t ** 1.3))
        if spot not in points:
            points.append(spot)
    strand(img, points)
    stake(img, x0 - 3, y0 - 4)
    return img


# --- Stairs ------------------------------------------------------------------------------
# Only their wooden edges: hills.gdshader cuts the steps out of the rock of the hill.

def edge(img, x0, y0, x1, y1, dark):
    """The board along the front of a step: two shades, a nail near both ends."""
    box(img, x0, y0, x1, y1, LIGHT)
    if x1 - x0 > y1 - y0:
        box(img, x0, y1, x1, y1, dark)
        for x in (x0 + 2, x1 - 2):
            dot(img, x, y0, DARK)
    else:
        box(img, x1, y0, x1, y1, dark)
        for y in (y0 + 2, y1 - 2):
            dot(img, x0, y, DARK)


def stairs_front(top, count, every=8, at=3):
    img = Image.new("RGBA", (CELL, CELL))
    for i in range(count):
        edge(img, 16, top + i * every + at, 31, top + i * every + at + 1, WOOD)
    return img


def stairs_side(size, x0, y0, count, fall):
    img = Image.new("RGBA", (size, size))
    for i in range(count):
        x, y = x0 + i * 8, y0 + i * fall + fall // 2
        edge(img, x + 5, y, x + 6, y + 15, WOOD)
    return img


def flat_side(kind):
    """On an edge of one tile, or where there is no room for the long one."""
    if kind == "ladder":
        return ladder_side(CELL, 20, 40, 20, 11, 11)
    if kind == "rope":
        return rope_side(CELL, 24, 37, 28, 9)
    return stairs_side(CELL, 16, 24, 2, 0)


def tall_side(kind):
    """Down a cliff of two tiles. The ladder comes out one tile on, the stairs two."""
    if kind == "ladder":
        return ladder_side(TALL, 28, 49, 15, 32, 13)
    if kind == "rope":
        return rope_side(TALL, 27, 45, 22, 33)
    return stairs_side(TALL, 32, 16, 4, 8)


def icon(kind):
    """16 px; build_icons.py puts the dark line around it."""
    img = Image.new("RGBA", (16, 16))
    if kind == "ladder":
        for y in range(3, 14, 4):
            box(img, 5, y, 10, y, SHINE)
            box(img, 5, y + 1, 10, y + 1, WOOD)
        for x in (2, 11):
            box(img, x, 1, x + 2, 14, WOOD)
            box(img, x, 1, x, 14, LIGHT)
            box(img, x + 2, 1, x + 2, 14, DARK)
            box(img, x, 1, x + 2, 1, SHINE)
        return img
    stone = [rgb(c) for c in ("61535c", "a8979a", "dccfca")]
    for i in range(4):                               # each lower step is wider and nearer
        y, out = i * 4, i
        box(img, 4 - out, y, 11 + out, y, stone[2])
        box(img, 4 - out, y + 1, 11 + out, y + 1, LIGHT)
        box(img, 4 - out, y + 2, 11 + out, y + 2, WOOD)
        box(img, 4 - out, y + 3, 11 + out, y + 3, stone[0])
    return img


def main():
    sheet = Image.new("RGBA", (CELL * 5, CELL * 3))
    tall = Image.new("RGBA", (TALL * 2, TALL * 3))
    for row, kind in enumerate(("ladder", "stairs", "rope")):
        side, long = flat_side(kind), tall_side(kind)
        if kind == "ladder":
            south, north, over = ladder_front(18, 44), ladder_back(), ladder_front(2, 44)
        elif kind == "rope":
            south, north, over = rope_front(16, 42), rope_back(), rope_front(1, 42)
        else:
            south, north, over = stairs_front(24, 3), stairs_front(16, 4, 6, 1), stairs_front(8, 5)
        for column, img in enumerate((south, side, side.transpose(Image.FLIP_LEFT_RIGHT), north, over)):
            sheet.paste(finish(img, 2, 2) if kind != "stairs" else img, (column * CELL, row * CELL))
        tall.paste(finish(long, 3, 2) if kind != "stairs" else long, (0, row * TALL))
        other = long.transpose(Image.FLIP_LEFT_RIGHT)
        tall.paste(finish(other, 3, 2) if kind != "stairs" else other, (TALL, row * TALL))
        if kind != "rope":   # it has an icon already
            icon(kind).save(os.path.join(HERE, "icons", kind + ".png"))
    sheet.save(OUT)
    tall.save(os.path.join(os.path.dirname(OUT), "climbs_tall.png"))
    print("climbs.png", sheet.size, "climbs_tall.png", tall.size)


if __name__ == "__main__":
    main()
