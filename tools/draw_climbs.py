"""Draws the ladder and the stairs you build on the edge of a hill: assets/art/climbs.png and
their icons. All original, in the browns of the door.

Usage (from the project folder):   python tools/draw_climbs.py      Requires Pillow.
Run it before build_icons.py.

24 px cells where the tile is the 16 px square at (4, 8). Rows: ladder, stairs. Columns: down
to the south (over a rock face), to the east, to the west, to the north.
"""
import os

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "art", "climbs.png")
CELL = 24


def rgb(text):
    return tuple(int(text[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


INK, DARK, WOOD, LIGHT, SHINE = (rgb(c) for c in ("2e1a18", "5d3731", "94614a", "c8966c", "deb588"))
SHADE = (18, 20, 44, 90)


def box(img, x0, y0, x1, y1, colour):
    for x in range(x0, x1 + 1):
        for y in range(y0, y1 + 1):
            if 0 <= x < CELL and 0 <= y < CELL:
                img.putpixel((x, y), colour)


def ladder(top, bottom):
    """Upright, from row `top` to row `bottom`."""
    img = Image.new("RGBA", (CELL, CELL))
    box(img, 9, top + 2, 17, bottom, SHADE)
    for y in range(top + 2, bottom - 1, 4):       # rungs
        box(img, 7, y, 16, y + 2, INK)
        box(img, 8, y, 15, y, SHINE)
        box(img, 8, y + 1, 15, y + 1, WOOD)
    for x in (6, 15):                             # rails
        box(img, x, top, x + 3, bottom, INK)
        box(img, x + 1, top + 1, x + 1, bottom - 1, LIGHT)
        box(img, x + 2, top + 1, x + 2, bottom - 1, WOOD)
        img.putpixel((x + 1, top + 1), SHINE)
    return img


def stairs(top, bottom, away=False):
    img = Image.new("RGBA", (CELL, CELL))
    box(img, 4, top, 19, bottom, INK)
    for i, y in enumerate(range(top + 1, bottom)):
        part = i % 4
        colour = ((DARK, SHINE, WOOD, WOOD) if away else (SHINE, LIGHT, LIGHT, DARK))[part]
        box(img, 7, y, 16, y, colour)
        for x in (5, 17):                         # the beams along it
            box(img, x, y, x, y, LIGHT)
            box(img, x + 1, y, x + 1, y, DARK)
    return img


def sideways(img, low, high):
    """The picture lying on its side: its foot points east, its middle on the tile's."""
    turned = img.rotate(90, expand=True)
    out = Image.new("RGBA", (CELL, CELL))
    out.paste(turned.crop((low, 0, high + 1, CELL)), (CELL - 1 - (high - low), 4))
    return out


def main():
    sheet = Image.new("RGBA", (CELL * 4, CELL * 2))
    for row, (south, side, north) in enumerate((
            (ladder(5, 23), ladder(8, 22), ladder(3, 17)),
            (stairs(5, 23), stairs(3, 23), stairs(4, 23, True)))):
        east = sideways(side, *((8, 22) if row == 0 else (3, 23)))
        for column, img in enumerate((south, east, east.transpose(Image.FLIP_LEFT_RIGHT), north)):
            sheet.paste(img, (column * CELL, row * CELL))
        south.crop((4, 7, 20, 23)).save(os.path.join(HERE, "icons", ("ladder", "stairs")[row] + ".png"))
    sheet.save(OUT)
    print("climbs.png", sheet.size)


if __name__ == "__main__":
    main()
