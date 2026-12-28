"""The leaf shelter (item id "leanto"): assets/art/camp.png, one 48 px cell, and its icon
tools/icons/leanto.png (original art). Afterwards run tools/build_icons.py.

Two crossed poles in front, a ridge going back, big leaves laid like shingles down both
sides, and a bed of hides in the dark inside."""
import math
import os
import random

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))


def ramp(*codes):
    return [tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) + (255,) for c in codes]


INK = ramp("1d1626")[0]
WOOD = ramp("3a2015", "5e3820", "845230", "ae7845", "d8a66a")
LEAF = ramp("1f3f2c", "2c5c34", "3f7d3c", "5f9f48", "8cc05c", "bcdc84")
DRY = ramp("5a4426", "83642f", "b08a44", "d6b464", "eed694", "f8ebbc")
DARK = ramp("120c14", "1c1318", "2a1b1c", "3a2620")
HIDE = ramp("6b2f2c", "9a4638", "c46a4a", "e6a06c")
FUR = ramp("8d7b70", "cbbca4", "f3e9d2")
ROPE = ramp("8a6a44", "e0c48c")


def shelter(size, apex, floor, half, back, thick, leaf, pole):
    """apex, floor: rows of the front's top and bottom. half: half its width. back: how far
    the ridge goes back (up the picture). thick: the roof's edge. leaf: length of a leaf."""
    img = Image.new("RGBA", (size, size))
    px = img.load()
    mid = (size - 1) / 2.0
    slope = half / float(floor - apex)

    def put(x, y, c):
        if 0 <= x < size and 0 <= y < size:
            px[int(x), int(y)] = c

    for y in range(size):
        for x in range(size):
            side = abs(x - mid)
            front = side - (y - apex) * slope               # below 0: inside the front triangle
            behind = side - (y + back - apex) * slope
            if y > floor or behind > 0 or (y > floor - back * 0.45 and front > 0 and side > half - 1):
                continue
            hole = side - (y - apex - thick) * slope < 0
            if hole:
                deep = (floor - y) / float(floor - apex)
                px[x, y] = DARK[0 if deep > 0.45 else 1 if deep > 0.25 else 2]
                continue
            down = (y - apex + back) / (1.0 if front > 0 else 1.0) + (0 if front > 0 else thick * 0.4)
            seed = random.Random(int(x // max(2, leaf // 2)) * 71 + (1 if x > mid else 0))
            along = down + seed.randrange(leaf) * 0.5 + side * 0.35
            row, part = int(along // leaf), (along % leaf) / leaf
            who = random.Random(row * 13 + int(x // max(2, leaf // 2)) * 7)
            colours = DRY if who.random() < 0.24 else LEAF
            tone = 3.6 - 2.6 * part + (0.8 if x < mid else -0.7) + who.choice((-0.5, 0, 0.5))
            if x % max(2, leaf // 2) == 0:
                tone -= 0.9                                 # between two leaves
            if front <= 0:
                tone -= 0.6                                 # the edge, turned to you
            px[x, y] = colours[max(0, min(5, int(round(tone))))]
    # a bed of hides on the floor
    if size > 20:
        for y in range(floor - 8, floor + 1):
            for x in range(int(mid - 11), int(mid + 13)):
                if px[x, y] in DARK:
                    d = y - (floor - 8)
                    if x < mid - 5:
                        px[x, y] = FUR[2 if d < 3 else 1 if d < 6 else 0]          # the pillow
                    else:
                        fold = math.sin(x * 0.9 + d * 0.4)
                        px[x, y] = HIDE[max(0, min(3, int(2.6 - d / 3.0 + (0.7 if fold > 0.5 else 0))))]
                    if d == 0:
                        px[x, y] = FUR[2] if x < mid - 5 else HIDE[3]
    else:
        for x in range(size):
            for y in (floor - 1, floor):
                if px[x, y] in DARK:
                    px[x, y] = HIDE[2 if y == floor - 1 else 1]
    # the two poles in front, crossing over the top
    over = pole * 2 + (2 if size > 20 else 0)
    for way in (1, -1):
        for i in range((floor - apex + over) * 2 + 1):
            y = apex - over + i / 2.0
            x = mid + way * (y - apex) * slope
            for k in range(pole):
                shade = (4, 3, 1)[k * 3 // pole] if way > 0 else (3, 2, 0)[k * 3 // pole]
                put(round(x - pole / 2.0 + k + 0.01), y, WOOD[shade])
    for y in range(apex - pole // 2, apex + max(1, pole // 2) + 1):    # tied with rope
        for x in range(int(mid - pole + 1), int(mid + pole) + 1):
            put(x, y, ROPE[(x + y) % 2])
    if size > 20:
        for x in (6, 40):                                    # stones that hold the poles
            for dx, dy, t in ((0, 0, 2), (1, 0, 2), (2, 0, 1), (-1, 1, 2), (0, 1, 1), (1, 1, 1), (2, 1, 0), (3, 1, 0)):
                put(x + dx - 1, floor - 1 + dy, ramp("4c5064", "7d8398", "b4bac8")[t])
    out = Image.new("RGBA", (size, size))
    o = out.load()
    for x in range(size):
        for y in range(size):
            if px[x, y][3] == 0 and any(0 <= x + a < size and 0 <= y + b < size and px[x + a, y + b][3]
                                        for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                o[x, y] = INK
    out.alpha_composite(img)
    return out


if __name__ == "__main__":
    shelter(48, 13, 45, 20, 8, 9, 7, 3).save(os.path.join(HERE, "..", "assets", "art", "camp.png"))
    shelter(16, 4, 14, 6.6, 2, 4, 3, 1).save(os.path.join(HERE, "icons", "leanto.png"))
