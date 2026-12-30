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
# dry and wet tones of each soil, in the order of Farm.SOILS
SOILS = [(DRY, WET),
         (hexed("7a5830", "a07a44", "c09a5c", "d8b678", "e8cc92", "f4e0b0"), hexed("4c3826", "68502f", "846840", "a08252", "b89a68", "d0b482")),
         (hexed("231c16", "372c22", "4c3e2e", "61503c", "78664c", "90805e"), hexed("15130f", "221d18", "302a22", "40382e", "524a3c", "686050")),
         (hexed("52261a", "723a28", "92523a", "ac6a4c", "c48462", "d89e7c"), hexed("301614", "47231e", "5e322a", "764438", "8c584a", "a47062"))]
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
RED = hexed("4a1018", "861e24", "bc3230", "e2543e", "f68c66", "ffd0b4")
BEET = hexed("34102a", "5c1c44", "8a2c5c", "b04878", "d07c9c", "f0bccc")
MELON = hexed("16341e", "24542a", "3c7a38", "64a24a", "9cc868", "d8eca0")
LEAFY = hexed("2a4a2c", "46743c", "6c9c4c", "98c068", "c4de94", "ecf6cc")
SKIN = hexed("5a3414", "8e5a20", "c0862e", "e0ac48", "f4d07c", "fff0c0")
SHADOW = (14, 10, 26)


# --- The soil --------------------------------------------------------------------------------

def field(mask, part, wet, soil=0):
    """Tilled soil: two soft ridges to a tile, running east and west, that go on into the next one.
    `mask`: the sides where the field goes on (1 north, 2 east, 4 south, 8 west)."""
    img = Image.new("RGBA", (T, T))
    tones = SOILS[soil][wet]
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
    long = {2: 5, 3: 8, 4: 7}[stage]
    for i, (x, foot) in enumerate(THREE):
        x += round(rnd(i, v, 6) * 2 - 1)
        one = Image.new("RGBA", (C, C))
        base = foot - (3.5 if stage == 4 else 0)
        for n, turn in enumerate((-14, 18, -52, 50, 2) if stage > 2 else (-30, 32, 0)):   # feathery leaves: a rib with side strokes
            turn = -turn if v else turn

            def plume(two):
                px, py = x + 0.5, base
                for k in range(long - (abs(turn) > 40)):
                    a = math.radians(turn * (0.6 + k / long))
                    px += math.sin(a); py -= math.cos(a)
                    tone = 1.7 + 0.35 * n + 1.8 * k / long
                    put(two, math.floor(px), math.floor(py), pick(BLUISH, tone))
                    if k > 1 and k % 2 == 0:
                        put(two, math.floor(px) - 1, math.floor(py), pick(BLUISH, tone + 1)); put(two, math.floor(px) + 1, math.floor(py), pick(BLUISH, tone - 0.8))
            lay(one, plume, 0.7)
        if stage == 4:                                            # the shoulders push out of the ridge
            lay(one, lambda two: ball(two, x + 0.5, foot - 1.4, 3.2, 2.8, ORANGE, 0.35), 0.45)
            put(one, math.floor(x), round(foot - 1), ORANGE[2]); put(one, math.floor(x) + 1, round(foot - 1), ORANGE[2])
        stand(img, one, foot, x + 0.5, 4.6, BLUISH[0])
    return img


def potato(stage, v):
    if stage == 0:
        return sown(v, TUBER)
    if stage == 1:
        return sprout(v, GREEN, 4.4)
    img = Image.new("RGBA", (C, C))
    tones = GREEN if stage < 4 else hexed("3a3c1a", "5c5c24", "84823a", "a8a24c", "ccc26c", "ece4a0")
    big = {2: 0.8, 3: 1.0, 4: 0.92}[stage]
    for i, (x, foot) in enumerate(PAIR):
        way = 1 if (i + v) % 2 else -1
        one = Image.new("RGBA", (C, C))
        for turn, up, long, light in ((-24, 5, 5.2, 1.9), (28, 5, 5.2, 1.7), (-84, 2, 6, 2.3), (86, 2, 6, 2.0), (-58, 4, 5.4, 2.9), (62, 4, 5.4, 2.6), (4, 3.5, 4.8, 3.3))[2 if stage == 2 else 0:]:
            lay(one, lambda two: blade(two, x + 0.5, foot - up * big, turn * way, long * big, 3.9 * big, tones, light, turn * way * 0.25))
        if stage == 3 and (i + v) % 2 == 0:                       # small pale flowers
            for a, b in ((-2, -9), (2, -8)):
                for dx, dy, tone in ((0, -1, 5), (-1, 0, 5), (1, 0, 3), (0, 1, 3)):
                    put(one, round(x + a) + dx, round(foot + b) + dy, PETAL[tone])
                put(one, round(x + a), round(foot + b), STRAW[4])
        stand(img, one, foot, x + 0.5, 6, tones[0])
        if stage == 4:                                            # potatoes beside it, half in the ridge
            for a, b, wide in ((-3.2 * way, -0.8, 2.7), (2.6 * way, 0, 2.3)):
                lay(img, lambda two: (ball(two, x + 0.5 + a, foot + b, wide, wide * 0.8, TUBER, 0.3), outline(two, TUBER[0])), 0.5)
                put(img, round(x + a), round(foot + b), TUBER[2])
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


def pumpkin(stage, v, fruit=GOURD, ribs=True):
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
        (gourd if ribs else melon_ball)(img, 16 + flip * 0.5, 25.4, 7.6, 5.8, fruit)
        layer(img, lambda one: ball(one, 16 - flip * 7, 30, 3, 1.8, GREEN, -0.2), GREEN[0])
    return img


def melon_ball(img, cx, cy, rx, ry, tones=MELON):
    """A melon: dark stripes that follow its curve."""
    def body(one):
        for x in range(math.floor(cx - rx), math.ceil(cx + rx) + 1):
            for y in range(math.floor(cy - ry), math.ceil(cy + ry) + 1):
                dx, dy = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
                if dx * dx + dy * dy > 1:
                    continue
                turn = dx / max(0.25, math.sqrt(1 - dy * dy * 0.95))
                stripe = math.sin(turn * 8.5 + math.sin(y * 1.9) * 0.5) > 0.35
                put(one, x, y, pick(tones, max(1, min(5, 3.7 - 1.2 * dx - 1.4 * dy - 1.5 * stripe))))
    layer(img, body, tones[0])
    put(img, round(cx), round(cy - ry), GREEN[4]); put(img, round(cx) + 1, round(cy - ry) - 1, GREEN[3])


def melon(stage, v):
    return pumpkin(stage, v, MELON, False)


# Plants that stand clear of each other (after the owner's look at the first ones): two or three to a
# tile, every leaf with a lit and a shaded half, a thin shadow where one leaf lies on another, and one
# dark line round the whole plant instead of one round each leaf.

PAIR = ((11.5, 22.5), (20.5, 30))
THREE = ((10.5, 22), (21, 24.5), (14, 30.5))
LINE = ((11.5, 27.5), (20.5, 29))                         # tall ones: one line to a tile, the furrow stays open


def dim(img, x, y, by):
    if 0 <= x < img.width and 0 <= y < img.height:
        r, g, b, a = img.getpixel((x, y))
        if a == 255:
            img.putpixel((x, y), (round(r * by), round(g * by), round(b * by), a))


def lay(img, draw, by=0.6):
    """Puts a part on top; what it touches gets darker, so it stands clear of it."""
    one = Image.new("RGBA", img.size)
    draw(one)
    solid = {(x, y) for x in range(one.width) for y in range(one.height) if one.getpixel((x, y))[3]}
    for spot in {(x + a, y + b) for x, y in solid for a, b in ((-1, 0), (1, 0), (0, -1), (0, 1), (1, 1))} - solid:
        dim(img, *spot, by)
    img.alpha_composite(one)


def stand(img, plant, foot, x, wide, ink):
    """A finished plant takes its place: shadow on the soil and on what stands behind, a line round it."""
    shade(img, x + 1, foot, wide, 2.2, 84)
    outline(plant, ink)
    lay(img, lambda one: one.alpha_composite(plant), 0.55)


def blade(img, x, y, turn, long, wide, tones, light=3.0, bend=0.0, rib=True):
    """A leaf: it may bend over; the half that faces up is light, the other in shade, a rib between."""
    a = math.radians(turn)
    points = []
    steps = max(4, round(long * 3))
    px, py = x, y
    for i in range(steps + 1):
        t = i / steps
        points.append((px, py, t, a + math.radians(bend) * t))
        px += math.sin(a + math.radians(bend) * t) * long / steps
        py -= math.cos(a + math.radians(bend) * t) * long / steps
    for gx in range(math.floor(x - long - wide), math.ceil(x + long + wide) + 1):
        for gy in range(math.floor(y - long - wide), math.ceil(y + long + wide) + 1):
            cx, cy = gx + 0.5, gy + 0.5
            qx, qy, t, way = min(points, key=lambda q: (q[0] - cx) ** 2 + (q[1] - cy) ** 2)
            half = max(0.5, wide / 2 * math.sin(math.pi * min(1, 0.12 + t * 0.86)) ** 0.7)
            d = math.hypot(cx - qx, cy - qy)
            if d > half:
                continue
            off = (cx - qx) * math.cos(way) + (cy - qy) * math.sin(way)
            off *= -1 if math.sin(way) >= 0 else 1                        # above the rib is positive
            if abs(math.sin(way)) < 0.25:
                off = -(cx - qx)
            tone = light + 0.9 * t - 0.3 + (0.7 if off > 0.3 else -0.8 if off < -0.3 else 0)
            if rib and wide >= 3.4 and abs(off) <= 0.5 and 0.1 < t < 0.85:
                tone = light + 1.5
            put(img, gx, gy, tones[max(1, min(5, round(tone)))])


def corn(stage, v):
    if stage == 0:
        return sown(v, STRAW)
    if stage == 1:
        return sprout(v, LEAFY, 7)
    img = Image.new("RGBA", (C, C))
    tall = {2: 9, 3: 16, 4: 18}[stage]
    for i, (x, foot) in enumerate(LINE):
        x, foot = round(x), round(foot)
        high = tall + round(rnd(i, v, 9) * 2) - 1
        way = 1 if (i + v) % 2 else -1
        one = Image.new("RGBA", (C, C))
        for k in range(high):                                     # a stem two wide, with joints
            for d, tone in ((0, 4), (1, 2)):
                put(one, x + d, foot - k, LEAFY[tone - (k % 5 == 4)])
        for k, at in enumerate((0.2, 0.46, 0.7) if stage > 2 else (0.2, 0.7)):
            for side in (-way, way):
                up = foot - round(high * at) - (2 if side == way else 0)
                lay(one, lambda two: blade(two, x + 0.5 + side * 0.5, up, side * 30, 8 - 0.7 * k, 2.8, GREEN, 2.0 + 0.7 * k, side * 100))
        if stage > 2:
            for a, b, tone in ((0, 0, 3), (1, 0, 2), (0, -1, 4), (0, -2, 5), (0, -3, 4), (-1, -1, 4), (-2, -2, 4), (-3, -2, 3), (2, -1, 3), (3, -2, 3), (1, -2, 3)):
                put(one, x + a, foot - high + b, STRAW[tone])
        if stage == 4:
            for up, side in ((11, way), (6, -way)):
                def cob(two):
                    for k in range(7):
                        for a in ((0, 1, 2) if 0 < k < 6 else (1,)):
                            corn_ = STRAW[(5, 4, 3)[a] - (1 if (k + a) % 2 else 0)]
                            put(two, x + (1 + a if side > 0 else -3 + a), foot - up + 3 - k, corn_ if k > 2 else LEAFY[(5, 3, 2)[a]])
                lay(one, cob, 0.45)
        stand(img, one, foot, x + 0.5, 5.5, GREEN[0])
    return img


def tomato(stage, v):
    if stage == 0:
        return sown(v, CREAM)
    if stage == 1:
        return sprout(v, GREEN, 5.5)
    img = Image.new("RGBA", (C, C))
    high = {2: 7, 3: 13, 4: 14}[stage]
    for i, (x, foot) in enumerate(LINE):
        x, foot = round(x), round(foot)
        way = 1 if (i + v) % 2 else -1
        one = Image.new("RGBA", (C, C))
        if stage > 2:                                             # the stick it climbs on
            for k in range(high + 4):
                put(one, x, foot - k, WOOD[4 - (k % 4 == 3)]); put(one, x + 1, foot - k, WOOD[2])
        for k in range(4 if stage > 2 else 2):
            up = foot - 1 - round(high * (0.1 + 0.25 * k if stage > 2 else 0.15 + 0.4 * k))
            for side in (-way, way):
                lay(one, lambda two: blade(two, x + 0.5, up - (side == way), side * (88 - 9 * k), 5.8 - 0.5 * k, 3.8, GREEN, 1.6 + 0.55 * k, side * 25))
        lay(one, lambda two: blade(two, x + 0.5, foot - high + 2, way * 8, 4.5, 3.4, GREEN, 3.2))
        if stage == 3:
            for a, b in ((-3, -4), (3, -7), (-2, -10)):
                for dx, dy in ((0, -1), (-1, 0), (1, 0), (0, 1)):
                    put(one, x + a * way + dx, foot + b + dy, STRAW[5 if dy < 1 else 3])
                put(one, x + a * way, foot + b, ORANGE[3])
        if stage == 4:
            for a, b, r in ((-3, -2.5, 2.2), (3.4, -5, 2.2), (-2.6, -8.5, 2.0), (2.6, -11, 1.7)):
                fx, fy = x + 0.5 + a * way, foot + b
                lay(one, lambda two: ball(two, fx, fy, r, r, RED, 0.5), 0.45)
                put(one, int(fx), int(fy - r), GREEN[5]); put(one, int(fx) + 1, int(fy - r), GREEN[3])
        stand(img, one, foot, x + 0.5, 5.5, GREEN[0])
    return img


def cabbage(stage, v):
    if stage == 0:
        return sown(v, GREEN)
    if stage == 1:
        return sprout(v, LEAFY, 4.6)
    img = Image.new("RGBA", (C, C))
    size = {2: 3.2, 3: 4.3, 4: 4.8}[stage]
    for i, (x, foot) in enumerate(PAIR):
        x += round(rnd(i, v, 12) * 1.4 - 0.7)
        one = Image.new("RGBA", (C, C))
        for turn, light in ((-28, 2.0), (30, 1.8), (-84, 2.8), (86, 2.4), (-124, 3.2), (126, 2.7), (180, 3.0)):  # the outer leaves lie open
            lay(one, lambda two: blade(two, x + 0.5, foot - size * 0.55, turn, size + (0.4 if abs(turn) < 100 else -1.0), size * 1.05, BLUISH, light))
        if stage > 2:
            def head(two):
                r = size * 0.72
                ball(two, x + 0.4, foot - size * 0.85, r, r * 0.95, LEAFY if stage == 4 else BLUISH, 0.3)
            lay(one, head, 0.5)
            tones = LEAFY if stage == 4 else BLUISH
            for k in range(round(size * 1.1)):                    # two wrapped leaves, each a light edge over a dark one
                a, b = round(x - size * 0.5) + k, round(foot - size * 1.15 + math.sin(k * 0.8) * -1.2)
                put(one, a, b, tones[5]); put(one, a, b + 1, tones[2])
            for k in range(3):
                put(one, round(x + size * 0.25) - k // 2, round(foot - size * 0.6) + k - 1, tones[2])
        stand(img, one, foot, x + 0.5, size + 1.6, BLUISH[0])
    return img


def rooty(stage, v, seed, leaves, fruit, long, wide, turns, stem=None, bend=0.5, spots=THREE):
    """Leaves in a tuft; ripe, the root or bulb sits on the ridge."""
    if stage == 0:
        return sown(v, seed)
    if stage == 1:
        return sprout(v, leaves, 5)
    img = Image.new("RGBA", (C, C))
    size = {2: long * 0.65, 3: long, 4: long * 0.85}[stage]
    for i, (x, foot) in enumerate(spots):
        x += round(rnd(i, v, 6) * 2 - 1)
        one = Image.new("RGBA", (C, C))
        base = foot - (4 if stage == 4 else 0)
        for n, turn in enumerate(turns[-3:] if stage == 2 else turns):   # from the back to the front
            light = 1.9 + 1.5 * n / len(turns)
            lay(one, lambda two: blade(two, x + 0.5, base, turn if not v else -turn, size - abs(turn) * 0.02, wide, leaves, light, turn * bend * (-1 if v else 1)))
            if stem:
                a = math.radians(turn if not v else -turn)
                for k in range(round(size * 0.6)):
                    put(one, math.floor(x + 0.5 + math.sin(a) * k), math.floor(base - math.cos(a) * k), stem[4 if n % 2 else 3])
        if stage == 4:
            lay(one, lambda two: ball(two, x + 0.5, foot - 1.6, 3.3, 3.0, fruit, 0.35), 0.45)
            if fruit is SKIN:                                     # the stripes of an onion
                for d, tone in ((-2, 5), (0, 2), (2, 1)):
                    put(one, math.floor(x + 0.5 + d), round(foot - 2), fruit[tone]); put(one, math.floor(x + 0.5 + d * 0.8), round(foot - 3), fruit[tone])
        stand(img, one, foot, x + 0.5, 4.6, leaves[0])
    return img


def onion(stage, v):
    return rooty(stage, v, SKIN, BLUISH, SKIN, 10, 1.8, (-10, 26, -34, 8), None, 0.9, LINE)


def beetroot(stage, v):
    return rooty(stage, v, BEET, GREEN, BEET, 7.6, 3.7, (-14, 22, -62, 64, 3), BEET)


def strawberry(stage, v):
    if stage == 0:
        return sown(v, RED)
    if stage == 1:
        return sprout(v, GREEN, 4)
    img = Image.new("RGBA", (C, C))
    big = {2: 0.75, 3: 1.0, 4: 1.0}[stage]
    for i, (x, foot) in enumerate(PAIR):
        way = 1 if (i + v) % 2 else -1
        one = Image.new("RGBA", (C, C))
        for turn, long, light in ((-30, 6, 2.0), (34, 6, 1.8), (-76, 6.2, 2.6), (80, 6.2, 2.3), (2, 5.6, 3.1), (-122, 4.6, 3.3), (126, 4.6, 2.8)):
            lay(one, lambda two: blade(two, x + 0.5, foot - 3.2 * big, turn * way, long * big, 4.0 * big, GREEN, light, turn * way * 0.15))
        for a, b in ((-3.4, -1.4), (3, -2.6), (0, 0)) if stage > 2 else ():
            fx, fy = round(x + a * way), round(foot + b) - 1
            if stage == 3:
                def star(two):
                    for dx, dy, tone in ((0, -1, 5), (-1, 0, 5), (1, 0, 4), (0, 1, 4), (-1, -1, 4), (1, 1, 2)):
                        put(two, fx + dx, fy + dy, PETAL[tone])
                    put(two, fx, fy, STRAW[4])
                lay(one, star)
            else:
                def berry(two):
                    for dx, dy, tone in ((-1, -1, 4), (0, -1, 4), (1, -1, 3), (-1, 0, 4), (0, 0, 3), (1, 0, 2), (0, 1, 2), (1, 1, 1), (2, -1, 2), (2, 0, 1)):
                        put(two, fx + dx, fy + dy, RED[tone])
                    put(two, fx, fy, STRAW[4])
                    put(two, fx, fy - 2, GREEN[5]); put(two, fx + 1, fy - 2, GREEN[4])
                lay(one, berry, 0.45)
        stand(img, one, foot, x + 0.5, 6, GREEN[0])
    return img


def rice(stage, v):
    if stage == 0:
        return sown(v, CREAM)
    if stage == 1:
        return sprout(v, LEAFY, 6)
    img = Image.new("RGBA", (C, C))
    tall = {2: 7, 3: 10.5, 4: 10.5}[stage]
    green = LEAFY if stage < 4 else hexed("4a4a22", "74742e", "9c963e", "bcb258", "d6cc7c", "ece6ac")
    husk = {2: None, 3: LEAFY, 4: hexed("6a4a1c", "a07a30", "c8a048", "e4c46c", "f6e29c", "fff8d8")}[stage]
    for i, (x, foot) in enumerate(LINE):
        x += round(rnd(i, v, 6) * 2 - 1)
        one = Image.new("RGBA", (C, C))
        for turn, light in ((-16, 1.8), (18, 1.6), (-44, 2.6), (46, 2.2), (2, 3.0))[:3 if stage == 2 else 5]:
            lay(one, lambda two: blade(two, x + 0.5, foot, turn, tall * (1 - abs(turn) * 0.004), 1.7, green, light, turn * 1.2, False), 0.7)
        if husk:                                                  # the heads hang over, grain by grain
            for turn in (-20, 24) if i % 2 == v else (-24, 14):
                side = -1 if turn < 0 else 1

                def head(two):
                    px, py = x + 0.5 + side * 1.5, foot - tall * 0.92
                    for k in range(6):
                        gx, gy = math.floor(px + side * (k * 0.75)), math.floor(py - 1.2 + (k - 1) ** 2 * 0.24)
                        put(two, gx, gy, husk[5 if k % 2 == 0 else 4]); put(two, gx + 1, gy, husk[3]); put(two, gx, gy + 1, husk[3 if k % 2 == 0 else 2])
                lay(one, head, 0.5)
        stand(img, one, foot, x + 0.5, 4.8, green[0] if stage < 4 else GREEN[0])
    return img


# --- Flowers ---------------------------------------------------------------------------------

BLOOMS = {   # colours of the petals, dark to light, and of the middle
    "sunflower": (hexed("6a3a10", "a8641a", "e09a24", "f8c438", "ffe474", "fff6c4"), WOOD),
    "tulip": (hexed("5c1230", "9c2048", "d43c5c", "f0687c", "fca0a4", "ffdcd8"), STRAW),
    "rose": (hexed("4c0c1c", "861828", "b82834", "dc4848", "f07c70", "fcc0b0"), RED),
    "lavender": (hexed("33265e", "543e92", "7a5cc0", "a084dc", "c8b0f0", "ece0fc"), PETAL),
    "poppy": (hexed("6a1408", "a8280e", "e04a1c", "f8763c", "fca870", "ffdcb8"), hexed("16101c", "201828", "2c2234", "3c3044", "54465c", "74647c")),
    "iris": (hexed("1c2a6a", "2e469c", "4a6ccc", "7698e8", "aac4f8", "e0ecff"), STRAW),
}


def bloom(img, kind, x, y, big=1.0):
    """One flower head, seen half from above."""
    petals, middle = BLOOMS[kind]

    def head(one):
        if kind == "sunflower":
            for k in range(10):
                a = k * math.tau / 10
                for d in (2.2, 3.2, 4.0):
                    put(one, round(x + math.cos(a) * d * big), round(y + math.sin(a) * d * 0.85 * big), pick(petals, 4.2 - math.sin(a) * 0.9 - math.cos(a) * 0.6))
            ball(one, x + 0.5, y + 0.5, 2.3 * big, 2.0 * big, middle, -0.8)
        elif kind == "tulip":
            for a, b, tone in ((-2, -2, 4), (0, -3, 5), (2, -2, 3), (-2, -1, 4), (-1, -2, 4), (0, -2, 4), (1, -2, 3), (-1, -1, 4), (0, -1, 3), (1, -1, 3), (2, -1, 2),
                               (-2, 0, 3), (-1, 0, 3), (0, 0, 3), (1, 0, 2), (2, 0, 1), (-1, 1, 2), (0, 1, 2), (1, 1, 1)):
                put(one, x + a, y + b, petals[tone])
        elif kind == "rose":
            ball(one, x + 0.5, y, 2.9 * big, 2.6 * big, petals)
            for a, b, tone in ((0, -1, 1), (1, -1, 1), (1, 0, 1), (0, 0, 5), (-1, 0, 4), (-1, 1, 1), (0, 1, 2)):
                put(one, x + a, y + b, petals[tone])
        elif kind == "lavender":
            for k in range(6):
                for a in (-1, 0, 1):
                    if abs(a) and k in (0,):
                        continue
                    put(one, x + a, y - 3 + k, petals[(5 if a < 0 else 4 if a == 0 else 2) - (k % 2)])
        elif kind == "poppy":
            for a, b, r in ((-1.4, 0, 2), (1.6, 0, 2), (0, -1.4, 2), (0, 1.2, 2)):
                ball(one, x + 0.5 + a * big, y + 0.5 + b * big, r * big, r * 0.85 * big, petals, 0.3)
            put(one, x, y, middle[1]); put(one, x + 1, y, middle[2]); put(one, x, y - 1, middle[3])
        else:                                                     # iris: three petals up, three that hang
            for a, b, tone in ((0, -3, 5), (-1, -2, 4), (0, -2, 4), (1, -2, 3), (-1, -1, 4), (0, -1, 3), (1, -1, 3), (-3, 0, 4), (-2, 0, 4), (2, 0, 3), (3, 0, 2),
                               (-3, 1, 3), (-2, 1, 3), (0, 0, 2), (0, 1, 4), (0, 2, 3), (2, 1, 2), (3, 1, 1), (-1, 0, 3), (1, 0, 2)):
                put(one, x + a, y + b, petals[tone])
            put(one, x - 2, y + 0, middle[4]); put(one, x + 2, y + 0, middle[4]); put(one, x, y + 1, middle[4])
    layer(img, head, petals[0])


def flower(kind):
    def make(stage, v):
        petals = BLOOMS[kind][0]
        if stage == 0:
            return sown(v, petals)
        green = BLUISH if kind in ("lavender", "poppy", "iris") else GREEN
        if stage == 1:
            return sprout(v, green, 4.5)
        img = Image.new("RGBA", (C, C))
        high = {"sunflower": 15, "tulip": 9, "rose": 9, "lavender": 9, "poppy": 10, "iris": 10}[kind] - (5 if stage == 2 else 0)
        narrow = kind in ("lavender", "iris", "tulip")
        for i, (x, foot) in enumerate(PAIR if kind == "sunflower" else THREE):
            x, foot = round(x + rnd(i, v, 14) * 1.6 - 0.8), round(foot)
            top = foot - high - round(rnd(i, v, 15) * 1.6)
            one = Image.new("RGBA", (C, C))
            for k in range(foot - top):                           # the stem, light on one side
                put(one, x, foot - k, green[4 if k % 4 else 3])
                if kind in ("sunflower", "rose") and k < high * 0.7:
                    put(one, x + 1, foot - k, green[2])
            if narrow:                                            # long leaves from the ground
                parts = [(-26, 0, 7.5, 2.4, 2.2, 0.5), (30, 0, 7.5, 2.4, 1.9, 0.5), (-58, 0, 6, 2.4, 3.1, 0.6), (62, 0, 6, 2.4, 2.6, 0.6)]
            else:                                                 # broad ones in pairs up the stem
                parts = [(-78, 1, 5.4, 3.5, 2.4, 0.2), (80, 2, 5.4, 3.5, 2.0, 0.2)]
                parts += [(-66, 5, 4.6, 3.2, 3.0, 0.3), (68, 6, 4.6, 3.2, 2.6, 0.3)] if stage > 2 else []
                parts += [(-60, 9, 3.8, 2.8, 3.4, 0.3), (62, 9, 3.8, 2.8, 2.9, 0.3)] if kind == "sunflower" and stage > 2 else []
            for turn, up, long, wide, light, bend in parts:
                turn = -turn if (i + v) % 2 else turn
                lay(one, lambda two: blade(two, x + 0.5, foot - up, turn, long * (0.8 if stage == 2 else 1), wide, green, light, turn * bend))
            if stage == 2:
                put(one, x, top, green[5])
            if stage == 3:                                        # a bud that shows its colour
                for a, b, tone in ((-1, 0, 4), (0, 0, 3), (1, 0, 2), (0, 1, 2)):
                    put(one, x + a, top + b, green[tone])
                for a, b, tone in ((-1, -1, 4), (0, -1, 4), (1, -1, 2), (0, -2, 5), (0, -3, 4)):
                    put(one, x + a, top + b, petals[tone])
            stand(img, one, foot, x + 0.5, 4.6, green[0])
            if stage == 4:
                bloom(img, kind, x, top)
        return img
    return make


FLOWERS = list(BLOOMS)
ROWS = [wheat, carrot, potato, pumpkin, corn, tomato, cabbage, onion, beetroot, strawberry, melon, rice] + [flower(kind) for kind in FLOWERS]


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
    more_icons(out, pouch)
    return out


def more_icons(out, pouch):
    new = lambda: Image.new("RGBA", (T, T))
    grain = ((11, 13), (13.5, 10.5), (8, 13.4))
    for name, colour in (("corn", STRAW), ("tomato", RED), ("cabbage", LEAFY), ("onion", SKIN), ("beetroot", BEET), ("strawberry", RED), ("melon", MELON), ("rice", CREAM)):
        out[name + "_seeds"] = pouch(colour, grain)
    out["corn_seeds"] = pouch(STRAW, ())                          # flat kernels with a pale tip
    for x, y in ((8, 11), (12, 12), (10, 8)):
        layer(out["corn_seeds"], lambda one: [put(one, x + i, y + j, CREAM[4] if j == 2 and i == 1 else STRAW[4 - (i + j) // 2]) for i in range(3) for j in range(3) if (i, j) not in ((0, 2), (2, 2))], STRAW[0])
    out["rice_seeds"] = pouch(LEAFY, ())                          # a spilled heap of small grains
    heap = {(x, y) for y, (a, b) in zip(range(9, 15), ((11, 12), (10, 13), (9, 14), (8, 14), (7, 15), (7, 15))) for x in range(a, b)}
    layer(out["rice_seeds"], lambda one: [put(one, x, y, CREAM[(2 if (x + 2 * y) % 5 == 0 else 5 if (x + y) % 3 else 4) - (x > 12)]) for x, y in heap], SACK[0])
    out["strawberry_seeds"] = pouch(RED, ())                      # young plants in the pouch
    for turn in (-40, 5, 45):
        layer(out["strawberry_seeds"], lambda one: leaf(one, 11, 13, turn, 5, 3, GREEN), GREEN[0])
    for kind in FLOWERS:                                          # seeds in a paper bag, with the flower on it
        a = out[kind + "_seeds"] = new()

        def bag(one):
            for x in range(2, 14):
                for y in range(1, 15):
                    put(one, x, y, CREAM[(5 if x < 4 else 4 if x < 11 else 3) - (1 if y > 12 else 0)])
                put(one, x, 3, CREAM[2]); put(one, x, 1, CREAM[5])
        layer(a, bag, CREAM[0])
        layer(a, lambda one: stalk(one, 7, 13, 7, 9, 0.0, GREEN), GREEN[1])
        bloom(a, kind, 7, 8, 0.8)
        # the cut flower: long stem, leaf, big head
        a = out[kind] = new()
        layer(a, lambda one: stalk(one, 3, 14, 9, 7, 0.0, GREEN), GREEN[0])
        layer(a, lambda one: leaf(one, 5, 12, 82, 6, 3, GREEN), GREEN[0])
        if kind == "lavender":
            for x, y in ((6, 6), (12, 7), (9, 4)):
                layer(a, lambda one: stalk(one, 5, 12, x, y + 2, 0.0, GREEN), GREEN[0])
                bloom(a, kind, x, y)
        else:
            bloom(a, kind, 10, 5, 1.2)
    a = out["corn"] = new()

    def cob(one):
        for i in range(26):
            t = i / 25
            ball(one, 4.4 + 7.4 * t, 11.4 - 7.4 * t, 2.9 - 1.5 * t ** 3, 2.9 - 1.5 * t ** 3, STRAW, 0.2)
        for x in range(16):
            for y in range(16):
                if one.getpixel((x, y))[3] and (x + y) % 2 == 0 and (x - y) % 4 == 0:
                    put(one, x, y, STRAW[2])
    layer(a, cob, STRAW[0])
    for x, y, turn in ((5, 14, 20), (3, 12, 62), (2, 13, 40)):
        layer(a, lambda one: leaf(one, x, y, turn, 8, 3.4, LEAFY), GREEN[0])
    a = out["roasted_corn"] = out["corn"].copy()
    for x in range(16):
        for y in range(16):
            c = a.getpixel((x, y))
            if c[:3] in STRAW[2:]:
                tone = STRAW.index(c[:3])
                a.putpixel((x, y), (CRUST[max(1, tone - 2)] if (x - y) % 5 < 2 or rnd(x, y, 3) > 0.8 else CRUST[tone]) + (255,))
    a = out["tomato"] = new()
    layer(a, lambda one: ball(one, 8, 9, 5.8, 5.2, RED, 0.2), RED[0])
    layer(a, lambda one: [leaf(one, 7.5, 5, turn, 4, 2, GREEN) for turn in (-100, 100, -150, 150)] + [stalk(one, 8, 5, 8, 2, 0.0, GREEN)], GREEN[0])
    a = out["cabbage"] = new()
    for turn in (-75, 78, -120, 118):
        layer(a, lambda one: leaf(one, 7.5, 9.5, turn, 7, 6, BLUISH), BLUISH[0])
    layer(a, lambda one: ball(one, 7.8, 8, 5.4, 5.2, LEAFY, 0.3), LEAFY[0])
    for path in (((4, 9), (5, 8), (6, 7), (7, 7), (8, 6), (9, 5)), ((8, 12), (8, 11), (9, 10), (10, 9), (11, 8))):
        for x, y in path:
            put(a, x, y, LEAFY[5]); put(a, x, y + 1, LEAFY[2])
    a = out["onion"] = new()
    layer(a, lambda one: (line(one, 7, 5, 6, 1, LEAFY, 3), line(one, 8, 5, 9, 1, LEAFY, 4), line(one, 8, 4, 11, 2, LEAFY, 2)), GREEN[0])
    layer(a, lambda one: (ball(one, 8, 9.4, 5.6, 4.6, SKIN, 0.2), ball(one, 8, 5.6, 1.9, 1.8, SKIN)), SKIN[0])
    for x, ys in ((5, (7, 8, 9, 10, 11)), (8, (6, 7, 11, 12)), (11, (7, 8, 9, 10))):
        for y in ys:
            put(a, x, y, SKIN[2 if x < 10 else 1])
    for x in (7, 9):
        put(a, x, 14, SKIN[1])
    a = out["beetroot"] = new()
    for turn in (-32, 34, 2):
        layer(a, lambda one: leaf(one, 7.5, 6, turn, 6, 3, GREEN), GREEN[0])
    for x, y in ((7, 5), (6, 4), (8, 5), (9, 4), (7, 3)):
        put(a, x, y, BEET[4])
    layer(a, lambda one: (ball(one, 8, 9, 4.9, 4.1, BEET, 0.2), ball(one, 8.3, 13, 1.1, 1.9, BEET, -0.5)), BEET[0])
    a = out["strawberry"] = new()

    def berry(one):
        for i in range(12):
            t = i / 11
            ball(one, 8, 7 + 5.6 * t, 5.2 * (1 - t) ** 0.6 + 0.6, 2.6, RED, 0.2)
        for x, y in ((5, 7), (8, 8), (11, 7), (6, 10), (10, 10), (8, 12)):
            put(one, x, y, STRAW[4])
    layer(a, berry, RED[0])
    layer(a, lambda one: [leaf(one, 7.5, 4, turn, 5, 2.6, GREEN) for turn in (-95, 95, -140, 140, 0)], GREEN[0])
    a = out["melon"] = new()
    melon_ball(a, 7.2, 8, 6.3, 5.6)

    def slice_(one):                                              # a slice in front, red inside
        for y in range(8, 15):
            for x in range(6, 16):
                d = math.hypot(x + 0.5 - 11, (y - 8) * 1.0)
                if d < 5.2:
                    put(one, x, y, MELON[3] if d > 4.4 else CREAM[4] if d > 3.6 else RED[4 if x < 10 else 3])
        put(one, 9, 10, WOOD[0]); put(one, 12, 9, WOOD[0]); put(one, 11, 11, WOOD[0])
    layer(a, slice_, MELON[0])
    a = out["rice"] = new()
    for i, (lean, top) in enumerate(((-4, 4), (4, 4), (0, 2))):
        def stem(one):
            line(one, 7, 14, 7 + lean, top + 2, LEAFY, 2, 4)
            for k in range(6):
                x = 7 + lean + round((lean or 1.5) * 0.22 * k)
                put(one, x, top + k, CREAM[5]); put(one, x + 1, top + k, CREAM[3 + k % 2])
        layer(a, stem, SACK[0])
    layer(a, lambda one: line(one, 5, 11, 9, 11, STRAW, 3, 2), STRAW[0])
    a = out["rice_bowl"] = out["pumpkin_soup"].copy()

    def heap(one):
        ball(one, 8, 5.4, 5.4, 3.6, CREAM, 0.6)
        for x in range(3, 13):
            for y in range(2, 9):
                if one.getpixel((x, y))[3] and rnd(x, y, 9) > 0.72:
                    put(one, x, y, CREAM[3])
    layer(a, heap, CREAM[0])
    for x, y, c in ((7, 3, GREEN[4]), (8, 4, GREEN[3]), (10, 5, ORANGE[3]), (5, 5, ORANGE[3]), (9, 3, RED[3])):
        put(a, x, y, c)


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
