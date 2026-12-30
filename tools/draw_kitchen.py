"""Draws the kitchen (2.9): cooking pot, oven, drying rack, and a picture for every meal. All original.

Usage (from the project folder):   python tools/draw_kitchen.py      Requires Pillow and numpy.
Run it after draw_keeping.py, before build_icons.py. It writes:
  assets/art/kitchen.png   32 px cells, the tile at the bottom in the middle. Rows:
                           pot over a fire (4 pictures), oven (4 pictures), drying rack: empty, then
                           meat, fish and fruit, each 1 to 4 pieces fresh and 1 to 4 pieces dry
  tools/icons/             these three, the meals and what keeps
"""
import math
import os

from PIL import Image

from draw_cave_plants import CREAM, ball, layer, leaf
from draw_crops import GREEN, SHADOW, STRAW, WOOD
from draw_deep_things import put
from draw_deeps import ICONS
from draw_holes import hexed, pick, rnd
from draw_keeping import DARK, HONEY, MILK, STONE, YOLK, ground, smaller
from generate_art import OUT

C, T = 32, 16
CLAY = hexed("3e1a16", "6e3426", "a05038", "c4704e", "e0966e", "f6c49c")
BOWL = hexed("30180f", "57301a", "85502a", "ac7440", "cc9860", "ecc490")
CHINA = hexed("38405c", "7884a4", "a8b4cc", "d0d8e6", "eef2f8", "ffffff")
BLUE = hexed("182448", "2c4680", "4068a8", "6290cc", "94bce4", "d0e8fa")
IRON = hexed("16161e", "2a2c38", "424654", "626878", "8c94a2", "c0c8d0")
CRUST = hexed("4a200c", "8a4a18", "bc7626", "dca044", "f2c878", "fdeab8")
BROWN = hexed("28100c", "4c2214", "74381e", "985430", "ba7848", "dca878")
MEAT = hexed("4a1018", "842630", "b4403c", "d8685c", "f0a08c", "fcd0bc")
FISH = hexed("20344c", "40607c", "6c90a8", "9cbccc", "ccdfe6", "f4fafa")
RED = hexed("4e0c10", "8c1c1a", "c4341e", "e85c34", "f89468", "fecca8")
ORANGE = hexed("5c2408", "a44c10", "dc7a1c", "f8a43c", "fcca74", "fff0c0")
CREAMY = hexed("6c5434", "b49868", "dcc494", "f0e0b8", "faf2d8", "fffdf2")
BEET = hexed("38081e", "6c1238", "a02456", "cc4a7c", "e888a8", "fcc8d8")
OLIVE = hexed("282a10", "4c501c", "74782c", "9ca044", "c4c46c", "e8e6a8")
PURPLE = hexed("1e1038", "3c2468", "5e3c96", "8460be", "b090dc", "dcc8f4")
ROT = hexed("1c1e14", "34381e", "50542a", "707040", "94905c", "b8b488")


# --- What you cook on ---------------------------------------------------------------------------

def fire(img, cx, foot, step, wide=3.4, tall=7):
    """Tongues of flame that lick up, from red outside to pale inside."""
    tones = hexed("8a1c14", "d8401c", "f47c20", "fcb834", "fee878")
    for x in range(math.floor(cx - wide), math.ceil(cx + wide) + 1):
        for y in range(foot - tall - 1, foot + 1):
            u = (x + 0.5 - cx) / wide
            high = tall * (1 - abs(u) ** 1.6) * (0.72 + 0.28 * math.sin(x * 1.9 + step * math.pi / 2))
            up = foot - y
            if abs(u) < 1 and up < high:
                heat = (1 - up / max(1, high)) * 3.2 + (1 - abs(u)) * 1.6
                put(img, x, y, tones[max(0, min(4, int(heat)))])


def pot(step):
    img = Image.new("RGBA", (C, C))
    ground(img, 17, 29.4, 9.4, 2.4)
    for x, y in ((9, 28), (12, 29), (16, 30), (20, 29), (22, 28)):
        layer(img, lambda one: ball(one, x + 0.5, y, 2.0, 1.6, STONE), STONE[0])
    fire(img, 16, 28, step, 4.6, 6)

    def legs(one):
        for t in range(24):
            for x0, x1 in ((15.5, 7.5), (16.5, 24.5)):
                x = x0 + (x1 - x0) * t / 23
                put(one, int(x), 6 + t, WOOD[4 if x1 < 16 else 3]); put(one, int(x) + 1, 6 + t, WOOD[2])
        for x in (14, 15, 16, 17):
            put(one, x, 7, STRAW[3 if x < 16 else 2]); put(one, x, 8, STRAW[2])
        put(one, 14, 5, WOOD[4]); put(one, 17, 5, WOOD[3]); put(one, 13, 4, WOOD[4]); put(one, 18, 4, WOOD[3])
    layer(img, legs, WOOD[0])
    for y in range(9, 14):
        put(img, 16, y, IRON[4 if y % 2 else 1])
    for i in range(13):                                             # the handle
        a = math.pi * i / 12
        put(img, round(15.5 - math.cos(a) * 5), round(17 - math.sin(a) * 3.6), IRON[3])

    def kettle(one):
        for y in range(16, 26):
            t = (y - 16) / 9
            wide = 5.4 + 1.3 * math.sin(min(1, t * 1.25) * math.pi) - (2.4 * max(0, t - 0.7) / 0.3)
            for x in range(8, 24):
                u = (x + 0.5 - 16) / wide
                if abs(u) <= 1:
                    tone = 3.2 - 1.5 * u - 1.0 * t + (1.2 if -0.62 < u < -0.38 and 0.15 < t < 0.7 else 0)
                    put(one, x, y, pick(IRON, max(1, min(5, tone))))
        for x in range(10, 22):
            for y in (15, 16):
                put(one, x, y, IRON[4 if y == 15 and x < 18 else 3])
    layer(img, kettle, IRON[0])
    for x in range(11, 21):                                         # soup, bubbling
        put(img, x, 15, ORANGE[2 if (x + step) % 4 else 4]); put(img, x, 16, ORANGE[3 if (x * 3 + step) % 5 else 5])
    for i, (x, y) in enumerate(((13, 11), (18, 9), (15, 6))):       # steam
        img.putpixel((x + (step + i) % 2, y - step % 3), (255, 255, 255, 120))
        img.putpixel((x + (step + i + 1) % 2, y - 1 - step % 3), (255, 255, 255, 70))
    return img


def oven(step):
    img = Image.new("RGBA", (C, C))
    ground(img, 17.5, 29.4, 10.6, 2.4)

    def base(one):
        for x in range(7, 25):
            for y in range(24, 31):
                row, part = divmod(y - 24, 3)
                seam = part == 2 or (x + row * 3) % 6 == 0
                put(one, x, y, STONE[1] if seam else STONE[max(1, min(5, round(4.2 - (x - 7) / 9 - part * 0.6 + (rnd(x // 6, row, 3) - 0.5))))])
    layer(img, base, STONE[0])

    def dome(one):
        for y in range(9, 25):
            wide = 9.2 * math.sqrt(max(0.05, 1 - ((24 - y) / 15.6) ** 2.2))
            for x in range(6, 26):
                u = (x + 0.5 - 16) / wide
                if abs(u) > 1:
                    continue
                v = (24 - y) / 15
                tone = 2.6 - 1.4 * u + 1.2 * v + (rnd(x // 2, y // 2, 9) - 0.5) * 0.7
                a = math.atan2(24 - y, x + 0.5 - 16)                # bricks around the mouth
                r = math.hypot(x + 0.5 - 16, (24 - y) * 0.95)
                if 5.4 <= r < 7.6:
                    tone += -1.6 if int(a * 3.6) % 2 and abs(a * 3.6 - round(a * 3.6)) < 0.12 else 0.9 if r > 6.6 else 0.3
                put(one, x, y, pick(CLAY, max(1, min(5, tone))))
        for y in range(4, 11):                                      # chimney
            for x in range(18, 22):
                put(one, x, y, CLAY[max(1, (5 if y == 4 else 4) - (x - 18) // 1)])
    layer(img, dome, CLAY[0])
    put(img, 19, 5, DARK[0]); put(img, 20, 5, DARK[0])
    for x in range(10, 22):
        for y in range(18, 25):
            if math.hypot(x + 0.5 - 16, (24 - y) * 0.95) < 5.4:
                put(img, x, y, DARK[0 if y < 21 else 1])
    fire(img, 16, 24, step, 3.6, 4)
    for x in range(9, 23):                                          # a shelf before the mouth, with a loaf on it
        put(img, x, 25, STONE[5 if x < 17 else 4])
    for i in range(3):
        k = (step + i * 2) % 6
        img.putpixel((19 + (k // 2) % 2, max(0, 3 - k // 2)), (210, 210, 220, 110 - k * 12))
    return img


def rack(kind, many, dry):
    img = Image.new("RGBA", (C, C))
    ground(img, 17, 29.6, 10, 2)

    def frame(one):
        for x0 in (6, 24):
            for t in range(24):
                put(one, x0, 7 + t, WOOD[4 if x0 < 9 else 3]); put(one, x0 + 1, 7 + t, WOOD[2])
        for x in range(5, 27):
            put(one, x, 9, WOOD[5 if x < 20 else 4]); put(one, x, 10, WOOD[2])
            if 8 <= x < 24:
                put(one, x, 26, WOOD[3]); put(one, x, 27, WOOD[1])
        for x0 in (6, 24):                                          # lashed with rope
            for y in (8, 9, 10, 11):
                put(one, x0, y, STRAW[4 if y % 2 else 2]); put(one, x0 + 1, y, STRAW[3 if y % 2 else 1])
    layer(img, frame, WOOD[0])
    for i in range(many):
        x = 9 + i * 4
        put(img, x + 1, 11, STRAW[3]); put(img, x + 1, 12, STRAW[2])

        def piece(one):
            if kind == 0:                                           # strips of meat
                tones = BROWN if dry else MEAT
                for y in range(13, 24 - i % 2 * 2):
                    for dx in range(3):
                        bend = 1 if dry and (y // 3 + i) % 2 else 0
                        if dry and dx == 2 and y % 4 == 0:
                            continue
                        put(one, x + dx + bend * (dx < 2), y, tones[(4, 3, 2)[dx] + (0 if (y + i) % 4 else -1)])
            elif kind == 1:                                         # split fish, tail up
                tones = hexed("3a2410", "6c4a22", "9c7438", "c4a05c", "e2c88c", "f8ecc8") if dry else FISH
                for y in range(13, 24):
                    half = (1.4 if y == 13 else 0.5 if y == 14 else 1.6 * math.sin((y - 13.5) / 10.5 * math.pi) + 0.4)
                    for dx in range(-1, 4):
                        u = (dx + 0.5 - 1.5) / max(0.6, half)
                        if abs(u) <= 1:
                            put(one, x + dx, y, tones[max(1, min(5, round(3.6 - 1.3 * u - (y % 3 == 0) * 0.8)))])
                put(one, x + 1, 22, tones[0])
            else:                                                   # rings and halves on a string
                for k in range(3 - i % 2):
                    tones = ((RED, ORANGE, PURPLE, HONEY)[(i + k) % 4])
                    r = 1.35 if dry else 1.9
                    ball(one, x + 1.5, 15 + k * 3.6, r, r, tones, -0.7 if dry else 0.4)
        layer(img, piece, (0x1d, 0x16, 0x26))
    return img


# --- Meals: 16 px, the food first, then what it lies in -------------------------------------------

def bowl(tones, soup, bits, seed=1, steam=False):
    """A bowl seen a little from above. `bits`: [(x, y, colour)] or tones to scatter."""
    img = Image.new("RGBA", (T, T))

    def dish(one):
        for y in range(7, 15):
            wide = 7 * math.sqrt(max(0.02, 1 - ((y - 7) / 8.4) ** 2)) if y > 7 else 7
            for x in range(16):
                u = (x + 0.5 - 8) / wide
                if abs(u) <= 1:
                    put(one, x, y, pick(tones, max(1, min(5, 3.4 - 1.5 * u - (y - 8) * 0.22))))
        for x in range(5, 11):
            put(one, x, 14, tones[1])
        for x in range(16):
            for y in range(3, 11):
                d = ((x + 0.5 - 8) / 7) ** 2 + ((y + 0.5 - 7) / 3.4) ** 2
                if d <= 1:
                    put(one, x, y, tones[5 if y < 7 and x < 9 else 4])
                if ((x + 0.5 - 8) / 6) ** 2 + ((y + 0.5 - 7) / 2.6) ** 2 <= 1:
                    put(one, x, y, pick(soup, max(1, min(5, 3.4 - (x - 8) * 0.12 + (y - 7) * 0.35 + (rnd(x // 2, y, seed) - 0.5)))))
    layer(img, dish, tones[0])
    for x, y, c in bits:
        put(img, x, y, c)
    return img


def chunk(img, x, y, tones, r=1.5):
    layer(img, lambda one: ball(one, x, y, r, r * 0.86, tones, 0.5), tones[0])


def plate(tones=CHINA):
    img = Image.new("RGBA", (T, T))

    def dish(one):
        for x in range(16):
            for y in range(6, 15):
                d = ((x + 0.5 - 8) / 7.2) ** 2 + ((y + 0.5 - 10.4) / 4) ** 2
                if d <= 1:
                    put(one, x, y, tones[(5 if x < 8 and y < 11 else 4) if d > 0.62 else 3 if d > 0.5 else 4])
        for x in range(4, 12):
            put(one, x, 14, tones[2])
    layer(img, dish, tones[0])
    return img


def pie(filling, lattice=False, slice_out=True, tones=CRUST):
    """A round pie in its dish, with a slice taken out so you see what is in it."""
    img = Image.new("RGBA", (T, T))

    def cake(one):
        for x in range(16):
            for y in range(2, 15):
                top = ((x + 0.5 - 8) / 7) ** 2 + ((y + 0.5 - 7) / 4.4) ** 2
                side = ((x + 0.5 - 8) / 6.6) ** 2 + ((y + 0.5 - 10) / 4.2) ** 2
                if top <= 1:
                    wave = (math.atan2(y - 6.5, x - 7.5) * 4) % 1
                    if top > 0.66:
                        put(one, x, y, pick(tones, 4.6 - (x - 8) * 0.16 - (1.2 if wave < 0.3 else 0)))
                    elif lattice:
                        cross = (x + y) % 4 == 0 or (x - y) % 4 == 0
                        put(one, x, y, tones[4 if x < 9 else 3] if cross else pick(filling, 3.2 - (x - 8) * 0.15))
                    else:
                        put(one, x, y, pick(tones, max(2, min(5, 3.8 - (x - 8) * 0.14 + (rnd(x, y, 4) - 0.5)))))
                elif side <= 1 and y > 7:
                    put(one, x, y, pick(CLAY, max(1, min(5, 3.4 - (x - 8) * 0.2 - (y - 12) * 0.3))))
    layer(img, cake, tones[0])
    if slice_out:
        for y in range(7, 13):
            for x in range(8, 8 + (y - 5)):
                if y < 11 - max(0, x - 11):
                    put(img, x, y, pick(filling, 2.2 + (y - 7) * 0.7 - (x - 8) * 0.12))
        for k in range(5):
            put(img, 8 + k, 7 + k // 3, tones[1])
    elif not lattice:
        for x, y in ((6, 6), (8, 5), (10, 6), (8, 7)):
            put(img, x, y, tones[1])
    return img


def cake(top, inside, dots):
    """A wedge of cake: top, layers and something on it."""
    img = Image.new("RGBA", (T, T))

    def wedge(one):
        for x in range(1, 15):
            high = 7 - round((x - 1) * 0.28)
            for y in range(high, 14):
                if y < high + 3 and y < 10 - (x < 3):
                    put(one, x, y, top[5 if y == high else 4 if x < 9 else 3])
                else:
                    put(one, x, y, inside[2 if (y - 1) % 4 == 3 else 4 if x < 7 else 3])
    layer(img, wedge, inside[0])
    for x, y, tones in dots:
        chunk(img, x, y, tones, 1.4)
    return img


def jar(tones, lid, bits=()):
    img = Image.new("RGBA", (T, T))

    def glass(one):
        for y in range(4, 15):
            wide = 4.4 if y in (4, 14) else 5.3
            for x in range(16):
                u = (x + 0.5 - 8) / wide
                if abs(u) <= 1:
                    put(one, x, y, CHINA[4 if u < 0 else 2] if y < 6 else tones[max(1, min(5, round(3.5 - 1.4 * u - (y - 9) * 0.1)))])
        for x in range(4, 12):
            for y in (1, 2, 3):
                put(one, x, y, lid[(5, 3, 2)[y - 1] - (x > 8)])
        for y in (7, 8, 9, 10):
            put(one, 4, y, tones[5])
    layer(img, glass, tones[0])
    for x, y, c in bits:
        put(img, x, y, c)
    return img


def sprig(img, x, y):
    for a, b, c in ((0, 0, 4), (1, -1, 5), (1, 0, 3), (-1, 0, 2)):
        put(img, x + a, y + b, GREEN[c])


def meals():
    out = {}
    g, r, o, y, w, p = GREEN[4], RED[3], ORANGE[3], YOLK[3], MILK[5], BEET[3]
    a = out["vegetable_soup"] = bowl(BOWL, OLIVE, [(6, 6, o), (7, 6, ORANGE[4]), (10, 7, g), (4, 7, r), (8, 8, o), (11, 6, w), (5, 8, g), (9, 5, r)], 2)
    a = out["tomato_soup"] = bowl(CHINA, RED, [(6, 7, w), (7, 7, w), (8, 6, w), (9, 7, w)], 3); sprig(a, 10, 6)
    a = out["mushroom_soup"] = bowl(CLAY, CREAMY, [], 4)
    for x, yy in ((5.5, 7), (10, 6.2)):
        layer(a, lambda one: ball(one, x, yy, 1.9, 1.3, BROWN, 1), BROWN[1]); put(a, int(x), int(yy) + 1, CREAM[4])
    a = out["fish_soup"] = bowl(BLUE, CREAMY, [(11, 7, g), (4, 7, g)], 5); chunk(a, 6.2, 6.8, FISH, 1.9); chunk(a, 9.8, 7.4, ORANGE, 1.3)
    a = out["chicken_soup"] = bowl(CHINA, HONEY, [(5, 7, o), (6, 8, o), (11, 6, g), (4, 6, g)], 6); chunk(a, 8.4, 6.6, CREAMY, 2)
    a = out["beet_soup"] = bowl(BOWL, BEET, [(9, 8, g), (6, 8, BEET[4])], 7)
    layer(a, lambda one: ball(one, 7.6, 6.4, 2.2, 1.3, MILK, 1), BEET[4]); put(a, 8, 5, GREEN[3])
    a = out["goulash"] = bowl(CLAY, BROWN, [(5, 7, r), (10, 5, r), (11, 8, g)], 8); chunk(a, 7, 6, BROWN, 1.8); chunk(a, 9.8, 7.6, MEAT, 1.6)
    a = out["coconut_curry"] = bowl(BOWL, YOLK, [(5, 6, g), (11, 7, r), (8, 9, g)], 9); chunk(a, 6.6, 7.4, BROWN, 1.6); chunk(a, 10, 6.4, MILK, 1.6)
    a = out["risotto"] = plate(BLUE)
    layer(a, lambda one: ball(one, 8, 8.6, 5, 3.4, CREAMY, 0.6), CREAMY[0])
    for x, yy in ((5, 8), (8, 6), (11, 9), (8, 10), (6, 10)):
        put(a, x, yy, CREAMY[1]); put(a, x + 1, yy - 1, w)
    layer(a, lambda one: ball(one, 8.6, 7.4, 1.9, 1.3, BROWN, 1), BROWN[1]); sprig(a, 5, 7)
    a = out["porridge"] = bowl(CLAY, CREAMY, [(6, 7, HONEY[3]), (7, 6, HONEY[4]), (8, 7, HONEY[3]), (9, 8, HONEY[2]), (10, 7, HONEY[3])], 10); chunk(a, 11, 5.6, RED, 1.1)
    a = out["corn_chowder"] = bowl(BLUE, YOLK, [(5, 6, YOLK[5]), (7, 8, YOLK[5]), (9, 6, YOLK[5]), (6, 7, YOLK[1]), (10, 8, YOLK[1]), (11, 6, g), (8, 7, g)], 11)
    a = out["seafood_stew"] = bowl(IRON, RED, [(4, 7, g), (9, 9, g)], 12); chunk(a, 6.2, 5.8, ORANGE, 1.8); chunk(a, 10.2, 6.6, FISH, 1.8); put(a, 5, 3, ORANGE[3]); put(a, 7, 3, ORANGE[3])
    a = out["noodles"] = bowl(RED, HONEY, [], 13)
    for x in range(3, 13):
        for yy in range(5, 9):
            if (x + round(math.sin(yy * 2.1) * 1.4)) % 3 != 0 and ((x - 7.5) / 5.4) ** 2 + ((yy - 6.6) / 2.3) ** 2 < 1:
                put(a, x, yy, YOLK[5 if x % 3 == 1 else 4])
    chunk(a, 10, 5.6, MILK, 1.7); put(a, 10, 5, YOLK[3]); put(a, 9, 5, YOLK[3]); sprig(a, 5, 6)
    for k in range(7):                                              # chopsticks
        put(a, 14 - k // 2, k, WOOD[4]); put(a, 12 - k // 2, k, WOOD[3])
    a = out["dumplings"] = plate(BOWL)
    for x, yy in ((5, 8.6), (10.6, 8.4), (8, 11), (8, 6.4)):
        layer(a, lambda one: ball(one, x, yy, 2.6, 1.8, CREAMY, 0.8), CREAMY[0]); put(a, int(x), int(yy - 1), CREAMY[1]); put(a, int(x) + 1, int(yy - 1), CREAMY[1])
    a = out["stewed_fruit"] = bowl(CHINA, BEET, [], 14); chunk(a, 5.6, 6.6, ORANGE, 1.6); chunk(a, 8.6, 5.8, PURPLE, 1.6); chunk(a, 10.8, 7.4, RED, 1.6); sprig(a, 8, 4)
    a = out["omelette"] = plate()

    def fold(one):
        for x in range(2, 14):
            for yy in range(5, 13):
                if ((x + 0.5 - 8) / 6) ** 2 + ((yy + 0.5 - 11) / 5.6) ** 2 <= 1 and yy <= 11:
                    put(one, x, yy, pick(YOLK, 4.4 - (x - 8) * 0.14 - (yy - 6) * 0.22 + (rnd(x // 2, yy, 6) - 0.5)))
    layer(a, fold, YOLK[0])
    for x, c in ((4, g), (6, r), (8, g), (10, r), (12, g)):
        put(a, x, 11, c); put(a, x, 12, c)
    a = out["pizza"] = Image.new("RGBA", (T, T))

    def flat(one):
        for x in range(16):
            for yy in range(1, 15):
                d = ((x + 0.5 - 8) / 7.2) ** 2 + ((yy + 0.5 - 8) / 6.2) ** 2
                if d <= 1:
                    put(one, x, yy, pick(CRUST, 4.4 - (x - 8) * 0.18 - (yy - 8) * 0.12) if d > 0.7 else pick(YOLK, 4.4 - (x - 8) * 0.1 + (rnd(x // 2, yy // 2, 2) - 0.5) * 1.6) if d < 0.58 else RED[2])
    layer(a, flat, CRUST[0])
    for x, yy in ((5.5, 5.5), (10.4, 5.8), (8, 8.6), (5.4, 10.4), (10.8, 10.2)):
        layer(a, lambda one: ball(one, x, yy, 1.4, 1.3, RED, 0.2), RED[1])
    for x, yy in ((8, 5), (4, 8), (11, 8), (8, 11)):
        put(a, x, yy, GREEN[4]); put(a, x + 1, yy, GREEN[2])
    out["meat_pie"] = pie(BROWN)
    a = out["fish_pie"] = pie(FISH, slice_out=False)
    layer(a, lambda one: ball(one, 7.6, 6.6, 3, 1.4, CRUST, 1.4), CRUST[1])
    for x, yy in ((11, 5), (11, 8), (12, 4), (12, 8), (11, 6), (11, 7)):
        put(a, x, yy, CRUST[2])
    put(a, 6, 6, CRUST[0])
    a = out["pumpkin_pie"] = pie(ORANGE, slice_out=False)
    for x in range(3, 13):
        for yy in range(4, 11):
            if ((x + 0.5 - 8) / 5.3) ** 2 + ((yy + 0.5 - 7) / 3.1) ** 2 <= 1:
                put(a, x, yy, pick(ORANGE, 3.4 - (x - 8) * 0.14))
    layer(a, lambda one: ball(one, 8, 6.4, 2.1, 1.4, MILK, 1), ORANGE[1])
    out["apple_pie"] = pie(HONEY, lattice=True, slice_out=False)
    a = out["berry_tart"] = pie(CREAMY, slice_out=False)
    for i, (x, yy) in enumerate(((5, 5.6), (8, 4.8), (11, 5.8), (4.4, 8), (7, 7.4), (9.8, 7.8), (12, 8), (7.6, 9.8))):
        chunk(a, x, yy, (RED, PURPLE, BEET)[i % 3], 1.4)
    a = out["quiche"] = pie(YOLK, slice_out=False)
    for x in range(3, 13):
        for yy in range(4, 11):
            if ((x + 0.5 - 8) / 5.3) ** 2 + ((yy + 0.5 - 7) / 3.1) ** 2 <= 1:
                put(a, x, yy, pick(YOLK, 4.6 - (x - 8) * 0.12 + (rnd(x // 2, yy, 3) - 0.5)))
    for x, yy, c in ((5, 6, g), (6, 6, GREEN[2]), (9, 5, r), (10, 8, g), (11, 8, GREEN[2]), (7, 8, r), (8, 8, RED[2]), (4, 7, CRUST[2]), (11, 6, CRUST[2])):
        put(a, x, yy, c)
    a = out["roast_dinner"] = plate()
    layer(a, lambda one: ball(one, 7.4, 7.2, 4.6, 3.6, BROWN, 0.7), BROWN[0])
    for x in (5, 8):
        put(a, x, 5, BROWN[1]); put(a, x + 1, 6, BROWN[1]); put(a, x + 1, 7, BROWN[1])
    chunk(a, 12, 9.4, YOLK, 1.7); chunk(a, 10.6, 11.4, YOLK, 1.6)
    for x, yy in ((3, 11), (4, 11), (5, 12), (6, 12)):
        put(a, x, yy, ORANGE[3]); put(a, x, yy + 1, ORANGE[2])
    sprig(a, 8, 11)
    a = out["stuffed_tomatoes"] = plate(BLUE)
    for x in (4.8, 11.2):
        layer(a, lambda one: ball(one, x, 9, 3, 3, RED, 0.3), RED[0]); layer(a, lambda one: ball(one, x, 6.4, 2.1, 1.3, CREAMY, 1), RED[1]); put(a, int(x), 5, GREEN[4]); put(a, int(x) + 1, 5, GREEN[3])
    a = out["potato_gratin"] = Image.new("RGBA", (T, T))

    def dish(one):
        for x in range(1, 15):
            for yy in range(5, 14):
                if yy < 10:
                    row = (yy - 5) // 2
                    put(one, x, yy, pick(YOLK if (x + row * 2) % 5 else CRUST, 4.2 - (x - 8) * 0.12 - (0.9 if (yy - 5) % 2 else 0)))
                else:
                    put(one, x, yy, pick(CLAY, max(1, 4.3 - (x - 8) * 0.16 - (yy - 10) * 0.5)))
        put(one, 0, 10, CLAY[3]); put(one, 15, 10, CLAY[2])
    layer(a, dish, CLAY[0])
    for x, yy in ((4, 6), (9, 7), (12, 6), (6, 9)):
        put(a, x, yy, CRUST[1]); put(a, x + 1, yy, CRUST[2])
    out["honey_cake"] = cake(HONEY, CRUST, [(8, 5, YOLK)])
    a = out["cornbread"] = Image.new("RGBA", (T, T))

    def loaf(one):
        for x in range(1, 15):
            for yy in range(4, 14):
                top = yy < 8 + (x > 9) * 0
                put(one, x, yy, pick(YOLK if yy > 7 else CRUST, 4.5 - (x - 8) * 0.14 - (0.8 if yy > 11 else 0) + (rnd(x, yy, 8) - 0.5)))
        for yy in range(4, 14):
            put(one, 7, yy, CRUST[1]); put(one, 8, yy, YOLK[5] if yy > 7 else CRUST[5])
        for x, yy in ((1, 4), (14, 4)):
            one.putpixel((x, yy), (0, 0, 0, 0))
    layer(a, loaf, CRUST[0])
    for x, yy in ((3, 10), (5, 12), (11, 9), (12, 12), (4, 5), (11, 5)):
        put(a, x, yy, YOLK[1])
    a = out["fruit_salad"] = bowl(CHINA, YOLK, [], 15)
    for x, yy, t in ((4.6, 6, RED), (7.6, 4.6, GREEN), (10.8, 5.6, ORANGE), (6.4, 7.6, YOLK), (9.4, 7.6, PURPLE), (12, 7.4, RED)):
        chunk(a, x, yy, t, 1.6)
    a = out["green_salad"] = bowl(BOWL, GREEN, [], 16)
    for turn, x in ((-70, 5), (-20, 7), (25, 9), (70, 11)):
        layer(a, lambda one: leaf(one, x, 8, turn, 5.6, 3.4, GREEN), GREEN[0])
    chunk(a, 6, 7.4, RED, 1.6); chunk(a, 10, 7.2, RED, 1.6); put(a, 8, 8, w); put(a, 7, 9, w); put(a, 12, 8, w)
    out["jam"] = jar(BEET, RED, [(7, 9, BEET[1]), (9, 11, BEET[1]), (6, 12, BEET[4]), (10, 8, BEET[4])])
    out["pickles"] = jar(OLIVE, STRAW, [(6, 8, GREEN[4]), (6, 9, GREEN[4]), (6, 10, GREEN[3]), (9, 7, GREEN[3]), (9, 8, GREEN[4]), (9, 9, GREEN[2]), (8, 12, BEET[4]), (7, 12, BEET[3]), (10, 12, MILK[4])])
    a = out["jerky"] = Image.new("RGBA", (T, T))
    for k in range(3):
        def strip(one):
            for t in range(12):
                x = 2 + k * 4 + t * 0.32 + math.sin(t * 0.9 + k) * 0.7
                for d in range(3):
                    put(one, int(x) + d, 2 + t, BROWN[(5, 4, 2)[d] - (t % 4 == 2)])
        layer(a, strip, BROWN[0])
    a = out["dried_fish"] = Image.new("RGBA", (T, T))

    def flatfish(one):
        for x in range(1, 15):
            t = (x - 1) / 13
            half = 3.6 * math.sin(min(1, t * 1.24) * math.pi) ** 0.7 if t < 0.78 else (t - 0.74) * 14
            for yy in range(16):
                u = (yy + 0.5 - 8) / max(0.5, half)
                if abs(u) <= 1:
                    put(one, x, yy, pick(STRAW, max(1, min(5, 3.8 - 1.2 * u - (1.2 if x % 3 == 0 and 4 < x < 11 else 0)))))
        put(one, 3, 7, STRAW[0])
        for x in range(4, 11):
            put(one, x, 8, STRAW[1])
    layer(a, flatfish, STRAW[0])
    a = out["dried_fruit"] = Image.new("RGBA", (T, T))
    for x, yy, t in ((4.6, 5, ORANGE), (10.6, 4.8, PURPLE), (8, 8.4, RED), (4, 11, PURPLE), (11.6, 11, ORANGE)):
        layer(a, lambda one: ball(one, x, yy, 2.9, 2.4, t, -0.5), t[0])
        put(a, int(x), int(yy), t[1]); put(a, int(x) - 1, int(yy) - 1, t[4]); put(a, int(x) + 1, int(yy) + 1, t[1])
    a = out["spoiled_food"] = Image.new("RGBA", (T, T))
    layer(a, lambda one: [ball(one, x, yy, rx, ry, ROT) for x, yy, rx, ry in ((5, 11.4, 4.2, 3), (11, 11.4, 4, 3), (8, 8, 4.4, 3.8))], ROT[0])
    for x, yy, c in ((6, 7, OLIVE[4]), (9, 9, OLIVE[4]), (4, 11, MILK[2]), (11, 10, MILK[2]), (12, 10, MILK[3]), (8, 12, ROT[1])):
        put(a, x, yy, c)
    for x, yy in ((4, 3), (11, 2), (13, 6)):
        put(a, x, yy, DARK[0]); put(a, x + 1, yy, MILK[2])
    return out


if __name__ == "__main__":
    sheet = Image.new("RGBA", (C * 25, C * 3))
    for step in range(4):
        sheet.paste(pot(step), (step * C, 0))
        sheet.paste(oven(step), (step * C, C))
    sheet.paste(rack(0, 0, False), (0, C * 2))
    for kind in range(3):
        for dry in range(2):
            for many in range(1, 5):
                sheet.paste(rack(kind, many, bool(dry)), ((kind * 8 + dry * 4 + many) * C, C * 2))
    sheet.save(os.path.join(OUT, "kitchen.png"))
    made = {"cooking_pot": smaller(pot(1)), "oven": smaller(oven(1)), "drying_rack": smaller(rack(0, 3, True)), **meals()}
    for name, icon in made.items():
        icon.save(os.path.join(ICONS, name + ".png"))
    print("kitchen: %d icons" % len(made))
