"""Draws the rope bridge (bridges.gd): assets/art/bridges.png and its icon. All original, in the
wood and rope of the ladder.

Usage (from the project folder):   python tools/draw_bridges.py      Requires Pillow.
Run it before build_icons.py.

48 px cells, the tile is the 16 px square in the middle. Columns: the left or upper end, two
middles, the right or lower end, both ends in one. Rows: east-west, the rope in front of whoever
walks there, north-south, shadows (east-west, north-south).
"""
import os

from PIL import Image

from draw_climbs import CELL, DARK, DEEP, FACE, HERE, INK, LIGHT, ROPE, ROPE_DARK, SHADOW, SHINE, WOOD, box, dot

OUT = os.path.join(HERE, "..", "assets", "art", "bridges.png")
A, B = 16, 31          # the tile
END = 9                # px that an end reaches over the ground
RAIL = 9               # px from the deck up to the hand rope
PLANKS = [(LIGHT, WOOD), (WOOD, FACE), (LIGHT, FACE), (WOOD, FACE)]   # face and shade


def new():
    return Image.new("RGBA", (CELL, CELL))


def plank_east(img, x, kind):
    """Three px wide, across the way you walk; you see its end on the near side."""
    face, shade = PLANKS[kind % 4]
    top, low = 17 + (kind * 5 % 7 == 0), 29 + (kind * 3 % 5 == 0)
    box(img, x, top, x + 2, low, face)
    box(img, x + 2, top, x + 2, low, shade)
    box(img, x, top, x + 2, top, SHINE)
    box(img, x, low + 1, x + 2, low + 1, DARK)
    box(img, x, low + 2, x + 2, low + 2, INK)
    box(img, x + 3, top + 1, x + 3, low, DEEP)
    for y in (20, 27):   # lashed to the two ropes below
        dot(img, x + 1, y, ROPE_DARK)
        dot(img, x + 3, y, ROPE)


def plank_south(img, y, kind):
    face, shade = PLANKS[kind % 4]
    left, right = 17 + (kind * 5 % 7 == 0), 30 - (kind * 3 % 5 == 0)
    box(img, left, y, right, y + 2, face)
    box(img, left, y, right, y, SHINE if kind % 2 else LIGHT)
    box(img, left, y + 2, right, y + 2, shade)
    box(img, left, y + 3, right, y + 3, DEEP)
    for x in (20, 27):
        dot(img, x, y + 1, ROPE_DARK)
        dot(img, x, y + 3, ROPE)


def post(img, x, y0, y1):
    box(img, x - 1, y0 - 1, x + 3, y1 + 1, INK)
    box(img, x, y0, x + 2, y1, WOOD)
    box(img, x, y0, x, y1, LIGHT)
    box(img, x + 2, y0, x + 2, y1, DARK)
    box(img, x, y0, x + 2, y0, SHINE)
    box(img, x, y0 + 2, x + 2, y0 + 2, ROPE)
    box(img, x, y0 + 3, x + 2, y0 + 3, ROPE_DARK)


def rail_east(img, x0, x1, foot, first, last):
    """The hand rope and what it hangs the deck on."""
    y = foot - RAIL
    for x in range(x0, x1 + 1):
        dot(img, x, y, ROPE)
        dot(img, x, y + 1, ROPE_DARK if x % 3 else INK)
    for x in (A + 3, A + 11):
        for down in range(y + 2, foot + 1):
            dot(img, x, down, ROPE if down % 3 else ROPE_DARK)
    if first:
        post(img, x0 - 1, y - 2, foot + 1)
    if last:
        post(img, x1 - 1, y - 2, foot + 1)


def rail_south(img, y0, y1, x, first, last):
    """Seen from above it runs straight down the screen, over the edge of the deck."""
    for y in range(y0, y1 + 1):
        box(img, x, y, x + 1, y, ROPE)
        dot(img, x + 1, y, ROPE_DARK)
        if y % 4 == 0:
            dot(img, x, y, ROPE_DARK)
        dot(img, x - 1, y, INK)
        dot(img, x + 2, y, INK)
    if first:
        post(img, x - 1, y0 - 4, y0 + 5)
    if last:
        post(img, x - 1, y1 - 7, y1 + 2)


def east(first, last, step):
    deck, front = new(), new()
    x0, x1 = A - (END if first else 0), B + (END if last else 0)
    rail_east(deck, x0, x1, 18, first, last)
    start = A - (8 if first else 0)
    for i, x in enumerate(range(start, B + (8 if last else 0), 4)):
        plank_east(deck, x, i + step + (2 if first else 0))
    rail_east(front, x0, x1, 30, first, last)
    return deck, front


def south(first, last, step):
    img = new()
    y0, y1 = A - (END if first else 0), B + (END if last else 0)
    start = A - (8 if first else 0)
    for i, y in enumerate(range(start, B + (8 if last else 0), 4)):
        plank_south(img, y, i + step + (2 if first else 0))
    if last:
        box(img, 17, B + 9, 30, B + 9, INK)
    for x in (15, 31):
        rail_south(img, y0, y1, x, first, last)
    return img


def icon():
    """Two posts, the planks between them and the hand rope."""
    img = Image.new("RGBA", (16, 16))
    for x in range(3, 13):
        dip = round(2 * (1 - ((x - 7.5) / 5.5) ** 2))
        box(img, x, 8 + dip, x, 11 + dip, (LIGHT, LIGHT, DEEP)[x % 3])
        dot(img, x, 12 + dip, DARK)
        dot(img, x, 3 + dip, ROPE)
        if x in (5, 10):
            box(img, x, 4 + dip, x, 7 + dip, ROPE_DARK)
    for x in (1, 12):
        box(img, x, 1, x + 2, 13, WOOD)
        box(img, x, 1, x, 13, LIGHT)
        box(img, x + 2, 1, x + 2, 13, DARK)
        box(img, x, 1, x + 2, 1, SHINE)
        box(img, x, 3, x + 2, 3, ROPE)
    return img


def main():
    sheet = Image.new("RGBA", (CELL * 5, CELL * 4))
    for column, (first, last, step) in enumerate(((True, False, 0), (False, False, 1), (False, False, 3), (False, True, 0), (True, True, 0))):
        deck, front = east(first, last, step)
        for row, img in enumerate((deck, front, south(first, last, step))):
            sheet.paste(img, (column * CELL, row * CELL))
    for column, area in enumerate(((A, 18, B, 29), (18, A, 29, B))):
        img = new()
        box(img, *area, SHADOW[:3] + (60,))
        sheet.paste(img, (column * CELL, 3 * CELL))
    sheet.save(OUT)
    icon().save(os.path.join(HERE, "icons", "bridge.png"))
    print("bridges.png", sheet.size)


if __name__ == "__main__":
    main()
