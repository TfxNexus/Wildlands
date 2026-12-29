"""Draws the ladder and the stairs you build on the edge of a hill: assets/art/climbs.png and
their icons. All original, in the browns of the door.

Usage (from the project folder):   python tools/draw_climbs.py      Requires Pillow.
Run it before build_icons.py.

48 px cells where the tile is the 16 px square at (16, 24). Rows: ladder, stairs. Columns: down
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


def post(img, x, top, bottom):
    """A square post, 4 px wide: its sawn top, a lit and a dark side."""
    box(img, x, top, x + 3, top + 1, SHINE)
    box(img, x, top + 1, x + 3, top + 1, LIGHT)
    box(img, x, top + 2, x + 1, bottom, WOOD)
    box(img, x, top + 2, x, bottom, LIGHT)
    box(img, x + 2, top + 2, x + 3, bottom, DARK)


def tread(img, x0, y0, x1, y1, nail=True):
    """The top of a step seen from above: a board with a lit front edge."""
    box(img, x0, y0, x1, y1, LIGHT)
    box(img, x0, y1, x1, y1, SHINE)
    if nail and x1 - x0 > 8:
        dot(img, x0 + 1, y0 + 1, WOOD)
        dot(img, x1 - 1, y0 + 1, WOOD)


def planks(img, x0, y0, x1, y1, seed=0):
    """Wood that faces you: lying boards of 4 px, like the walls."""
    for y in range(y0, y1 + 1):
        row = (y - seed) // 4
        for x in range(x0, x1 + 1):
            part = (y - seed) % 4
            colour = DARK if part == 3 else WOOD if part == 0 else FACE
            if part != 3 and (x + row * 11) % 29 == 0:
                colour = DARK
            dot(img, x, y, colour)


# --- Ladder ------------------------------------------------------------------------------

def ladder_front(top, bottom):
    img = Image.new("RGBA", (CELL, CELL))
    for y in range(top + 3, bottom - 1, 6):
        box(img, 18, y, 29, y + 2, LIGHT)
        box(img, 18, y, 29, y, SHINE)
        box(img, 18, y + 2, 29, y + 2, DARK)
    for x in (16, 29):
        box(img, x, top, x + 2, bottom, WOOD)
        box(img, x, top, x, bottom, LIGHT)
        box(img, x + 2, top, x + 2, bottom, DARK)
        box(img, x, top, x + 2, top, SHINE)
        for y in (top + 4, bottom - 6):              # tied with rope
            box(img, x, y, x + 2, y, ROPE)
            box(img, x, y + 1, x + 2, y + 1, ROPE_DARK)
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


# --- Stairs ------------------------------------------------------------------------------

def stairs_front(rows):
    """Comes towards you: light treads, dark boards between them, a beam on both sides."""
    img = Image.new("RGBA", (CELL, CELL))
    count, deep = (3, 8) if rows == 1 else (5, 8)
    top = 43 - count * deep
    for i in range(count):
        y = top + i * deep
        tread(img, 16, y, 31, y + 4)
        box(img, 16, y + 5, 31, y + 7, WOOD)
        box(img, 16, y + 5, 31, y + 5, DARK)         # in the shade of the board above
        for x in (21, 26):
            box(img, x, y + 5, x, y + 7, DARK)
    for x in (14, 32):                               # the beams the steps rest on
        box(img, x, top - 1, x + 1, 42, WOOD)
        box(img, x, top - 1, x, 42, LIGHT if x == 14 else WOOD)
        box(img, x + 1, top - 1, x + 1, 42, DARK)
    for x in (12, 32):
        post(img, x, top - 6, top + 3)
        post(img, x, 33, 43)
    return img


def stairs_side(size, x0, y0, steps, wide, fall, deep):
    """From the edge at the left down to the right. You see the treads from above and the
    planked side; `deep` is how far a tread reaches from front to back."""
    img = Image.new("RGBA", (size, size))
    foot = y0 + steps * fall + deep - 1              # where it stands
    for i in range(steps):
        x, y = x0 + i * wide, y0 + i * fall
        planks(img, x, y + deep, x + wide - 1, foot, foot + 1)
    for i in range(steps):
        x, y = x0 + i * wide, y0 + i * fall
        box(img, x, y, x + wide - 1, y + deep - 1, LIGHT)
        box(img, x + wide - 1, y, x + wide - 1, y + deep - 1, SHINE)      # its front edge
        if i:
            box(img, x, y, x, y + deep - 1, DARK)                         # shade of the step above
            box(img, x + 1, y, x + 1, y + deep - 1, WOOD)
        for j in range(4, deep - 1, 5):                                   # the grain of its board
            box(img, x + 3, y + j, x + wide - 3, y + j, WOOD)
        box(img, x, y + deep, x + wide - 1, y + deep + 1, WOOD)           # the thick end of its board
        box(img, x, y + deep, x + wide - 1, y + deep, SHINE)
        box(img, x, y + deep + 2, x + wide - 1, y + deep + 2, DEEP)       # and its shade on the side
    last = x0 + steps * wide - 1
    for x in (x0, last - 1):                                              # corner posts, flush with the side
        top = (y0 if x == x0 else y0 + (steps - 1) * fall) + deep + 3
        box(img, x, top, x, foot, LIGHT)
        box(img, x + 1, top, x + 1, foot, DARK)
    return img


def stairs_back():
    """Down the far side: the nearest tread is the highest, the others sink away behind it."""
    img = Image.new("RGBA", (CELL, CELL))
    for i, colour in enumerate((FACE, WOOD, LIGHT)):
        y, out = 19 + i * 5, 2 - i
        box(img, 14 + out, y, 33 - out, y + 4, colour)
        box(img, 14 + out, y, 33 - out, y, (WOOD, LIGHT, SHINE)[i])
        box(img, 14 + out, y + 4, 33 - out, y + 4, DARK)
        for x in (15 + out, 32 - out):
            dot(img, x, y + 2, DARK)
    return img


def flat_side(kind):
    """On an edge of one tile, or where there is no room for the long one."""
    if kind == "ladder":
        return ladder_side(CELL, 20, 40, 20, 11, 11)
    return stairs_side(CELL, 18, 18, 3, 8, 4, 12)


def tall_side(kind):
    """Down a cliff of two tiles. The ladder comes out one tile on, the stairs two."""
    if kind == "ladder":
        return ladder_side(TALL, 28, 49, 15, 32, 13)
    return stairs_side(TALL, 32, 17, 4, 8, 8, 15)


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
    for i in range(4):                               # climbs to the right
        x, top = 1 + i * 4 - (i > 1) - (i > 2), 10 - i * 3
        box(img, x, top, 14, top + 1, LIGHT)
        box(img, x, top, 14, top, SHINE)
        box(img, x, top + 2, 14, 14, WOOD)
        box(img, x, top + 2, x, 14, DARK)
    return img


def main():
    sheet = Image.new("RGBA", (CELL * 5, CELL * 2))
    tall = Image.new("RGBA", (TALL * 2, TALL * 2))
    for row, kind in enumerate(("ladder", "stairs")):
        side, long = flat_side(kind), tall_side(kind)
        if kind == "ladder":
            south, north, over = ladder_front(22, 43), ladder_front(20, 35), ladder_front(4, 43)
        else:
            south, north, over = stairs_front(1), stairs_back(), stairs_front(2)
        for column, img in enumerate((south, side, side.transpose(Image.FLIP_LEFT_RIGHT), north, over)):
            sheet.paste(finish(img, 2, 2), (column * CELL, row * CELL))
        tall.paste(finish(long, 3, 2), (0, row * TALL))
        tall.paste(finish(long.transpose(Image.FLIP_LEFT_RIGHT), 3, 2), (TALL, row * TALL))
        icon(kind).save(os.path.join(HERE, "icons", kind + ".png"))
    sheet.save(OUT)
    tall.save(os.path.join(os.path.dirname(OUT), "climbs_tall.png"))
    print("climbs.png", sheet.size, "climbs_tall.png", tall.size)


if __name__ == "__main__":
    main()
