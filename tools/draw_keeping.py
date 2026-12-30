"""Draws what you need to keep animals (2.9). All original.

Usage (from the project folder):   python tools/draw_keeping.py      Requires Pillow and numpy.
Run it after draw_creatures.py and draw_crops.py, before build_icons.py. It writes:
  assets/art/keeping.png   32 px cells, the tile at the bottom in the middle. Rows:
                           hen house (empty, with a hen in it), goat shed (empty, with a goat in it),
                           trough (feed none, some, much; for each: water none, some, much), hive
                           (honey none, some, much), manure in the soil, compost in the soil
  tools/icons/             these four, the hen, the goat, the swarm, and what the animals give
"""
import math
import os

from PIL import Image

from draw_cave_plants import CREAM, ball, layer, leaf
from draw_crops import DRY, GREEN, SACK, SHADOW, STEEL, STRAW, WOOD, stand
from draw_deep_things import outline, put
from draw_deeps import ICONS
from draw_holes import hexed, pick, rnd
from generate_art import OUT

C, T = 32, 16
THATCH = hexed("4a3018", "7a5424", "a87c34", "cca04c", "e6c474", "f8e4a8")
PLANK = hexed("3a1e18", "643824", "8c5434", "ac7044", "c89060", "e4b888")
DARK = hexed("1a1018", "2a1a20", "3c2628", "503430", "68463a", "84604a")
STONE = hexed("2a2834", "48485a", "6a6c80", "9094a4", "b8bcc4", "dee0e0")
WATER = hexed("16304c", "245078", "3478a4", "56a4c8", "8ccce0", "d8f4f8")
HONEY = hexed("6a3408", "a85c0c", "dc8c14", "f8b82c", "fcdc68", "fff6bc")
MILK = hexed("5a6478", "a0acc0", "ccd6e0", "eaf0f2", "fafcfa", "ffffff")
YOLK = hexed("8a4408", "c87010", "f09c1c", "fcc038", "fce078", "fff8c8")
DUNG = hexed("24160f", "3e2718", "5a3a22", "765030", "946a42", "b48a5c")


def ground(img, cx, cy, rx, ry):
    for x in range(img.width):
        for y in range(img.height):
            d = ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2
            if d <= 1 and img.getpixel((x, y))[3] == 0:
                img.putpixel((x, y), SHADOW + (90 if d < 0.6 else 52,))


def boards(img, x0, y0, x1, y1, tones, across=True, seed=0, tone=3.2):
    """Boards with a lit upper edge, a dark seam, some grain and nails."""
    for x in range(x0, x1 + 1):
        for y in range(y0, y1 + 1):
            at, along = (y - y0, x) if across else (x - x0, y)
            k = at // 4
            t = tone + (rnd(k, seed, 1) - 0.5) * 0.8 + (0.9 if at % 4 == 0 else -1.5 if at % 4 == 3 else 0)
            t += 0.6 * (rnd(along // 3, at, seed) - 0.5) - 0.7 * (x - x0) / max(1, x1 - x0)
            img.putpixel((x, y), pick(tones, max(1, min(5, t))) + (255,))


def roof(img, cx, top, eave, half, tones, seed, ridge=2):
    """A roof of straw seen from the front and a little from above: bundles in rows, lit from the left."""
    def draw(one):
        for y in range(top, eave + 1):
            t = (y - top) / (eave - top)
            wide = half * (0.62 + 0.38 * t ** 0.7)
            for x in range(math.floor(cx - wide), math.ceil(cx + wide)):
                u = (x + 0.5 - cx) / wide
                if abs(u) > 1:
                    continue
                row = (y - top + (1 if rnd(x // 2, seed, 3) > 0.5 else 0)) % 5
                tone = 3.5 - 1.1 * u - 0.5 * t + (0.9 if row == 0 else -1.3 if row == 4 else 0) + (rnd(x, (y - top) // 5, seed) - 0.5) * 1.5
                if y - top < ridge:
                    tone = 4.6 - u
                put(one, x, y + (1 if y == eave and rnd(x, seed, 8) > 0.5 else 0), pick(tones, max(1, min(5, tone))))
    layer(img, draw, tones[0])


def animal(name, column=0, row=0):
    """One picture of a creature, cut to what is drawn."""
    sheet = Image.open(os.path.join(OUT, "creatures", name + ".png")).convert("RGBA")
    c = sheet.height // 3
    one = sheet.crop((column * c, row * c, column * c + c, row * c + c))
    return one.crop(one.getbbox())


def peeking(img, name, box, down):
    """An animal that looks out of a doorway: only what is inside `box` shows."""
    who = animal(name)
    left = (box[0] + box[2] + 1 - who.width) // 2
    for x in range(who.width):
        for y in range(who.height):
            c = who.getpixel((x, y))
            px, py = left + x, box[1] + down + y
            if c[3] and box[0] <= px <= box[2] and box[1] <= py <= box[3]:
                img.putpixel((px, py), c)


def hen_house(there):
    img = Image.new("RGBA", (C, C))
    ground(img, 17.5, 29, 11, 2.6)
    for x in (9, 21):                                                     # it stands on stones
        layer(img, lambda one: ball(one, x + 0.5, 28.4, 2.2, 1.8, STONE), STONE[0])

    def wall(one):
        boards(one, 7, 15, 24, 26, PLANK, True, 1)
        for x in (7, 8, 23, 24):                                          # corner posts
            for y in range(14, 28):
                put(one, x, y, PLANK[(5, 3, 3, 1)[(7, 8, 23, 24).index(x)]])
    layer(img, wall, PLANK[0])
    for x in range(9, 23):                                                # shade under the eaves
        for y in (16, 17):
            c = img.getpixel((x, y))
            img.putpixel((x, y), tuple(round(v * (0.55 if y == 16 else 0.75)) for v in c[:3]) + (255,))
    for x in range(12, 20):                                               # a round doorway
        for y in range(17, 27):
            if y > 19 or math.hypot(x + 0.5 - 16, y + 0.5 - 20.5) < 4.1:
                put(img, x, y, DARK[1 if y < 23 else 2])
    for x, y in ((11, 20), (11, 21), (11, 22), (11, 23), (11, 24), (11, 25), (11, 26), (12, 18), (13, 17), (14, 16), (15, 16), (16, 16), (17, 16), (18, 17), (19, 18), (20, 20), (20, 21), (20, 22), (20, 23), (20, 24), (20, 25), (20, 26)):
        put(img, x, y, PLANK[4 if x < 16 else 2])
    if there:
        peeking(img, "hen", (12, 17, 19, 26), 2)
    for x in range(12, 20):                                               # straw on the threshold
        for y in (25, 26):
            if rnd(x, y, 4) > (0.25 if y == 26 else 0.6):
                put(img, x, y, THATCH[2 + int(rnd(x, y, 5) * 3)])

    def ramp(one):
        for y in range(27, 31):
            for x in range(13 - (y - 27) // 2, 19 + (y - 27) // 2):
                put(one, x, y, PLANK[4 if y % 2 else 2] if x < 18 else PLANK[1])
    layer(img, ramp, PLANK[0])
    roof(img, 16, 3, 15, 11.4, THATCH, 3)
    for x in range(12, 20):                                               # a pole along the ridge
        put(img, x, 3, WOOD[4]); put(img, x, 4, WOOD[2])
    return img


def goat_shed(there):
    img = Image.new("RGBA", (C, C))
    ground(img, 17.5, 29.6, 13, 2.6)

    def back(one):
        boards(one, 6, 13, 25, 28, DARK, False, 2, 2.3)
        for x in range(6, 26):                                            # deep straw on the floor
            for y in range(23, 30):
                if y > 24 + rnd(x, 1, 7) * 2:
                    put(one, x, y, THATCH[max(1, min(5, round(2.2 + (y - 24) * 0.35 + (rnd(x // 2, y, 6) - 0.5) * 2.4)))])
    layer(img, back, DARK[0])
    for x in range(7, 25):
        for y in (13, 14, 15):
            c = img.getpixel((x, y))
            img.putpixel((x, y), tuple(round(v * 0.6) for v in c[:3]) + (255,))
    if there:
        peeking(img, "goat", (8, 12, 23, 28), 3)

    def front(one):                                                       # half a wall on each side, and two posts
        boards(one, 5, 20, 9, 28, PLANK, True, 5)
        boards(one, 22, 20, 26, 28, PLANK, True, 6, 2.8)
        for x0 in (5, 25):
            for y in range(12, 30):
                put(one, x0, y, WOOD[4 if x0 < 9 else 3]); put(one, x0 + 1, y, WOOD[2])
        for x in list(range(5, 10)) + list(range(22, 27)):
            put(one, x, 19, PLANK[5 if x < 16 else 4])
    layer(img, front, PLANK[0])
    roof(img, 16, 2, 13, 13, THATCH, 9)
    return img


def trough(feed, water):
    img = Image.new("RGBA", (C, C))
    ground(img, 17, 29.4, 9.6, 2)

    def box(one):
        for x in range(8, 24):
            for y in range(20, 24):
                put(one, x, y, DARK[1 if y < 22 else 2])                  # inside
        boards(one, 7, 24, 24, 28, PLANK, True, 3, 3.5)
        for x in range(7, 25):
            put(one, x, 19, PLANK[3 if x < 22 else 2]); put(one, x, 24, PLANK[5 if x < 20 else 4])
        for x in (7, 24, 16):
            for y in range(19, 25):
                put(one, x, y, PLANK[4 if x < 24 else 2])
        for x in (9, 21):                                                 # feet
            for y in (28, 29, 30):
                put(one, x, y, WOOD[3]); put(one, x + 1, y, WOOD[1])
    layer(img, box, PLANK[0])
    if feed:
        for x in range(8, 16):
            rise = 1.6 * math.sin((x - 7.5) / 8 * math.pi) if feed == 2 else 0
            for y in range(round(22 - feed - rise) if feed == 2 else 22, 24):
                put(img, x, y, STRAW[max(1, min(5, round(3.6 - (x - 8) * 0.12 + (22 - y) * 0.3 + (rnd(x, y, 2) - 0.5) * 2.6)))])
    if water:
        for x in range(17, 24):
            for y in range(20 if water == 2 else 22, 24):
                put(img, x, y, WATER[4 if y == (20 if water == 2 else 22) else 3 if (x + y) % 5 else 5])
        if water == 2:
            put(img, 18, 21, WATER[5]); put(img, 19, 21, WATER[5]); put(img, 21, 22, WATER[4])
    return img


def hive(honey):
    """A skep: coils of straw on a stool, with a hole near the foot."""
    img = Image.new("RGBA", (C, C))
    ground(img, 17, 29.6, 8.4, 2)

    def stool(one):
        for x in (10, 20):
            for y in range(26, 31):
                put(one, x, y, WOOD[4]); put(one, x + 1, y, WOOD[2])
        for x in range(8, 24):
            for y, tone in ((24, 5), (25, 4), (26, 2)):
                put(one, x, y, WOOD[max(1, tone - (x > 19))])
    layer(img, stool, WOOD[0])

    def straw(one):
        for y in range(8, 25):
            t = (y - 8) / 16
            wide = 7.4 * math.sqrt(max(0.05, 1 - (1 - min(1, t * 1.35 + 0.06)) ** 2.2))
            for x in range(math.floor(16 - wide), math.ceil(16 + wide)):
                u = (x + 0.5 - 16) / wide
                if abs(u) > 1:
                    continue
                coil = (y + round(1.2 * u * u)) % 3
                tone = 3.5 - 1.5 * u - 0.6 * t + (0.8 if coil == 0 else -1.1 if coil == 2 else 0) + (0.5 if (x + y // 3 * 2) % 4 == 0 else 0)
                put(one, x, y, pick(THATCH, max(1, min(5, tone))))
        put(one, 16, 7, THATCH[4]); put(one, 15, 7, THATCH[5]); put(one, 16, 6, THATCH[3])
    layer(img, straw, THATCH[0])
    for x, y in ((14, 21), (15, 20), (16, 20), (17, 21), (14, 22), (15, 21), (16, 21), (17, 22), (15, 22), (16, 22), (14, 23), (15, 23), (16, 23), (17, 23)):
        put(img, x, y, DARK[0])
    for x in range(13, 19):
        put(img, x, 24, WOOD[5])
    if honey:                                                             # it runs out of the hole
        for x, long in ((15, 3), (16, 2)) if honey == 1 else ((13, 3), (14, 5), (15, 4), (16, 6), (17, 3), (18, 4)):
            for k in range(long):
                put(img, x, 22 + k, HONEY[(4 if k == long - 1 else 3) if x < 17 else 2])
    return img


def crumbs(tones, bits, seed):
    """What was dug into a field: little lumps that lie loose, more to the edges where the plant is not."""
    img = Image.new("RGBA", (C, C))
    for i in range(9):
        x, y = 9 + int(rnd(i, seed, 1) * 13), 17 + int(rnd(i, seed, 2) * 13)
        if abs(x - 15.5) < 3 and abs(y - 24) < 4:
            continue
        put(img, x, y, tones[5]); put(img, x + 1, y, tones[4]); put(img, x, y + 1, tones[2]); put(img, x + 1, y + 1, tones[0])
        if i % 2:
            put(img, x + 1, y - 1, bits[3 + i % 3 // 2])
    return img


def smaller(img, tones=None):
    """A picture of 32 px as an icon of 16, in its own colours."""
    img = img.copy()
    for x in range(img.width):
        for y in range(img.height):
            if img.getpixel((x, y))[3] < 255:
                img.putpixel((x, y), (0, 0, 0, 0))
    img = img.crop(img.getbbox())
    own = [c[:3] for n, c in img.getcolors(4096) if c[3]]
    s = 15 / max(img.size)
    w, h = max(1, round(img.width * s)), max(1, round(img.height * s))
    little = img.resize((w, h), Image.BOX)
    out = Image.new("RGBA", (T, T))
    for x in range(w):
        for y in range(h):
            r, g, b, a = little.getpixel((x, y))
            if a > 120:
                out.putpixel((x + (T - w) // 2, y + T - h), min(own, key=lambda c: (c[0] - r) ** 2 + (c[1] - g) ** 2 + (c[2] - b) ** 2) + (255,))
    return out


def bee(img, x, y, way=1):
    """Six pixels and two wings."""
    for a, b, c in ((0, 0, HONEY[4]), (1, 0, DARK[0]), (2, 0, HONEY[3]), (0, 1, HONEY[2]), (1, 1, DARK[0]), (2, 1, HONEY[1]), (3, 0, DARK[1])):
        put(img, x + a * way, y + b, c)
    put(img, x, y - 1, MILK[5]); put(img, x + way, y - 2, MILK[4]); put(img, x + 2 * way, y - 1, MILK[3])


def icons():
    new = lambda: Image.new("RGBA", (T, T))
    out = {"hen_house": smaller(hen_house(True)), "goat_shed": smaller(goat_shed(False)), "trough": smaller(trough(2, 2)), "hive": smaller(hive(1))}
    a = out["hen"] = new()
    who = animal("hen", 0, 1)
    a.paste(who, ((T - who.width) // 2, T - who.height), who)
    a = out["goat"] = new()                                               # its head, from the side
    who = animal("goat", 0, 1)
    who = who.crop((who.width - 15, 0, who.width, 16))
    a.paste(who, (1, 0), who)
    a = out["egg"] = new()

    def egg(one):
        for y in range(2, 15):
            t = (y - 2) / 12
            wide = 5.2 * math.sin(math.pi * min(1, 0.09 + 0.83 * t ** 0.86)) ** 0.62
            for x in range(16):
                u = (x + 0.5 - 8) / wide
                if abs(u) <= 1:
                    put(one, x, y, pick(CREAM, max(2, min(5, 5.1 - 1.4 * u - 1.4 * t))))
        for x, y in ((6, 9), (9, 6), (10, 10), (7, 12)):
            put(one, x, y, CREAM[2])
    layer(a, egg, CREAM[0])
    a = out["fried_egg"] = new()

    def white(one):
        for x, y, rx, ry in ((7, 8.5, 5.6, 4.6), (10.4, 9.6, 4.4, 4), (5, 11, 3.4, 2.4), (9, 5.4, 3.6, 2.4)):
            ball(one, x, y, rx, ry, MILK, 1.6)
    layer(a, white, DUNG[4])
    layer(a, lambda one: ball(one, 8.4, 8, 3.2, 2.8, YOLK, 0.5), YOLK[1])
    a = out["milk"] = new()

    def bottle(one):
        for y in range(1, 15):
            wide = 1.9 if y < 5 else min(4.6, 1.9 + (y - 4) * 1.1)
            for x in range(16):
                u = (x + 0.5 - 8) / wide
                if abs(u) <= 1:
                    tones = SACK if y < 3 else MILK
                    put(one, x, y, tones[max(1, min(5, round(4.2 - 1.3 * u - (1 if y > 12 else 0))))] if y > 4 or y < 3 else MILK[max(1, round(2.4 - u))])
        for y in range(7, 12):
            put(one, 5, y, MILK[5])
    layer(a, bottle, MILK[0])
    a = out["cheese"] = new()

    def wedge(one):
        for x in range(1, 15):
            top = 9 - round((x - 1) * 0.42)
            for y in range(top, 13):
                face = y > top + 2 + (14 - x) * 0.12
                put(one, x, y, HONEY[(4 if x < 9 else 3) if face else 5])
            put(one, x, 13, HONEY[2])
        for x, y, r in ((5, 11, 1.2), (10, 10, 1.6), (12, 6.4, 1.0), (8, 7.6, 0.9)):
            ball(one, x + 0.5, y + 0.5, r, r, HONEY, -1.7)
    layer(a, wedge, HONEY[0])
    a = out["honey"] = new()

    def jar(one):
        for y in range(5, 15):
            wide = 5.6 if 6 <= y <= 13 else 4.8
            for x in range(16):
                u = (x + 0.5 - 8) / wide
                if abs(u) <= 1:
                    put(one, x, y, HONEY[max(1, min(5, round(3.6 - 1.3 * u - (y - 9) * 0.12)))])
        for x in range(4, 12):                                            # a cloth over it, tied with string
            for y, tone in ((2, 5), (3, 4), (4, 3)):
                put(one, x, y, CREAM[max(1, tone - (x > 8))])
        for x in range(3, 13):
            put(one, x, 5, WOOD[3 if x < 8 else 2])
        for y in (7, 8, 9):
            put(one, 4, y, HONEY[5])
    layer(a, jar, HONEY[0])
    a = out["swarm"] = new()

    def comb(one):
        for x in range(16):
            for y in range(16):
                if ((x - 6.5) / 6) ** 2 + ((y - 9) / 5.6) ** 2 < 1:
                    cell = ((x + (y // 2 % 2) * 2) % 4, y % 2)
                    put(one, x, y, HONEY[1 if cell in ((0, 0), (0, 1)) or y % 4 == 3 else 4 if x < 7 else 3])
    layer(a, comb, HONEY[0])
    bee(a, 10, 4); bee(a, 12, 11, -1); bee(a, 3, 6)
    for name, tones, bits in (("manure", DUNG, STRAW), ("compost", DRY, GREEN)):
        a = out[name] = new()

        def heap(one):
            for x, y, rx, ry in ((5, 11.5, 4.4, 3), (11, 11.6, 4.2, 2.8), (8, 8.6, 4.6, 3.6), (8.2, 5.8, 2.6, 2.4)):
                ball(one, x, y, rx, ry, tones)
        layer(a, heap, tones[0])
        for i, (x, y) in enumerate(((4, 10), (8, 6), (11, 11), (7, 10), (9, 8), (6, 12), (12, 12))):
            put(a, x, y, bits[4 - i % 2]); put(a, x + 1, y - (i % 2), bits[3])
        if name == "compost":
            for turn in (-50, 40):
                layer(a, lambda one: leaf(one, 8, 5, turn, 5, 2.8, GREEN), GREEN[0])
    return out


if __name__ == "__main__":
    sheet = Image.new("RGBA", (C * 9, C * 5))
    for x in range(2):
        sheet.paste(hen_house(x), (x * C, 0))
        sheet.paste(goat_shed(x), (x * C, C))
    for x in range(9):
        sheet.paste(trough(x // 3, x % 3), (x * C, C * 2))
    for x in range(3):
        sheet.paste(hive(x), (x * C, C * 3))
    sheet.paste(crumbs(DUNG, STRAW, 3), (0, C * 4))
    sheet.paste(crumbs(DRY, GREEN, 5), (C, C * 4))
    sheet.save(os.path.join(OUT, "keeping.png"))
    for name, icon in icons().items():
        icon.save(os.path.join(ICONS, name + ".png"))
    print("keeping")
