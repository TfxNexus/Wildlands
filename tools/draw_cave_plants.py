"""Draws the plants of the caves, the Deeps and the Core, one for each region, and what you pick. All original.

Usage (from the project folder):   python tools/draw_cave_plants.py      Requires Pillow.
Run it after draw_deep_things.py, before build_icons.py. It writes:
  assets/art/cave_plants.png   32 px cells, the tile is the 16 px square at (8, 16). Three pictures
                               across; rows: pale cap, sweet root, frost bell, stone pear, puffball,
                               sea grapes, glass lily, moon reed, ghost orchid; cinder melon, glass thorn, wire vine
  tools/icons/<item>.png       one for each but the moon reed, the glass thorn and the wire vine, which give something else
"""
import math
import os

from PIL import Image

from draw_deep_things import outline, put
from draw_deeps import ICONS
from draw_holes import hexed, pick, rnd
from generate_art import OUT

C = 32
INK = (24, 18, 34)
CREAM = hexed("5a4a4c", "8c7a70", "b8a690", "dccdb0", "f4ead0", "fffaec")
EARTH = hexed("2a1f26", "44333a", "64505a", "8c7680")
LEAF = hexed("1c3230", "2c5244", "447a54", "6ca264", "a0c880", "d4ecb0")
ORANGE = hexed("5a2a20", "96482a", "cc7440", "eca05c", "fccc90", "fff0d0")
FROST = hexed("2c3c64", "4a6c9c", "78a4cc", "a8d0e8", "d8f0fa", "ffffff")
SILVER = hexed("24404c", "3c6470", "5c8c90", "8cb4b0", "c0dcd0", "ecfaf0")
SAGE = hexed("2c3c34", "4a6450", "70906c", "9cb88c", "c8d8b0", "f0f4d8")
PLUM = hexed("4c1c3c", "842c58", "bc4c74", "e07c90", "f8b4b0", "ffe8dc")
MOSS = hexed("20301c", "38502a", "5a7838", "86a04c", "b8c878", "e4ecb0")
BEAD = hexed("0c3c40", "1a6460", "2c9480", "5cc49c", "a4e8bc", "ecfff0")
KELP = hexed("142c34", "204c4c", "2f7064", "4c9878", "80c094", "c0e4b8")
LILAC = hexed("3a3068", "645aa0", "9488cc", "c0b8ec", "e4e0fc", "ffffff")
BLUE = hexed("20285a", "38488c", "5474b8", "80a4dc", "b8d4f4", "f0f8ff")
MOON = hexed("204058", "387090", "64a8b8", "a0dcd4", "d8f8e8", "ffffff")
REED = hexed("1c2c3c", "2c4c58", "447474", "6c9c8c", "a0c4a8", "d8ecd0")
ROSE = hexed("4c3448", "886078", "c094a4", "e4c0c4", "f8e4e0", "ffffff")
STONE = hexed("2a2430", "4a414c", "6b6066", "8d8280", "b0a496", "d6c9b2")


def layer(img, draw, ink=INK):
    """One part with its own line round it, laid over what is there."""
    one = Image.new("RGBA", img.size)
    draw(one)
    outline(one, ink)
    img.alpha_composite(one)


def ball(img, cx, cy, rx, ry, tones, shift=0.0):
    for x in range(math.floor(cx - rx), math.ceil(cx + rx) + 1):
        for y in range(math.floor(cy - ry), math.ceil(cy + ry) + 1):
            dx, dy = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
            if dx * dx + dy * dy > 1:
                continue
            tone = 3.1 - 1.25 * dx - 1.45 * dy + shift - (0.6 if dx * dx + dy * dy > 0.75 and dx + dy > 0.3 else 0)
            if math.hypot(dx + 0.38, dy + 0.42) < 0.24:
                tone = 5
            put(img, x, y, pick(tones, max(1, min(5, tone))))


def dome(img, cx, low, wide, high, tones):
    """The cap of a mushroom."""
    for x in range(math.floor(cx - wide / 2), math.ceil(cx + wide / 2) + 1):
        dx = (x + 0.5 - cx) / (wide / 2)
        if abs(dx) > 1:
            continue
        top = low - high * math.sqrt(1 - dx * dx)
        for y in range(round(top), low + 1):
            tone = 3.9 - 1.3 * dx - 1.7 * (y - top) / high * 0.8
            if y == low:
                tone = 1.2
            put(img, x, y, pick(tones, max(1, min(5, tone))))


def stalk(img, x0, y0, x1, y1, half, tones, bend=0.0):
    steps = int(max(abs(x1 - x0), abs(y1 - y0)) * 2) + 1
    for i in range(steps + 1):
        t = i / steps
        cx = x0 + (x1 - x0) * t + bend * math.sin(t * math.pi)
        cy = y0 + (y1 - y0) * t
        for x in range(round(cx - half), round(cx + half) + 1):
            put(img, x, round(cy), pick(tones, 3.6 if x < cx else 2.2 if x > cx else 3.0))


def leaf(img, x0, y0, turn, long, wide, tones, curl=0.0):
    """Pointed at both ends, light on the upper half, with a vein. `turn` in degrees from up."""
    x, y = x0, y0
    spots = []
    for i in range(int(long * 3) + 1):
        t = i / (long * 3)
        a = math.radians(turn + curl * t)
        x += math.sin(a) / 3
        y -= math.cos(a) / 3
        spots.append((x, y, a, wide / 2 * math.sin(math.pi * min(1, t ** 0.75 * 0.94 + 0.06)) + 0.3, t))
    for px in range(img.width):
        for py in range(img.height):
            best = None
            for sx, sy, a, half, t in spots:
                dx, dy = px + 0.5 - sx, py + 0.5 - sy
                d = math.hypot(dx, dy)
                if d <= half and (best is None or d < best[0]):
                    best = (d, dx * math.cos(a) + dy * math.sin(a), a, t, half)
            if best:
                d, off, a, t, half = best
                up = -(math.cos(a) * 0.6 + math.sin(a) * 0.8) * (1 if off > 0 else -1)
                tone = 2.7 + 0.9 * up + 0.8 * (t - 0.4)
                if d < 0.42 and wide >= 3.5:
                    tone = 1.8
                put(img, px, py, pick(tones, max(1, min(5, tone))))


def soil(img, cx, foot, half, tones=EARTH):
    for x in range(cx - half, cx + half + 1):
        high = 3.4 * (1 - abs((x - cx) / (half + 0.5)) ** 1.6) + rnd(x, cx, 7) * 0.9 - 0.6
        if high < 0.3:
            continue
        for y in range(round(foot - high), foot + 1):
            put(img, x, y, pick(tones, 3.0 - (y - foot + high) * 0.8 - (x - cx) / half * 0.5))


def flip(img):
    """Turned round, but light keeps coming from the left: used where the shape is what counts."""
    return img.transpose(Image.FLIP_LEFT_RIGHT)


# --- One for each region --------------------------------------------------------------------

def one_cap(img, x, foot, tall, wide):
    def draw(one):
        stalk(one, x, foot, x, foot - tall, wide * 0.17, CREAM)
        dome(one, x + 0.5, foot - tall + 1, wide, wide * 0.62, CREAM)
    layer(img, draw)


def pale_cap(v):
    img = Image.new("RGBA", (C, C))
    for spot in ([(10, 27, 6, 8), (21, 27, 5, 7), (15, 29, 9, 12), (22, 30, 2, 5)],
                 [(20, 27, 8, 10), (11, 28, 6, 9), (16, 30, 3, 6)],
                 [(13, 27, 10, 11), (22, 28, 6, 9), (9, 30, 3, 6), (17, 30, 3, 5)])[v]:
        one_cap(img, *spot)
    return img


def sweet_root(v):
    img = Image.new("RGBA", (C, C))
    lean = (0, 6, -6)[v]
    for turn, long, curl in ((-62, 10, -35), (58, 10, 40), (-30, 13, -25), (32, 13, 25), (2, 14, 8)):
        layer(img, lambda one: leaf(one, 16, 21, turn + lean, long, 4.6, LEAF, curl), LEAF[0])
    layer(img, lambda one: (ball(one, 16, 24.5, 5, 5, ORANGE), [box_line(one, x, y, w) for x, y, w in ((13, 24, 3), (16, 27, 3))]), ORANGE[0])
    if v:
        layer(img, lambda one: ball(one, 16 + (6 if v == 1 else -6), 26.5, 3, 3, ORANGE), ORANGE[0])
    layer(img, lambda one: soil(one, 16, 29, 7))
    return img


def box_line(img, x, y, wide):
    for i in range(wide):
        put(img, x + i, y, ORANGE[2])


def frost_bell(v):
    img = Image.new("RGBA", (C, C))
    for turn, long in ((-66, 9), (64, 9), (-40, 8), (38, 8)):
        layer(img, lambda one: leaf(one, 16, 29, turn, long, 3.6, SILVER, turn * 0.4), SILVER[0])
    for x, y in ([(7, 15), (24, 17), (19, 10)], [(8, 11), (23, 14)], [(7, 18), (12, 11), (24, 13)])[v]:
        way = -1 if x < 16 else 1

        def arch(one):                                         # up, over, and down to the bell
            stalk(one, 16, 28, x - way * 3, y - 3, 0.4, SILVER, -way * 1.5)
            for a, b in ((-3, -4), (-2, -5), (-1, -5), (0, -4), (0, -3), (0, -2)):
                put(one, x + way * a, y + b, SILVER[4])
        layer(img, arch, SILVER[0])

        def bell(one):
            for i, half in enumerate((1, 2, 3, 3, 3, 4)):
                for px in range(-half, half + 1):
                    tone = 3.6 - px / half * 1.3 - (0.9 if i == 0 else 0) + (0.8 if px == -half + 1 else 0)
                    if i == 5 and px % 2 == 0:
                        continue                               # a frilled hem
                    put(one, x + px, y - 1 + i, pick(FROST, max(1, min(5, tone))))
            put(one, x, y + 5, ORANGE[4])
        layer(img, bell, FROST[0])
    return img


def stone_pear(v):
    img = Image.new("RGBA", (C, C))
    pads = ([(9, 25, 4.5, 4.5), (23, 25.5, 4.5, 4), (12, 18, 4, 4.5), (20, 18.5, 3.6, 4), (16, 24.5, 5.5, 5)],
            [(21, 24, 5, 5), (11, 25.5, 5, 4.2), (20, 15.5, 4, 4.5), (15.5, 27, 3.5, 3)],
            [(16, 16, 4.4, 5), (9.5, 24.5, 4.8, 4.6), (22.5, 24.5, 4.8, 4.6), (16, 25, 5, 4.8)])[v]
    fruit = ([(11, 12), (21, 13), (24, 21)], [(20, 10), (10, 21), (24, 19)], [(14, 10), (19, 10), (9, 20)])[v]
    for x, y in fruit:
        layer(img, lambda one: ball(one, x + 0.5, y + 0.5, 2.6, 3, PLUM), PLUM[0])
    for spot in pads:
        def pad(one):
            ball(one, *spot, SAGE)
            for a, b in ((-1.5, -0.5), (1.5, 0.5), (0, 2)):    # fine pale thorns
                put(one, spot[0] + a, spot[1] + b, SAGE[5])
        layer(img, pad, SAGE[0])
    return img


def puffball(v):
    img = Image.new("RGBA", (C, C))
    for spot in ([(9.5, 24, 4.5, 4.5), (22.5, 24.5, 4, 4), (16, 21.5, 7, 7)],
                 [(21, 21.5, 6, 6), (11, 24, 5, 5)],
                 [(11, 20.5, 5.5, 6), (21.5, 23, 5.5, 5), (15, 26.5, 3, 2.6)])[v]:
        def puff(one):
            x, y, rx, ry = spot
            ball(one, x, y, rx, ry, CREAM)
            for i in range(int(rx * 2)):                       # warts, denser at the crown
                a, d = rnd(i, v, 3) * 6.28, rnd(i, v, 4) * 0.75
                put(one, x + math.cos(a) * d * rx, y - ry * 0.2 + math.sin(a) * d * ry, MOSS[3] if i % 3 else CREAM[1])
        layer(img, puff)
    layer(img, lambda one: soil(one, 16, 30, 12, MOSS[:4]), MOSS[0])
    for x, turn in ((6, -25), (11, 8), (21, -8), (26, 25)):
        layer(img, lambda one: leaf(one, x, 30, turn, 5, 2, MOSS), MOSS[0])
    return img


def sea_grapes(v):
    img = Image.new("RGBA", (C, C))
    for x, turn, long in ((8, -34, 12), (24, 34, 12), (13, -12, 16)):
        layer(img, lambda one: leaf(one, x if v != 1 else 32 - x, 30, turn if v != 1 else -turn, long, 4.2, KELP, turn * 0.8), KELP[0])
    for x, y0, n in ([(11, 28, 5), (20, 28, 6)], [(16, 28, 7), (23, 29, 4)], [(9, 29, 4), (16, 28, 6), (23, 29, 4)])[v]:
        def bunch(one):
            for i in range(n):
                y = y0 - i * 2.4
                ball(one, x - 1.6 + (i % 2) * 3.2, y, 2.1, 2.1, BEAD)
            ball(one, x, y0 - n * 2.4, 1.7, 1.8, BEAD)
        layer(img, bunch, BEAD[0])
    return img


def glass_lily(v):
    img = Image.new("RGBA", (C, C))
    x, y = ((16, 14), (14, 13), (18, 15))[v]
    for turn, long in ((-70, 11), (70, 11), (-42, 8), (44, 8)):
        layer(img, lambda one: leaf(one, 16, 29, turn, long, 4.4, BLUE, turn * 0.35), BLUE[0])
    layer(img, lambda one: stalk(one, 16, 29, x, y + 3, 0.6, BLUE), BLUE[0])
    if v:
        bud = 25 if v == 1 else 8
        layer(img, lambda one: stalk(one, 16, 28, bud, 20, 0.4, BLUE), BLUE[0])
        layer(img, lambda one: leaf(one, bud, 21, 12 if v == 1 else -12, 6, 4, LILAC), LILAC[0])
    for turn in (-88, 88, -52, 52, -20, 20):
        layer(img, lambda one: leaf(one, x, y + 5, turn, 10 if abs(turn) < 80 else 9, 4.4, LILAC, -turn * 0.25), LILAC[0])
    ball(img, x + 0.5, y + 4, 2.2, 1.8, ORANGE, 1.4)
    return img


def moon_reed(v):
    img = Image.new("RGBA", (C, C))
    for x, turn in ((10, -24), (22, 26), (14, -8), (19, 10)):
        layer(img, lambda one: leaf(one, x, 30, turn, 15 - abs(turn) * 0.1, 2.6, REED, turn * 1.2), REED[0])
    for x, x1, top in ([(13, 10, 9), (18, 21, 12), (16, 16, 4)], [(12, 8, 13), (15, 14, 5), (20, 23, 8)], [(14, 12, 6), (18, 20, 4), (21, 25, 13)])[v]:
        layer(img, lambda one: stalk(one, x, 30, x1, top + 3, 0.0, REED), REED[0])

        def head(one):
            for y in range(top, top + 8):
                half = 0 if y == top else 1
                for a in range(-half, half + 1):
                    put(one, x1 + a, y, MOON[5 if a < 0 and y < top + 4 else 4 if a <= 0 else 3])
        layer(img, head, MOON[1])
    return img


def ghost_orchid(v):
    img = Image.new("RGBA", (C, C))
    for turn, long in ((-60, 9), (62, 9), (-25, 7)):
        layer(img, lambda one: leaf(one, 16, 28, turn, long, 3.8, SAGE, turn * 0.5), SAGE[0])
    ways = ([(9, 9), (22, 12)], [(22, 8)], [(8, 13), (17, 6), (25, 12)])[v]
    for x, y in ways:
        layer(img, lambda one: stalk(one, 16, 27, x, y + 2, 0.3, SAGE, (x - 16) * 0.25), SAGE[0])
    for x, y in ways + [(16 + (3 if v == 1 else -3), 18)]:
        def bloom(one):
            for turn, long in ((-90, 4.6), (90, 4.6), (-35, 4.4), (35, 4.4), (180, 5)):
                leaf(one, x, y + 1, turn, long, 3.2, ROSE, 0)
            ball(one, x + 0.5, y + 1.5, 1.4, 1.4, PLUM, 0.4)
        layer(img, bloom, ROSE[0])

    for x, y, rx, ry in ((11, 28.5, 3.4, 2.2), (20.5, 28.5, 4, 2.4), (15.5, 29.3, 2.4, 1.6)):   # between fallen stones
        layer(img, lambda one: ball(one, x, y, rx, ry, STONE, -0.4))
    return img


CINDER = hexed("170f14", "33242a", "523c3c", "7a5c52", "a88670", "dcc0a0")
EMBER = hexed("5a1414", "a42c14", "e05a1c", "fa9a34", "ffd470", "fff6cc")
GLASS = hexed("0a0714", "1c1634", "352a5e", "5c4c92", "9c8cd0", "f0eaff")
BRASS = hexed("3a2620", "6b4a30", "a07840", "d0aa5c", "f2dc98", "fff4cc")
COPPER = hexed("3a1a14", "74331f", "b0582f", "de8a50", "f8bc84", "ffe8c4")


def melon(one, x, y, r):
    """Black rind with glowing seams, like the ground it grows from."""
    ball(one, x, y, r, r * 0.9, CINDER)
    for i in range(-1, 2):
        for k in range(-int(r), int(r) + 1):
            px = x + i * r * 0.55 * math.sqrt(max(0, 1 - (k / r) ** 2))
            if math.hypot((px - x) / r, k / r) < 0.86:
                put(one, px, y + k * 0.86, EMBER[4 if k < -r * 0.2 else 3 if k < r * 0.4 else 2])


def cinder_melon(v):
    img = Image.new("RGBA", (C, C))
    for turn, long in ((-70, 12), (68, 12), (-34, 10), (38, 10)):
        layer(img, lambda one: leaf(one, 16, 27, turn, long, 4.8, CINDER, turn * 0.5), CINDER[0])
    for x, y, r in ([(10, 24, 4), (21, 23.5, 5)], [(16, 22, 6.2)], [(9, 25, 3.4), (16, 20.5, 4.4), (23, 25, 4)])[v]:
        layer(img, lambda one: melon(one, x + 0.5, y, r), CINDER[0])
        layer(img, lambda one: stalk(one, x, round(y - r), x + 1, round(y - r) - 2, 0.0, CINDER), CINDER[0])
    return img


def glass_thorn(v):
    """A thorn bush that turned to glass."""
    img = Image.new("RGBA", (C, C))
    for turn, long in ([(-64, 13), (60, 13), (-38, 16), (34, 17), (-8, 21), (14, 12)], [(-52, 15), (66, 12), (24, 20), (-18, 18), (4, 12)], [(-68, 12), (52, 15), (-28, 20), (2, 17), (28, 13)])[v]:
        layer(img, lambda one: leaf(one, 16, 29, turn, long, 3.4, GLASS, -turn * 0.2), GLASS[0])
    for x, y in ([(7, 19), (22, 12), (15, 9)], [(23, 13), (11, 14)], [(10, 13), (17, 14), (25, 20)])[v]:    # drops of light in it
        for a, b, c in ((0, 0, 5), (1, 0, 4), (0, 1, 4), (-1, 0, 4), (0, -1, 4)):
            put(img, x + a, y + b, LILAC[c])
    return img


def wire_vine(v):
    """It grew out of the old cables, or they out of it."""
    img = Image.new("RGBA", (C, C))
    for x0, x1, top, bend in ([(12, 6, 13, -3), (20, 26, 11, 3), (16, 15, 5, 2)], [(13, 9, 7, -4), (19, 24, 12, 3)], [(11, 7, 16, -2), (17, 20, 6, 3), (21, 26, 17, 2)])[v]:
        layer(img, lambda one: stalk(one, x0, 30, x1, top, 0.5, COPPER, bend), COPPER[0])
        for y, way in ((top + 4, 1), (top + 9, -1), (top + 13, 1)):
            x = x0 + (x1 - x0) * (30 - y) / (30 - top)
            if y < 28:
                layer(img, lambda one: leaf(one, x, y, 62 * way, 6, 3.2, LEAF, 20 * way), LEAF[0])

        def bulb(one):
            ball(one, x1 + 0.5, top - 1.5, 2.6, 2.8, EMBER, 1.0)
            for a in (-1, 0, 1):
                put(one, x1 + a, top + 1, BRASS[3 - a])
        layer(img, bulb, BRASS[0])
    layer(img, lambda one: soil(one, 16, 30, 8, CINDER[:4]), CINDER[0])
    return img


# --- What you pick --------------------------------------------------------------------------

def icons():
    def new():
        return Image.new("RGBA", (16, 16))
    out = {}
    a = out["pale_cap"] = new()
    layer(a, lambda one: (stalk(one, 11, 13, 11, 8, 0.9, CREAM), dome(one, 11.5, 9, 7, 4.5, CREAM)))
    layer(a, lambda one: (stalk(one, 6, 14, 6, 7, 1.4, CREAM), dome(one, 6.5, 8, 11, 6.4, CREAM)))
    a = out["sweet_root"] = new()
    for turn in (-15, 65, 25):
        layer(a, lambda one: leaf(one, 10, 6, turn, 6, 3, LEAF), LEAF[0])

    def root(one):
        for i in range(12):
            t = i / 11
            ball(one, 10 - 7 * t, 6 + 7.5 * t, 3.4 * (1 - t) + 0.7, 3.4 * (1 - t) + 0.7, ORANGE)
        ball(one, 9.3, 6.8, 3.4, 3.4, ORANGE)
    layer(a, root, ORANGE[0])
    a = out["frost_bell"] = new()
    layer(a, lambda one: leaf(one, 8, 4, 78, 7, 3.4, SILVER), SILVER[0])
    layer(a, lambda one: stalk(one, 6, 1, 7, 4, 0.0, SILVER), SILVER[0])

    def bell(one):
        for i, half in enumerate((1, 2, 3, 4, 4, 4, 5, 5)):
            for px in range(-half, half + 1):
                if i == 7 and px % 2:
                    continue
                tone = 3.7 - px / half * 1.3 - (0.9 if i == 0 else 0) + (0.8 if px == -half + 1 else 0)
                put(one, 7 + px, 5 + i, pick(FROST, max(1, min(5, tone))))
        put(one, 7, 13, ORANGE[4]); put(one, 7, 12, ORANGE[3])
    layer(a, bell, FROST[0])
    a = out["stone_pear"] = new()

    def pear(one):
        ball(one, 8, 9.5, 5.2, 5, PLUM); ball(one, 8, 5.5, 3.4, 3.4, PLUM)
        for p in ((6, 9), (10, 8), (8, 12), (10, 11), (7, 6)):
            put(one, *p, PLUM[5])
        for p in (6, 8, 10):
            put(one, p, 2, SAGE[3]); put(one, p, 1, SAGE[4])
    layer(a, pear, PLUM[0])
    a = out["puffball"] = new()

    def puff(one):
        ball(one, 8, 7.5, 6, 5.6, CREAM)
        for p in ((6, 9), (9, 5), (11, 8), (8, 8), (10, 11), (5, 6)):
            put(one, *p, MOSS[3])
        for px in range(6, 10):
            put(one, px, 13, CREAM[2])
    layer(a, puff)
    a = out["sea_grapes"] = new()
    layer(a, lambda one: leaf(one, 8, 4, 70, 6, 3, KELP), KELP[0])

    def bunch(one):
        for x, y in ((5, 4), (9, 4.5), (3.5, 7.5), (7.5, 7.5), (11, 8), (5.5, 10.5), (9.5, 11), (7.5, 13)):
            ball(one, x, y, 2.2, 2.2, BEAD)
    layer(a, bunch, BEAD[0])
    a = out["glass_lily"] = new()
    layer(a, lambda one: stalk(one, 8, 14, 8, 9, 0.5, BLUE), BLUE[0])
    for turn in (-88, 88, -48, 48, -16, 16):
        layer(a, lambda one: leaf(one, 7.5, 11, turn, 7 if abs(turn) > 60 else 8, 3.8, LILAC, -turn * 0.3), LILAC[0])
    ball(a, 8, 10, 1.8, 1.5, ORANGE, 1.4)
    a = out["ghost_orchid"] = new()
    for turn, long in ((-90, 6), (90, 6), (-35, 6.4), (35, 6.4), (180, 6)):
        layer(a, lambda one: leaf(one, 7.5, 8, turn, long, 4, ROSE), ROSE[0])
    layer(a, lambda one: ball(one, 8, 8.5, 1.9, 1.9, PLUM, 0.4), ROSE[1])
    a = out["cinder_melon"] = new()
    layer(a, lambda one: melon(one, 8, 9, 5.8), CINDER[0])
    layer(a, lambda one: stalk(one, 8, 3, 10, 1, 0.0, LEAF), LEAF[0])
    layer(a, lambda one: leaf(one, 8, 3, -70, 5, 2.6, LEAF), LEAF[0])
    return out


if __name__ == "__main__":
    rows = [pale_cap, sweet_root, frost_bell, stone_pear, puffball, sea_grapes, glass_lily, moon_reed, ghost_orchid, cinder_melon, glass_thorn, wire_vine]
    sheet = Image.new("RGBA", (C * 3, C * len(rows)))
    for y, make in enumerate(rows):
        for v in range(3):
            sheet.paste(make(v), (v * C, y * C))
    sheet.save(os.path.join(OUT, "cave_plants.png"))
    for name, icon in icons().items():
        icon.save(os.path.join(ICONS, name + ".png"))
    print("cave plants")
