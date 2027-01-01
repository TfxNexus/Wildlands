"""Draws the paths you can lay (original art): assets/art/paths.png and their icons.
Fifteen kinds, four rows each: stepping stones, boardwalk, cobbles, bricks, white and blue bricks,
rails (draw_mine_things.py), and tilled soil, dry and wet, of four kinds (draw_crops.py). A pattern repeats
every two tiles, so the rows are its four quarters. The columns say on which sides the path
goes on (1 north, 2 east, 4 south, 8 west); the other sides get an edge.
Run it before build_icons.py:   python tools/draw_paths.py"""
import json
import math
import os
import random

from PIL import Image

from draw_crops import field
from draw_mine_things import rails

T, P = 16, 32        # a tile, and the size of a pattern
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SHADOW = (24, 20, 34, 70)
INK = (29, 22, 38, 255)
STONE = ["454856", "656979", "868a98", "a3a7b2", "c0c3ca"]
WOOD = ["4d382c", "79583f", "9a7450", "b48d64", "cda97c"]
with open(os.path.join(ROOT, "data", "materials.json"), encoding="utf-8") as f:
    FIRED = [m for m in json.load(f)["families"] if m["id"] == "fired"][0]["materials"]


def rgb(text):
    return tuple(int(text[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


def mix(a, b, share):
    return tuple(round(a[i] * (1 - share) + b[i] * share) for i in range(3)) + (255,)


def around(d):
    """The short way round a pattern that repeats."""
    return (d + P / 2) % P - P / 2


def stones(spots, size, joint, tones, seed):
    """Rounded stones around the given spots; `joint` (or nothing) shows between them."""
    rng = random.Random(seed)
    img = Image.new("RGBA", (P, P))
    kinds = [(rng.choice(tones), rng.uniform(0.85, 1.12)) for _ in spots]
    owner = {}
    for x in range(P):
        for y in range(P):
            near = sorted((math.hypot(around(x - sx), around(y - sy) * 1.18) / kinds[i][1], i) for i, (sx, sy) in enumerate(spots))
            gap = near[1][0] - near[0][0]
            if gap > 1.1 and near[0][0] < size:
                owner[x, y] = near[0][1]
    for x in range(P):
        for y in range(P):
            i = owner.get((x, y))
            side = lambda dx, dy: owner.get(((x + dx) % P, (y + dy) % P)) == i
            if i is None:
                if joint:
                    img.putpixel((x, y), joint if (x * 7 + y * 3) % 5 else mix(joint, rgb("000000"), 0.2))
                elif owner.get((x, (y - 1) % P)) is not None:
                    img.putpixel((x, y), SHADOW)
                continue
            c = kinds[i][0]
            if not side(0, -1) or not side(-1, 0):
                c = mix(c, rgb("ffffff"), 0.3)
            elif not side(0, 1):
                c = mix(c, rgb(STONE[0]), 0.72)
            elif not side(1, 0):
                c = mix(c, rgb(STONE[0]), 0.5)
            else:                              # worn round: light falls from the upper left
                lean = around(x - spots[i][0]) + around(y - spots[i][1]) * 1.2
                c = mix(c, rgb("ffffff"), min(0.2, -lean * 0.05)) if lean < 0 else mix(c, rgb(STONE[0]), min(0.3, lean * 0.065))
                if rng.random() < 0.09:
                    c = mix(c, rgb(STONE[0]), 0.22)
            img.putpixel((x, y), c)
    return img


def stepping():
    spots = [(4, 4), (12, 5), (7, 12), (14, 13), (20, 4), (28, 3), (21, 12), (28, 11),
             (3, 20), (10, 19), (5, 28), (13, 27), (19, 20), (27, 19), (22, 28), (29, 28)]
    return stones(spots, 4.4, None, [rgb(STONE[2]), rgb(STONE[3]), mix(rgb(STONE[3]), rgb("a89880"), 0.4)], 5)


def cobbles():
    rng = random.Random(12)
    spots = [(x * 5.33 + (y % 2) * 2.7 + rng.uniform(-0.7, 0.7), y * 4.57 + rng.uniform(-0.5, 0.5)) for y in range(7) for x in range(6)]
    return stones(spots, 9, mix(rgb(STONE[0]), rgb("5a4a3c"), 0.35),
                  [rgb(STONE[1]), rgb(STONE[2]), mix(rgb(STONE[2]), rgb(STONE[3]), 0.5), mix(rgb(STONE[2]), rgb("8a7a68"), 0.4)], 13)


def boardwalk():
    """Planks side by side from north to south, with nails and gaps."""
    img = Image.new("RGBA", (P, P))
    rng = random.Random(21)
    for row in range(8):
        cut = (row * 13 + 5) % P           # where one plank ends and the next begins
        tone = [mix(rgb(WOOD[2]), rgb(WOOD[3]), rng.random()) for _ in range(2)]
        for x in range(P):
            c = tone[((x - cut) % P) // 16]
            for y in range(4):
                p = (mix(c, rgb(WOOD[4]), 0.75), c, mix(c, rgb(WOOD[1]), 0.55), mix(rgb(WOOD[0]), rgb("000000"), 0.2))[y]
                if y < 3 and (x - cut) % 16 == 0:
                    p = rgb(WOOD[0])
                elif y == 1 and (x - cut) % 16 in (2, 14):
                    p = rgb(WOOD[0])       # a nail
                img.putpixel((x, row * 4 + y), p)
        for _ in range(3):                 # grain
            x, long = rng.randrange(P), rng.randrange(2, 6)
            for k in range(long):
                if (x + k - cut) % 16 not in (0, 2, 14):
                    img.putpixel(((x + k) % P, row * 4 + 1), mix(tone[0], rgb(WOOD[1]), 0.4))
    return img


def bricks(CLAY):
    img = Image.new("RGBA", (P, P))
    rng = random.Random(33)
    joint = mix(rgb(CLAY[0]), rgb("8a7a68"), 0.35)
    for row in range(8):
        for col in range(4):
            c = mix(rgb(CLAY[2]), rgb(rng.choice((CLAY[1], CLAY[3], CLAY[3], CLAY[2]))), rng.uniform(0.2, 0.8))
            for x in range(8):
                for y in range(4):
                    p = mix(joint, rgb("000000"), 0.15) if x == 7 or y == 3 else mix(c, rgb(CLAY[4]), 0.6) if y == 0 or x == 0 else mix(c, rgb(CLAY[0]), 0.45) if y == 2 or x == 6 else c
                    if p == c and rng.random() < 0.12:
                        p = mix(c, rgb(CLAY[0]), 0.25)
                    img.putpixel(((col * 8 + x + row % 2 * 4) % P, row * 4 + y), p)
    return img


def edged(tile, open_sides, dark, border, rough):
    """Closes the sides where the path stops: a border, round corners, a shadow to the south."""
    out = tile.copy()
    north, east, south, west = (not open_sides >> i & 1 for i in range(4))
    for x in range(T):
        for y in range(T):
            reach = [d for d, shut in ((y, north), (T - 1 - x, east), (T - 2 - y, south), (x, west)) if shut]
            if not reach:
                continue
            uneven = 1 if rough and (x * 5 + y * 11 + open_sides) % 7 < 2 else 0
            near = min(reach) - uneven
            corner = len(reach) > 1 and sorted(reach)[0] + sorted(reach)[1] < (4 if rough else 2)
            if near < 0 or corner:
                lower = south and y >= T - 2 and not (corner and (x in (0, T - 1)))
                out.putpixel((x, y), SHADOW if lower else (0, 0, 0, 0))
            elif near == 0 or (len(reach) > 1 and sorted(reach)[0] + sorted(reach)[1] == (4 if rough else 2)):
                out.putpixel((x, y), dark)
            elif near == 1 and border:
                out.putpixel((x, y), mix(border, rgb("ffffff"), 0.12) if (north and y <= 2) or (west and x <= 2) else border)
    return out


def icon(tile, dark):
    """The path as a thick slab, seen from above at an angle."""
    img = Image.new("RGBA", (T, T))
    for x in range(1, 15):
        half = (min(x, 15 - x) + 1) // 2 + 0.5
        for y in range(16):
            v = y - 6.5
            if abs(v) <= half:             # the top: turned by 45 degrees
                u = (x - 7.5) / 1.0
                c = tile.getpixel((int(u + v * 2 + 32) % P, int(v * 2 - u + 32) % P))
                img.putpixel((x, y), c if c[3] == 255 else rgb("7a9c40"))
            elif 0 < v <= half + 3:        # its sides
                c = tile.getpixel((x * 2 % P, 8))
                img.putpixel((x, y), mix(c if c[3] == 255 else rgb("7c5436"), dark, 0.45 if x < 8 else 0.75))
    out = img.copy()
    for x in range(T):
        for y in range(T):
            if img.getpixel((x, y))[3] == 0 and any(0 <= x + a < T and 0 <= y + b < T and img.getpixel((x + a, y + b))[3]
                                                    for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                out.putpixel((x, y), INK)
    return out


if __name__ == "__main__":
    kinds = [("stepping_stones", stepping(), None, None, False), ("boardwalk", boardwalk(), rgb(WOOD[0]), None, False),
             ("cobbles", cobbles(), rgb(STONE[0]), None, True), *((name, bricks(FIRED[c]), rgb(FIRED[c][0]), rgb(FIRED[c][1]), False) for name, c in
               (("bricks", "fired_red"), ("white_clay_bricks", "fired_white"), ("blue_clay_bricks", "fired_blue")))]
    sheet = Image.new("RGBA", (16 * T, (len(kinds) + 9) * 4 * T))
    for k, (name, pattern, dark, border, rough) in enumerate(kinds):
        for part in range(4):
            x, y = part % 2 * T, part // 2 * T
            tile = pattern.crop((x, y, x + T, y + T))
            for mask in range(16):
                sheet.paste(edged(tile, mask, dark, border, rough) if dark else tile, (mask * T, (k * 4 + part) * T))
        icon(pattern, dark or rgb(STONE[0])).save(os.path.join(ROOT, "tools", "icons", name + ".png"))
    for i in range(16 * 4):
        sheet.paste(rails(i % 16, {1: False, 2: True}.get(i // 16)), (i % 16 * T, (len(kinds) * 4 + i // 16) * T))
        for k in range(8):
            sheet.paste(field(i % 16, i // 16, k % 2, k // 2), (i % 16 * T, ((len(kinds) + 1 + k) * 4 + i // 16) * T))
    sheet.save(os.path.join(ROOT, "assets", "art", "paths.png"))
    print("%d paths" % len(kinds))
