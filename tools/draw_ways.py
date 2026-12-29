"""Draws the ways down into the caves (landmarks.gd): assets/art/ways.png, 112 px cells in one row:
mine head, sinkhole in grass, sinkhole in the desert, hollow tree, crevasse, well.
Also cave_stairs.png (32 px, the way down inside a hill), daylight.png (what falls through a
hole into the cave) and hanging.png (roots and icicles over the mouth of a hillside cave).
All original. Light comes from the north-west, as everywhere.

Usage (from the project folder):   python tools/draw_ways.py      Requires Pillow.
Run draw_cliffs.py first: the rock takes its colours from cliff_colours.png.
"""
import math
import os
import random

from PIL import Image

import draw_holes
import draw_shafts
from draw_climbs import HERE, INK, SHADOW, box, dot, rgb

ART = os.path.join(HERE, "..", "assets", "art")
C = 96         # what stands is drawn on 96 px, in the lower middle of its cell
CELL = draw_holes.N
FLOOR = [rgb(c) for c in ("171222", "211a30", "2f2640", "433856", "5c5070", "7b6f8c")]   # the caves, dark to lit
VOID = rgb("100c16")
BARK = [rgb(c) for c in ("2e1a18", "452c20", "5b3a28", "754c32", "93643f", "b58152")]
MOSS = [rgb(c) for c in ("2a4a2c", "41692f", "5f8c3a", "86ac48", "b0cc62")]
STONE = [rgb(c) for c in ("2a2a34", "464652", "62626e", "80808a", "a0a0a6", "c6c4c4")]
IRON = [rgb(c) for c in ("23242e", "3e4250", "646a7a", "9298a6", "c4c8d0")]


def new(size=C):
    return Image.new("RGBA", (size, size))


def tones_of(row):
    sheet = Image.open(os.path.join(ART, "cliff_colours.png")).convert("RGBA")
    return [sheet.getpixel((x, row)) for x in range(12)]


def outline(img, colour=INK):
    out = img.copy()
    for x in range(img.width):
        for y in range(img.height):
            if not img.getpixel((x, y))[3] and any(0 <= a < img.width and 0 <= b < img.height and img.getpixel((a, b))[3]
                    for a, b in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1))):
                out.putpixel((x, y), colour)
    return out


def on_ground(img, spots):
    """The shadow under what stands there: ellipses, to the lower right."""
    under = Image.new("RGBA", img.size)
    for cx, cy, rx, ry in spots:
        for x in range(img.width):
            for y in range(img.height):
                if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1:
                    under.putpixel((x, y), SHADOW)
    under.alpha_composite(img)
    return under


# --- Things that stand ----------------------------------------------------------------------

def hollow_tree():
    img = new()
    rng = random.Random(5)
    def left(y):
        return 29 - 2 * math.sin((y - 14) * 0.07) - (max(0, y - 62) / 26) ** 2.2 * 17
    def right(y):
        return 66 + 1.6 * math.sin((y - 10) * 0.09) + (max(0, y - 62) / 26) ** 2.2 * 17
    crown = lambda x: 15 + [6, 2, 5, 0, 3, 8, 4, 9, 3, 7][int(x) // 4 % 10] * 0.9 + abs(x - 44) * 0.16
    foot = lambda x: 86 + 2.4 * math.sin(x * 0.52) - (3 if abs(x - 47) > 32 else 0)
    for x in range(8, 90):
        for y in range(8, 92):
            if not (left(y) <= x <= right(y) and crown(x) <= y <= foot(x)):
                continue
            across = (x - left(y)) / (right(y) - left(y))
            tone = 4.6 - 4.4 * abs(across - 0.26) ** 1.1
            groove = math.sin(across * 34 + 0.9 * math.sin(y * 0.13)) + 0.5 * math.sin(across * 61 + y * 0.05)
            tone += -1.3 if groove < -0.9 else 0.6 if groove > 0.95 else 0
            if (x * 13 + y * 7) % 23 == 0:
                tone -= 1
            img.putpixel((x, y), BARK[int(max(0, min(5, tone)))])
    # broken top: you see a little into it
    for x in range(33, 63):
        for y in range(int(crown(x)) - 1, int(crown(x)) + 1):
            dot(img, x, y, BARK[5])
    # the hollow, with the thickness of the wood on its right side
    arch = lambda x: 45 + ((x - 47) / 11) ** 2 * 13
    for x in range(36, 59):
        for y in range(int(arch(x)), int(foot(x)) + 1):
            img.putpixel((x, y), VOID if y < 78 else FLOOR[0] if y < 83 else FLOOR[1])
        dot(img, x, int(arch(x)) - 1, BARK[5])
        dot(img, x, int(arch(x)) - 2, BARK[1])
    for y in range(50, 87):
        for i in range(4):
            if y >= arch(58 - i) + i:
                dot(img, 58 - i, y, BARK[4 - i])
        if y >= arch(36):
            dot(img, 36, y, BARK[0])
            dot(img, 35, y, BARK[5])
    for y, tone in ((57, 2), (63, 3), (69, 4), (75, 4), (81, 5)):   # roots grown into rungs
        for x in range(38, 56):
            bend = round(1.3 * math.sin(x * 0.5 + y))
            dot(img, x, y + bend, BARK[tone])
            dot(img, x, y + bend + 1, BARK[max(0, tone - 2)])
    for x in (39, 53):
        for y in range(53, 87):
            dot(img, x + round(math.sin(y * 0.3)), y, BARK[3 if y > 66 else 2])
    # branch stubs
    for sx, sy, way in ((28, 33, -1), (66, 27, 1)):
        for i in range(9):
            for t in range(-2 + i // 4, 3 - i // 5):
                dot(img, sx + way * i, sy - i // 2 + t, BARK[4 if t < 0 else 3 if t < 1 else 1])
    img = outline(img)
    def leaves(cx, cy, r):
        for x in range(cx - r - 1, cx + r + 2):
            for y in range(cy - r, cy + r + 1):
                d = math.hypot(x - cx, (y - cy) * 1.25) + 1.2 * math.sin(x * 1.9 + y * 1.3)
                if d <= r:
                    lit = (cx - x) * 0.5 + (cy - y) + 0.8 * math.sin(x * 2.1 + y * 2.9)
                    dot(img, x, y, MOSS[4 if lit > r * 0.8 else 3 if lit > r * 0.25 else 2 if lit > -r * 0.4 else 1])
                elif d <= r + 1:
                    dot(img, x, y, MOSS[0])
    leaves(17, 27, 7); leaves(23, 21, 6); leaves(77, 21, 7); leaves(70, 15, 5); leaves(50, 13, 5); leaves(36, 14, 6)
    for x in range(10, 88):       # moss on the roots
        y = 0
        while y < C - 1 and img.getpixel((x, y))[3] == 0:
            y += 1
        if y > 60 and math.sin(x * 0.7) > -0.3:
            for i in range(2 + rng.randint(0, 2)):
                dot(img, x, y + i, MOSS[4 - min(3, i)])
    for x, y in ((29, 50), (31, 56), (62, 41)):   # shelf mushrooms
        box(img, x - 2, y, x + 3, y, rgb("f0d9a8"))
        box(img, x - 2, y + 1, x + 3, y + 1, rgb("d08c4c"))
        box(img, x - 1, y + 2, x + 2, y + 2, rgb("6d3f2a"))
    return on_ground(img, [(52, 85, 40, 7)])


# --- Small ones --------------------------------------------------------------------------------

def daylight():
    """Falls from above, wider and fainter further down, onto a bright patch. Drawn as light."""
    wide, tall = 80, 112
    img = Image.new("RGBA", (wide, tall))
    for x in range(wide):
        for y in range(tall):
            t = y / 96
            half = 15 + 13 * t
            off = abs(x - 39.5) / half
            beam = max(0.0, 1 - off ** 3) * (0.22 + 0.30 * min(1, t)) * min(1.0, y / 26) if y < 96 else 0
            ray = 1 + 0.35 * math.sin((x - 39.5) / half * 9 + 1)
            d = ((x - 39.5) / 31) ** 2 + ((y - 94) / 13) ** 2
            pool = 0.62 if d < 0.4 else 0.46 if d < 0.7 else 0.3 if d < 1 else 0
            if y > 94:
                beam = 0
            a = max(beam * ray, pool)
            a = round(a * 12) / 12 if a > 0.04 else 0    # steps, as in the rest of the pixel art
            if a:
                img.putpixel((x, y), (255, 240, 200, int(255 * min(1, a))))
    return img


def hanging():
    """32 px cells, laid over mouths.png: roots, icicles."""
    img = Image.new("RGBA", (64, 32))
    for x, long in ((8, 9), (10, 5), (13, 7), (17, 4), (20, 8), (22, 12)):
        for i in range(long):
            bend = round(math.sin(i * 0.6 + x))
            dot(img, x + bend, 6 + i, BARK[4 if i < 3 else 3])
            dot(img, x + bend + 1, 6 + i, BARK[1])
        dot(img, x, 5, MOSS[3]); dot(img, x + 1, 5, MOSS[2]); dot(img, x - 1, 6, MOSS[2])
    for x, long in ((9, 8), (12, 5), (15, 7), (18, 4), (21, 9)):
        for i in range(long):
            box(img, 32 + x, 6 + i, 32 + x + (1 if i < long - 3 else 0), 6 + i, rgb("eaf8ff" if i < 2 else "a8dcf4" if i < long - 2 else "6fb0dc"))
            if i < long - 3:
                dot(img, 32 + x + 1, 6 + i, rgb("6fb0dc"))
    return img


def main():
    pictures = [draw_shafts.mine_head(), draw_holes.sinkhole(tones_of(0), True, 5), draw_holes.sinkhole(tones_of(2), False, 9),
                hollow_tree(), draw_holes.crevasse(), draw_shafts.well()]
    sheet = Image.new("RGBA", (CELL * len(pictures), CELL))
    for i, img in enumerate(pictures):
        sheet.paste(img, (i * CELL + (CELL - img.width) // 2, CELL - img.height))
    sheet.save(os.path.join(ART, "ways.png"))
    draw_shafts.cave_stairs().save(os.path.join(ART, "cave_stairs.png"))
    daylight().save(os.path.join(ART, "daylight.png"))
    hanging().save(os.path.join(ART, "hanging.png"))
    print("ways.png", sheet.size)


if __name__ == "__main__":
    main()
