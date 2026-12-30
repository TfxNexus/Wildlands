"""Makes the fruit trees you plant (2.9): the game's own trees (pack/trees.png) in other greens, with
blossom drawn on them and the fruit of the item icons.

Usage (from the project folder):   python tools/draw_orchard.py      Requires Pillow.
Run it after import_assets.py, clear_ground.py and draw_crops.py, before build_icons.py. It writes:
  assets/art/orchard.png   64 px cells, the tile at the bottom in the middle. A row per tree, in the
                           order of data/crops.json; five stages with two pictures each: sapling,
                           small, young, in blossom, with fruit
  tools/icons/             the saplings and the fruit
"""
import colorsys
import math
import os
import random

from PIL import Image

from draw_cave_plants import ball, layer, leaf, stalk
from draw_crops import GREEN, LEAFY, RED, SACK, SHADOW, STRAW
from draw_deep_things import put
from draw_deeps import ICONS
from draw_holes import hexed
from generate_art import OUT

C, T = 64, 16
EARTH = hexed("2c1c18", "4a3024", "6a4632", "8a6044", "a87c58", "c49c74")
BARK = hexed("2a1614", "4a2820", "6e4030", "945c40", "b87c54", "d8a478")
OLIVE = hexed("203020", "37502a", "567236", "7c9648", "a6b862", "d4dc94")
WINE = hexed("2c1428", "4c2040", "6e3054", "924a68", "b87284", "dca8ac")
DEEP = hexed("12302a", "1c4c34", "2e6e3c", "4c924a", "80b85c", "bcdc88")
PINK = hexed("7c3458", "b85c80", "e08ca8", "f6b8c8", "fcdce2", "ffffff")
WHITE = hexed("7a7a70", "aeb09c", "d8dac8", "f0f0e4", "fcfcf6", "ffffff")
YELLOW = hexed("4c5a14", "7c8a1c", "b0b430", "d8d050", "f0ec88", "fcfcd0")
CITRUS = hexed("6a2c08", "b05410", "e8821c", "fca83c", "fccc74", "fff0c0")
PLUMS = hexed("1c1440", "342468", "523c94", "7a60b8", "a894d8", "dcd4f4")
FIGS = hexed("26142c", "442448", "683a60", "8e5a7c", "b88ca0", "e0c4cc")
CHERRY = hexed("40060e", "7c0c18", "b81c24", "e04038", "f88070", "ffd0c4")
# leaves of the sapling, blossom, fruit, size of a fruit on the tree
TREES = {
    "apple": (GREEN, PINK, RED, 10), "pear": (LEAFY, WHITE, YELLOW, 11), "cherry": (GREEN, PINK, CHERRY, 11),
    "orange": (DEEP, WHITE, CITRUS, 10), "plum": (WINE, WHITE, PLUMS, 10), "fig": (OLIVE, YELLOW, FIGS, 10),
}


def base(cell, hue, rich, light, clean=False):
    """One of the game's own trees, its leaves in another green. Trunk, roots and shadow stay."""
    x, y = cell
    img = Image.open(os.path.join(OUT, "pack", "trees.png")).convert("RGBA").crop((x * C, y * C, x * C + C, y * C + C))
    leaves = set()
    for px in range(C):
        for py in range(C):
            r, g, b, a = img.getpixel((px, py))
            if a < 200:
                continue
            h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
            if clean and py > 36 and v > 0.6 and s < 0.62 and g > 120:            # the pale threads of a swamp tree
                img.putpixel((px, py), (0, 0, 0, 0))
            elif clean and py > 53:                                         # roots
                continue
            elif g >= r * 0.98 and g > b * 0.9 or (h > 0.4 and v < 0.35):
                h += (hue - h) * (0.85 if abs(hue - h) > 0.25 else 0.7)   # keep a little of the drift from light to dark
                rgb = colorsys.hsv_to_rgb(h % 1, min(1, s * rich), min(1, v * light))
                img.putpixel((px, py), tuple(round(c * 255) for c in rgb) + (255,))
                leaves.add((px, py))
    if clean:                                                             # what is left of the threads: thin, low, loose
        for turn in range(8):
            thin = [p for p in leaves if p[1] > 38 and sum((p[0] + a, p[1] + b) in leaves for a in (-1, 0, 1) for b in (-1, 0, 1)) < 6]
            for q in thin:
                leaves.discard(q)
                img.putpixel(q, (0, 0, 0, 0))
        for q in [q for q in leaves if q[1] > 36 and any((q[0] + a, q[1] + b) not in leaves and img.getpixel((q[0] + a, q[1] + b))[3] < 200 for a, b in ((0, 1), (1, 0), (-1, 0)))]:
            img.putpixel(q, WINE[0] + (255,))
        crown, (img, green) = img, base((3, 0), 0.3, 1, 1)                # and on the trunk of the big tree
        for q in green:
            img.putpixel(q, (0, 0, 0, 0))
        for x, y in sorted(leaves):
            img.putpixel((x + 2, y + 5), crown.getpixel((x, y)))
        leaves = {(x + 2, y + 5) for x, y in leaves}
    return img, leaves


# which tree of trees.png (column, row), then hue, colour and light of its leaves
BASES = {
    "apple": ((3, 0), 0.27, 1.0, 1.0), "pear": ((0, 0), 0.22, 0.95, 1.12), "cherry": ((3, 0), 0.36, 0.8, 0.88),
    "orange": ((0, 0), 0.38, 1.1, 0.92), "plum": ((0, 3), 0.94, 0.6, 1.12, True), "fig": ((0, 2), 0.24, 0.85, 0.92),
}


def small(img, scale):
    """The same tree, younger: smaller, in its own colours, standing on the same spot."""
    w = round(C * scale)
    tones = sorted({p[:3] for n, p in img.getcolors(C * C) if p[3] > 200})
    out = Image.new("RGBA", (C, C))
    little = img.resize((w, w), Image.BOX)
    for x in range(w):
        for y in range(w):
            r, g, b, a = little.getpixel((x, y))
            if a < 40:
                continue
            if a >= 150:
                near = min(tones, key=lambda t: (t[0] - r) ** 2 + (t[1] - g) ** 2 + (t[2] - b) ** 2)
                out.putpixel((x + (C - w) // 2, y + C - w - round(3 * (1 - scale))), near + (255,))
            else:
                out.putpixel((x + (C - w) // 2, y + C - w - round(3 * (1 - scale))), SHADOW + (70,))
    return out


def fruit_picture(name, size):
    """The item icon, at the size it has on the tree."""
    icon = icons()[name]
    icon = icon.crop(icon.getbbox())
    tones = sorted({p[:3] for n, p in icon.getcolors(C * C) if p[3] > 200})
    wide = max(3, round(size * icon.width / max(icon.size)))
    high = max(3, round(size * icon.height / max(icon.size)))
    big = icon.resize((wide * 8, high * 8), Image.NEAREST).resize((wide, high), Image.BOX)
    out = Image.new("RGBA", (wide, high))
    for x in range(wide):
        for y in range(high):
            r, g, b, a = big.getpixel((x, y))
            if a > 120:
                out.putpixel((x, y), min(tones, key=lambda t: (t[0] - r) ** 2 + (t[1] - g) ** 2 + (t[2] - b) ** 2) + (255,))
    return out


def darken(img, leaves, x, y, by):
    if (x, y) in leaves:
        r, g, b, a = img.getpixel((x, y))
        img.putpixel((x, y), (round(r * by), round(g * by), round(b * by), a))


def places(leaves, n, seed, apart, edge):
    """Spots in the crown, well apart, spread evenly: of many tries the ones farthest from the rest."""
    inner = sorted(p for p in leaves if all((p[0] + a, p[1] + b) in leaves for a, b in ((-edge, 0), (edge, 0), (0, -edge), (0, edge), (0, 0))))
    dice = random.Random(seed)
    out = []
    while inner and len(out) < n:
        tries = [dice.choice(inner) for i in range(14)]
        far = lambda p: min([math.hypot(p[0] - q[0], (p[1] - q[1]) * 1.15) for q in out] or [99])
        p = max(tries, key=far)
        if far(p) < apart:
            break
        out.append(p)
    return sorted(out, key=lambda p: p[1])


def leaf_tones(name):
    """Six greens of the grown tree, dark to light."""
    img, leaves = base(*BASES[name])
    tones = sorted((img.getpixel(p)[:3] for p in leaves), key=lambda c: c[0] * 3 + c[1] * 6 + c[2])
    return [tones[round((len(tones) - 1) * at)] for at in (0.03, 0.2, 0.42, 0.64, 0.84, 0.995)]


def young_leaf(img, x, y, turn, long, wide, tones, light):
    """A leaf with a bend: the upper half in the light, the lower half in shade, a rib between them."""
    a = math.radians(turn)
    ux, uy = math.sin(a), -math.cos(a)
    side = 1 if ux >= 0 else -1                                           # which half faces up
    for px in range(C):
        for py in range(C):
            dx, dy = px + 0.5 - x, py + 0.5 - y
            t = (dx * ux + dy * uy) / long
            if not 0 <= t <= 1:
                continue
            off = (dx * -uy + dy * ux) * -side - math.sin(t * math.pi) * 0.5  # above the rib is positive
            half = wide / 2 * math.sin(math.pi * min(1, t * 0.92 + 0.1)) ** 0.75
            if abs(off) > half:
                continue
            tone = light + (0.9 if off > 0.35 else -0.9) + 0.7 * t - (0.5 if t < 0.2 else 0)
            if abs(off) <= 0.35:
                tone = light - 0.3
            put(img, px, py, tones[max(1, min(5, round(tone)))])


def young_tree(img, x, foot, high, tones, v, size=1.0):
    """A stem with its leaves in three layers: dark ones behind, light ones in front, one outline round all."""
    way = -1 if v else 1

    def stem(one):
        for k in range(high + 1):
            bend = round(math.sin(k / high * math.pi) * 0.8) * way
            for d, tone in ((-1, 4), (0, 3), (1, 1)) if k < high * 0.55 else ((-1, 4), (0, 2)):
                put(one, x + d + bend, foot - k, BARK[max(1, tone - (k > high * 0.6))])
    layer(img, stem, BARK[0])
    top = foot - high

    for turn, up, long, wide, light in ((-22, 2, 8, 4.4, 1.7), (30, 2, 8, 4.4, 1.5), (-106, -3, 7.5, 4.4, 2.0), (110, -3, 7.5, 4.4, 1.8),
                                        (-66, 0, 9, 4.8, 3.1), (70, 0, 9, 4.8, 2.7), (3, 1, 7.5, 4.6, 3.7)):
        if size < 1 and abs(turn) > 90:                                   # no room for the low ones in an icon
            continue
        # each leaf has its own dark edge, so the front ones stand clear of those behind
        layer(img, lambda one: young_leaf(one, x + 0.5, top + 1 - up * size, turn * way, long * size, wide * size, tones, light), tones[0] if light < 3 else tones[1])
    outline_all(img, tones[0], top + 4)


def outline_all(img, tone, low):
    """The darkest green round the whole crown."""
    solid = {(x, y) for x in range(img.width) for y in range(min(low, img.height)) if img.getpixel((x, y))[3] == 255}
    for x, y in solid:
        if any((x + a, y + b) not in solid for a, b in ((-1, 0), (1, 0), (0, -1))) and img.getpixel((x, y))[:3] not in BARK:
            put(img, x, y, tone)


def tree(name, stage, v):
    tones, petals, fruit, size = TREES[name]
    seed = list(TREES).index(name) * 11 + v * 5
    if stage == 0:                                                       # the sapling you planted, without its sack
        img = Image.new("RGBA", (C, C))
        for x in range(C):
            for y in range(C):
                d = ((x + 0.5 - 33.5) / 9) ** 2 + ((y + 0.5 - 60.5) / 3.2) ** 2
                if d <= 1:
                    img.putpixel((x, y), SHADOW + (78 if d < 0.55 else 46,))
        layer(img, lambda one: ball(one, 32.5, 60, 5.4, 2.6, EARTH, 0.2), EARTH[0])   # the earth it was set in
        for x, y, tone in ((29, 59, 5), (31, 60, 2), (35, 60, 4), (34, 61, 1), (30, 61, 4), (36, 61, 2)):
            put(img, x, y, EARTH[tone])
        young_tree(img, 32, 59, 11, leaf_tones(name), v)
        return img
    img, leaves = base(*BASES[name])
    if v:
        img = img.transpose(Image.FLIP_LEFT_RIGHT)
        leaves = {(C - 1 - x, y) for x, y in leaves}
    if stage < 3:
        return small(img, (0.45, 0.72)[stage - 1])
    if stage == 3:
        for i, (x, y) in enumerate(places(leaves, 22, seed, 5.6, 3)):     # blossom, lit from the upper left
            big = i % 5 < 3
            flower = {(0, -1): 5, (-1, 0): 5, (1, 0): 3, (0, 1): 3, (0, 0): 4}
            if big:                                                       # five round petals and a yellow heart
                flower = {(-1, -2): 5, (0, -2): 5, (1, -2): 4, (-2, -1): 5, (-1, -1): 5, (0, -1): 4, (1, -1): 4, (2, -1): 3, (-2, 0): 4, (-1, 0): 4,
                          (1, 0): 3, (2, 0): 2, (-1, 1): 4, (0, 1): 2, (1, 1): 3, (-1, 2): 3, (1, 2): 2, (-2, 1): 3, (2, 1): 2}
            for a, b in {(a + c, b + d) for a, b in flower for c, d in ((1, 1), (0, 1), (1, 2))} - set(flower):
                darken(img, leaves, x + a, y + b, 0.7)
            for (a, b), tone in flower.items():
                put(img, x + a, y + b, petals[tone])
            if big:
                put(img, x, y, STRAW[4])
        return img
    picture = fruit_picture(name, size)
    w, h = picture.size
    for i, (x, y) in enumerate(places(leaves, 7, seed + 3, 9.5, 5)):
        one = picture.transpose(Image.FLIP_LEFT_RIGHT) if i % 3 == 2 else picture
        left, top = x - w // 2, y - h // 2
        for px in range(w):                                               # its shade on the leaves
            for py in range(h):
                if one.getpixel((px, py))[3]:
                    darken(img, leaves, left + px + 1, top + py + 2, 0.72)
        img.paste(one, (left, top), one)
    return img


def icons():
    new = lambda: Image.new("RGBA", (T, T))
    out = {}
    for name, (tones, petals, fruit, size) in TREES.items():     # a young tree with its roots in a sack
        a = out[name + "_sapling"] = new()
        young_tree(a, 7, 12, 5, leaf_tones(name), 0, 0.72)

        def sack(one):
            ball(one, 8, 12.6, 4, 2.8, SACK, 0.2)
            for x in range(5, 11):
                put(one, x, 10, fruit[3 if x < 9 else 2])                # a ribbon in the colour of the fruit
        layer(a, sack, SACK[0])
    for name in TREES:
        tones, petals, fruit, size = TREES[name]
        a = out[name] = new()
        if name == "cherry":
            layer(a, lambda one: (stalk(one, 5, 9, 9, 2, 0.0, LEAFY), stalk(one, 11, 10, 9, 2, 0.0, LEAFY)), GREEN[0])
            layer(a, lambda one: leaf(one, 9, 2, 100, 6, 3.4, GREEN), GREEN[0])
            for x, y in ((11, 11), (5, 10.6)):
                layer(a, lambda one: ball(one, x, y, 3.3, 3.2, fruit, 0.2), fruit[0])
            continue
        layer(a, lambda one: stalk(one, 8, 5, 9, 1, 0.0, BARK), BARK[0])
        layer(a, lambda one: leaf(one, 9, 3, 72, 5.6, 3.4, GREEN), GREEN[0])

        def body(one):
            if name == "pear":
                ball(one, 7.8, 10.2, 4.9, 4.4, fruit, 0.1); ball(one, 8.1, 6.2, 2.9, 3.4, fruit, 0.2)
            elif name == "fig":
                for i in range(12):
                    t = i / 11
                    ball(one, 8, 10.2 - 5.6 * t, 4.9 * (1 - t) ** 0.7 + 1.1, 4.2 * (1 - t) + 1.2, fruit, 0.1)
                for y in range(7, 13):
                    put(one, 6, y, fruit[4]); put(one, 10, y, fruit[1])
            elif name == "apple":
                ball(one, 6, 9, 4.2, 4.9, fruit, 0.2); ball(one, 10, 9, 4.2, 4.9, fruit, -0.2)
                put(one, 7, 5, fruit[1]); put(one, 8, 5, fruit[1]); put(one, 8, 6, fruit[2])
            else:
                ball(one, 8, 9.2, 5.6 if name == "orange" else 5, 5.2, fruit, 0.1)
                if name == "orange":
                    for x, y in ((6, 8), (9, 7), (11, 10), (7, 12), (9, 11), (5, 10)):
                        put(one, x, y, fruit[2])
                else:
                    for y in range(5, 13):                               # the seam
                        put(one, 10 - (y < 7) - (y > 11), y, fruit[1])
        layer(a, body, fruit[0])
    return out


if __name__ == "__main__":
    sheet = Image.new("RGBA", (C * 10, C * len(TREES)))
    for y, name in enumerate(TREES):
        for stage in range(5):
            for v in range(2):
                sheet.paste(tree(name, stage, v), ((stage * 2 + v) * C, y * C))
    sheet.save(os.path.join(OUT, "orchard.png"))
    for name, icon in icons().items():
        icon.save(os.path.join(ICONS, name + ".png"))
    print("orchard")
