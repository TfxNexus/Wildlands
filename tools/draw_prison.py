"""Draws the bars of the old prison in the buried city (original art): a piece of bars and an open door.

    python tools/draw_prison.py

Writes assets/art/prison.png: 16 x 32 px cells, the tile at the bottom. Bars run from edge to edge, so
pieces side by side are one row."""
from PIL import Image

OUT = "assets/art/prison.png"
INK, DARK, MID, LIGHT, SHINE, RUST = [tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) + (255,) for c in ("1a1a26", "343848", "5c6478", "8a92a4", "c4ccd4", "8a5038")]


def bar(img, x, top, bottom, rust=()):
    """Round: a dark edge, a lit side, a shaded side."""
    for y in range(top, bottom + 1):
        for i, colour in enumerate((INK, LIGHT, MID, INK)):
            img.putpixel((x + i, y), RUST if colour == MID and y in rust else colour)
    img.putpixel((x + 1, top + 1), SHINE)


def rail(img, x0, x1, y):
    for x in range(x0, x1 + 1):
        for i, colour in enumerate((INK, SHINE, LIGHT, DARK, INK)):
            img.putpixel((x, y + i), colour)


def bars():
    img = Image.new("RGBA", (16, 32))
    for x, rust in ((1, (11, 12, 21)), (5, (17,)), (9, (14, 22, 23)), (13, ())):   # thin, so you see through
        for y in range(3, 31):
            img.putpixel((x, y), RUST if y in rust else LIGHT)
            img.putpixel((x + 1, y), DARK)
        img.putpixel((x, 30), INK)
    rail(img, 0, 15, 4)
    rail(img, 0, 15, 25)
    for x in (2, 6, 10, 14):            # points on top
        for dy, half in ((0, 0), (1, 0), (2, 1), (3, 1)):
            for dx in range(-half, half + 1):
                img.putpixel((min(15, x + dx), dy), SHINE if dx <= 0 and dy else INK if dy == 0 else MID)
    return img


def door():
    """Open: two posts, a lintel, and the door swung back against the left one."""
    img = Image.new("RGBA", (16, 32))
    for x in (0, 12):
        bar(img, x, 1, 31, (14, 15) if x else (21,))
    rail(img, 0, 15, 2)
    for x, top in ((4, 9), (6, 10)):    # the door seen from its edge
        for y in range(top, 31):
            img.putpixel((x, y), LIGHT if y % 9 else SHINE)
            img.putpixel((x + 1, y), DARK)
    for y in (10, 19, 29):
        for x in range(4, 8):
            img.putpixel((x, y), INK)
    for dx, dy, colour in ((8, 18, INK), (8, 19, RUST), (8, 20, RUST), (8, 21, INK)):   # the lock
        img.putpixel((dx, dy), colour)
    return img


if __name__ == "__main__":
    sheet = Image.new("RGBA", (32, 32))
    sheet.paste(bars(), (0, 0))
    sheet.paste(door(), (16, 0))
    sheet.save(OUT)
    print("prison")
