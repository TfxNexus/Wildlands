"""Staircases inside a house (2.6), one row per material in the order of walls.png. All original.

Usage (from the project folder):   python tools/draw_steps.py      Requires Pillow.
Run it after draw_pieces.py and before build_icons.py.

assets/art/steps.png, cells of 24 x 34 px, the tile is the 16 px square at (4, 18):
  0  seen from the floor below: the steps rise away from you, as high as a wall
  1  the railing round the opening in the floor above
  2  the opening itself: the steps go down towards you
"""
import os

from PIL import Image

import draw_pieces as pieces
import draw_walls as walls
from draw_walls import INK

HIGH = walls.HIGH


def steps(c, riser=None):
    riser = riser or c
    out = pieces.Cell(high=HIGH)
    for i in range(5):                 # from the lowest one up
        y = 33 - i * 5
        out.box(5, y - 2, 18, y, riser[2])        # riser
        out.box(5, y, 18, y, c[0])                # and its shade at the foot
        out.box(5, y - 4, 18, y - 3, c[6])        # tread
        out.box(5, y - 4, 18, y - 4, c[5])
        out.box(5, y - 3, 18, y - 3, c[7])
        for x in range(7, 18, 4):                 # grain or joints
            out.dot(x + i % 2 * 2, y - 1, c[1])
    for x, light in ((4, 5), (18, 3)):            # the two sides that carry them
        out.box(x, 9, x + 1, 33, c[light])
        out.box(x, 9, x, 33, c[min(7, light + 1)])
        out.box(x, 7, x + 1, 8, c[7])
        out.box(x, 32, x + 1, 33, c[1])
    out.outline()
    return out.shadow(20, 22, 26, 33).img


def rail(c):
    out = pieces.Cell(high=HIGH)
    for x, light in ((4, 5), (18, 4)):            # along both sides
        out.box(x, 11, x + 1, 26, c[light])
        out.box(x, 11, x, 26, c[min(7, light + 2)])
        for y in (11, 24):                        # posts with a knob
            out.box(x, y, x + 1, y + 9, c[light - 1])
            out.box(x, y, x, y + 9, c[light + 1])
            out.box(x, y - 1, x + 1, y, c[7])
    out.box(6, 25, 17, 26, c[5])                  # across the front
    out.box(6, 25, 17, 25, c[7])
    out.box(6, 30, 17, 30, c[3])
    for x in range(8, 17, 3):
        out.box(x, 27, x, 32, c[4])
    return out.outline().img


def hole(c):
    out = pieces.Cell(high=HIGH)
    out.box(4, 18, 19, 33, INK)
    for i, tones in enumerate(((6, 7), (5, 6), (3, 4), (2, 3), (1, 1))):
        y = 18 + i * 3
        out.box(6, y, 17, y + 1, c[tones[0]])
        out.box(6, y, 17, y, c[tones[1]])
    out.box(4, 18, 4, 33, c[3]); out.box(19, 18, 19, 33, c[2])
    return out.img


def main():
    sheet = Image.new("RGBA", (72, len(pieces.SETS) * HIGH))
    for row, name in enumerate(pieces.SETS):
        c = pieces.use(name)
        light = pieces.sets.PLASTER[2:] + pieces.sets.PLASTER[-2:] if name == "timber" else c
        for column, draw in enumerate((steps, rail, hole)):
            sheet.paste(steps(c, light) if column == 0 else draw(c), (column * 24, row * HIGH))
        icon = Image.new("RGBA", (16, 16), (0, 0, 0, 0))   # from the side, which reads best small
        for i in range(4):
            x0, y0 = 1 + i * 3, 11 - i * 3
            for x in range(x0, 15):
                for y in range(y0, 15):
                    tone = 7 if y == y0 else 5 if y == y0 + 1 else 3 if (x + y) % 5 else 2
                    if y > y0 + 2 and x > x0 + 3:
                        continue
                    icon.putpixel((x, y), (light if y > y0 + 1 else c)[tone])
                icon.putpixel((x, 14), c[1])
            for y in range(y0, 15):
                icon.putpixel((x0, y), c[2] if y > y0 else c[7])
        solid = [(x, y) for x in range(16) for y in range(16) if icon.getpixel((x, y))[3] > 200]
        for x, y in solid:
            for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                if 0 <= x + a < 16 and 0 <= y + b < 16 and (x + a, y + b) not in solid:
                    icon.putpixel((x + a, y + b), INK)
        icon.save(os.path.join(pieces.ICONS, ("" if name == "oak" else name + "_") + "staircase.png"))
    sheet.save(os.path.join(pieces.ART, "steps.png"))
    print("%d staircases" % len(pieces.SETS))


if __name__ == "__main__":
    main()
