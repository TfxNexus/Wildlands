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


INK, DARK, WOOD, LIGHT, SHINE = (rgb(c) for c in ("2e1a18", "5d3731", "94614a", "c8966c", "e6c394"))
ROPE = rgb("d8c08a")


def dot(img, x, y, colour):
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), colour)


def box(img, x0, y0, x1, y1, colour):
    for x in range(x0, x1 + 1):
        for y in range(y0, y1 + 1):
            dot(img, x, y, colour)


def shaded(img, dx, dy, strength=95):
    """The picture with its own shadow, thrown to the lower right."""
    out = Image.new("RGBA", img.size)
    for x in range(img.width):
        for y in range(img.height):
            if img.getpixel((x, y))[3]:
                dot(out, x + dx, y + dy, (18, 16, 40, strength))
    out.alpha_composite(img)
    return out


def post(img, x, top, bottom):
    """A round post, 4 px wide with its outline."""
    box(img, x, top, x + 3, bottom, INK)
    box(img, x + 1, top + 1, x + 1, bottom - 1, LIGHT)
    box(img, x + 2, top + 1, x + 2, bottom - 1, WOOD)
    dot(img, x + 1, top + 1, SHINE)
    dot(img, x + 2, top + 1, LIGHT)


def ladder(img, middle, top, bottom, spread):
    """Leans against the rock: its foot stands out by `spread` px on both sides."""
    long = bottom - top
    for y in range(top + 4, bottom - 2, 5):
        out = round(spread * (y - top) / long)
        box(img, middle - 5 - out, y, middle + 4 + out, y + 2, INK)
        box(img, middle - 4 - out, y, middle + 3 + out, y, SHINE)
        box(img, middle - 4 - out, y + 1, middle + 3 + out, y + 1, WOOD)
    for y in range(top, bottom + 1):
        out = round(spread * (y - top) / long)
        end = y in (top, bottom)
        for x in (middle - 7 - out, middle + 3 + out):
            box(img, x, y, x + 3, y, INK)
            if not end:
                dot(img, x + 1, y, SHINE if y == top + 1 else LIGHT)
                dot(img, x + 2, y, WOOD)
    for x in (middle - 6, middle + 4):          # tied to the edge
        box(img, x, top + 2, x + 1, top + 3, ROPE)


def flight(img, middle, top, bottom, narrow, wide, step=5):
    """Stairs that come towards you, a little wider at the foot."""
    long = bottom - top
    for y in range(top, bottom + 1):
        half = round((narrow + (wide - narrow) * (y - top) / long) / 2)
        part = (y - top) % step
        colour = SHINE if part == 0 else LIGHT if part < step - 2 else DARK if part == step - 2 else INK
        box(img, middle - half, y, middle + half - 1, y, INK)
        box(img, middle - half + 1, y, middle + half - 2, y, colour)
        if part in (1, 2) and (y // step) % 2:   # joints of the planks
            dot(img, middle - 2 + (y // step) % 4, y, WOOD)
    box(img, middle - half, bottom, middle + half - 1, bottom, INK)


def south(kind, rows):
    img = Image.new("RGBA", (CELL, CELL))
    top = 40 - 16 * rows
    if kind == "ladder":
        ladder(img, 24, top - 5, 43, 1)
        return shaded(img, 3, 1)
    flight(img, 24, top - 2, 42, 14, 18)
    post(img, 14, top - 7, top + 3)
    post(img, 30, top - 7, top + 3)
    post(img, 12, 33, 44)
    post(img, 32, 33, 44)
    return shaded(img, 2, 1)


def east(kind):
    """From the left to the right, seen from the side: its foot is lower on the screen."""
    img = Image.new("RGBA", (CELL, CELL))
    if kind == "ladder":
        x0, x1, y0, fall = 21, 44, 21, 10
        for x in range(x0 + 3, x1 - 1, 5):       # rungs
            y = y0 + round(fall * (x - x0) / (x1 - x0))
            box(img, x, y + 2, x + 2, y + 13, INK)
            box(img, x, y + 2, x, y + 12, SHINE)
            box(img, x + 1, y + 2, x + 1, y + 12, WOOD)
        for x in range(x0, x1 + 1):              # rails
            y = y0 + round(fall * (x - x0) / (x1 - x0))
            for at in (y, y + 11):
                box(img, x, at, x, at + 3, INK)
                if x not in (x0, x1):
                    dot(img, x, at + 1, SHINE if x == x0 + 1 else LIGHT)
                    dot(img, x, at + 2, WOOD)
        return shaded(img, 0, 3)
    steps, x0, wide, foot = 5, 19, 5, 43
    for i in range(steps):
        x, top = x0 + i * wide, 16 + i * 4
        box(img, x, top, x + wide, foot, INK)
        box(img, x + 1, top + 1, x + wide - 1, top + 10, LIGHT)  # what you step on
        box(img, x + wide - 1, top + 1, x + wide - 1, top + 10, SHINE)
        box(img, x + 1, top + 1, x + 1, min(foot - 1, top + 10), WOOD if i else LIGHT)
        if top + 12 < foot:
            box(img, x + 1, top + 12, x + wide - 1, foot - 1, DARK)  # the side towards you
            box(img, x + 1, top + 12, x + wide - 1, top + 12, WOOD)
    for y in range(32, foot, 5):                                 # boards along the side
        for x in range(x0, x0 + steps * wide):
            if img.getpixel((x, y)) == DARK:
                dot(img, x, y, INK)
    post(img, x0 - 1, 24, 35)
    return shaded(img, 2, 1)


def north(kind):
    """Over the far edge: you see its top, the rest goes down behind."""
    img = Image.new("RGBA", (CELL, CELL))
    if kind == "ladder":
        for i, y in enumerate((15, 19, 23)):
            box(img, 19, y, 28, y + 2, INK)
            box(img, 20, y, 27, y, (DARK, WOOD, SHINE)[i])
            box(img, 20, y + 1, 27, y + 1, (INK, DARK, WOOD)[i])
        post(img, 17, 13, 29)
        post(img, 27, 13, 29)
        for x in (18, 28):
            box(img, x, 13, x + 1, 17, DARK)
            box(img, x, 26, x + 1, 26, ROPE)
        return shaded(img, 2, 1)
    for i, half in enumerate((5, 6, 6, 7, 7)):    # from the lowest, farthest step to the top one
        y = 10 + i * 4
        box(img, 24 - half - 1, y - 1, 24 + half, y + 4, INK)
        box(img, 24 - half, y, 24 + half - 1, y + 2, (DARK, DARK, WOOD, LIGHT, SHINE)[i])
        box(img, 24 - half, y, 24 + half - 1, y, (INK, INK, DARK, WOOD, LIGHT)[i])
    post(img, 14, 20, 31)
    post(img, 30, 20, 31)
    post(img, 16, 8, 15)
    post(img, 28, 8, 15)
    return shaded(img, 2, 1)


def tall_east(kind):
    """The same down a cliff of two tiles: from the edge at the left to the ground, 32 px lower.
    What you walk on runs from (32, 16) to (48, 64), 16 px high at both ends."""
    img = Image.new("RGBA", (TALL, TALL))
    x0, x1, y0, y1 = 28, 50, 13, 45               # the upper rail
    if kind == "ladder":
        long = 24
        for i in range(1, 8):                     # rungs, from the far rail to the near one
            x, y = x0 + round((x1 - x0) * i / 8), y0 + round((y1 - y0) * i / 8)
            box(img, x, y, x + 2, y + 16, INK)
            box(img, x, y + 1, x, y + 15, SHINE)
            box(img, x + 1, y + 1, x + 1, y + 15, WOOD)
        for down in (0, 15):
            for i in range(long * 2 + 1):
                x, y = x0 + round((x1 - x0) * i / long / 2), y0 + down + round((y1 - y0) * i / long / 2)
                box(img, x - 1, y - 1, x + 2, y + 2, INK)
            for i in range(long * 2 + 1):
                x, y = x0 + round((x1 - x0) * i / long / 2), y0 + down + round((y1 - y0) * i / long / 2)
                box(img, x, y, x, y + 1, LIGHT)
                box(img, x + 1, y, x + 1, y + 1, WOOD)
        for down in (0, 15):
            box(img, x0, y0 + down + 2, x0 + 2, y0 + down + 3, ROPE)
        return shaded(img, 2, 3)
    steps, wide, fall, deep = 8, 3, 4, 17
    foot = y1 + deep + 3
    for i in range(steps):
        x, top = x0 - 1 + i * wide, y0 + 1 + i * fall
        box(img, x, top, x + wide, foot, INK)
        box(img, x + 1, top + 1, x + wide, top + deep, LIGHT if i % 2 else WOOD)   # what you step on
        box(img, x + wide, top + 1, x + wide, top + deep, SHINE)
        box(img, x, top + deep + 1, x + wide, foot - 1, DARK)                      # the side towards you
        box(img, x, top + deep + 1, x + wide, top + deep + 1, INK)
        box(img, x, top + deep + 2, x + wide, top + deep + 2, WOOD)
    for x in range(x0 + 4, x0 + steps * wide, 7):   # posts below
        for y in range(y0 + deep, foot):
            if img.getpixel((x, y)) == DARK:
                dot(img, x, y, LIGHT)
                dot(img, x + 1, y, INK)
    for i in range(steps * wide + 1):               # a rail on the near side
        x, y = x0 - 1 + i, y0 + deep - 6 + round(i * fall / wide)
        box(img, x, y - 1, x, y + 2, INK)
        dot(img, x, y, SHINE)
        dot(img, x, y + 1, WOOD)
    post(img, x0 - 2, y0 + deep - 9, y0 + deep + 4)
    post(img, x0 + steps * wide - 3, y1 + deep - 9, foot)
    return shaded(img, 2, 1)


def icon(kind):
    img = Image.new("RGBA", (16, 16))
    if kind == "ladder":
        for y in range(2, 15, 4):
            box(img, 4, y, 11, y + 2, INK)
            box(img, 4, y, 11, y, SHINE)
            box(img, 4, y + 1, 11, y + 1, WOOD)
        post(img, 2, 0, 15)
        post(img, 10, 0, 15)
        return img
    for i in range(4):                           # climbs to the right
        x, top = 1 + i * 4 - (i > 0), 11 - i * 3
        box(img, x - 1, top - 1, 15, 15 if i == 0 else top + 2, INK)
        box(img, x, top, 14, top, SHINE)
        box(img, x, top + 1, 14, 14, LIGHT if i % 2 else WOOD)
        box(img, x, top + 1, x, top + 2, DARK)
    box(img, 1, 14, 14, 14, DARK)
    return img


def main():
    sheet = Image.new("RGBA", (CELL * 5, CELL * 2))
    for row, kind in enumerate(("ladder", "stairs")):
        side = east(kind)
        for column, img in enumerate((south(kind, 1), side, side.transpose(Image.FLIP_LEFT_RIGHT), north(kind), south(kind, 2))):
            sheet.paste(img, (column * CELL, row * CELL))
        icon(kind).save(os.path.join(HERE, "icons", kind + ".png"))
    sheet.save(OUT)
    tall = Image.new("RGBA", (TALL * 2, TALL * 2))
    for row, kind in enumerate(("ladder", "stairs")):
        side = tall_east(kind)
        tall.paste(side, (0, row * TALL))
        tall.paste(side.transpose(Image.FLIP_LEFT_RIGHT), (TALL, row * TALL))
    tall.save(os.path.join(os.path.dirname(OUT), "climbs_tall.png"))
    print("climbs.png", sheet.size)


if __name__ == "__main__":
    main()
