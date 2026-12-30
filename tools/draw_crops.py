"""Draws the fields and what grows on them (2.9). All original.

Usage (from the project folder):   python tools/draw_crops.py      Requires Pillow.
Run it after draw_cave_plants.py, before build_icons.py. draw_paths.py takes the tilled soil from
here (field()), so run that again after changing it. It writes:
  assets/art/crops.png   32 px cells, the tile is the 16 px square at (8, 16). A row per crop, in the
                         order of data/crops.json; five stages with two pictures each: sown, sprout,
                         young, grown, ripe
  tools/icons/           the hoe, the watering can, seeds, what you harvest and what you cook from it
"""
import math
import os

from PIL import Image

from draw_cave_plants import CREAM, ball, layer, leaf, stalk
from draw_deep_things import outline, put
from draw_deeps import ICONS
from draw_holes import hexed, pick, rnd
from generate_art import OUT

C, T, P = 32, 16, 32
DRY = hexed("3e2619", "57371f", "704a2c", "8a6040", "a67a52", "bd9468")
WET = hexed("231718", "33211f", "452e29", "583c33", "6d4d40", "856254")
GREEN = hexed("1f3a22", "2f5a2c", "4a8038", "70a446", "9cc65c", "cce48c")
BLUISH = hexed("1c3828", "2c5638", "427a48", "62a058", "92c474", "c8e6a0")
STRAW = hexed("5c3a14", "8e6020", "bc8a30", "dcb048", "f2d074", "fdeeb0")
ORANGE = hexed("5a2814", "984418", "d06a20", "ec8e34", "fab85c", "fee0a0")
GOURD = hexed("52240f", "8c3e12", "c4621a", "e68828", "f6ae4c", "fdd88c")
TUBER = hexed("4e3420", "7c5834", "a88050", "c8a26c", "e2c490", "f6e4bc")
CRUST = hexed("4a2410", "7c4418", "b06c28", "d49440", "ecbc68", "fce4a8")
PETAL = hexed("5a4a78", "8a78ac", "b8a8d0", "dcd0e8", "f4ecf8", "ffffff")
STEEL = hexed("2a2c3e", "4a5268", "707a92", "9aa6bc", "c8d2de", "f4f8fc")
WOOD = hexed("3a2112", "5e3820", "845232", "ae7845", "d8a66a", "f3d4a0")
SACK = hexed("4c3826", "755a3a", "9c7c50", "c0a070", "dcc496", "f2e4c0")
COPPER = hexed("4a2018", "7c3820", "b05c30", "d88848", "f0b478", "fce0b8")
SHADOW = (14, 10, 26)


# --- The soil --------------------------------------------------------------------------------

def field(mask, part, wet):
    """Tilled soil: two soft ridges to a tile, running east and west, that go on into the next one.
    `mask`: the sides where the field goes on (1 north, 2 east, 4 south, 8 west)."""
    img = Image.new("RGBA", (T, T))
    tones = WET if wet else DRY
    ox, oy = part % 2 * T, part // 2 * T
    north, east, south, west = (not mask >> i & 1 for i in range(4))
    for x in range(T):
        for y in range(T):
            gx, gy = ox + x, oy + y
            sway = 0.75 * math.sin(gx * math.tau / P + gy // 8 * 1.9) + 0.45 * math.sin(gx * math.tau * 3 / P + gy // 8)
            at = (gy + sway) % 8 / 8
            tone = 2.75 + 1.35 * math.sin(at * math.tau + 0.5)       # lit from above, dark in the furrow
            clod = rnd(gx % P, gy % P, 41)
            tone += 0.75 if clod > 0.93 else -0.7 if clod < 0.07 else (clod - 0.5) * 0.5
            reach = sorted((d, side) for d, side, shut in ((y, "n", north), (T - 1 - x, "e", east), (T - 2 - y, "s", south), (x, "w", west)) if shut)
            if reach:
                rough = 0.9 if rnd(gx, gy, 5) > 0.55 else 0.0
                near = reach[0][0] - rough
                if len(reach) > 1:                                    # round corners
                    a, b = max(0.0, 4 - reach[0][0]), max(0.0, 4 - reach[1][0])
                    near = min(near, 4 - math.hypot(a, b))
                if near < 0:
                    if reach[0][1] == "s" and near > -1.6:
                        img.putpixel((x, y), SHADOW + (60,))
                    continue
                if near < 1:
                    tone = min(tone, 1.0 if reach[0][1] != "n" else 1.7)
                elif near < 2:
                    tone -= 0.5
            img.putpixel((x, y), pick(tones, max(0, min(5, tone))) + (255,))
    return img


# --- The crops -------------------------------------------------------------------------------

def shade(img, cx, cy, rx, ry, dark=70):
    for x in range(C):
        for y in range(C):
            if ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2 <= 1 and img.getpixel((x, y))[3] == 0:
                img.putpixel((x, y), SHADOW + (dark,))


def sown(v, tones):
    """Small heaps, with a seed showing here and there."""
    img = Image.new("RGBA", (C, C))
    for i, (x, y) in enumerate(((11, 21), (16, 20), (21, 21), (12, 28), (17, 27), (21, 28))):
        x += int(rnd(i, v, 1) * 2)
        for a, b, tone in ((-1, 0, 3), (0, -1, 5), (1, -1, 4), (0, 0, 4), (1, 0, 3), (2, 0, 2), (-1, 1, 1), (0, 1, 1), (1, 1, 1)):
            img.putpixel((x + a, y + b), DRY[tone] + (255 if tone != 1 else 130,))
        if (i + v) % 2 == 0:
            img.putpixel((x, y - 1), tones[4] + (255,))
            img.putpixel((x + 1, y - 1), tones[2] + (255,))
    return img


SPOTS = ((11.5, 23), (20.5, 23), (12, 30), (20, 30))      # four plants to a tile, on its two ridges


def sprout(v, tones, long=5.0):
    img = Image.new("RGBA", (C, C))
    for i, (x, foot) in enumerate(SPOTS):
        x += rnd(i, v, 2) * 2 - 1
        shade(img, x + 0.5, foot + 0.5, 3, 1.4)
        for turn in (-38 + 12 * v, 40 - 8 * v):
            layer(img, lambda one: leaf(one, x, foot, turn, long - rnd(i, v, 3), 2.4, tones, turn * 0.5), tones[0])
    return img


def straw(img, x, foot, tall, lean, tones, ear=None):
    """One stem of grain with a leaf or two; `ear`: the colours of its head."""
    points = []
    for i in range(tall + 1):
        t = i / tall
        points.append((round(x + lean * t * t), foot - i))

    def draw(one):
        for i, (px, py) in enumerate(points):
            put(one, px, py, pick(tones, 2.2 + 2.2 * i / tall))
        side = 1 if lean >= 0 else -1
        for k, start in enumerate((0.25, 0.5)):
            px, py = points[int(tall * start)]
            way = side if k else -side
            for a, b, tone in ((1, -1, 3), (2, -2, 4), (3, -2, 4), (4, -1, 3)):
                put(one, px + way * a, py + b, tones[tone])
        if ear:
            px, py = points[-1]
            for k in range(6):                                    # grains left and right, and the beard
                bend = round(lean * 0.12 * k)
                put(one, px + bend, py - k, ear[3])
                put(one, px + bend - 1, py - k, ear[5 if k % 2 else 4])
                put(one, px + bend + 1, py - k, ear[2 if k % 2 else 3])
            put(one, px + round(lean * 0.12 * 6), py - 6, ear[4])
    layer(img, draw, tones[1] if ear else tones[0])


def wheat(stage, v):
    if stage == 0:
        return sown(v, STRAW)
    if stage == 1:
        return sprout(v, GREEN, 6)
    img = Image.new("RGBA", (C, C))
    shade(img, 16.5, 23, 8, 2)
    shade(img, 16.5, 30, 8, 2)
    tones = {2: GREEN, 3: GREEN, 4: STRAW}[stage]
    tall = {2: 6, 3: 11, 4: 13}[stage]
    ear = {2: None, 3: hexed("3c4a1c", "5e7028", "88983a", "b0bc54", "d2d87c", "f0f0b0"), 4: STRAW}[stage]
    for row, foot in enumerate((23, 30)):
        for i in range(4):
            x = 9.4 + i * 4.2 + rnd(i, row, v) * 1.6
            straw(img, round(x), foot + (i % 2), tall + int(rnd(i, row, v + 5) * 3) - 1 - row, round((i - 1.5) * 0.9 + rnd(i, v, row) * 1.6), tones, ear)
    return img


def carrot(stage, v):
    if stage == 0:
        return sown(v, ORANGE)
    if stage == 1:
        return sprout(v, BLUISH, 5)
    img = Image.new("RGBA", (C, C))
    long = {2: 5, 3: 7, 4: 7}[stage]
    for i, (x, foot) in enumerate(SPOTS):
        x += round(rnd(i, v, 6) * 2 - 1)
        shade(img, x + 0.5, foot + 0.5, 4, 1.6)
        turns = (-46, 44, -20, 20, 2)

        def plume(one, turn):                                     # a feathery leaf: a rib with short side strokes
            px, py = x, foot - (3 if stage == 4 else 0)
            for k in range(long):
                a = math.radians(turn * (0.5 + k / long))
                px += math.sin(a) * 0.95
                py -= math.cos(a) * 0.95
                tone = 2.0 + 2.6 * k / long
                put(one, round(px), round(py), pick(BLUISH, tone))
                if k > long * 0.3 and k % 2 == 0:
                    put(one, round(px) - 1, round(py), pick(BLUISH, tone + 0.8))
                    put(one, round(px) + 1, round(py), pick(BLUISH, tone - 0.7))
        for turn in turns[2:] if stage == 2 else turns:
            layer(img, lambda one: plume(one, turn), BLUISH[0])
        if stage == 4:                                            # the shoulders push out of the ridge
            def root(one):
                ball(one, x + 0.5, foot - 0.6, 2.9, 2.6, ORANGE, 0.3)
            layer(img, root, ORANGE[0])
    return img


def bush(img, x, foot, wide, high, tones, seed, clumps=9):
    """A low plant of round leaves."""
    leaves = []
    for i in range(clumps):
        a = -math.pi * (0.04 + 0.92 * rnd(i, seed, 1))
        d = 0.35 + 0.65 * rnd(i, seed, 2)
        leaves.append((x + math.cos(a) * wide * d, foot - 1.5 + math.sin(a) * high * d, 3.0 + rnd(i, seed, 3) * 0.9))
    for lx, ly, size in sorted(leaves, key=lambda one: one[1]):
        layer(img, lambda one: ball(one, lx, ly, size, size * 0.8, tones, -0.2), tones[0] if ly > foot - high * 0.5 else tones[1])


def potato(stage, v):
    if stage == 0:
        return sown(v, TUBER)
    if stage == 1:
        return sprout(v, GREEN, 4.4)
    img = Image.new("RGBA", (C, C))
    tones = GREEN if stage < 4 else hexed("3a3c1a", "5c5c24", "84823a", "a8a24c", "ccc26c", "ece4a0")
    wide, high = {2: (2.6, 4), 3: (4.4, 8), 4: (4.4, 6)}[stage]
    for i, (x, foot) in enumerate(((11.5, 22), (20.5, 23), (12, 30), (20.5, 30))):
        shade(img, x + 0.5, foot, wide + 2, 2)
        bush(img, x, foot, wide, high, tones, i * 7 + v + stage * 40, 4 if stage == 2 else 7)
        if stage == 3 and (i + v) % 2 == 0:                       # small pale flowers
            for a, b in ((-2, -high + 1), (2, -high + 3)):
                for dx, dy in ((0, -1), (-1, 0), (1, 0), (0, 1)):
                    put(img, round(x + a) + dx, round(foot + b) + dy, PETAL[4 if dy < 1 else 3])
                put(img, round(x + a), round(foot + b), STRAW[4])
    if stage == 4:
        for x, y, r in ((15.5, 24.3, 2.3), (23.6, 24.6, 1.8), (9, 30.6, 1.9), (17, 30.8, 2.4)):
            layer(img, lambda one: ball(one, x + v * 0.6, y, r + 0.5, r, TUBER), TUBER[0])
    return img


def gourd(img, cx, cy, rx, ry, tones=GOURD):
    """A pumpkin: ribs that bulge, and a stalk."""
    def body(one):
        for x in range(math.floor(cx - rx), math.ceil(cx + rx) + 1):
            for y in range(math.floor(cy - ry), math.ceil(cy + ry) + 1):
                dx, dy = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
                if dx * dx + dy * dy > 1:
                    continue
                turn = math.asin(max(-1, min(1, dx / max(0.2, math.sqrt(1 - dy * dy * 0.98))))) / (math.pi / 2)
                rib = abs(((turn * 2.5 + 0.5) % 1) - 0.5) * 2       # 1 in a groove, 0 on a rib
                tone = 3.4 - 1.2 * dx - 1.35 * dy - 1.25 * max(0, rib - 0.55) / 0.45
                if dx < -0.15 and dy < -0.25 and rib < 0.4:
                    tone += 0.8
                put(one, x, y, pick(tones, max(1, min(5, tone))))
    layer(img, body, tones[0])

    def stem(one):
        top = round(cy - ry)
        for a, b, tone in ((0, 1, 2), (0, 0, 3), (0, -1, 4), (1, 1, 1), (1, 0, 2), (1, -2, 4), (1, -1, 3), (2, -2, 3)):
            put(one, round(cx) - 1 + a, top + b, GREEN[tone])
    layer(img, stem, GREEN[0])


def pumpkin(stage, v):
    if stage == 0:
        return sown(v, CREAM)
    flip = -1 if v else 1
    img = Image.new("RGBA", (C, C))
    if stage == 1:
        shade(img, 16.5, 27, 6, 2)
        layer(img, lambda one: stalk(one, 16, 28, 16, 22, 0.3, GREEN), GREEN[0])
        for x, y, size in ((12.5, 24, 3.1), (20, 23.6, 3.3), (16.2, 20.6, 2.2)):
            layer(img, lambda one: ball(one, 32 - x if v else x, y, size, size * 0.74, GREEN, 0.2), GREEN[0])
        return img
    shade(img, 16.5, 28.5, 10 if stage > 2 else 8, 3)
    big = {2: 3.4, 3: 4.2, 4: 4.0}[stage]
    spots = {2: [(12, 23), (20, 24), (15, 28)], 3: [(9, 22), (16, 20), (23, 23), (10, 28), (21, 29)], 4: [(8, 23), (24, 22), (17, 19), (25, 29), (7, 29)]}[stage]

    def vine(one):
        for t in range(40):
            a = t / 39
            put(one, round(16 + flip * (a * 18 - 9)), round(25 + math.sin(a * 7) * 2), GREEN[3 if t % 5 else 4])
    layer(img, vine, GREEN[0])
    for i, (x, y) in enumerate(spots):
        x = 16 + flip * (x - 16)

        def plate(one):                                           # a wide leaf with light veins
            ball(one, x, y, big + 0.4, big * 0.82, GREEN, -0.3)
            for k in range(int(big)):
                put(one, round(x - 0.5), round(y - k * 0.8), GREEN[5 if k == 0 else 4])
                if k % 2:
                    put(one, round(x - 0.5) - k, round(y - k * 0.4), GREEN[4])
                    put(one, round(x - 0.5) + k, round(y - k * 0.4), GREEN[4])
        layer(img, plate, GREEN[0])
    if stage == 3:
        for x, y in ((16 + flip * 1, 24), (16 - flip * 7, 25)):   # flowers
            def star(one):
                for a, b, tone in ((0, -2, 5), (-1, -1, 4), (0, -1, 5), (1, -1, 4), (-2, 0, 4), (-1, 0, 5), (1, 0, 3), (2, 0, 3), (-1, 1, 3), (0, 1, 3), (1, 1, 2)):
                    put(one, x + a, y + b, STRAW[tone])
                put(one, x, y, ORANGE[2])
            layer(img, star, GREEN[0])
        layer(img, lambda one: ball(one, 16 + flip * 4, 28, 3, 2.4, GREEN, 0.6), GREEN[0])
    if stage == 4:
        gourd(img, 16 + flip * 0.5, 25.4, 7.6, 5.8)
        layer(img, lambda one: ball(one, 16 - flip * 7, 30, 3, 1.8, GREEN, -0.2), GREEN[0])
    return img


ROWS = [wheat, carrot, potato, pumpkin]


# --- What you hold ---------------------------------------------------------------------------

def line(one, x0, y0, x1, y1, tones, tone0, tone1=None):
    n = max(abs(x1 - x0), abs(y1 - y0))
    for i in range(n + 1):
        t = i / max(1, n)
        put(one, round(x0 + (x1 - x0) * t), round(y0 + (y1 - y0) * t), pick(tones, tone0 if tone1 is None else tone0 + (tone1 - tone0) * t))


def pouch(tones, grain):
    """A small sack, tied shut, with what is in it in front."""
    img = Image.new("RGBA", (T, T))

    def sack(one):
        ball(one, 7, 9.6, 5.4, 4.9, SACK, 0.1)
        for x in range(4, 10):
            put(one, x, 3, SACK[4 if x < 7 else 3]); put(one, x, 2, SACK[5 if x < 6 else 4])
        for x in range(5, 9):
            put(one, x, 4, SACK[2])
    layer(img, sack, SACK[0])
    line(img, 4, 5, 9, 5, tones, 3, 2)
    put(img, 9, 6, tones[3]); put(img, 10, 7, tones[2])
    for x, y in grain:
        layer(img, lambda one: ball(one, x, y, 1.9, 1.5, tones), tones[0])
    return img


def icons():
    new = lambda: Image.new("RGBA", (T, T))
    out = {}
    # the hoe: the same handle as the other tools, and a blade that turns down at its end
    a = out["hoe"] = new()

    def handle(one):
        line(one, 2, 13, 11, 4, WOOD, 4); line(one, 3, 13, 11, 5, WOOD, 2)
        line(one, 1, 13, 4, 10, ORANGE, 1); line(one, 2, 14, 5, 11, ORANGE, 2)
    layer(a, handle)

    def blade(one):
        for x0, y0, x1, y1, tone in ((8, 2, 12, 2, 4), (6, 3, 13, 3, 3), (12, 4, 13, 5, 2)):       # the neck
            line(one, x0, y0, x1, y1, STEEL, tone)
        for x in range(2, 7):                                     # the blade, sharp below
            for y in range(3, 10):
                if (x, y) in ((2, 3), (6, 9)):
                    continue
                put(one, x, y, STEEL[5 if y == 9 or x == 2 else 4 if x < 4 else 3 if x < 6 else 2])
        put(one, 12, 3, STEEL[5])
    layer(a, blade)
    # the watering can
    a = out["watering_can"] = new()

    def spout(one):
        line(one, 9, 11, 13, 6, WOOD, 3); line(one, 9, 12, 14, 7, WOOD, 2); line(one, 9, 10, 12, 6, WOOD, 4)
        line(one, 11, 4, 15, 8, STEEL, 4, 2); line(one, 12, 4, 15, 7, STEEL, 5, 3)
    layer(a, spout)

    def grip(one):
        for x, y, tone in ((3, 4, 3), (4, 3, 4), (5, 2, 4), (6, 2, 5), (7, 2, 4), (8, 3, 3), (9, 4, 2)):
            put(one, x, y, STEEL[tone])
    layer(a, grip)

    def tub(one):
        for x in range(2, 11):
            at = (x - 6) / 4.5
            for y in range(6, 15):
                tone = 3.6 - 1.5 * at + (0.7 if x == 3 else 0) - (1.2 if x in (5, 8) else 0)
                if y in (8, 12):
                    put(one, x, y, pick(STEEL, 3.8 - 1.6 * at)); continue
                put(one, x, y, pick(WOOD, max(1, min(5, tone))))
        for x in range(2, 11):
            put(one, x, 5, WOOD[4]); put(one, x, 6, hexed("2f6cc0", "52a0ea", "a4dcff")[2 if x in (4, 5) else 1 if 3 <= x <= 8 else 0])
        put(one, 2, 6, WOOD[4]); put(one, 10, 6, WOOD[2])
    layer(a, tub)
    out["wheat_seeds"] = pouch(STRAW, ((11, 13), (13.5, 10.5), (8, 13.4)))
    out["carrot_seeds"] = pouch(ORANGE, ((11, 13), (13.5, 10.5), (8, 13.4)))
    out["pumpkin_seeds"] = pouch(CREAM, ((11, 13), (13.4, 10.2), (8, 13.4)))
    # seed potatoes: the pouch with two potatoes that have begun to sprout
    a = out["potato_seeds"] = pouch(GREEN, ())
    for x, y in ((11.5, 12), (6, 13)):
        layer(a, lambda one: ball(one, x, y, 3, 2.2, TUBER), TUBER[0])
        put(a, round(x), round(y - 2), GREEN[4]); put(a, round(x) + 1, round(y - 3), GREEN[5]); put(a, round(x) - 1, round(y - 3), GREEN[3])
    # wheat: a sheaf, tied in the middle
    a = out["wheat"] = new()
    for i, (top, lean) in enumerate(((3, -5), (3, 5), (1, -2), (1, 2), (0, 0))):
        def stem(one):
            line(one, 7 - lean // 3, 14, 7 + lean, top + 5, STRAW, 2, 3)
            for k in range(6):
                x = 7 + lean + round(lean * 0.12 * k)
                y = top + 5 - k
                put(one, x, y, STRAW[3]); put(one, x + 1, y, STRAW[2 if k % 2 else 4]); put(one, x - 1, y, STRAW[5 if k % 2 else 3])
        layer(a, stem, STRAW[0])
    layer(a, lambda one: (line(one, 5, 10, 10, 10, ORANGE, 3, 1), line(one, 5, 11, 10, 11, ORANGE, 2, 1)))
    a = out["carrot"] = new()
    for turn in (75, -10, 32):
        layer(a, lambda one: leaf(one, 10, 5, turn, 6, 2.8, BLUISH), BLUISH[0])

    def root(one):
        for i in range(24):
            t = i / 23
            ball(one, 10.2 - 8.2 * t, 5.8 + 8.2 * t, 3.0 * (1 - t) ** 0.7 + 0.5, 3.0 * (1 - t) ** 0.7 + 0.5, ORANGE)
        for x, y in ((8, 6), (9, 7), (6, 9), (7, 10), (5, 11)):
            put(one, x, y, ORANGE[2])
        for x, y in ((9, 4), (8, 5), (6, 7), (4, 10)):
            put(one, x, y, ORANGE[5])
    layer(a, root, ORANGE[0])

    def spuds(tones, eyes):
        img = new()
        for x, y, rx, ry in ((10.5, 5.5, 4.2, 3.6), (6.5, 10, 5.4, 4.2)):
            layer(img, lambda one: ball(one, x, y, rx, ry, tones), tones[0])
        for x, y in eyes:
            put(img, x, y, tones[1]); put(img, x, y - 1, tones[2])
        return img
    out["potato"] = spuds(TUBER, ((5, 9), (8, 11), (4, 12), (11, 5), (9, 4)))
    a = out["baked_potato"] = spuds(CRUST, ((4, 12), (12, 5), (9, 4)))      # split open, steaming white inside
    for x, y, tone in ((4, 9, 4), (5, 8, 5), (6, 8, 5), (7, 8, 5), (8, 8, 5), (9, 9, 4), (5, 9, 5), (6, 9, 5), (7, 9, 4), (8, 9, 4), (6, 10, 3), (7, 10, 3)):
        put(a, x, y, CREAM[tone])
    put(a, 6, 7, STRAW[4]); put(a, 7, 7, STRAW[5]); put(a, 7, 8, STRAW[4])
    a = out["pumpkin"] = new()
    gourd(a, 8, 9, 6.9, 5.4)
    layer(a, lambda one: leaf(one, 9, 4, 80, 5, 3.4, GREEN), GREEN[0])
    # bread: a loaf with three cuts
    a = out["bread"] = new()

    def loaf(one):
        for i in range(30):
            t = i / 29
            r = 3.5 * (1 - (2 * t - 1) ** 4 * 0.45)
            ball(one, 3.9 + 8 * t, 10.6 - 5 * t, r, r, CRUST, 0.2)
    layer(a, loaf, CRUST[0])
    for x, y in ((4, 7), (7, 5), (10, 4)):
        for k in range(4):
            put(a, x + k // 2 + (k > 2), y + k, CREAM[4 if k < 3 else 3]); put(a, x + k // 2 + (k > 2) + 1, y + k, CRUST[2])
    # pumpkin soup in a wooden bowl
    a = out["pumpkin_soup"] = new()

    def bowl(one):
        for y in range(8, 14):
            half = (7, 7, 6, 5, 4, 3)[y - 8]
            for x in range(8 - half, 8 + half):
                put(one, x, y, pick(WOOD, max(1, 3.8 - (x - 5) * 0.28 - (y - 8) * 0.18)))
    layer(a, bowl)

    def rim(one):
        for x in range(1, 15):
            for y in range(4, 10):
                d = ((x + 0.5 - 8) / 7) ** 2 + ((y + 0.5 - 7) / 2.9) ** 2
                if d <= 1:
                    put(one, x, y, WOOD[4 if y < 7 else 3] if d > 0.66 else pick(GOURD, 3.9 - (x - 8) * 0.12))
    layer(a, rim)
    for x, y, tone in ((6, 6, 5), (7, 6, 5), (8, 7, 5), (9, 7, 4), (7, 7, 4)):
        put(a, x, y, CREAM[tone])
    put(a, 10, 6, GREEN[4]); put(a, 11, 6, GREEN[3]); put(a, 5, 7, GREEN[3])
    return out


if __name__ == "__main__":
    sheet = Image.new("RGBA", (C * 10, C * len(ROWS)))
    for y, make in enumerate(ROWS):
        for stage in range(5):
            for v in range(2):
                sheet.paste(make(stage, v), ((stage * 2 + v) * C, y * C))
    sheet.save(os.path.join(OUT, "crops.png"))
    for name, icon in icons().items():
        icon.save(os.path.join(ICONS, name + ".png"))
    print("crops")
