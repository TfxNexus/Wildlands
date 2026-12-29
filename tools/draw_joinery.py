"""Furniture in every wood (2.6): one matching set per wood, all original.

Usage (from the project folder):   python tools/draw_joinery.py      Requires Pillow.
Run it after draw_steps.py and before build_icons.py.

assets/art/joinery.png, cells of 24 x 34 px, the tile is the 16 px square at (4, 18). One row per
wood in the order of walls.png. Columns:
  0-15   table, by which sides go on (1 north, 2 east, 4 south, 8 west)
  16-31  counter, the same
  32-47  bench, the same
  48-51  chair, facing south, west, north, east
  52-55 bookshelf   56-59 cupboard, the same four ways
  60 stool   61 barrel   62 planter   63-66 lamp, four steps of the flame
"""
import math
import os

from PIL import Image

import draw_pieces as pieces
from draw_walls import INK, rgb

HIGH = 34
COLUMNS = 67
N, E, S, W = 1, 2, 4, 8
BOOKS = [[rgb(c) for c in tones] for tones in (("6e2430", "a83c44", "d86a62"), ("24476e", "3a70a4", "74a8d0"),
         ("2e5a3a", "4c8a50", "86ba70"), ("7a5a1e", "b8902e", "e8c860"), ("4a3260", "74509a", "a884c4"))]
LEAF = [rgb(c) for c in ("1c3a28", "2a5a34", "3f7f3e", "64a648", "9acb5e")]
SOIL = [rgb(c) for c in ("2c1c18", "452c22")]
FLAME = [rgb(c) for c in ("c2521a", "f09028", "ffd040", "fff4b8")]
GLASS = rgb("ffe08a")


def pick(c, tone):
    return c[max(0, min(7, int(round(tone))))]


def finish(out, mask=0, shadow=True):
    """The dark outline, but not where the piece goes on into the next tile, and the shadow."""
    img = out.img
    solid = [[img.getpixel((x, y))[3] > 200 for y in range(HIGH)] for x in range(24)]
    has = lambda x, y: 0 <= x < 24 and 0 <= y < HIGH and solid[x][y]
    for x in range(24):
        for y in range(HIGH):
            if has(x, y) or not any(has(x + a, y + b) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                continue
            if (mask & W and x < 4) or (mask & E and x > 19) or (mask & N and y < 14 and has(x, y + 1)):
                continue
            img.putpixel((x, y), INK)
    if shadow:
        done = [[img.getpixel((x, y))[3] > 200 for y in range(HIGH)] for x in range(24)]
        for x in range(24):
            for y in range(24, HIGH):
                if not done[x][y] and any(0 <= x - i < 24 and done[x - i][max(0, y - i // 2)] for i in (1, 2)):
                    if not (mask & W and x < 4):
                        img.putpixel((x, y), pieces.SOFT)
    return img


def top(out, c, x0, y0, x1, y1, mask, seed=0):
    """A flat top of boards that run east-west, lit from the upper left."""
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            row = (y - y0) // 4
            tone = 5.4 if (y - y0) % 4 != 3 else 3.6
            if (y - y0) % 4 == 1 + row % 2 and (x + row * 7 + seed) % 13 < 5:     # grain, along the board
                tone -= 0.9
            out.dot(x, y, pick(c, tone))
    if not mask & N:
        out.box(x0, y0, x1, y0, c[7])
    if not mask & W:
        out.box(x0, y0, x0, y1, c[7])
    if not mask & E:
        out.box(x1, y0 + 1, x1, y1, c[4])


def leg(out, x, y0, y1, c, wide=2):
    out.box(x, y0, x + wide - 1, y1, c[3])
    out.box(x, y0, x, y1, c[5])
    out.box(x, y1, x + wide - 1, y1, c[1])


def spans(mask, inset=0):
    return 4 if mask & W else 4 + inset, 19 if mask & E else 19 - inset


def table(c, mask):
    out = pieces.Cell(high=HIGH)
    x0, x1 = spans(mask)
    end = 29 if mask & S else 25
    if not mask & S:
        out.box(x0 + 1, 28, x1 - 1, 29, c[0])                       # the dark below it
        for x, there in ((x0 + (0 if mask & W else 1), not mask & W), (x1 - 2, not mask & E)):
            if there:
                leg(out, x, 28, 32, c)
        if mask & (E | W):                                          # you see the floor under a long one
            for x in range(x0, x1 + 1):
                if out.img.getpixel((x, 29))[:3] == c[0][:3]:
                    out.img.putpixel((x, 29), (0, 0, 0, 0))
    top(out, c, x0, 14, x1, end, mask)
    if not mask & S:
        out.box(x0, 26, x1, 27, c[3])
        out.box(x0, 26, x1, 26, c[4])
        out.box(x0, 27, x1, 27, c[2])
    return finish(out, mask)


def counter(c, mask):
    out = pieces.Cell(high=HIGH)
    x0, x1 = spans(mask)
    end = 27 if mask & S else 20
    top(out, c, x0, 12, x1, end if not mask & S else 29, mask, 4)
    for x in range(x0 + 2, x1 - 1, 5):                              # worn by the knife
        out.dot(x, 15, c[3]); out.dot(x + 1, 16, c[3])
    if not mask & S:
        out.box(x0, 21, x1, 21, c[7]); out.box(x0, 22, x1, 22, c[2])
        out.box(x0, 23, x1, 32, c[3])
        for a, b in ((x0 + 1, 11), (12, x1 - 1)):                   # two doors
            out.box(a, 24, b, 31, c[4])
            out.box(a, 24, b, 24, c[6]); out.box(a, 24, a, 31, c[6])
            out.box(a, 31, b, 31, c[2]); out.box(b, 24, b, 31, c[2])
            out.box(a + 2, 26, b - 2, 29, c[3])
        out.box(10, 26, 10, 28, pieces.BRASS[1]); out.box(13, 26, 13, 28, pieces.BRASS[1])
        out.dot(10, 26, pieces.BRASS[2]); out.dot(13, 26, pieces.BRASS[2])
        out.box(x0, 32, x1, 32, c[1])
    return finish(out, mask)


def bench(c, mask):
    out = pieces.Cell(high=HIGH)
    upright = mask & (N | S) and not mask & (E | W)
    if upright:
        x0, x1 = 7, 16
        end = 29 if mask & S else 27
        start = 14 if mask & N else 17
        if not mask & S:
            leg(out, x0, 29, 32, c); leg(out, x1 - 1, 29, 32, c)
        out.box(x0, start, x1, end, c[5])
        for x in range(x0, x1 + 1):                                 # its boards run up the screen
            if (x - x0) % 4 == 3:
                out.box(x, start, x, end, c[3])
        out.box(x0, start, x0, end, c[7]); out.box(x1, start, x1, end, c[4])
        if not mask & N:
            out.box(x0, start, x1, start, c[7])
        if not mask & S:
            out.box(x0, 28, x1, 29, c[3]); out.box(x0, 29, x1, 29, c[2])
        return finish(out, mask)
    x0, x1 = spans(mask)
    if not mask & W:
        leg(out, x0 + 1, 28, 32, c)
    if not mask & E:
        leg(out, x1 - 2, 28, 32, c)
    if mask & (E | W) == E | W:
        leg(out, 11, 28, 32, c)
    top(out, c, x0, 19, x1, 26 if not mask & S else 29, mask, 2)
    if not mask & S:
        out.box(x0, 27, x1, 28, c[3]); out.box(x0, 28, x1, 28, c[2])
    return finish(out, mask)


def cushion(out, x0, y0, x1, y1):
    red = BOOKS[0]
    out.box(x0, y0, x1, y1, red[1])
    out.box(x0, y0, x1, y0, red[2]); out.box(x0, y1, x1, y1, red[0])
    out.dot(x0 + 1, y0 + 1, red[2])


def chair(c, way):
    out = pieces.Cell(high=HIGH)
    if way == 0:                                                    # towards you
        leg(out, 6, 26, 32, c); leg(out, 16, 26, 32, c)
        out.box(6, 8, 17, 21, c[2])
        for x in (8, 11, 14):                                       # three slats
            out.box(x, 11, x + 1, 20, c[5]); out.box(x, 11, x, 20, c[6])
        out.box(6, 8, 7, 21, c[4]); out.box(6, 8, 6, 21, c[6]); out.box(16, 8, 17, 21, c[4])
        out.box(6, 8, 17, 10, c[5]); out.box(6, 8, 17, 8, c[7]); out.box(6, 10, 17, 10, c[3])
        out.box(5, 20, 18, 26, c[5]); out.box(5, 20, 5, 26, c[7]); out.box(18, 20, 18, 26, c[4])
        cushion(out, 7, 20, 16, 24)
        out.box(5, 26, 18, 27, c[3]); out.box(5, 27, 18, 27, c[2])
    elif way == 2:                                                  # away from you: its back
        leg(out, 6, 26, 32, c); leg(out, 16, 26, 32, c)
        out.box(5, 17, 18, 24, c[4])
        out.box(6, 11, 17, 27, c[2])
        for x in (8, 11, 14):
            out.box(x, 14, x + 1, 25, c[4]); out.box(x, 14, x, 25, c[5])
        out.box(6, 11, 7, 28, c[4]); out.box(6, 11, 6, 28, c[6]); out.box(16, 11, 17, 28, c[4])
        out.box(6, 11, 17, 13, c[5]); out.box(6, 11, 17, 11, c[7]); out.box(6, 13, 17, 13, c[3])
        out.box(6, 26, 17, 27, c[4]); out.box(6, 27, 17, 27, c[2])
    else:                                                           # to the right, or mirrored
        leg(out, 6, 27, 32, c); leg(out, 16, 27, 32, c)
        out.box(6, 20, 18, 26, c[5]); out.box(18, 20, 18, 26, c[4])
        cushion(out, 9, 20, 17, 24)
        out.box(6, 26, 18, 27, c[3]); out.box(6, 27, 18, 27, c[2])
        out.box(5, 8, 8, 25, c[4]); out.box(5, 8, 5, 25, c[6]); out.box(8, 9, 8, 25, c[2])
        out.box(5, 8, 8, 9, c[7])
        out.box(6, 13, 7, 13, c[2]); out.box(6, 18, 7, 18, c[2])
        if way == 1:
            out.img = out.img.transpose(Image.FLIP_LEFT_RIGHT)
    return finish(out)


def ellipse(out, cx, cy, rx, ry, paint):
    for x in range(24):
        for y in range(HIGH):
            a, b = (x - cx) / rx, (y - cy) / ry
            if a * a + b * b <= 1:
                out.dot(x, y, paint(a, b))


def stool(c):
    out = pieces.Cell(high=HIGH)
    for x, y in ((6, 31), (16, 31), (11, 32)):
        leg(out, x, 25, y, c)
    ellipse(out, 11.5, 24.4, 6.6, 3.6, lambda a, b: pick(c, 3 - a))
    ellipse(out, 11.5, 22.6, 6.6, 3.6, lambda a, b: pick(c, 6.6 if a * a + b * b > 0.72 and a + b < 0 else 5.6 - 0.8 * (int(math.hypot(a * 3.4, b * 3.4)) % 2) - 0.6 * a))
    return finish(out)


def frame(out, c, y0):
    """A tall piece against the wall: its top and its front."""
    out.box(4, y0, 19, y0 + 3, c[5]); out.box(4, y0, 19, y0, c[7]); out.box(4, y0 + 1, 4, y0 + 3, c[7])
    out.box(4, y0 + 4, 19, 32, c[3])
    out.box(4, y0 + 4, 19, y0 + 4, c[6]); out.box(4, y0 + 5, 19, y0 + 5, c[2])
    out.box(4, y0 + 6, 4, 32, c[6]); out.box(5, y0 + 6, 5, 32, c[4]); out.box(18, y0 + 6, 18, 32, c[4]); out.box(19, y0 + 6, 19, 32, c[2])


def bookshelf(c, seed):
    out = pieces.Cell(high=HIGH)
    frame(out, c, 3)
    for level, y in enumerate((9, 17, 25)):
        out.box(6, y, 17, y + 6, c[0])
        x, i = 6, 0
        while x <= 17:
            roll = (seed * 5 + level * 7 + i * 11 + i * i * 3) % 17
            wide = 1 + roll % 2
            tall = 4 + roll % 3
            if roll in (3, 12) and x < 16:                          # a gap, with one leaning
                x += 1; i += 1
                continue
            tones = BOOKS[(roll + level + i) % len(BOOKS)]
            last = min(17, x + wide - 1)
            out.box(x, y + 6 - tall, last, y + 5, tones[1])
            out.box(x, y + 6 - tall, x, y + 5, tones[2])
            out.box(x, y + 6 - tall + 1, last, y + 6 - tall + 1, tones[0])
            x += wide; i += 1
        out.box(6, y + 6, 17, y + 6, c[6]); out.box(6, y + 7, 17, y + 7, c[2])
    out.box(4, 32, 19, 32, c[1])
    return finish(out)


def cupboard(c):
    out = pieces.Cell(high=HIGH)
    frame(out, c, 5)
    for a, b in ((6, 11), (12, 17)):
        out.box(a, 11, b, 30, c[4])
        out.box(a, 11, b, 11, c[6]); out.box(a, 11, a, 30, c[6]); out.box(b, 11, b, 30, c[2]); out.box(a, 30, b, 30, c[2])
        for y0, y1 in ((13, 19), (22, 28)):                         # sunk panels
            out.box(a + 1, y0, b - 1, y1, c[3]); out.box(a + 1, y0, b - 1, y0, c[1]); out.box(a + 1, y1, b - 1, y1, c[5])
    for x in (10, 13):
        out.box(x, 19, x, 22, pieces.BRASS[1]); out.dot(x, 19, pieces.BRASS[2]); out.dot(x, 22, pieces.BRASS[0])
    out.box(4, 31, 19, 32, c[2]); out.box(4, 31, 19, 31, c[4])
    return finish(out)


def turned(c, way, y0, front):
    """A tall piece seen from its side or its back. `front(out, x, y)` paints the edge of its front."""
    out = pieces.Cell(high=HIGH)
    if way == 2:                                                    # its back: three long boards
        frame(out, c, y0)
        for x in (6, 10, 14):
            out.box(x, y0 + 7, x + 3, 31, c[4]); out.box(x, y0 + 7, x, 31, c[5]); out.box(x + 3, y0 + 7, x + 3, 31, c[2])
        out.box(6, 21, 17, 22, c[5]); out.box(6, 23, 17, 23, c[2])
        out.box(4, 32, 19, 32, c[1])
        return finish(out)
    out.box(4, y0, 13, y0 + 13, c[5])                               # against the wall to the left
    out.box(4, y0, 13, y0, c[7]); out.box(4, y0, 4, y0 + 13, c[7]); out.box(12, y0 + 1, 12, y0 + 13, c[4])
    out.box(4, y0 + 14, 13, 32, c[3])
    out.box(4, y0 + 14, 13, y0 + 14, c[6]); out.box(4, y0 + 15, 13, y0 + 15, c[2])
    out.box(5, y0 + 17, 10, 29, c[4]); out.box(5, y0 + 17, 10, y0 + 17, c[2]); out.box(5, 29, 10, 29, c[5]); out.box(4, y0 + 16, 4, 31, c[5])
    for y in range(y0 + 1, 32):
        front(out, 13, y)
    out.box(4, 32, 13, 32, c[1])
    if way == 3:
        out.img = out.img.transpose(Image.FLIP_LEFT_RIGHT)
    return finish(out)


def shelf_edge(c):
    return lambda out, x, y: out.dot(x, y, c[6] if y % 7 == 3 else BOOKS[y // 2 % 5][1])


def door_edge(c):
    return lambda out, x, y: out.dot(x, y, pieces.BRASS[1] if y in (18, 19) else c[2] if y % 9 == 0 else c[5])


def barrel(c):
    out = pieces.Cell(high=HIGH)
    for y in range(16, 33):
        t = (y - 24) / 8.5
        half = 7.0 - 1.4 * t * t
        for x in range(24):
            a = (x - 11.5) / half
            low = 32.2 - 1.6 * a * a if abs(a) <= 1 else 0
            if abs(a) > 1 or y > low:
                continue
            tone = 4.8 - 2.0 * a - 1.2 * a * a - (1.4 if (x - 4) % 3 == 0 else 0)
            out.dot(x, y, pick(c, tone))
    for y in (19, 28):                                              # hoops
        for x in range(24):
            t = (y - 24) / 8.5
            a = (x - 11.5) / (7.0 - 1.4 * t * t)
            if abs(a) <= 1:
                bend = round(1.4 * (1 - a * a))
                out.dot(x, y + bend, pieces.IRON[2 if a < 0.1 else 1]); out.dot(x, y + bend + 1, pieces.IRON[1 if a < 0.1 else 0])
                if -0.6 < a < -0.35:
                    out.dot(x, y + bend, pieces.IRON[3])
    ellipse(out, 11.5, 16, 6.0, 2.9, lambda a, b: pick(c, 6.6 if a * a + b * b > 0.66 else 3.6 + (0.9 if int((a + 1) * 3) % 2 else 0)))
    return finish(out)


def planter(c):
    out = pieces.Cell(high=HIGH)
    out.box(5, 23, 18, 25, c[5]); out.box(5, 23, 18, 23, c[7]); out.box(6, 24, 17, 25, SOIL[1]); out.box(6, 24, 17, 24, SOIL[0])
    out.box(5, 26, 18, 32, c[4]); out.box(5, 26, 18, 26, c[6]); out.box(5, 32, 18, 32, c[1])
    for x in (8, 12, 16):
        out.box(x, 27, x, 31, c[2])
    out.box(5, 29, 18, 29, pieces.IRON[1]); out.box(5, 26, 5, 31, c[6]); out.box(18, 27, 18, 32, c[2])
    plant = pieces.Cell(high=HIGH)
    for i, (x, y, r) in enumerate(((7.5, 20, 3.4), (15.5, 19.6, 3.5), (11.5, 21, 3.6), (9.5, 15.5, 3.4), (14, 14.6, 3.2), (11.6, 11.6, 2.9))):
        ellipse(plant, x, y, r, r * 0.9, lambda a, b: LEAF[max(0, min(4, int(2.6 - a * 0.9 - b * 1.5 + ((a * 7 + b * 5 + i) % 1.6) - 0.6)))])
    for x, y in ((8, 14), (15, 12), (12, 17), (6, 19), (17, 18), (11, 9)):
        plant.dot(x, y, BOOKS[0][2]); plant.dot(x + 1, y, rgb("ffb0a0"))
    finish(plant, shadow=False)
    out.img.alpha_composite(plant.img)
    return finish(out)


def lamp(c, step):
    out = pieces.Cell(high=HIGH)
    ellipse(out, 11.5, 30.6, 4.6, 2.2, lambda a, b: pick(c, 3 - a))
    ellipse(out, 11.5, 29.6, 4.6, 2.2, lambda a, b: pick(c, 5.6 - a * 1.2 - b))
    out.box(11, 17, 12, 29, c[3]); out.box(11, 17, 11, 29, c[6])
    out.box(10, 24, 13, 24, c[5]); out.box(9, 16, 14, 17, c[4]); out.box(9, 16, 14, 16, c[6])
    out.box(8, 7, 15, 15, FLAME[1])                                 # the glass, lit from within
    for x in range(8, 16):
        for y in range(7, 16):
            d = math.hypot((x - 11.5) / 3.6, (y - 11.8) / 4.2)
            out.dot(x, y, GLASS if d < 0.75 else FLAME[1] if d < 1.08 else FLAME[0])
    lean = (0, 1, 0, -1)[step]
    tall = (4, 5, 3, 4)[step]
    for i in range(tall):
        y = 14 - i
        x = 11 + (lean if i > 1 else 0)
        out.box(x, y, x + (1 if i < tall - 1 else 0), y, FLAME[3] if i < 3 else FLAME[2])
    out.box(8, 7, 8, 15, c[2]); out.box(15, 7, 15, 15, c[1]); out.box(8, 15, 15, 15, c[3])
    out.box(7, 5, 16, 6, c[4]); out.box(7, 5, 16, 5, c[7]); out.box(9, 3, 14, 4, c[5]); out.box(9, 3, 14, 3, c[7])
    out.box(11, 2, 12, 2, c[3])
    return finish(out)


SINGLE = {"table": 0, "counter": 16, "bench": 32, "chair": 48, "bookshelf": 52, "cupboard": 56, "stool": 60, "barrel": 61, "planter": 62, "lamp": 63}
ROWS = {   # which rows of the picture its icon keeps
    "chair": (7, 8, 9, 10, 11, 13, 14, 15, 19, 20, 22, 24, 26, 27, 31, 32, 33), "bench": (18, 19, 20, 22, 23, 26, 27, 28, 31, 32, 33),
    "lamp": range(1, 19)}
WOODS = [name for name in pieces.SETS if pieces.is_wood(name)]


def icon(cell, keep=None):
    """The piece at 16 px: rows and columns that say least are left out, so no pixel is blended."""
    if keep:
        whole = cell
        cell = Image.new("RGBA", (24, HIGH))
        for i, y in enumerate(keep):
            cell.paste(whole.crop((0, y, 24, y + 1)), (0, i))
    box = cell.crop((3, 0, 21, HIGH))
    solid = Image.new("RGBA", box.size)
    for x in range(box.width):
        for y in range(box.height):
            if box.getpixel((x, y))[3] > 200:
                solid.putpixel((x, y), box.getpixel((x, y)))
    part = solid.crop(solid.getbbox())
    while part.width > 16 or part.height > 16:
        rows = part.height > 16
        length = part.height if rows else part.width
        line = lambda i: [part.getpixel((k, i) if rows else (i, k)) for k in range(part.width if rows else part.height)]
        change = lambda i: sum(sum(abs(p - q) for p, q in zip(a, b)) for a, b in zip(line(i), line(i - 1)))
        gone = min(range(2, length - 2), key=lambda i: change(i) + 40 * (i % 2))
        keep = [i for i in range(length) if i != gone]
        out = Image.new("RGBA", (part.width - (not rows), part.height - rows))
        for i, k in enumerate(keep):
            out.paste(part.crop((0, k, part.width, k + 1) if rows else (k, 0, k + 1, part.height)), (0, i) if rows else (i, 0))
        part = out
    out = Image.new("RGBA", (16, 16))
    out.paste(part, ((16 - part.width) // 2, 16 - part.height - (16 - part.height) // 2))
    return out


def main():
    sheet = Image.new("RGBA", (COLUMNS * 24, len(WOODS) * HIGH))
    for row, name in enumerate(WOODS):
        c = pieces.use(name)
        cells = [draw(c, mask) for draw in (table, counter, bench) for mask in range(16)]
        cells += [chair(c, way) for way in range(4)]
        # ways: 0 towards you, 1 to the left, 2 away, 3 to the right
        cells += [bookshelf(c, row)] + [turned(c, {1: 3, 2: 2, 3: 1}[way], 3, shelf_edge(c)) for way in (1, 2, 3)]
        cells += [cupboard(c)] + [turned(c, {1: 3, 2: 2, 3: 1}[way], 5, door_edge(c)) for way in (1, 2, 3)]
        cells += [stool(c), barrel(c), planter(c)]
        cells += [lamp(c, step) for step in range(4)]
        for column, cell in enumerate(cells):
            sheet.paste(cell, (column * 24, row * HIGH))
        for what, column in SINGLE.items():
            icon(cells[column], ROWS.get(what)).save(os.path.join(pieces.ICONS, ("" if name == "oak" else name + "_") + what + ".png"))
    sheet.save(os.path.join(pieces.ART, "joinery.png"))
    print("joinery.png", sheet.size)


if __name__ == "__main__":
    main()
