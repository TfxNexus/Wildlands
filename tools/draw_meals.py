"""Draws every meal and what keeps, with depth (2.9): deep bowls, pies you can look into, wedges with a
top and a side, glass you can see through. All original.

Usage (from the project folder):   python tools/draw_meals.py      Requires Pillow and numpy.
Run it after draw_item_icons.py, draw_crops.py, draw_keeping.py and draw_kitchen.py (it replaces some of
their simpler pictures) and before build_icons.py. It writes 16 px pictures to tools/icons/.

How they get their depth: light from the upper left; a dish shows its far inner wall in shade and its
near rim lit; food lies in it in heaps, each piece with a shadow below it; a cut side is darker than the top.
"""
import math
import os

from PIL import Image

from draw_cave_plants import CREAM, ball, layer, leaf
from draw_crops import GREEN, STRAW, WOOD
from draw_deep_things import put
from draw_deeps import ICONS
from draw_holes import hexed, pick, rnd
from draw_keeping import DARK, HONEY, MILK, YOLK

T = 16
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
G, R, O, W = GREEN[4], RED[3], ORANGE[3], MILK[5]


def new():
    return Image.new("RGBA", (T, T))


def shade(img, x, y, by):
    """What lies in a shadow: the same colour, darker and a little bluer."""
    if 0 <= x < T and 0 <= y < T and img.getpixel((x, y))[3]:
        r, g, b, a = img.getpixel((x, y))
        img.putpixel((x, y), (int(r * by), int(g * by), int(b * min(1, by + 0.06)), a))


def inside(points, x, y):
    x, y, hit = x + 0.5, y + 0.5, False
    for (x0, y0), (x1, y1) in zip(points, points[1:] + points[:1]):
        if (y0 > y) != (y1 > y) and x < (x1 - x0) * (y - y0) / (y1 - y0) + x0:
            hit = not hit
    return hit


def piece(img, x, y, tones, rx=1.6, ry=1.4, lift=0.3):
    """Something lying in the dish: round, with its shadow to the lower right and a dark foot."""
    one = new()
    ball(one, x, y, rx, ry, tones, lift)
    for px in range(T):
        for py in range(T):
            if one.getpixel((px, py))[3]:
                for dx, dy, by in ((1, 1, 0.76), (0, 1, 0.8)):
                    if not (px + dx < T and py + dy < T and one.getpixel((px + dx, py + dy))[3]):
                        shade(img, px + dx, py + dy, by)
    img.alpha_composite(one)


def bowl(tones, soup, band=None):
    """A deep bowl from a little above: far wall in shade, soup, lit near rim, round body, foot."""
    img = new()
    for y in range(6, 14):
        wide = 7.0 * (1 - max(0, (y - 5.5) / 9.4) ** 3.2) ** 0.5
        for x in range(T):
            u = (x + 0.5 - 8) / wide
            if abs(u) <= 1:
                put(img, x, y, pick(band if band and y == 11 else tones, max(1, min(4, 3.5 - 1.6 * u - (y - 8) * 0.16))))
    put(img, 3, 10, tones[5]); put(img, 4, 12, tones[4])            # light on the side
    for x in range(4, 12):                                          # the foot
        put(img, x, 14, tones[2 if x < 8 else 1])
    for x in range(T):
        for y in range(1, 10):
            dx, dy = x + 0.5 - 8, y + 0.5 - 6
            if (dx / 7) ** 2 + (dy / 4.0) ** 2 <= 1:
                put(img, x, y, tones[5 if dx < 3 else 4])
            if (dx / 6) ** 2 + (dy / 2.6) ** 2 <= 1:
                put(img, x, y, pick(soup, 2 if dy < -1.2 else 3) if dy > -2 else tones[1])
            if (dx / 6) ** 2 + (dy / 2.6) ** 2 <= 1 and dy > 1 and dx < 0:
                put(img, x, y, soup[4])
    return img


def dots(img, places):
    for x, y, c in places:
        put(img, x, y, c)
        if (x, y + 1) not in [(p[0], p[1]) for p in places]:
            shade(img, x, y + 1, 0.8)
    return img


def sprig(img, x, y):
    shade(img, x + 1, y + 1, 0.7); shade(img, x, y + 1, 0.7)
    put(img, x, y, GREEN[4]); put(img, x + 1, y - 1, GREEN[5]); put(img, x - 1, y - 1, GREEN[3])


def plate(tones=CHINA):
    img = new()
    for x in range(T):
        for y in range(6, 15):
            dx, dy = x + 0.5 - 8, y + 0.5 - 10
            if (dx / 7.2) ** 2 + ((dy - 1) / 3.9) ** 2 <= 1:       # its thickness
                put(img, x, y, tones[2 if dx < 3 else 1])
            d = (dx / 7.2) ** 2 + (dy / 3.8) ** 2
            if d <= 1:
                put(img, x, y, tones[(5 if dx < 1 else 4) if d > 0.66 else (2 if dx + dy < -1.5 else 3) if d > 0.46 else 4])
    return img


def dish_pie(filling, lattice=False, lid=True, tones=CRUST):
    """A pie in a clay dish: ribbed side, pinched edge, and a lid, a lattice or an open top."""
    img = new()
    for y in range(7, 15):
        wide = 6.6 - (y - 7) * 0.22
        low = 14 - ((abs(0.5) / wide) ** 2)
        for x in range(T):
            u = (x + 0.5 - 8) / wide
            if abs(u) <= 1 and y <= 9.4 + 4.2 * math.sqrt(1 - u * u) and y <= low:
                put(img, x, y, pick(CLAY, max(1, min(5, 3.9 - 1.7 * u - (0.9 if x % 2 else 0) - (y - 10) * 0.22))))
    for x in range(T):
        for y in range(1, 12):
            dx, dy = x + 0.5 - 8, y + 0.5 - 6.4
            d = (dx / 7.2) ** 2 + (dy / 4.6) ** 2
            if d > 1:
                continue
            if d > 0.62:                                            # pinched between finger and thumb
                turn = math.atan2(dy * 1.5, dx) * 9 / math.pi
                fold = turn - math.floor(turn)
                put(img, x, y, pick(tones, max(1, min(5, 4.3 - dx * 0.12 + dy * 0.05 - (1.7 if fold < 0.36 else 0)))))
            elif lid:
                put(img, x, y, pick(tones, max(2, min(5, 3.7 - dx * 0.24 - dy * 0.34))))
            elif lattice and ((x + y) % 5 == 0 or (x - y) % 5 == 0):
                put(img, x, y, tones[5 if dx + dy < -1 else 4 if dx < 3 else 3])
            else:
                put(img, x, y, pick(filling, max(0, min(5, 3.3 - dx * 0.14 + dy * 0.12 - (1.6 if dy < -2 else 0) - (1.0 if lattice else 0)))))
    return img


def wedge(top, side, back, high=5, layers=()):
    """One slice, its point to the left: a lit top, a darker cut side, the crust or edge at the back."""
    img = new()
    a, b, c = (0.6, 7.6), (10.6, 1.8), (15.2, 6.2)
    for x in range(T):
        for y in range(T):
            t = (x + 0.5 - a[0]) / (c[0] - a[0])
            edge = a[1] + (c[1] - a[1]) * t + 1.6 * math.sin(max(0, min(1, t)) * math.pi)
            if 0 <= t <= 1 and edge - 0.6 <= y + 0.5 <= edge + high:
                deep = (y + 0.5 - edge) / high
                put(img, x, y, pick(side, max(1, min(5, 3.6 - t * 1.2 - deep * 1.1))))
                for at, tones in layers:
                    if abs(deep - at) < 0.13:
                        put(img, x, y, tones[4 if t < 0.5 else 3])
                if deep > 0.82:
                    put(img, x, y, back[2 if t < 0.5 else 1])
                if t > 0.87:
                    put(img, x, y, back[3 if deep < 0.3 else 2])
    for x in range(T):
        for y in range(T):
            if inside([a, b, c, (8, 8.6)], x, y):
                put(img, x, y, pick(top, max(2, min(5, 4.8 - (x - 4) * 0.12 - (y - 4) * 0.16))))
                rim = (x + 0.5 - b[0]) * (c[1] - b[1]) - (y + 0.5 - b[1]) * (c[0] - b[0])
                if rim > -9:
                    put(img, x, y, back[(5 if (x + y) % 3 else 3) if x < 13 else 3])
    return img


def jar(tones, lid, bits=(), full=6):
    """Clear glass: a bright edge, a dark one, what is inside, and a cloth tied over the lid."""
    img = new()
    for y in range(4, 15):
        wide = 4.2 if y in (4, 14) else 5.4
        for x in range(T):
            u = (x + 0.5 - 8) / wide
            if abs(u) > 1:
                continue
            if y < full:
                put(img, x, y, BLUE[4 if abs(u) > 0.7 else 5])
            elif y == full:
                put(img, x, y, tones[5 if u < 0.3 else 4])
            else:
                put(img, x, y, pick(tones, max(1, min(5, 3.7 - 1.5 * u - (y - 8) * 0.14 + (0.8 if u > 0.8 else 0)))))
    dots(img, bits)
    for y in range(7, 12):                                          # light on the glass
        put(img, 4, y, (255, 255, 255) if y < 10 else tones[5])
    put(img, 11, 12, tones[4]); put(img, 11, 11, tones[4])
    for x in range(3, 13):
        put(img, x, 3, lid[(4 if x < 8 else 3) - (x % 3 == 0)])
        if 4 <= x < 12:
            put(img, x, 1, lid[5 if x < 9 else 4]); put(img, x, 2, lid[4 if x < 8 else 3])
        if x % 3 != 1:
            put(img, x, 4, lid[2 if x < 9 else 1])
    return img


def cob(tones, husk, burnt=False):
    """An ear of corn on the slant: rows of kernels, the husk peeled down."""
    img = new()

    def ear(one):
        for x in range(T):
            for y in range(T):
                along = (x + 0.5 + 15 - y - 0.5) / 2.0              # 0 lower left, 15 upper right
                across = (x + 0.5 - 15 + y + 0.5) / 2.0
                wide = 2.7 * math.sqrt(max(0, 1 - (max(0, along - 8.5) / 5.6) ** 2))
                if 3 < along < 14.2 and abs(across) <= wide:
                    kernel = (x // 1 + (y % 2)) % 2
                    tone = 3.7 - across * 0.75 + (0.7 if kernel else -0.6)
                    if burnt and rnd(x // 2, y // 2, 5) < 0.3:
                        tone = 1.2
                    put(one, x, y, pick(tones, max(1, min(5, tone))))
    layer(img, ear, tones[0])
    for x, y, turn, long, wide in ((4.0, 13.6, 12, 8.5, 3.0), (2.6, 12.6, 82, 8.5, 3.0), (2.6, 13.6, 48, 5.0, 3.2)):
        layer(img, lambda one: leaf(one, x, y, turn, long, wide, husk), husk[0])
    return img


def meals():
    out = {}
    # --- soups
    a = out["vegetable_soup"] = bowl(BOWL, OLIVE, GREEN)
    piece(a, 5.4, 6.4, ORANGE); piece(a, 9.6, 5.8, GREEN, 1.9, 1.4); piece(a, 7.6, 7.8, CREAMY, 1.4, 1.2); piece(a, 11.4, 7.2, ORANGE, 1.2, 1.1); dots(a, [(7, 5, R), (4, 8, G)])
    a = out["tomato_soup"] = bowl(CHINA, RED, RED)
    dots(a, [(5, 7, W), (6, 8, W), (7, 8, W), (8, 8, CREAMY[4]), (9, 7, W), (9, 6, W), (8, 5, W), (7, 6, CREAMY[4])]); sprig(a, 11, 7)
    a = out["mushroom_soup"] = bowl(CLAY, CREAMY, CREAMY)
    for x, y, r in ((5.4, 6.6, 1.9), (10.2, 5.8, 2.1), (8.0, 8.2, 1.5)):
        piece(a, x, y, BROWN, r, r * 0.75, 1.1); put(a, int(x), int(y + r * 0.75), CREAM[5])
    sprig(a, 7, 5)
    a = out["fish_soup"] = bowl(BLUE, CREAMY, CHINA)
    piece(a, 6.0, 6.2, FISH, 2.3, 1.5, 0.8); dots(a, [(6, 6, FISH[2]), (7, 7, FISH[2])]); piece(a, 10.4, 7.2, ORANGE, 1.5, 1.2); piece(a, 10.2, 4.9, GREEN, 1.3, 1.0); dots(a, [(8, 8, G)])
    a = out["chicken_soup"] = bowl(CHINA, HONEY, BLUE)
    piece(a, 8.6, 5.8, CREAMY, 2.6, 1.7, 0.4); dots(a, [(8, 6, CREAMY[2]), (9, 5, CREAMY[2])]); piece(a, 4.8, 7.0, ORANGE, 1.3, 1.1); piece(a, 11.6, 7.4, ORANGE, 1.2, 1.0); sprig(a, 6, 8)
    a = out["beet_soup"] = bowl(BOWL, BEET, BEET)
    piece(a, 7.6, 6.0, MILK, 2.6, 1.6, 0.8); dots(a, [(9, 6, MILK[3])]); sprig(a, 8, 5); piece(a, 11.4, 7.4, BEET, 1.2, 1.1, 1.0); piece(a, 4.4, 7.6, BEET, 1.1, 1.0, 1.0)
    a = out["corn_chowder"] = bowl(BLUE, CREAMY, YOLK)
    dots(a, [(4, 6, YOLK[3]), (6, 5, YOLK[4]), (7, 7, YOLK[3]), (9, 5, YOLK[3]), (10, 7, YOLK[4]), (5, 8, YOLK[3]), (12, 6, YOLK[3]), (8, 8, YOLK[4])]); piece(a, 8.6, 6.4, ORANGE, 1.2, 1.0); sprig(a, 11, 6)
    a = out["seafood_stew"] = bowl(IRON, RED, IRON)
    piece(a, 5.2, 5.2, ORANGE, 2.0, 1.7, 0.6); put(a, 3, 3, ORANGE[3]); put(a, 4, 3, ORANGE[4]); put(a, 6, 3, ORANGE[3]); piece(a, 10.4, 5.4, FISH, 2.2, 1.6, 0.6); piece(a, 7.8, 7.8, DARK, 1.6, 1.1, 1.4); dots(a, [(7, 7, BLUE[4]), (11, 7, G), (4, 8, G)])
    a = out["goulash"] = bowl(CLAY, BROWN, RED)
    piece(a, 5.4, 6.0, BROWN, 2.0, 1.6, 0.9); piece(a, 10.4, 5.4, BROWN, 2.1, 1.6, 0.9); piece(a, 8.0, 7.6, RED, 1.5, 1.2); piece(a, 11.6, 7.6, YOLK, 1.2, 1.1); dots(a, [(4, 8, G), (8, 4, G)])
    a = out["stew"] = bowl(BOWL, ORANGE)
    piece(a, 5.6, 5.8, BROWN, 2.1, 1.6, 0.8); piece(a, 10.0, 6.4, BROWN, 1.9, 1.5, 0.5); piece(a, 7.8, 8.0, ORANGE, 1.2, 1.0, 0.8); dots(a, [(8, 5, G), (12, 7, R), (4, 8, G), (9, 4, R)])
    a = out["pumpkin_soup"] = bowl(BOWL, ORANGE, ORANGE)
    dots(a, [(5, 7, W), (6, 6, W), (7, 6, CREAMY[4]), (8, 7, W), (9, 8, W)]); dots(a, [(10, 5, GREEN[3]), (11, 6, GREEN[3]), (8, 5, GREEN[2])])
    # --- dishes
    a = out["coconut_curry"] = bowl(BOWL, YOLK, BROWN)
    piece(a, 10.4, 5.2, MILK, 2.5, 2.0, 0.4); dots(a, [(10, 5, MILK[3]), (9, 6, MILK[3]), (11, 4, MILK[3])]); piece(a, 5.0, 6.4, BROWN, 1.8, 1.4, 0.6); piece(a, 7.6, 7.9, ORANGE, 1.4, 1.1); dots(a, [(5, 8, G), (7, 5, R)])
    a = out["rice_bowl"] = bowl(BOWL, CREAMY)
    piece(a, 8, 4.9, CREAMY, 4.9, 3.4, 0.9)
    dots(a, [(5, 5, CREAMY[2]), (8, 3, CREAMY[3]), (10, 5, CREAMY[2]), (7, 7, CREAMY[2]), (9, 6, O), (6, 4, G), (10, 3, R), (4, 6, G), (11, 6, R), (7, 5, W), (9, 4, W)])
    a = out["risotto"] = plate(BLUE)
    piece(a, 8, 7.8, CREAMY, 5.2, 3.7, 0.6)
    dots(a, [(4, 8, CREAMY[2]), (6, 6, CREAMY[2]), (11, 9, CREAMY[1]), (8, 10, CREAMY[2]), (5, 10, CREAMY[2]), (11, 6, CREAMY[2]), (6, 9, W), (9, 9, W)])
    for x, y in ((6.6, 6.4), (10.0, 7.6)):
        piece(a, x, y, BROWN, 1.8, 1.3, 1.0); put(a, int(x), int(y + 1.3), CREAM[5])
    sprig(a, 8, 5)
    a = out["porridge"] = bowl(CLAY, CREAMY)
    dots(a, [(5, 7, HONEY[3]), (6, 6, HONEY[3]), (7, 7, HONEY[4]), (8, 8, HONEY[2]), (9, 7, HONEY[3])]); piece(a, 10.6, 5.4, RED, 1.4, 1.3); piece(a, 8.2, 4.8, PURPLE, 1.3, 1.2); piece(a, 11.8, 7.2, PURPLE, 1.1, 1.0)
    a = out["noodles"] = bowl(RED, HONEY, CRUST)
    for k in range(4):                                              # strands lying over each other
        for x in range(3, 13):
            y = round(5.1 + k * 1.15 + math.sin(x * 1.1 + k * 2.0) * 0.8)
            if ((x - 7.5) / 5.6) ** 2 + ((y - 6.2) / 2.5) ** 2 < 1:
                put(a, x, y, YOLK[5 - (x + k) % 3 // 2 - (x > 9)]); shade(a, x, y + 1, 0.78)
    piece(a, 9.8, 5.4, MILK, 2.0, 1.6, 0.6); piece(a, 9.8, 5.4, YOLK, 0.9, 0.8, 0.4); sprig(a, 5, 6)
    for k in range(9):                                              # chopsticks
        for x0, c in ((14, WOOD[5]), (12, WOOD[4])):
            if k < 6:
                put(a, x0 - k // 2, k, c)
    a = out["dumplings"] = plate(BOWL)
    for x, y in ((8, 5.8), (4.6, 8.4), (11.4, 8.2), (8, 10.4)):
        piece(a, x, y, CREAMY, 2.7, 2.0, 0.2)
        for dx, dy, c in ((-1, -1, 3), (0, -2, 5), (1, -1, 2)):
            put(a, int(x) + dx, int(y) + dy, CREAMY[c])
    a = out["omelette"] = plate()

    for x in range(2, 14):
        for y in range(4, 13):
            if ((x + 0.5 - 8) / 6.2) ** 2 + ((y + 0.5 - 11.2) / 6.4) ** 2 <= 1 and y <= 11:
                put(a, x, y, pick(YOLK, max(1, min(5, 4.9 - (x - 7) * 0.2 - (y - 5) * 0.2 - (1.3 if rnd(x // 2, y // 2, 12) < 0.18 else 0)))))
    for x in range(3, 13):                                          # the fold, with what is in it
        put(a, x, 10, YOLK[1]); put(a, x, 11, (GREEN[3], RED[3], YOLK[4], GREEN[4], CREAMY[4])[(x * 3) % 5]); put(a, x, 12, YOLK[3 if x < 8 else 2])
    a = out["roast_dinner"] = plate()
    piece(a, 7.0, 6.8, BROWN, 4.8, 3.9, 0.7)
    for x, y in ((4, 5), (5, 6), (6, 7), (7, 4), (8, 5), (9, 6), (10, 7)):
        put(a, x, y, BROWN[1]); put(a, x, y - 1, BROWN[5])
    piece(a, 12.2, 8.6, YOLK, 1.8, 1.6); piece(a, 10.8, 10.8, YOLK, 1.8, 1.5); piece(a, 3.6, 10.6, ORANGE, 1.6, 1.2); piece(a, 6.4, 11.6, ORANGE, 1.5, 1.1); sprig(a, 8, 11)
    a = out["stuffed_tomatoes"] = plate(BLUE)
    for x in (4.6, 11.4):
        piece(a, x, 9.0, RED, 3.2, 3.2, 0.3); piece(a, x, 6.6, CREAMY, 2.5, 1.7, 0.7); dots(a, [(int(x) - 1, 7, YOLK[3]), (int(x) + 1, 6, YOLK[3])]); sprig(a, int(x), 5)
    a = out["potato_gratin"] = new()
    for x in range(T):
        for y in range(3, 15):
            dx = x + 0.5 - 8
            if (dx / 7) ** 2 + ((y + 0.5 - 9.4) / 4.4) ** 2 <= 1:
                put(a, x, y, pick(CLAY, max(1, min(5, 3.8 - dx * 0.24 - (y - 10) * 0.35))))
            d = (dx / 7) ** 2 + ((y + 0.5 - 7.4) / 4.2) ** 2
            if d <= 1:
                put(a, x, y, CLAY[5 if dx < 1 else 4])
            if d <= 0.74:
                put(a, x, y, CLAY[1])
    for x in range(T):
        for y in range(4, 12):
            dx, dy = x + 0.5 - 8, y + 0.5 - 7.6
            if (dx / 5.7) ** 2 + (dy / 3.0) ** 2 <= 1:              # rows of slices, each over the next
                row = (dy + 3) % 2.0
                put(a, x, y, pick(YOLK, max(2, min(5, 4.4 - dx * 0.1 + (0.8 if row < 1 else -0.9)))))
    dots(a, [(4, 6, CRUST[2]), (5, 6, CRUST[2]), (9, 5, CRUST[2]), (10, 5, CRUST[1]), (11, 8, CRUST[2]), (12, 8, CRUST[1]), (6, 9, CRUST[2]), (7, 9, CRUST[2]), (8, 7, G)])
    # --- baking
    a = out["pizza"] = new()
    for x in range(T):
        for y in range(1, 15):
            dx, dy = x + 0.5 - 8, y + 0.5 - 7.2
            if (dx / 7.2) ** 2 + ((dy - 1.3) / 5.9) ** 2 <= 1:
                put(a, x, y, CRUST[2 if dx < 2 else 1])
            d = (dx / 7.2) ** 2 + (dy / 5.9) ** 2
            if d <= 1:
                put(a, x, y, pick(CRUST, max(2, min(5, 4.5 - dx * 0.14 - dy * 0.1 - (1.2 if rnd(x, y, 3) < 0.2 else 0)))))
            if d <= 0.68:
                put(a, x, y, RED[1 if dy < -3 else 2])
            if d <= 0.58:
                put(a, x, y, pick(YOLK, max(2, min(5, 4.5 - dx * 0.12 + (rnd(x // 2, y // 2, 2) - 0.5) * 0.9))))
    for x, y in ((8, 4.2), (4.8, 6.4), (11.2, 6.6), (6.6, 9.6), (10.2, 10.2)):
        piece(a, x, y, RED, 1.6, 1.3, 0.1)
    for x, y in ((8, 7), (4, 9), (12, 9), (6, 5)):
        sprig(a, x, y)
    a = out["meat_pie"] = wedge(CRUST, BROWN, CRUST, 6)
    for x, y in ((5, 6), (6, 5), (8, 5), (9, 4)):                   # cuts in the lid
        put(a, x, y, CRUST[1])
    piece(a, 6, 11, MEAT, 1.5, 1.3); piece(a, 10, 11, BROWN, 1.6, 1.3, 1.2); put(a, 8, 12, ORANGE[3]); put(a, 12, 10, ORANGE[3]); put(a, 4, 10, GREEN[3])
    a = out["fish_pie"] = dish_pie(CREAMY)
    shape = [(3, 6.4), (5, 4.4), (8, 4.6), (10, 6), (12.6, 4), (12.6, 9), (10, 7), (8, 8.6), (5, 8.6)]
    one = new()
    for x in range(T):
        for y in range(T):
            if inside(shape, x, y):
                put(one, x, y, pick(CRUST, max(2, min(5, 5.9 - (y - 4) * 0.35))))
                shade(a, x + 1, y + 1, 0.76); shade(a, x, y + 1, 0.8)
    a.alpha_composite(one); put(a, 5, 6, CRUST[0]); put(a, 12, 6, CRUST[2])
    a = out["pumpkin_pie"] = wedge(ORANGE, ORANGE, CRUST, 5)
    piece(a, 8.4, 4.8, MILK, 2.3, 1.7, 0.6); put(a, 8, 3, MILK[5]); put(a, 9, 5, MILK[3])
    a = out["apple_pie"] = dish_pie(RED, lattice=True, lid=False)
    a = out["berry_tart"] = dish_pie(CREAMY, lid=False)
    for i, (x, y) in enumerate(((6, 4.0), (9.2, 3.9), (4.4, 6), (7.4, 6), (10.6, 5.8), (12.2, 7), (5.8, 8.2), (9, 8.2))):
        piece(a, x, y, (RED, PURPLE, BEET)[i % 3], 1.6, 1.5, 0.3)
    sprig(a, 8, 5)
    a = out["quiche"] = wedge(YOLK, YOLK, CRUST, 5)
    dots(a, [(5, 6, GREEN[3]), (8, 4, GREEN[4]), (9, 6, R), (11, 5, GREEN[3]), (7, 6, RED[2]), (4, 10, GREEN[3]), (7, 11, RED[3]), (10, 10, GREEN[4]), (12, 9, RED[2])])
    a = out["honey_cake"] = wedge(HONEY, CRUST, HONEY, 6, ((0.36, CREAMY), (0.66, CREAMY)))
    for x, low in ((3, 9), (6, 11), (9, 10), (12, 9)):              # honey runs down the side
        for y in range(8, low + 1):
            put(a, x, y, HONEY[4 if y < low else 5])
    piece(a, 9, 4.6, YOLK, 1.6, 1.4, 0.4); put(a, 9, 4, HONEY[2])
    a = out["cornbread"] = new()
    for x0, y0 in ((6.2, 0.6), (0.4, 4.4)):                         # two squares, one leaning on the other
        def block(one):
            top = [(x0, y0 + 3), (x0 + 5, y0 + 0.4), (x0 + 9.4, y0 + 3), (x0 + 4.4, y0 + 5.8)]
            for x in range(T):
                for y in range(T):
                    u = x + 0.5 - x0
                    if 0 <= u < 9.4:
                        front = y0 + 3 + 2.8 * (u / 4.4 if u < 4.4 else (9.4 - u) / 5)
                        if front - 0.5 < y + 0.5 < front + 4.4:
                            put(one, x, y, pick(YOLK, max(1, min(5, (4.0 if u < 4.4 else 2.7) - (y + 0.5 - front) * 0.2 + (rnd(x, y, 8) - 0.5)))))
                    if inside(top, x, y):
                        put(one, x, y, pick(CRUST, max(2, min(5, 4.4 - (u - 3) * 0.12 + (rnd(x, y, 6) - 0.5) * 0.8))))
        layer(a, block, CRUST[0])
    a = out["bread"] = new()

    for x in range(T):
        for y in range(T):
            along, across = (x + 15 - y - 6) / 2.0 * 0.9 + 0.2, (x + y - 15) / 2.0
            lx, ly = (x + 0.5 - 8), (y + 0.5 - 8)
            p, q = lx * 0.86 - ly * 0.5, lx * 0.5 + ly * 0.86
            if (p / 7.4) ** 4 + (q / 4.2) ** 2 <= 1:
                tone = 3.9 - q * 0.62 - p * 0.08
                cut = (p + 0.5 * q + 10) % 3.6
                if q < 1.4 and cut < 1.5:
                    tone = 5 if cut < 0.8 else 4.4
                elif q < 1.6 and cut < 2.3:
                    tone -= 1.3
                put(a, x, y, pick(CRUST, max(1, min(5, tone))))
    a = out["baked_potato"] = new()
    piece(a, 8, 8.6, CRUST, 7, 5, -0.6)
    for x in range(3, 13):                                          # split open and fluffy, with butter
        for y in range(4, 11):
            d = ((x + 0.5 - 8) / 4.8) ** 2 + ((y + 0.5 - 7.4) / 2.6) ** 2
            if d <= 1:
                put(a, x, y, CREAMY[(1 if y < 7 else 5) if d > 0.7 else 4 if rnd(x, y, 2) < 0.6 else 3])
    piece(a, 8.2, 6.6, YOLK, 1.9, 1.4, 0.8); dots(a, [(5, 7, G), (10, 8, G), (7, 9, GREEN[3]), (11, 7, G)])
    # --- fresh
    a = out["stewed_fruit"] = bowl(CHINA, BEET, BEET)
    piece(a, 5.2, 6.0, ORANGE, 1.9, 1.6); piece(a, 8.6, 5.0, PURPLE, 1.9, 1.6); piece(a, 11.2, 6.8, RED, 1.6, 1.4); piece(a, 7.8, 7.8, ORANGE, 1.6, 1.2); sprig(a, 8, 4)
    a = out["fruit_salad"] = bowl(CHINA, YOLK, GREEN)
    for x, y, t in ((8, 3.4, GREEN), (4.6, 5.0, RED), (11.2, 4.8, ORANGE), (7.2, 5.8, YOLK), (12, 7, PURPLE), (4.4, 7.4, PURPLE), (9.6, 7.4, RED)):
        piece(a, x, y, t, 1.9, 1.7, 0.4)
    a = out["green_salad"] = bowl(BOWL, GREEN)
    for turn, x, y in ((-78, 4.6, 7), (72, 11.4, 7), (-38, 6.4, 6.6), (36, 9.6, 6.6), (0, 8, 7.4)):
        layer(a, lambda one: leaf(one, x, y, turn, 6.4, 4.2, GREEN), GREEN[1])
    piece(a, 5.4, 7.0, RED, 1.7, 1.5); piece(a, 10.8, 7.0, RED, 1.7, 1.5); piece(a, 8.2, 8.0, CREAMY, 1.6, 1.1, 0.8); dots(a, [(8, 8, MILK[3])])
    a = out["tea"] = plate(BLUE)

    for y in range(5, 13):                                          # a cup on its saucer
        wide = 5.0 * math.sqrt(max(0.05, 1 - ((y - 5) / 8.4) ** 2.4))
        for x in range(T):
            u = (x + 0.5 - 7) / wide
            if abs(u) <= 1:
                put(a, x, y, pick(CHINA, max(1, min(5, 3.9 - 1.7 * u - (y - 6) * 0.2 + (1.2 if -0.66 < u < -0.4 else 0)))))
    for x, y in ((12, 5), (13, 6), (14, 7), (13, 8), (14, 6), (12, 9)):
        put(a, x, y, CHINA[4 if y < 7 else 2])
    for x in range(1, 13):
        for y in range(1, 9):
            dx, dy = x + 0.5 - 7, y + 0.5 - 4.6
            if (dx / 5.4) ** 2 + (dy / 2.6) ** 2 <= 1:
                put(a, x, y, CHINA[5 if dx < 2 or dy > 0 else 4])
            if (dx / 4.4) ** 2 + (dy / 1.8) ** 2 <= 1:
                put(a, x, y, CHINA[2] if dy < -0.9 else pick(GREEN, 4.2 - dx * 0.25 + dy * 0.4))
    put(a, 5, 5, GREEN[5]); put(a, 8, 5, GREEN[2]); put(a, 9, 4, GREEN[2]); put(a, 7, 10, GREEN[3]); put(a, 8, 9, GREEN[4])
    # --- from the farm
    a = out["corn"] = cob(YOLK, GREEN)
    a = out["roasted_corn"] = cob(CRUST, STRAW, True)
    a = out["egg"] = new()
    for x in range(T):
        for y in range(1, 15):
            v = (y + 0.5 - 8.6) / (7.2 if y < 8.6 else 5.6)
            if abs(v) < 1:
                u = (x + 0.5 - 8) / (5.2 * math.sqrt(1 - v * v))
                if abs(u) <= 1:
                    tone = 4.1 - 1.3 * u - 1.2 * v + (0.8 if u > 0.75 and v > 0 else 0)
                    if rnd(x, y, 21) < 0.08:
                        tone -= 1.3
                    put(a, x, y, pick(hexed("7c4c34", "a8745a", "d0a080", "e8c4a4", "f8e0c8", "fff6ea"), max(1, min(5, tone))))
    put(a, 5, 5, (255, 255, 255)); put(a, 6, 4, (255, 255, 255)); put(a, 5, 6, (255, 255, 255))
    a = out["milk"] = new()
    for y in range(1, 15):
        wide = 2.0 if y < 5 else min(4.9, 2.4 + (y - 5) * 1.0) if y < 14 else 4.2
        for x in range(T):
            u = (x + 0.5 - 8) / wide
            if abs(u) <= 1:
                tones, tone = (BLUE, 4.9 - (1.2 if u > 0.3 else 0)) if y < 6 else (CHINA, 4.7 - 1.5 * max(0, u) - (y - 9) * 0.08)
                put(a, x, y, pick(tones, max(1, min(5, tone))) if u < 0.8 or y < 6 else BLUE[3])
    for x in range(5, 11):                                          # foil cap, milk line, light on the glass
        put(a, x, 1, BLUE[4 if x < 8 else 2]); put(a, x, 2, BLUE[3 if x < 8 else 1])
    for y in range(8, 13):
        put(a, 4, y, (255, 255, 255)); put(a, 3, y, BLUE[4])
    for x in range(6, 10):
        put(a, x, 6, MILK[5])
    a = out["honey"] = jar(HONEY, CREAMY)
    for x in range(5, 11):                                          # a paper label with a bee on it
        for y in range(8, 12):
            put(a, x, y, CREAMY[5 if x < 8 else 4])
    for x, y, c in ((6, 9, DARK[1]), (7, 9, HONEY[3]), (8, 9, DARK[1]), (7, 10, DARK[1]), (8, 10, HONEY[2]), (9, 9, HONEY[3]), (7, 8, BLUE[4])):
        put(a, x, y, c)
    a = out["cheese"] = wedge(YOLK, HONEY, YOLK, 6)
    for x, y, r in ((4.4, 10.2, 1.2), (8.4, 11.2, 1.5), (12, 9.2, 1.2), (8, 5, 1.2)):
        for px in range(T):
            for py in range(T):
                d = math.hypot(px + 0.5 - x, py + 0.5 - y)
                if d <= r:
                    put(a, px, py, HONEY[1 if py + 0.5 < y + 0.3 else 2])
    # --- what keeps
    out["jam"] = jar(BEET, RED, [(7, 8, RED[2]), (8, 8, RED[1]), (6, 11, RED[2]), (9, 11, BEET[1]), (7, 12, BEET[1]), (10, 9, BEET[4])])
    a = out["pickles"] = jar(OLIVE, STRAW)
    for x, y in ((6.6, 9), (9.2, 8.4)):
        piece(a, x, y, GREEN, 1.3, 2.4); put(a, int(x), int(y) + 1, GREEN[5])
    piece(a, 7.4, 12.2, BEET, 1.6, 1.3); piece(a, 10.4, 11.6, ORANGE, 1.3, 1.3)
    a = out["jerky"] = new()
    for k in range(3):
        def strip(one):
            for t in range(13):
                x = 1.4 + k * 4.2 + t * 0.3 + math.sin(t * 0.8 + k * 1.3) * 0.9
                for d in range(4):
                    put(one, int(x) + d, 1 + t, pick(BROWN, max(1, (5.4, 4.6, 3.4, 2.0)[d] + math.cos(t * 0.8 + k * 1.3) * 0.7 - (1.1 if (t + d) % 5 == 0 else 0))))
        layer(a, strip, BROWN[0])
    a = out["dried_fish"] = new()

    def flatfish(one):
        for x in range(1, 14):
            t = (x - 1) / 12
            half = 4.4 * math.sin(min(1, t * 1.24) * math.pi) ** 0.7 if t < 0.78 else (t - 0.74) * 14
            for y in range(T):
                u = (y + 0.5 - 8) / max(0.5, half)
                if abs(u) <= 1:
                    rib = 5 <= x <= 10 and (x + abs(y - 8)) % 3 == 0
                    put(one, x, y, pick(CRUST, max(1, min(5, 4.1 - 1.5 * u - (1.6 if rib else 0) - (0.9 if t > 0.78 and y % 2 else 0)))))
        put(one, 3, 6, CRUST[0]); put(one, 4, 5, CRUST[1]); put(one, 4, 8, CRUST[1]); put(one, 4, 9, CRUST[1])
        for x in range(5, 11):
            put(one, x, 8, CRUST[1]); put(one, x, 7, CRUST[5])
    layer(a, flatfish, CRUST[0])
    a = out["dried_fruit"] = new()
    for x, y, t in ((8, 4.4, PURPLE), (4.2, 6.6, ORANGE), (11.8, 6.8, RED), (7.8, 9.0, ORANGE), (4.2, 11.4, RED), (11.4, 11.6, PURPLE)):
        layer(a, lambda one: ball(one, x, y, 3.1, 2.6, t, -0.1), t[0])
        for dx, dy, c in ((0, 0, 1), (1, -1, 1), (-1, 1, 1), (0, -1, 4), (1, 0, 4), (-1, 0, 5)):   # wrinkles
            put(a, int(x) + dx, int(y) + dy, t[c])
    a = out["spoiled_food"] = plate(ROT)
    layer(a, lambda one: ball(one, 7.4, 8.2, 5.0, 3.9, ROT, 0.6), ROT[0])
    piece(a, 5.4, 8.2, OLIVE, 1.7, 1.5); piece(a, 9.6, 6.8, MILK, 1.9, 1.5, -0.9); piece(a, 8.4, 10.2, BROWN, 1.7, 1.3); piece(a, 11.4, 10, OLIVE, 1.4, 1.2, 0.8)
    dots(a, [(9, 6, GREEN[2]), (10, 7, GREEN[2]), (5, 6, ROT[1]), (7, 6, ROT[1])])
    for x, y in ((3, 3), (12, 2)):                                  # flies
        put(a, x, y, DARK[0]); put(a, x + 1, y, DARK[0]); put(a, x, y - 1, CHINA[3]); put(a, x + 2, y - 1, CHINA[3])
    return out


if __name__ == "__main__":
    made = meals()
    for name, icon in made.items():
        icon.save(os.path.join(ICONS, name + ".png"))
    print("meals: %d icons" % len(made))
