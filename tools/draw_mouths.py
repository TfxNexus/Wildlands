"""Draws the mouths of tunnels that are dug into a hill (interior.gd). All original.

Usage (from the project folder):   python tools/draw_mouths.py      Requires Pillow.
Run draw_cliffs.py first: the stones take the colours of the rock from cliff_colours.png.

mouths.png: cells of 32 x 32 px, one row for each kind of land. The tile of the mouth is the
middle 16 px of the lower half. Columns: towards you alone, and the left end, middle and right
end of a wide one; to the east; to the west; to the north.
"""
import os
import random

from PIL import Image

ART = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "art")
CELL = 32
DARK = [(16, 12, 22, 255), (24, 19, 32, 255), (36, 29, 44, 255), (50, 42, 56, 255)]   # from deep inside to the doorstep
LINE = (22, 15, 24, 255)


def south(tones, left, right, seed):
    """An arch in the tall face. `left`, `right`: does it end on that side?"""
    rng = random.Random(seed)
    img = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    first, last = 8, 23

    def top(x):
        inset = min(x - first if left else 9, last - x if right else 9)
        return 7 + {0: 6, 1: 4, 2: 2, 3: 1, 4: 1}.get(inset, 0)

    for x in range(first, last + 1):
        for y in range(top(x), CELL):
            deep = 0 if y < 21 else 1 if y < 25 else 2 if y < 29 else 3
            if y in (20, 24, 28) and (x + y // 4) % 2:   # one tone runs into the next
                deep += 1
            img.putpixel((x, y), DARK[deep])
    # the thickness of the rock: the wall on the right catches the light, the other is in shade
    for y in range(12, CELL):
        if right:
            for i, tone in enumerate((3, 2, 1)):
                x = last - i
                if y >= top(x) + 1 + i * 2:
                    img.putpixel((x, y), tones[max(0, tone - (1 if (y // 5) % 2 else 0))])
        if left and y >= top(first) + 1:
            img.putpixel((first, y), tones[0])
    # stones round the edge, lit from above
    ring = []
    if left:
        ring += [(first - 1, y) for y in range(CELL - 1, 13, -1)]
    ring += [(x, top(x) - 1) for x in range(first, last + 1)]
    if right:
        ring += [(last + 1, y) for y in range(14, CELL)]
    for i, (x, y) in enumerate(ring):
        side = x < first or x > last
        joint = (i + seed) % 5 == 0
        for out in range(3):
            px, py = (x + (out if x > last else -out), y) if side else (x, y - out)
            if not 0 <= px < CELL or not 0 <= py < CELL:
                continue
            tone = 1 if joint else (4 if side and x < first else 3 if side else 5 - out)
            if out == 2:
                tone = 0
            elif out == 1 and side:
                tone = max(1, tone - 1)
            img.putpixel((px, py), tones[tone])
    # loose stones on the doorstep
    for _ in range(3):
        x = rng.randrange(first + 1, last - 3)
        y = rng.randrange(28, 31)
        img.putpixel((x, y), tones[4])
        img.putpixel((x + 1, y), tones[3])
        img.putpixel((x, y + 1), tones[1])
        img.putpixel((x + 1, y + 1), LINE)
    return img


def east(tones, seed):
    """Half an arch in the narrow band of rock on a side: you look along the hill, not into it."""
    img = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))

    def hole(x, y):
        return x <= 24 and 14 <= y <= 30 and ((24.5 - x) / 9.5) ** 2.4 + (abs(y - 23) / 9.0) ** 2.4 <= 1

    def near(x, y, reach):
        return any(hole(x + i, y + j) for i in range(-reach, reach + 1) for j in range(-reach, reach + 1) if abs(i) + abs(j) <= reach)

    for y in range(CELL):
        for x in range(25):
            joint = (x + y + seed) % 6 == 0
            if hole(x, y):
                deep = 0 if x < 18 else 1 if x < 21 else 2 if x < 23 else 3
                img.putpixel((x, y), DARK[deep])
            elif near(x, y, 1):
                img.putpixel((x, y), tones[1 if joint else 3 if y < 23 else 2])
            elif near(x, y, 2):   # lit on top, in shade below
                img.putpixel((x, y), tones[1 if joint else 5 if y < 19 else 3 if y < 26 else 1])
            elif near(x, y, 3) and y < 26:
                img.putpixel((x, y), tones[0 if y < 16 else 1])
    return img


def north(tones, seed):
    """Behind the hill: only the top of the hole shows, in the thin edge."""
    img = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    for x in range(9, 23):
        low = 21 if 11 <= x <= 20 else 20 if x in (10, 21) else 18
        for y in range(14, low + 1):
            img.putpixel((x, y), DARK[3 if y < 16 else 2 if y < 18 else 1 if y < 20 else 0])
        joint = (x + seed) % 5 == 0
        img.putpixel((x, low + 1), tones[1 if joint else 5])
        img.putpixel((x, low + 2), tones[1 if joint else 4])
        img.putpixel((x, low + 3), tones[0])
    return img


def main():
    colours = Image.open(os.path.join(ART, "cliff_colours.png")).convert("RGBA")
    sheet = Image.new("RGBA", (7 * CELL, colours.height * CELL), (0, 0, 0, 0))
    for row in range(colours.height):
        tones = [colours.getpixel((i, row)) for i in range(6)]
        cells = [south(tones, True, True, 1 + row), south(tones, True, False, 2 + row), south(tones, False, False, 3 + row),
                 south(tones, False, True, 4 + row), east(tones, row)]
        cells.append(cells[4].transpose(Image.FLIP_LEFT_RIGHT))
        cells.append(north(tones, row))
        for column, cell in enumerate(cells):
            sheet.paste(cell, (column * CELL, row * CELL))
    sheet.save(os.path.join(ART, "mouths.png"))
    print("mouths.png", sheet.size)


if __name__ == "__main__":
    main()
