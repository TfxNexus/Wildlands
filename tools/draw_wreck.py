"""The shipwreck: assets/art/wreck.png, one picture of 112 px. All original.

Usage (from the project folder):   python tools/draw_wreck.py     Requires Pillow.

A small trader driven onto the beach. You look down on the deck and along the near side: the bow
(left) is half buried, the middle torn open so that the ribs show, the stern stands up with its
cabin. Drawn part by part from the back to the front with the tools of draw_shafts.py: each part
is round or has a thickness, has its own outline and throws a shadow on what lies behind it.
"""
import math
import os

from PIL import Image

from draw_holes import N, hexed, mix, noise, pick, rnd
from draw_shafts import INK, IRON, MOSS, OAK, ROPE, RUST, SHADOW, VOID, Layer

ART = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "art")
HULL = hexed("1f120f", "3a2118", "5a3421", "7b4a2b", "9c6538", "bd854e", "dcae74")
DECK = hexed("2a2024", "443638", "61504c", "7f6c60", "9c8874", "b9a68a", "d3c3a2")
SAIL = hexed("4e4650", "7c7070", "a89a8e", "cfc2aa", "ebe0c6", "faf4e2")
SAND = hexed("9a7448", "b99058", "d3ab6e", "e6c78e", "f4dda8")
LEFT, RIGHT = 9, 102


def u(x):
    return (x - LEFT) / (RIGHT - LEFT)


def near(x):                     # the top of the near side
    t = u(x)
    return 73 - 12 * max(0, 0.42 - t) ** 1.6 / 0.42 ** 1.6 - 9 * max(0, t - 0.55) ** 1.5 / 0.45 ** 1.5


def far(x):                      # the far rail
    t = u(x)
    return near(x) - 15 * max(0.0, math.sin(math.pi * min(1, 0.02 + t * 0.86))) ** 0.6


def low(x):                      # the keel
    t = u(x)
    return 104 - 24 * max(0, 0.24 - t) ** 1.7 / 0.24 ** 1.7 - 7 * max(0, t - 0.86) / 0.14


def curve(layer, f, x0, x1, r, seed, colours=OAK, shade=0.0, step=6):
    """A beam that follows a line y = f(x)."""
    x = x0
    while x < x1:
        n = min(x1, x + step)
        layer.log(x, f(x), n, f(n), r, seed, colours, shade)
        x = n
    return layer


def planks(layer, x, y, along, v, tones, lit, seed, tall):
    """One pixel of planks: `v` counts them, `tall` is how many px one is high."""
    row, f = int(v), v % 1
    px = f * tall
    tone = lit + (rnd(row, seed) - 0.5) * 1.3
    joint = (along + int(rnd(row, seed + 1) * 27)) % 27
    if px < 1:
        tone += 1.0
    elif px > tall - 1:
        tone -= 2.0
    elif px > tall - 2:
        tone -= 0.6
    if joint == 0:
        tone -= 2.2
    elif joint == 1:
        tone += 0.7
    elif joint in (3, 25) and 1 <= px < 2:
        tone -= 2.0                                    # nails
    elif noise(along / 5, row * 3 + px * 0.8, seed + 2) < 0.27:
        tone -= 0.9                                    # grain
    layer.put(x, y, pick(tones, max(0, min(6.4, tone))))


def in_hole(x, y):
    row = int((y - near(x)) / 5)
    jag = (2, -3, 3, -2, 4, -1, 2, 0)[row % 8]
    return 42 + jag + row * 0.8 < x < 66 - (-2, 3, -1, -4, 2, -2, 1, 0)[row % 8] - row * 0.7


def sail(base):
    cloth = Layer()
    for x in range(12, 52):
        ragged = 45 + 5 * math.sin(x * 0.5) + 3 * math.sin(x * 1.7) - abs(x - 32) * 0.35
        for y in range(18, 56):
            top = 24 - (x - 12) * 0.17 + 1.6 * math.sin((x - 12) / 40 * math.pi * 4) ** 2
            tear = ((x - 23) / 3.2) ** 2 + ((y - 36) / 5) ** 2 < 1 or ((x - 43) / 2.2) ** 2 + ((y - 28) / 4) ** 2 < 1
            if y < top or y > ragged or tear or x < 13 + 1.5 * math.sin(y * 0.6) or x > 50 - (y - 18) * 0.2 + 2 * math.sin(y * 0.8):
                continue
            fold = math.sin(x * 0.55 + (y - top) * 0.05) + 0.5 * math.sin(x * 1.3 + 1)
            belly = (y - top) / 26
            tone = 3.3 + 1.2 * fold - 0.9 * abs(belly - 0.35) - (0.9 if y > ragged - 2 else 0) + (0.8 if y < top + 1 else -0.9 if y < top + 3 else 0)
            colour = pick(SAIL, max(0, tone))
            if 9 < y - top < 13:                        # a faded stripe
                colour = mix(colour, (164, 60, 50), 0.62)
            cloth.put(x, y, colour)
    for x, y in ((30, 38), (31, 38), (30, 39), (31, 39), (32, 39), (30, 40), (31, 40)):       # a patch
        if cloth.has(x, y):
            cloth.put(x, y, SAIL[2])
    cloth.onto(base, cast=(3, 4), dark=0.3)


def ship():
    base = Layer()
    # --- the far side: you see the inside of its planks above the deck
    inner = Layer()
    for x in range(LEFT + 3, 88):
        for y in range(int(far(x)) - 6, int(far(x)) + 1):
            planks(inner, x, y, x, (y - far(x) + 12) / 4, HULL, 2.5, 5, 4)
    inner.onto(base, cast=(0, 0))
    for x in range(18, 84, 9):
        Layer().log(x, far(x) - 7, x, far(x), 1.2, x, HULL, 0.8).onto(base, cast=(1, 0))
    curve(Layer(), lambda x: far(x) - 7, LEFT + 2, 87, 1.9, 3).onto(base, cast=(0, 3))
    # --- the deck
    deck = Layer()
    for x in range(LEFT + 2, 92):
        for y in range(int(far(x)) + 1, int(near(x)) + 1):
            d = y - far(x)
            planks(deck, x, y, x, d / 3.6 + 20, DECK, 4.2 - (1.5 if d < 3 else 0) - 0.4 * abs(u(x) - 0.4), 9, 3.6)
    for x in range(38, 70):                              # torn open above the hole
        edge = far(x) + 7 + 2.6 * math.sin(x * 1.1) + 1.6 * math.sin(x * 0.5)
        for y in range(int(edge), int(near(x)) + 1):
            if 41 + (y * 5 % 4) < x < 67 - (y * 3 % 5):
                deck.put(x, y, VOID)
    deck.onto(base, cast=(0, 0))
    for x, y0 in ((46, 0), (53, 2), (60, 1)):            # ends of broken boards over it
        end = Layer()
        for i in range(5):
            y = far(x) + 5 + y0 + i
            end.box(x, int(y), x + 2, int(y), DECK[5 if i < 3 else 4]); end.put(x + 2, int(y), DECK[2])
        end.onto(base, cast=(1, 2))
    # a hatch on the foredeck
    hatch = Layer()
    for x in range(25, 38):
        for y in range(62, 69):
            edge = x in (25, 37) or y in (62, 68)
            hatch.put(x, y, OAK[5 if y == 62 or x == 25 else 2] if edge else VOID if (x - 25) % 3 and (y - 62) % 3 else HULL[3])
    hatch.onto(base)
    # --- mast, yard, ropes
    for a, b in (((36, 12), (15, 62)), ((37, 12), (62, 60)), ((38, 14), (79, 40))):
        Layer().rope(*a, *b).onto(base, cast=(0, 0))
    sail(base)
    mast = Layer().log(33, 68, 37, 8, 3.0, 21)
    for i, (x, tall) in enumerate(((35, 3), (36, 6), (37, 4), (38, 7), (39, 2))):
        for k in range(tall):
            mast.put(x, 7 - k, OAK[5 if i < 3 else 3])
    mast.onto(base, cast=(4, 2), dark=0.35)
    for y in (22, 44, 58):
        band = Layer()
        x = 33 + (68 - y) / 60 * 4
        for k in range(-3, 4):
            band.box(round(x + k), y, round(x + k), y + 1, IRON[4 if k < -1 else 3 if k < 2 else 1])
        band.onto(base, cast=(0, 1))
    Layer().log(9, 23, 56, 15, 1.9, 22).onto(base, cast=(1, 4))
    for x in (13, 19, 25, 31, 43, 49):                   # the sail is lashed to it
        y = 23 - (x - 9) * 0.17
        for k in range(-2, 3):
            base.put(x, round(y) + k, ROPE[3 if k < 0 else 2 if k < 2 else 1]); base.put(x + 1, round(y) + k, ROPE[1])
    foot = Layer()                                        # a ring of wood at its foot
    for x in range(28, 39):
        for y in range(66, 71):
            if ((x - 33) / 5) ** 2 + ((y - 68) / 2.2) ** 2 <= 1:
                foot.put(x, y, OAK[5 if y < 68 else 3])
    foot.onto(base, cast=(2, 2))
    Layer().log(33, 67, 33.4, 60, 3.0, 21).onto(base, cast=(0, 0))
    # --- the cabin at the stern: its roof from above, its wall towards the deck
    roof = lambda x: near(x) - 24 - (x - 74) * 0.16
    top = Layer()
    for x in range(74, 105):
        for y in range(int(roof(x)) - 13, int(roof(x)) + 1):
            if x > 74 + (roof(x) - y) * 0.35:
                planks(top, x, y, x, (y - roof(x) + 40) / 3.6, DECK, 4.6, 31, 3.6)
    top.onto(base, cast=(0, 0))
    for x in range(80, 106, 8):                           # the far railing
        Layer().log(x, roof(x) - 19, x, roof(x) - 12, 1.3, x).onto(base, cast=(0, 0))
    curve(Layer(), lambda x: roof(x) - 19, 79, 104, 1.5, 33).onto(base, cast=(0, 2))
    wall = Layer()
    for x in range(74, 98):
        for y in range(int(roof(x)), int(near(x)) + 1):
            planks(wall, x, y, y, (x - 74) / 4 + 60, HULL, 4.6 - (y - roof(x)) / 13, 37, 4)
    wall.onto(base, cast=(0, 3))
    # a door that hangs open, and a window with a last pane
    hole = Layer(); hole.box(78, int(roof(80)) + 7, 84, int(near(81)) - 1, VOID); hole.onto(base, cast=(0, 0))
    leaf = Layer()
    for x in range(75, 79):
        for y in range(int(roof(77)) + 8 + (78 - x) // 2, int(near(77)) + 1 + (78 - x) // 2):
            leaf.put(x, y, OAK[5 if x == 75 else 4 if x < 78 else 2])
    for y in (int(roof(77)) + 11, int(near(77)) - 4):
        leaf.box(75, y, 78, y, IRON[3])
    leaf.onto(base)
    Layer().log(77, roof(80) + 6, 86, roof(85) + 6, 1.4, 40).onto(base, cast=(0, 2))
    y0 = int(roof(91)) + 8
    pane = Layer()
    for x in range(88, 95):
        for y in range(y0, y0 + 8):
            edge = x in (88, 94) or y in (y0, y0 + 7)
            pane.put(x, y, OAK[6 if y == y0 else 5 if x == 88 else 2] if edge else VOID)
    pane.box(91, y0 + 1, 91, y0 + 6, OAK[3]); pane.box(89, y0 + 3, 93, y0 + 3, OAK[3])
    for x, y, c in ((92, 1, (150, 206, 222)), (93, 1, (96, 150, 178)), (92, 2, (96, 150, 178)), (89, 5, (74, 120, 150))):
        pane.put(x, y0 + y, c)
    pane.onto(base)
    # --- the near side: planks that run together at the bow
    hull = Layer()
    for x in range(LEFT, RIGHT + 1):
        a, b = near(x), low(x)
        for y in range(int(a), int(b) + 1):
            tall = max(4.6, (b - a) / 7)
            lit = 5.1 - 2.4 * abs(u(x) - 0.3) ** 1.3 - 1.5 * max(0, (y - a) / (b - a)) ** 1.6
            planks(hull, x, y, x, max(0, y - a) / tall, HULL, lit, 51, tall)
            if in_hole(x, y):
                del_edge = any(not in_hole(x + k, y) for k in (-1, 1))
                hull.put(x, y, VOID if not del_edge else HULL[1])
    # the ends of the torn planks are pale
    for x in range(36, 74):
        for y in range(int(near(x)), int(low(x))):
            if hull.p[x, y][:3] not in (VOID, HULL[1]) and (in_hole(x + 1, y) or in_hole(x - 1, y)):
                hull.put(x, y, HULL[6 if in_hole(x + 1, y) else 5] if (y - near(x)) % 5 < 3 else HULL[1])
    hull.onto(base, cast=(0, 0))
    # inside: the far planks, faint, and the ribs
    for x in range(38, 72):
        for y in range(int(near(x)) - 9, int(low(x)) + 1):
            if base.p[x, y][:3] == VOID and y > near(x) + 2:
                f = (y - near(x)) % 5
                if f > 1:
                    base.put(x, y, mix(VOID, HULL[2], 0.5 if noise(x / 6, y / 3, 3) > 0.45 else 0.28))
    ribs = Layer()
    for i, x0 in enumerate((45, 51.5, 58, 64)):
        head = (58, 67, 60, 65)[i]
        pts = [(x0 + (i - 1.5) * 1.6 * math.sin(t / 8 * math.pi) + 0.5, head + (102 - head) * t / 8) for t in range(9)]
        for a, b in zip(pts, pts[1:]):
            ribs.log(*a, *b, 1.8, 60 + i, OAK, 0.2)
    hidden = Layer()                                       # only where the side is open
    for x in range(N):
        for y in range(N):
            if ribs.has(x, y) and (y < near(x) + 1 or in_hole(x, y)):
                hidden.p[x, y] = ribs.p[x, y]
    hidden.onto(base, cast=(2, 1), dark=0.5)
    loose = Layer().log(41, 91, 69, 84, 1.6, 70, HULL)     # a plank that fell across
    loose.onto(base, cast=(1, 3), dark=0.55)
    # wales: thick beams along the side, broken at the hole
    for at, r in ((0.40, 1.7),):
        line = lambda x: near(x) + (low(x) - near(x)) * at
        for a, b in ((LEFT + 1, 41), (68, RIGHT - 1)):
            curve(Layer(), line, a, b, r, 80, OAK, 0.3).onto(base, cast=(0, 2), dark=0.32)
    # the rail
    for a, b in ((LEFT, 43), (66, RIGHT - 1)):
        curve(Layer(), lambda x: near(x) - 1, a, b, 2.2, 81).onto(base, cast=(0, 3), dark=0.38)
    for x in (17, 27, 72):                                 # cleats
        c = Layer(); c.box(x, int(near(x)) - 5, x + 1, int(near(x)) - 2, IRON[3]); c.box(x - 1, int(near(x)) - 5, x + 3, int(near(x)) - 5, IRON[4]); c.onto(base)
    # stem and broken bowsprit
    Layer().log(13, 55, 2, 46, 2.0, 82).onto(base)
    Layer().end(2.5, 46.5, 1.6).onto(base, cast=(0, 0))
    stem = Layer()
    for a, b in (((10, 55), (8.6, 66)), ((8.6, 66), (9.6, 78)), ((9.6, 78), (14, 88)), ((14, 88), (20, 96))):
        stem.log(*a, *b, 2.3, 83)
    stem.onto(base)
    Layer().end(10, 54.5, 2.6).onto(base)
    # --- the stern: a strip of its back, turned from the light, and the corner post
    back = Layer()
    edge = lambda y: 108 - (0.10 * (y - 34) if y < 72 else 3.8 + 9 * ((y - 72) / 30) ** 2)
    corner = lambda y: 98 - (0.02 * (y - 34) if y < 72 else 0.8 + 7 * ((y - 72) / 30) ** 2)
    for y in range(int(roof(98)), 101):
        for x in range(int(corner(y)), int(edge(y)) + 1):
            planks(back, x, y, x + 9, (y + (x - corner(y)) * 0.45) / 5 + 90, HULL, 2.9 - (y - 34) / 60, 91, 5)
    back.onto(base, cast=(0, 0))
    for y in (int(near(98)) + 1, int(near(98)) + 17):
        Layer().log(corner(y), y, edge(y) + 1, y + 4, 1.6, 92, OAK, 1.6).onto(base, cast=(0, 2))
    post = Layer()
    ys = [int(roof(98)) - 1, 50, 64, 74, 84, 92, 100]
    for a, b in zip(ys, ys[1:]):
        post.log(corner(a), a, corner(b), b, 2.0, 93)
    post.onto(base, cast=(2, 1))
    rudder = Layer()
    for y in range(76, 103):
        for x in range(int(edge(y)) + 1, int(edge(y)) + 5 + (y - 76) // 9):
            rudder.put(x, y, pick(HULL, 3.6 - (x - edge(y)) * 0.45 - (y - 76) / 26 - (rnd(x, y // 4) > 0.8)))
    rudder.onto(base)
    for y in (81, 93):
        p = Layer(); p.box(int(edge(y)) - 3, y, int(edge(y)) + 3, y + 1, IRON[3]); p.box(int(edge(y)) - 3, y, int(edge(y)) + 3, y, IRON[4]); p.onto(base, cast=(0, 1))
    # the edge of the roof and the near railing
    curve(Layer(), roof, 74, 106, 2.0, 94).onto(base, cast=(0, 4), dark=0.5)
    for x in (76, 84, 98, 105):
        Layer().log(x, roof(x) - 8, x, roof(x) - 1, 1.4, x).onto(base, cast=(1, 1))
    curve(Layer(), lambda x: roof(x) - 8, 75, 87, 1.5, 95).onto(base, cast=(0, 2))
    curve(Layer(), lambda x: roof(x) - 8 + (x - 97) * 0.1, 96, 106, 1.5, 96).onto(base, cast=(0, 2))
    lamp = Layer()
    lx, ly = 103, int(roof(103)) - 21
    lamp.box(lx + 2, ly - 2, lx + 3, ly - 1, IRON[4]); lamp.box(lx, ly, lx + 5, ly, IRON[4]); lamp.box(lx + 1, ly + 1, lx + 4, ly + 5, RUST[3])
    lamp.box(lx + 2, ly + 2, lx + 2, ly + 4, (255, 246, 206)); lamp.box(lx + 4, ly + 1, lx + 4, ly + 5, IRON[1]); lamp.box(lx, ly + 6, lx + 5, ly + 6, IRON[2])
    lamp.onto(base, cast=(0, 0))
    # --- anchor on its chain
    for i in range(9):
        y = int(near(21)) + 1 + i * 2
        base.put(21 + i % 2, y, IRON[4]); base.put(21 + i % 2, y + 1, IRON[1])
    a = Layer()
    a.box(21, 81, 22, 93, IRON[3]); a.box(21, 81, 21, 93, IRON[4]); a.box(18, 83, 25, 84, OAK[4]); a.box(18, 83, 25, 83, OAK[6])
    for i in range(13):
        w = math.pi * i / 12
        x, y = 21.5 - 6 * math.cos(w), 89 + 5 * math.sin(w)
        a.box(round(x), round(y), round(x) + 1, round(y) + 1, IRON[3 if x < 22 else 2]); a.put(round(x), round(y), IRON[4])
    a.box(14, 87, 16, 88, IRON[4]); a.box(27, 87, 29, 88, IRON[3])
    a.onto(base)
    # --- weed and barnacles
    for i in range(46):
        x, y = 11 + int(rnd(i, 1) * 88), 84 + int(rnd(i, 2) * 14)
        if base.has(x, y) and base.p[x, y][:3] in HULL and not in_hole(x, y):
            for k in range(2 + int(rnd(i, 3) * 4)):
                if base.has(x, y + k):
                    base.put(x, y + k, MOSS[max(0, 3 - k)]); base.put(x + 1, y + k, MOSS[max(0, 1 - k // 2)])
        x, y = 70 + int(rnd(i, 4) * 28), 88 + int(rnd(i, 5) * 12)
        if i % 3 == 0 and base.has(x, y) and base.p[x, y][:3] in HULL:
            base.put(x, y, (224, 218, 204)); base.put(x + 1, y, (150, 142, 140)); base.put(x, y + 1, (96, 84, 84))
    return base


def cargo(base):
    # sand blown against the hull, in soft heaps
    sand = Layer()
    for x in range(1, 111):
        bank = 100 - 7 * math.exp(-((x - 13) / 10) ** 2) - 3.5 * math.exp(-((x - 56) / 11) ** 2) - 4 * math.exp(-((x - 96) / 9) ** 2) + math.sin(x * 0.5) * 0.9
        end = 107 + 1.8 * math.sin(x * 0.3) - 5 * max(0, abs(x - 56) - 44) / 11
        for y in range(int(bank), min(N - 1, int(end))):
            d = y - bank
            tone = 4.3 - d * 0.28 + 0.9 * (noise(x / 4, y / 2, 7) - 0.5) - (0.9 if y > end - 2 else 0)
            if noise(x / 9, y / 2.2, 17) > 0.68:
                tone -= 0.8                                # ripples
            sand.put(x, y, pick(SAND, max(0, tone)))
    for x in range(N):
        for y in range(N):
            if sand.p[x, y][3]:
                base.p[x, y] = sand.p[x, y]
    # crate: top, front, side
    crate = Layer()
    for x in range(26, 41):
        for y in range(91, 107):
            if y < 95:
                tone = 5.6 - (0.9 if (y - 91) == 3 else 0) - (1.6 if (x - 26) % 5 == 4 else 0)
            else:
                rim = x < 28 or x > 38 or y < 97 or y > 104
                cross = abs((x - 27) - (y - 95)) < 1.6
                tone = (4.8 if x < 28 or y < 97 else 3.6) if rim else 4.4 if cross else 2.4 - ((x - 28) % 3 == 0)
                tone -= (x - 26) * 0.05
            crate.put(x, y, pick(OAK, max(0, tone)))
    for x, y in ((27, 96), (39, 96), (27, 105), (39, 105)):
        crate.put(x, y, IRON[4])
    crate.onto(base, cast=(4, 2))
    # barrel on its side: hoops, and its round end
    barrel = Layer().log(76, 101, 91, 101, 5.4, 44)
    for x in (78, 83, 88):
        for y in range(95, 108):
            if barrel.has(x, y):
                barrel.put(x, y, pick(IRON, 4.6 - abs(y - 99) * 0.55)); barrel.put(x + 1, y, pick(IRON, 2.6 - abs(y - 99) * 0.3))
    barrel.onto(base, cast=(3, 2))
    Layer().end(76, 101, 4.6).onto(base, cast=(0, 0))
    # planks and the snapped-off top of the mast
    Layer().log(45, 105, 66, 101, 1.8, 45, HULL).onto(base)
    Layer().log(52, 101, 60, 107, 1.4, 46, HULL).onto(base)
    Layer().end(66, 101, 1.5).onto(base, cast=(0, 0))
    for x, y in ((71, 106), (73, 105), (44, 101)):
        base.put(x, y, RUST[4]); base.put(x + 1, y, RUST[3]); base.put(x, y + 1, RUST[2])
    for x0 in (26, 33, 76, 84, 47, 61):                    # sand in front of it all
        for i in range(7):
            for k in range(2):
                if k < 1 or 1 < i < 5:
                    base.put(x0 + i, 107 - k, SAND[3 if k else 2])


def main():
    base = ship()
    cargo(base)
    out = Image.new("RGBA", (N, N))
    for x in range(N):
        for y in range(N):
            if ((x - 57) / 54) ** 2 + ((y - 103) / 6.5) ** 2 <= 1:
                out.putpixel((x, y), SHADOW)
    out.alpha_composite(base.img)
    out.save(os.path.join(ART, "wreck.png"))
    print("wreck.png", out.size)


if __name__ == "__main__":
    main()
