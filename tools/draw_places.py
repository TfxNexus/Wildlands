"""Draws the middle of every place underground (data/cave_places.json): two for each kind of cave and
each region of the Deeps and the Core. All original, sculpted with sculpt_big.py.

    python tools/draw_places.py            all of them
    python tools/draw_places.py forge      only this one, the others stay

Writes assets/art/cave_places.png: 96 x 96 px cells in one row, in the order of PLACES. The tile it
stands on is the 16 px square at the bottom, in the middle."""
import math
import os
import random
import sys

from PIL import Image

from sculpt_big import Sculpture, bricks, grain, planks, ramp, rings, spin

OUT = "assets/art/cave_places.png"
CELL = 96
WOOD = ramp("24161a 4a2e26 6e4632 926242 b48458 d4ac7c")
PALE = ramp("2a2024 5a463c 7e6650 a28868 c4ac86 e2d0a8")
DARK = ramp("1a141c 34282c 4c3a38 665048 82685a a08874")
IRON = ramp("1a1a26 343848 4e5466 6e7688 949cac c4ccd4")
RUST = ramp("22141a 4a2a28 6e4032 965a3c b87a4e d8a472")
ROCK = ramp("1e1a28 3c384a 575366 757184 9894a2 c0bec6")
SOOT = ramp("15121a 2a2630 403a44 5a525a 78706e 9c948c")
MOSS = ramp("18241a 2e4628 466832 648a42 8cae5a bcd284")
ICE = ramp("16294c 2f5f94 4c8aba 76b2d8 aad8ee ecfbff")
FROST = ramp("2a4468 5c84ac 8cb4d0 b6d6e6 daeef6 ffffff")
SAND = ramp("33201c 6a452c 94683c b98d56 d8b47c f0d8a6")
GOLD = ramp("3e2216 7c4a1c b07a26 dcaa3a f6d468 fff4b4")
RED = ramp("32121e 6c2430 9c3a3a c45a4a e08868 f6c09c")
BLUE = ramp("161c3a 28386a 3c5894 5880b4 86aed0 c0dcea")
CREAM = ramp("3e322e 7e6a58 a89478 ccba98 e6d8b8 faf4de")
CLOTH = ramp("2c2a20 565238 7a744a a09a62 c4be84 e4e0b0")
FIRE = ramp("5a1c14 b03a18 e06a20 f8a030 ffd464 fff8c8")
STRAW = ramp("2e2218 5e4826 866a34 ae8e48 d0b468 ecd898")
WEED = ramp("122a26 1e4a40 2e6a54 48906c 78b48c b4d8b0")
SEA = ramp("1a2830 344a50 4e6a6c 70908c 9cb6aa ccdcc8")
GLOW = ramp("0e3440 14606c 1f9a98 4fd6bc a6f7d8 f0fff4")
STEM = ramp("28264c 4e4c7c 7472a4 9c9cc8 c4c6e2 eceefa")
LILAC = ramp("2b2f5e 46549a 6a82c4 93b0e2 c2dcf6 f4fbff")
ROSE = ramp("3d2a5c 66488c 9070b4 b89ad2 dcc6ea faf2fc")
STONE = ramp("2a2430 4a414c 6b6066 8d8280 b0a496 d6c9b2")
BONE = ramp("38303a 6c5c60 978a80 c0b49e e0d8c0 fbf6e6")
DUSK = ramp("1a2030 323e50 4c5c6e 6e8090 98a8b2 c8d4d6")
PAGES = ramp("3a2e30 84705c b8a484 dccaa4 f0e4c4 fffaea")


def rubble(s, seed, count, where, size, colours, moss=None):
    """Stones on the ground. `where`: x from, x to, y from, y to."""
    r = random.Random(seed)
    for _ in range(count):
        d = r.uniform(*size)
        x, y = r.uniform(where[0], where[1]), r.uniform(where[2], where[3])
        turn = spin(r.uniform(0, 90), r.uniform(-15, 15), r.uniform(-15, 15))
        s.box((x, y, d * 0.35), (d * 1.2, d, d * 0.9), colours, turn, grain(0.1), soft=d * 0.2)
        if moss and r.random() < 0.4:
            s.ball((x, y, d * 0.75), (d * 0.45, d * 0.4, d * 0.16), moss)


def cart(s, at, turn, load):
    x, y, z = at
    for side in (-8, 8):
        for end in (-7, 7):
            p = turn @ (end, side, 0)
            s.drum((x + p[0], y + p[1] - 1, z + 3.4), 3.4, 3.4, 2.0, IRON, turn=turn @ spin(roll=90))
    s.box((x, y, z + 6), (24, 15, 2), IRON, turn)
    s.box((x, y, z + 12), (25, 17, 11), RUST, turn, planks(4.2, 0, 2))
    for end in (-12.4, 12.4):
        p = turn @ (end, 0, 0)
        s.box((x + p[0], y + p[1], z + 12), (1.6, 18.4, 12), IRON, turn)
    s.box((x, y, z + 18), (26.5, 18.5, 1.8), IRON, turn)
    r = random.Random(4)
    for _ in range(16):
        p = turn @ (r.uniform(-9, 9), r.uniform(-6, 6), 0)
        s.ball((x + p[0], y + p[1], z + 19 + r.uniform(0, 2)), r.uniform(2.2, 3.6), load if r.random() < 0.6 else ROCK, look=grain(0.12))


def mine(s):
    """The way in fell down. A cart stands there as they left it."""
    for x in (-22, 22):
        s.box((x, -30, 20), (7, 7, 40), WOOD, None, planks(3.5, 2, 0))
    s.box((-5, -29, 40), (40, 7.5, 7), WOOD, spin(0, -9), planks(3.5, 0, 2))
    s.box((16, -24, 23), (7, 6, 40), WOOD, spin(0, 38), planks(3.5, 2, 0))
    rubble(s, 3, 12, (-17, 20, -40, -22), (11, 17), ROCK, MOSS)
    for x, z, d in ((-10, 13, 13), (3, 15, 15), (13, 11, 12), (-2, 25, 12), (8, 24, 9)):
        s.box((x, -34, z), (d * 1.1, d, d), ROCK, spin(x * 7, 12, -9), grain(0.1), soft=2.4)
    for y in (-17, 0.5):
        s.box((-2, y - 1, 0.8), (62, 1.8, 1.8), IRON)
    for x in range(-28, 28, 9):
        s.box((x, -9, 0.2), (4, 26, 1.2), DARK, look=grain(0.1))
    cart(s, (-10, -9, 1.6), spin(4), GOLD)
    rubble(s, 8, 6, (12, 32, -16, 1), (4, 8), ROCK)
    s.box((28, -26, 7), (3, 3, 22), WOOD, spin(0, 0, 20))


def forge(s):
    """A hearth big enough for a giant, still warm."""
    s.box((0, -22, 8), (62, 32, 16), STONE, None, bricks(9, 5.3))
    s.box((0, -21, 17), (66, 35, 3), SOOT, None, grain(0.08))
    hole = lambda p: _box(p, (0, -8, 29), (26, 26, 24))
    s.drum((0, -27, 18), 23, 12, 30, STONE, bricks(8, 5), flat=0.72, cut=hole)
    s.drum((0, -27, 47), 10.5, 9.5, 24, STONE, bricks(7, 5), flat=0.8)
    s.drum((0, -27, 70), 12.5, 12.5, 4, SOOT, flat=0.8)
    for i, (x, z, r) in enumerate(((-8, 20, 4), (-2, 21, 5), (5, 20, 4.5), (10, 19, 3), (0, 19, 5), (-11, 19, 3))):
        s.ball((x, -19 + i % 3 * 2, z), r, FIRE if i % 3 else RED, glow=0.5 if i % 3 else 0.2, look=grain(0.3))
    for x, z in ((-5, 29), (1, 33), (6, 28)):
        s.tube([(x, -23, 20), (x + 1, -23, z)], 3.4, 0.5, FIRE, lambda q: -q[2] * 0.045 + 0.1, glow=0.55)
    s.box((-26, -14, 22), (12, 15, 5), WOOD, spin(0, -10), planks(3, 0, 1))         # bellows
    s.box((-27, -14, 27), (13, 15, 3), RUST, spin(0, -22))
    s.tube([(-20, -14, 21), (-12, -15, 20)], 1.8, 1.2, IRON)
    s.box((25, -14, 22), (13, 16, 7), IRON)                                         # a trough of water
    s.box((25, -14, 25.4), (10, 13, 1.2), BLUE, glow=0.3)
    s.tube([(23, 0, 1), (25, -3, 24)], 1.2, 1.2, WOOD)                             # a hammer leans there
    s.box((25.4, -3.4, 25), (9, 5, 5), IRON)
    rubble(s, 5, 5, (-32, -20, -4, 2), (4, 6), STONE)


def _box(p, at, size):
    import numpy as np
    q = np.abs(p - np.array(at, float)[:, None]) - np.array(size, float)[:, None] / 2
    return np.linalg.norm(np.maximum(q, 0), axis=0) + np.minimum(q.max(axis=0), 0)


def _drum(p, at, r, tall):
    import numpy as np
    q = p - np.array(at, float)[:, None]
    return np.maximum(np.hypot(q[0], q[1]) - r, np.abs(q[2]) - tall / 2)


def tent(s):
    for side in (-1, 1):                                    # two sheets over a ridge
        s.box((side * 12.5, -18, 14.5), (38.5, 38, 1.8), CLOTH if side < 0 else CREAM, spin(0, -side * 50), planks(9, 0, 1, 0.05))
    s.box((0, -35, 11), (30, 1.5, 22), CLOTH, None, None, cut=lambda p: _roof(p))
    s.tube([(0, -39, 30), (0, 2, 30)], 1.6, 1.6, WOOD)
    s.tube([(0, 1, 0), (0, 1, 31)], 1.5, 1.4, WOOD)
    for side in (-1, 1):                                    # the door, tied back
        s.tube([(side * 2, 0.5, 27), (side * 13, 1, 12), (side * 21, 1.5, 1)], 1.6, 2.6, CREAM)
        s.tube([(side * 25, -6, 2), (side * 32, -4, 0)], 0.6, 0.6, STRAW)
        s.box((side * 32, -4, 1.5), (2, 2, 5), WOOD, spin(0, side * 20))
    s.box((-2, -16, 1.5), (17, 30, 3), RED, None, planks(5, 0, 1, 0.05))            # a bedroll
    s.tube([(-9, -29, 4), (6, -29, 4)], 3, 3, CREAM)
    s.box((8, -10, 3), (7, 9, 6), WOOD, spin(12), planks(3))
    s.ball((25, 2, 4), (5, 4.5, 5), RUST, look=grain())     # a pack outside
    s.tube([(21, 3.5, 6), (29, 3.5, 6)], 1.4, 1.4, RED)
    s.box((25, 5.6, 4), (3, 1.6, 3), GOLD)


def _roof(p):
    import numpy as np
    return -(np.abs(p[0]) * 1.2 + p[2] - 29)


def nest(s):
    r = random.Random(11)
    for level, (big, z) in enumerate(((25, 2), (27, 5), (26, 8.5), (23.5, 11))):
        for i in range(26):
            a = i / 26 * math.tau + level * 0.4 + r.uniform(-0.1, 0.1)
            b = a + r.uniform(0.45, 0.75)
            k = big + r.uniform(-2, 2)
            s.tube([(math.cos(a) * k, -24 + math.sin(a) * k, z + r.uniform(-1, 1)), (math.cos(b) * k, -24 + math.sin(b) * k, z + r.uniform(-0.5, 2.5))],
                   1.9, 1.1, r.choice((WOOD, WOOD, PALE, DARK, STRAW)))
    s.drum((0, -24, 0), 24, 22, 5, DARK, grain(0.15))
    for i in range(12):
        a = r.uniform(0, math.tau)
        s.tube([(math.cos(a) * 8, -24 + math.sin(a) * 8, 5), (math.cos(a) * 20, -24 + math.sin(a) * 20, 7)], 1.3, 0.8, STRAW)
    speck = lambda q: grain(0.05)(q) - 0.45 * (_speck(q) > 0.86)
    for x, y, turn in ((-9, -30, -12), (8, -31, 14), (-1, -19, 4)):
        s.ball((x, y, 13.5), (6.8, 6.8, 9.2), CREAM, spin(0, turn), speck)
    s.ball((13, -17, 9), (6, 6, 4), CREAM, None, speck, cut=lambda p: _box(p, (13, -17, 14), (20, 20, 8)))       # one hatched
    for a in (0.9, 2.2, 3.9, 5.4):
        x, y = math.cos(a) * 27, -24 + math.sin(a) * 27
        s.tube([(x, y, 5), (x * 1.22, y + math.sin(a) * 6, 15)], 1.3, 0.4, WOOD)
    s.tube([(24, -2, 1), (32, 1, 1)], 1.6, 1.6, BONE)
    s.ball((33, 1.5, 2), 2.3, BONE); s.ball((23.5, -2.5, 1.5), 2.2, BONE)


def _speck(q):
    from sculpt_big import noise
    return noise(q[0] / 1.8, q[1] / 1.8, q[2] / 1.8)


def ice_ship(s):
    """The front half of a ship, held by the ice for as long as anyone knows."""
    n = 15
    for k in range(n):                                      # the hull, rib by rib, bow to the left
        u = k / (n - 1)
        x = -32 + 58 * u
        half = 14.5 * min(1.0, (u * 1.9) ** 0.6 + 0.10)
        low, high = 3 + 8 * (1 - u) ** 3, 27 + 9 * (1 - u) ** 2
        for side in (-1, 1):
            s.tube([(x, -22 + side * half * 0.35, low), (x, -22 + side * half * 0.9, low + (high - low) * 0.45), (x, -22 + side * half, high)], 2.7, 2.5, WOOD, look=rings(4.6, 2, 0.45))
        s.box((x, -22, high - 6), (4.6, half * 1.9, 2), PALE, None, planks(4, 0, 1))
    for side in (-1, 1):
        path = [(-32 + 58 * k / 14, -22 + side * 14.5 * min(1.0, (k / 14 * 1.9) ** 0.6 + 0.10), 28.5 + 9 * (1 - k / 14) ** 2) for k in range(15)]
        s.tube(path, 1.7, 1.7, DARK)
    s.tube([(-32, -22, 34), (-46, -22, 45)], 2.2, 1.2, WOOD)
    s.tube([(-1, -22, 18), (3, -22, 80)], 2.8, 1.9, WOOD, look=rings(9, 2, 0.3))
    s.tube([(-19, -20, 64), (24, -20, 68)], 1.7, 1.5, WOOD)
    for i, x in enumerate((-15, -9, -3, 4, 10, 16, 21)):    # what is left of the sail
        long = (22, 27, 17, 25, 12, 20, 9)[i]
        s.box((x, -18.6, 64.5 - long / 2 + (x + 19) * 0.09), (6.6, 1.4, long), CREAM, spin(0, 0, 4), grain(0.06))
    s.tube([(2, -22, 76), (-40, -22, 42)], 0.6, 0.6, DARK)
    for x, y, h, r, a in ((-34, -8, 16, 7, -5), (-22, -3, 20, 7, -3), (-8, -2, 13, 6, 1), (4, -3, 21, 7.5, 2), (17, -4, 27, 8, 4), (29, -8, 35, 8.5, 5), (33, -24, 42, 8, 5), (25, -34, 45, 8, 2), (-40, -20, 11, 5, -4)):
        s.shard((x, y, -2), (x + a, y, h), r, ICE, 0.12)
    for i in range(6):                                      # icicles under the yard
        x = -17 + i * 7.4
        s.tube([(x, -18.5, 63 + i * 0.6), (x, -18.5, 57 - i % 3 * 2)], 1.0, 0.3, FROST)
    for x, y in ((-28, 1), (-14, 4), (0, 3), (12, 3), (24, 0)):
        s.ball((x, y, 0), (9, 5, 3), FROST)


def ice_altar(s):
    for i, (w, d) in enumerate(((58, 36), (46, 28), (34, 20))):
        s.box((0, -19, 2.5 + i * 5), (w, d, 5), ICE if i % 2 else FROST, None, grain(0.05, 4))
    s.box((0, -19, 21), (13, 11, 13), ICE)
    s.box((0, -19, 28.5), (22, 15, 3.5), FROST)
    s.shard((0, -19, 31), (0, -19, 62), 6.5, FROST, 0.75)   # the heart
    s.shard((-4, -17, 30), (-10, -16, 45), 3, ICE, 0.45)
    s.shard((4, -17, 30), (10, -16, 47), 3, ICE, 0.45)
    for side in (-1, 1):
        s.shard((side * 24, -31, 0), (side * 20, -33, 56), 6.5, ICE, 0.1)
        s.shard((side * 30, -25, 0), (side * 32, -25, 35), 5, ICE, 0.1)
        s.shard((side * 27, -7, 0), (side * 28, -7, 18), 4, ICE, 0.1)
        s.tube([(side * 15, -7, 11), (side * 15, -7, 16)], 2.2, 1.8, CREAM)         # candles
        s.tube([(side * 15, -7, 17), (side * 15, -7, 21)], 1.5, 0.3, GLOW, glow=1.0)
        s.ball((side * 22, 0, 0), (9, 4, 2.6), FROST)


def tomb(s):
    s.box((0, -20, 2.5), (62, 38, 5), SAND, None, bricks(11, 5))
    s.box((0, -20, 7), (52, 30, 4), SAND, None, bricks(11, 5))
    s.box((-2, -20, 15), (42, 19, 13), STONE, None, lambda q: grain(0.08)(q) - 0.45 * ((abs(q[2] - 0) < 0.8) | ((q[0] % 8 < 1) & (abs(q[2]) < 4))))
    s.box((-1, -21, 23), (45, 21, 3.5), SAND, spin(-5))
    s.drum((14.5, -21.4, 25), 6.5, 5, 3, GOLD, flat=0.9)     # the one on the lid, asleep
    s.ball((13.5, -21.2, 27.5), (4.6, 4.2, 3), GOLD)
    s.ball((13.5, -20, 28.6), (3.0, 2.8, 2.4), BONE)
    s.tube([(10, -21, 26.5), (-2, -20, 26.5), (-19, -18.6, 26)], 5.6, 3.2, GOLD, look=rings(4, 0, 0.5))
    s.tube([(4, -23.5, 30.5), (8, -17.5, 30.5)], 1.2, 1.2, BLUE)
    s.tube([(4, -17.5, 30.5), (8, -23.5, 30.5)], 1.2, 1.2, BLUE)
    for side in (-1, 1):
        s.drum((side * 26, -4, 5), 4.4, 3, 4, SAND)          # jars
        s.ball((side * 26, -4, 12), (4.8, 4.8, 5.5), RED if side < 0 else BLUE, look=rings(4, 2, 0.4))
        s.drum((side * 26, -4, 16.5), 2.4, 3.2, 2.4, GOLD)
        s.box((side * 27, -35, 24), (8, 8, 42), SAND, None, bricks(8, 7))
        s.box((side * 27, -35, 46), (11, 11, 4), SAND)
        s.ball((side * 27, -35, 53), (4.5, 4.5, 5.5), GOLD)


def market(s):
    s.box((0, -15, 7), (54, 17, 14), WOOD, None, planks(4.5, 2, 0))
    s.box((0, -15, 15), (58, 20, 2.4), PALE, None, planks(5, 0, 1))
    for x in (-27, 27):
        for y in (-31, -5):
            s.tube([(x, y, 0), (x, y, 40 if y > -9 else 46)], 1.8, 1.8, WOOD)
    for i in range(9):                                      # an awning in stripes, scalloped
        x = -29 + i * 7.25
        colours = RED if i % 2 == 0 else CREAM
        s.box((x, -16, 44.5), (7.25, 36, 1.8), colours, spin(0, 0, -13), grain(0.05))
        s.drum((x, 1.3, 35.6), 3.6, 3.6, 1.4, colours, turn=spin(roll=90))
    s.box((21, -17, 47), (9, 12, 2), RED, spin(25, 0, -13), planks(3))              # a patch
    for x, colours, r in ((-21, GOLD, 3.6), (-15, GOLD, 3.2), (-18, GOLD, 3.0)):
        s.ball((x, -15 + (x % 2) * 3, 18.5), r, colours)
    s.drum((-3, -15, 16), 4, 5, 5, RUST); s.ball((-3, -15, 21), (4.4, 4.4, 2), RED, look=grain(0.2))
    s.drum((8, -16, 16), 3.4, 2.2, 3, BLUE); s.ball((8, -16, 22), (4.4, 4.4, 4.6), BLUE, look=rings(3)); s.drum((8, -16, 25.5), 1.6, 2.6, 3, BLUE)
    s.box((20, -15, 18), (8, 8, 4), PAGES, spin(18), planks(1.6, 0, 2)); s.box((20, -15, 21), (8, 7, 2.4), RED, spin(-6))
    s.drum((-24, 1, 0), 5, 6, 9, WOOD, planks(3, 2, 0)); s.ball((-24, 1, 9), (5.4, 5.4, 2.4), SAND, look=grain(0.2))
    s.ball((25, 0, 5), (6, 5, 5.6), CLOTH, look=grain()); s.tube([(25, 0, 10), (25, 0, 13)], 1.6, 2.6, CLOTH)
    rubble(s, 6, 4, (-32, 32, -2, 3), (3, 5), SAND)


def hut(s):
    """Round, with a roof of moss and a light in the window."""
    door = lambda p: _box(p, (3, 0, 9), (12, 16, 24))
    s.drum((0, -26, 0), 25, 23, 31, STONE, bricks(8, 5), flat=0.95, cut=door)
    s.box((3, -8.5, 10), (12, 2, 21), WOOD, None, planks(3.4, 2, 0))
    s.ball((7, -6.6, 10), 1.0, GOLD)
    for x in (-4.2, 10.2):
        s.box((x, -5.6, 11), (2.6, 4, 22), DARK)
    s.box((3, -5.4, 22), (19, 4.6, 3), DARK)
    s.drum((-14, -9.5, 13), 4.4, 4.4, 3.6, DARK, turn=spin(-38) @ spin(roll=90))
    s.drum((-14, -8, 13), 3.2, 3.2, 2.8, FIRE, turn=spin(-38) @ spin(roll=90), glow=0.9)
    for i in range(7):                                      # the roof, layer on layer
        u = i / 6
        s.drum((0, -26, 29 + i * 4.4), 27 * (1 - u ** 1.3) + 5, 24 * (1 - u ** 1.2) + 2, 6.2, MOSS if i % 3 else STRAW, grain(0.16, 1.6), flat=0.92)
    s.drum((12, -30, 42), 4, 4, 20, STONE, bricks(5, 4)); s.drum((12, -30, 61), 5, 5, 2.6, SOOT)
    for x, y, z, r in ((-15, -9, 36, 3), (-19, -13, 35, 2), (10, -7, 37, 2.4), (-6, -16, 50, 2)):
        s.tube([(x, y, z), (x, y + 1, z + 4)], 1.1, 0.9, CREAM)
        s.ball((x, y + 1, z + 5), (r, r, r * 0.6), RED)
    s.box((26, -2, 5), (12, 6, 2), WOOD, None, planks(3)); s.box((22, -2, 2), (2, 5, 4), WOOD); s.box((30, -2, 2), (2, 5, 4), WOOD)
    s.drum((25, -2, 6), 2.4, 2.8, 4.5, IRON)
    for i in range(4):
        s.tube([(-30 + i * 4.4, 0, 1.8 if i < 4 else 5), (-30 + i * 4.4, -12, 1.8)], 2.1, 2.1, WOOD)


def toadstool(s):
    s.drum((0, -9, 0), 7, 4.6, 27, CREAM, rings(5, 2, 0.12))
    s.drum((0, -9, 17), 8, 5, 2.6, CREAM, rings(2, 0, 0.3))
    s.drum((0, -9, 26.5), 16, 18.5, 2.4, CREAM, rings(2.4, 0, 0.4))
    s.ball((0, -9, 28), (20, 20, 16), RED, cut=lambda p: _below(p, 28))
    for a, u, r in ((0.6, 0.35, 3.8), (2.0, 0.4, 4.0), (1.3, 0.85, 4.2), (3.4, 0.6, 3.4), (5.2, 0.5, 3.6), (0.0, 0.8, 3), (2.7, 0.85, 3.0), (4.4, 0.9, 3)):
        e = math.asin(min(0.98, u))
        s.ball((math.cos(a) * 19.4 * math.cos(e), -9 + math.sin(a) * 19.4 * math.cos(e), 28 + 15.6 * math.sin(e)), (r, r, r * 0.8), CREAM, glow=0.15)
    s.tube([(13, 0, 0), (14, 0, 8)], 2, 1.5, CREAM); s.ball((14, 0, 9), (5, 5, 3.8), RED); s.ball((12.6, 2, 11.4), 1.2, CREAM)
    s.tube([(-13, -1, 0), (-14, -1, 5)], 1.6, 1.2, CREAM); s.ball((-14, -1, 6), (3.6, 3.6, 2.8), RED)
    s.ball((0, -6, 0), (13, 8, 2.4), MOSS, look=grain(0.16))


def _below(p, z):
    return p[2] - z


def crates(s):
    def crate(at, d, turn):
        s.box(at, (d, d, d), WOOD, turn, planks(d / 4, 0, 2))
        for a in (-1, 1):
            for b in (-1, 1):
                p = turn @ (a * d / 2, b * d / 2, 0)
                s.box((at[0] + p[0], at[1] + p[1], at[2]), (2.6, 2.6, d + 0.8), DARK, turn)
        for z in (-1, 1):
            s.box((at[0], at[1], at[2] + z * (d / 2 - 0.6)), (d + 1, d + 1, 2.4), PALE, turn, planks(d / 3, 0, 1))
    crate((-15, -14, 9.5), 19, spin(6)); crate((7, -17, 9.5), 19, spin(-5)); crate((-6, -17, 27), 16, spin(16))
    for x, y, z in ((25, -13, 0), (30, -2, 0)):
        s.drum((x, y, z), 6, 7.4, 8, WOOD, planks(3, 2, 0)); s.drum((x, y, z + 8), 7.4, 6, 8, WOOD, planks(3, 2, 0))
        for h in (3, 12):
            s.drum((x, y, z + h), 7.3, 7.3, 1.8, IRON)
        s.drum((x, y, z + 15.6), 5, 5, 0.8, PALE, planks(3, 0, 1))
    s.box((10, -14, 21), (7, 6, 4), SAND, spin(20)); s.box((12, -12, 24), (6, 4, 2), GOLD, spin(-14))
    s.tube([(-6, -14, 35), (-6, -14, 36)], 3.4, 3.4, IRON)  # a lantern on top
    s.drum((-6, -14, 36), 2.6, 2.6, 7, FIRE, glow=1.0); s.drum((-6, -14, 43), 3.6, 1.2, 3, IRON); s.ring((-6, -14, 47), 1.8, 0.5, IRON, spin(roll=90))
    s.ball((-31, -5, 4.6), (6.6, 5.4, 5.2), CLOTH, look=grain()); s.tube([(-31, -5, 9), (-31.5, -5, 12)], 1.7, 2.6, CLOTH)
    s.tube([(-23, 2, 1), (-10, 4, 1), (4, 1, 1), (-4, -1, 1)], 1.2, 1.2, STRAW, look=rings(2.4, 0, 0.5))
    for x, y in ((14, 2), (18, 0), (16.5, 4)):
        s.drum((x, y, 0), 1.8, 1.8, 1.2, GOLD)


def wreck(s):
    """Half a boat, leaning against the rock. The boards are gone where the sea took them."""
    lean = spin(0, 5, 14)
    at = lambda x, y, z: tuple(lean @ (x, y, z) + (0, -20, 3))
    n = 17
    side = lambda u, v, w: (-40 + 78 * u, w * (17 * min(1.0, (u * 1.8) ** 0.6 + 0.08)) * (0.35 + 0.65 * v ** 0.6), 1 + (26 + 10 * (1 - u) ** 2) * v + 7 * (1 - u) ** 3)
    for k in range(n):
        u = k / (n - 1)
        for w in (-1, 1):
            top = 1.0 if u < 0.62 or k % 2 == 0 else 0.55
            s.tube([at(*side(u, v * top, w)) for v in (0, 0.2, 0.5, 0.8, 1.0)], 1.7, 1.3, PALE)
    for row in range(7):
        v = 0.08 + row * 0.145
        for w in (-1, 1):
            end = (0.98, 0.9, 0.72, 0.78, 0.55, 0.60, 0.46)[row] if w > 0 else 0.85
            points = [at(*side(end * i / 9, v, w)) for i in range(10)]
            s.tube(points, 2.6, 2.6, WOOD if row % 2 else RUST, look=grain(0.16, 1.7))
    for w in (-1, 1):
        s.tube([at(*side(0.5 * i / 9, 1.03, w)) for i in range(10)], 1.9, 1.9, DARK)
    s.tube([at(-42, 0, 4), at(-45, 0, 24), at(-43, 0, 47)], 2.8, 1.8, DARK)
    s.tube([at(-40, 0, 1), at(42, 0, 1)], 2.8, 2.4, DARK)
    for x in (-18, -4, 11):
        s.box(at(x, 0, 20), (5, 28, 2.2), PALE, lean, planks(4, 1, 0))
    s.tube([at(-10, 0, 2), at(-8, 0, 52)], 2.4, 2.1, WOOD, look=rings(7, 2, 0.3))   # the mast broke
    s.tube([at(-8, 0, 50), at(14, 5, 40), at(33, 14, 6)], 1.9, 1.3, WOOD)
    s.box(at(13, 7, 30), (15, 1.4, 19), CREAM, spin(12, -35, 10), grain(0.07))
    s.ring((27, 1, 5), 4.6, 1.3, IRON, spin(12, 0, 68)); s.tube([(27, 1, 9), (28, -2, 21)], 1.3, 1.3, IRON)   # an anchor
    s.tube([(22.5, 0, 17), (33.5, 0, 19)], 1.1, 1.1, IRON)
    for x, y, h in ((-33, -2, 12), (-29, 1, 8), (6, 2, 9), (38, -12, 13), (17, 3, 6), (-12, 3, 6)):
        s.tube([(x, y, 0), (x + 1.6, y, h * 0.5), (x - 0.6, y, h)], 1.4, 0.5, WEED)
    for u, v in ((0.2, 0.9), (0.42, 0.55), (0.1, 0.4), (0.33, 0.95)):
        s.ball(at(*side(u, v, 1.06)), (3.6, 2.4, 3), WEED)
    for x, y in ((-3, 3), (12, 4)):
        s.ball((x, y, 1), (2.8, 2.4, 1.6), CREAM, look=rings(1.6, 0, 0.4))
    s.ball((0, -9, 0), (38, 13, 3), SEA, look=grain(0.12))


def shroom_house(s):
    door = lambda p: _box(p, (0, 0, 8), (11, 18, 22))
    s.drum((0, -22, 0), 19, 14.5, 32, STEM, rings(6, 2, 0.06), cut=door)
    s.ball((0, -7.5, 10), (6.5, 3, 12), DUSK)
    s.box((0, -6, 8.5), (10, 2, 17), WOOD, None, planks(3.3, 2, 0)); s.ball((3.4, -4.4, 8.5), 0.9, GOLD)
    s.ring((0, -5.6, 9), 7.4, 1.2, WOOD, spin(roll=90), cut=lambda p: _below(p, 9))
    for x in (-10.6, 10.6):                                 # round windows
        turn = spin(x * 3.6) @ spin(roll=90)
        s.drum((x, -8.6, 22), 3.6, 3.6, 2.6, WOOD, turn=turn); s.drum((x * 1.03, -7.8, 22), 2.6, 2.6, 2.6, FIRE, turn=turn, glow=0.95)
    s.drum((0, -22, 30), 24, 28, 3.4, STEM, rings(3, 0, 0.3), glow=0.2)
    s.ball((0, -22, 33), (31, 30, 26), GLOW, cut=lambda p: _below(p, 33), glow=0.12)
    for a, u, r in ((1.2, 0.3, 4.6), (2.2, 0.35, 5), (0.2, 0.45, 4), (1.7, 0.75, 5), (3.1, 0.6, 4.4), (0.7, 0.9, 4), (4.6, 0.8, 4), (2.7, 0.9, 3.2)):
        e = math.asin(u)
        s.ball((math.cos(a) * 30 * math.cos(e), -22 + math.sin(a) * 29 * math.cos(e), 33 + 25 * math.sin(e)), (r, r, r * 0.8), STEM, glow=0.3)
    s.drum((13, -27, 50), 3, 3, 13, STONE, bricks(5, 4)); s.drum((13, -27, 62), 4, 4, 2, STONE)
    for i, (x, y) in enumerate(((-5, 2), (4, 3), (-1, 6))):
        s.ball((x, y, 0), (4, 2.8, 1.6), STONE)
    for x, y, h, r in ((25, -4, 9, 4.6), (30, -8, 6, 3.4), (-25, -3, 11, 5), (-30, -9, 6, 3)):
        s.tube([(x, y, 0), (x, y, h)], 1.7, 1.2, STEM); s.ball((x, y, h), (r, r, r * 0.75), GLOW, glow=0.35)


def spring(s):
    """A bowl of old stone, with water that shines."""
    s.drum((0, -24, 0), 31, 30, 4, STONE, bricks(9, 9), flat=0.95)
    s.drum((0, -24, 4), 26, 26, 8, STONE, bricks(8, 4.2), flat=0.95, cut=lambda p: _drum(p, (0, -24, 12), 21.5, 12))
    s.ring((0, -24, 12), 24, 2.3, STONE, look=grain(0.1))
    s.drum((0, -24, 4), 22, 22, 4.5, GLOW, lambda q: 0.35 * ((abs(q[0] ** 2 + q[1] ** 2 - 170) < 17) | (abs(q[0] ** 2 + q[1] ** 2 - 330) < 15)) - 0.1, glow=0.45)
    s.drum((0, -24, 4), 5, 3.6, 18, STONE, rings(6)); s.drum((0, -24, 21), 5, 13, 5, STONE, grain(0.08)); s.drum((0, -24, 25), 11, 11, 1.8, GLOW, glow=0.7)
    s.drum((0, -24, 26), 2.8, 2, 9, STONE); s.shard((0, -24, 34), (0, -24, 50), 3.8, GLOW, 0.75)
    for a in (0.4, 1.57, 2.74, 3.9, 5.5):                   # it runs over
        x, y = math.cos(a) * 12.8, -24 + math.sin(a) * 12.8
        s.tube([(x, y, 25), (x * 1.12, y + math.sin(a) * 1.6, 17), (x * 1.14, y + math.sin(a) * 1.8, 8)], 1.3, 1.0, GLOW, glow=0.85)
    for x, y, h, r in ((-28, -2, 10, 5), (-22, 2, 6, 3.4), (28, -5, 12, 5.4), (32, -1, 6, 3)):
        s.tube([(x, y, 0), (x, y, h)], 1.7, 1.2, STEM); s.ball((x, y, h), (r, r, r * 0.75), GLOW, glow=0.35)
    for a in (1.1, 2.2, 4.4, 5.9):
        s.ball((math.cos(a) * 25, -24 + math.sin(a) * 24, 13), (5, 3.6, 2.2), MOSS, look=grain(0.15))


def shelves(s):
    """Books behind crystal: somebody hid them well."""
    r = random.Random(5)
    s.box((0, -20, 25), (56, 4, 50), DARK, None, planks(5, 2, 0))
    for x in (-28, 0, 28):
        s.box((x, -14, 26), (4.4, 15, 52), WOOD, None, planks(4.4, 2, 1))
    for z in (1.6, 14, 26.5, 39):
        s.box((0, -14, z), (56, 15, 2.8), WOOD, None, planks(4, 0, 1))
    s.box((0, -14, 52), (64, 18, 4), WOOD, None, planks(4, 0, 1)); s.box((0, -13, 55.5), (40, 13, 4), WOOD)
    s.shard((0, -13, 56), (0, -13, 68), 3.6, LILAC, 0.5)
    for shelf, z in enumerate((3, 15.4, 28, 40.4)):
        for half in (-1, 1):
            x = half * 14 - 11.4
            while x < half * 14 + 9.5:
                w, h = r.uniform(2.4, 4.0), r.uniform(7.2, 9.6)
                if r.random() < 0.14:
                    x += 3.4
                    continue
                turn = spin(0, r.choice((0, 0, 0, -9)))
                s.box((x + w / 2, -10.5 + r.uniform(-1, 0.6), z + h / 2), (w, 8, h), r.choice((RED, BLUE, MOSS, GOLD, ROSE, RUST, PAGES)), turn, rings(5, 2, 0.35))
                x += w + 0.35
    for foot, tip, size, colours in (((-30, -6, 0), (-34, -5, 34), 6, LILAC), ((-24, -3, 0), (-22, -2, 21), 4.6, ROSE), ((30, -5, 0), (33, -4, 27), 5.4, ROSE), ((25, -2, 0), (23, -1, 15), 4, LILAC),
                                     ((28, -14, 50), (34, -13, 65), 3.6, LILAC), ((-35, -4, 0), (-41, -3, 15), 3.4, ROSE)):
        s.shard(foot, tip, size, colours, 0.3)
    s.box((3, 2, 1.4), (10, 7, 2.4), RED, spin(24)); s.box((3, 2, 3.4), (8.6, 6, 1.6), PAGES, spin(12))
    s.box((-9, 3, 1), (9, 6, 1.4), PAGES, spin(-15), rings(1.6, 1, 0.25))


def geode(s):
    hollow = lambda p: _ball(p, (0, -9, 24), (25, 25, 19))
    s.ball((0, -25, 20), (35, 27, 29), ROCK, None, grain(0.14, 4), cut=hollow)
    s.ball((0, -25, 20), (32, 25, 26.5), BLUE, None, None, cut=lambda p: _ball(p, (0, -9, 24), (23.4, 23.4, 17.4)))
    r = random.Random(9)
    for i in range(26):
        a, z = r.uniform(0, math.tau), r.uniform(-0.5, 0.95)
        k = math.sqrt(1 - z * z)
        d = r.uniform(6, 10)
        s.box((math.cos(a) * k * 31, -25 + math.sin(a) * k * 23, 20 + z * 25), (d * 1.5, d * 1.2, d), ROCK, spin(r.uniform(0, 90), r.uniform(-30, 30), r.uniform(-30, 30)), grain(0.12), soft=2.2, cut=hollow)
    for i in range(34):
        a = i * 2.399
        u = math.sqrt((i + 0.5) / 34)
        x, z = math.cos(a) * u * 23, 23 + math.sin(a) * u * 17
        deep = -31 + 13 * u * u
        long = r.uniform(9, 15) * (1.15 - 0.5 * u)
        s.shard((x, deep, z), (x * 0.55, deep + long * 0.95, 23 + (z - 23) * 0.62 + 2), r.uniform(2.4, 3.6), LILAC if i % 3 else ROSE, 0.42)
    s.shard((-3, -26, 10), (-5, -12, 35), 4.6, ROSE, 0.5); s.shard((6, -27, 10), (8, -11, 29), 4, LILAC, 0.55)
    rubble(s, 12, 7, (-34, 34, -3, 3), (4, 8), ROCK)
    for x, y, h, c in ((-29, 0, 9, LILAC), (-24, 3, 6, ROSE), (27, 1, 11, ROSE), (32, -2, 7, LILAC), (5, 4, 5, LILAC)):
        s.shard((x, y, 0), (x + x * 0.06, y, h), 2.6, c, 0.4)


def _ball(p, at, r):
    import numpy as np
    q = (p - np.array(at, float)[:, None]) / np.array(r, float)[:, None]
    return (np.linalg.norm(q, axis=0) - 1) * min(r)


def lighthouse(s):
    s.drum((0, -22, 0), 25, 22, 7, DUSK, bricks(9, 5))
    s.drum((0, -22, 6), 17.5, 11, 52, CREAM, bricks(7, 5, 0.08), cut=lambda p: _box(p, (0, -2, 13), (10, 14, 16)))
    for z, r in ((20, 16.2), (38, 13.8)):
        s.drum((0, -22, z), r + 0.6, r - 0.4, 8, RED, bricks(7, 5, 0.08))
    s.box((0, -7.5, 14), (9, 2, 15), WOOD, None, planks(3, 2, 0)); s.box((0, -5.4, 22), (13, 4, 2.4), DUSK)
    s.box((0, 0, 5), (13, 6, 3), DUSK); s.box((0, 4, 2), (15, 7, 3), DUSK)
    s.box((0, -9, 34), (4.4, 3, 7), DARK); s.box((0, -8, 34), (3, 2.6, 5), FIRE, glow=0.8)
    s.drum((0, -22, 57), 13, 16, 3, DUSK); s.drum((0, -22, 60), 16, 16, 1.6, IRON)
    for i in range(10):
        a = i / 10 * math.tau
        s.tube([(math.cos(a) * 14.6, -22 + math.sin(a) * 14.6, 61), (math.cos(a) * 14.6, -22 + math.sin(a) * 14.6, 67)], 0.7, 0.7, IRON)
    s.ring((0, -22, 67), 14.6, 0.8, IRON)
    s.drum((0, -22, 61), 8, 8, 13, GLOW, lambda q: -0.5 * ((q[0] % 5) < 1.0), glow=0.9)
    s.drum((0, -22, 74), 12, 3, 9, RED, rings(3, 2, 0.25)); s.ball((0, -22, 84), 2.2, GOLD)
    rubble(s, 14, 8, (-33, 33, -9, 2), (5, 9), DUSK, WEED)
    s.tube([(26, -8, 0), (27, -8, 13)], 1.5, 1.3, WOOD); s.ring((27, -6, 9), 3.4, 1.0, STRAW, spin(roll=80))


def bones(s):
    """Something as big as a house died here."""
    for k in range(7):
        x = -14 + k * 8.4
        r = 21 - abs(k - 2) * 2.0
        for side in (-1, 1):
            s.tube([(x + 1, -20 + side * 1.5, r * 1.36), (x, -20 + side * r * 0.62, r * 1.2), (x - 1.5, -20 + side * r * 0.95, r * 0.7), (x - 2.5, -20 + side * r * 0.74, 0 if k != 4 or side < 0 else r * 0.5)], 2.4, 1.3, BONE)
        s.ball((x + 1, -20, r * 1.4), (3.4, 3.4, 3.6), BONE); s.tube([(x + 1, -20, r * 1.4), (x + 2.4, -20, r * 1.4 + 5.4)], 1.6, 0.7, BONE)
    s.tube([(-14, -20, 24), (42, -19, 10)], 1.8, 1.4, BONE)
    s.ball((-28, -14, 10), (13, 11, 9.6), BONE, look=grain(0.05), cut=lambda p: min_of(_ball(p, (-29, -4, 11), (4, 5, 4)), _ball(p, (-40, -4.5, 9), (2.4, 4, 2.6))))
    s.tube([(-34, -12, 8), (-44, -9, 5)], 7, 4.6, BONE)
    s.ball((-29, -7, 11), (4.4, 3, 4.4), DARK); s.dot((-29, -3.6, 11.5), {(0, 0): GLOW[4], (1, 0): GLOW[3]})
    s.tube([(-28, -2, 3), (-38, 2, 1.8), (-45, 0, 2)], 3, 2.2, BONE)
    for i in range(5):
        s.tube([(-44 + i * 3.4, -3.4, 4.6), (-44 + i * 3.4, -2.6, 0.8)], 1.1, 0.4, CREAM)
    for side in (-1, 1):
        s.tube([(-24, -14 + side * 6, 18), (-17, -14 + side * 10, 26)], 2.2, 0.8, BONE)
    for x, y in ((-6, 2), (12, 1), (29, -3)):
        s.tube([(x, y, 1), (x + 7, y - 1, 1)], 1.3, 1.3, BONE); s.ball((x, y, 1.4), 2, BONE); s.ball((x + 7, y - 1, 1.4), 2, BONE)
    for x, y, h in ((5, -8, 8), (21, -12, 11), (24, -10, 7), (-11, -5, 7)):
        s.tube([(x, y, 0), (x + 1.4, y, h * 0.5), (x, y, h)], 1.2, 0.5, WEED)
    s.ball((12, -18, 0), (31, 16, 2.6), DUSK, look=grain(0.13))


def min_of(a, b):
    import numpy as np
    return np.minimum(a, b)


def throne(s):
    s.box((0, -20, 2), (62, 40, 4), STONE, None, bricks(11, 9)); s.box((0, -22, 6), (48, 32, 4), STONE, None, bricks(11, 9))
    s.box((0, 0.6, 0.5), (15, 12, 1.4), RED); s.box((0, -9, 5), (15, 18, 7), RED, None, planks(13, 2, 0, 0.04))
    s.box((0, -26, 14), (26, 20, 12), STONE, None, grain(0.08)); s.box((0, -24.6, 20.6), (18, 18, 3), RED)
    s.box((0, -35, 34), (28, 6, 46), STONE, None, grain(0.08)); s.box((0, -32, 38), (17, 3, 28), RED, None, planks(4.3, 2, 0, 0.05))
    for side in (-1, 1):
        s.box((side * 13, -25, 24), (6, 20, 7), STONE); s.ball((side * 13, -15.5, 25.5), (3.8, 3.6, 4), BRONZE)
        s.box((side * 13.6, -35, 37), (5.6, 8, 50), STONE, None, rings(9, 2, 0.3)); s.tube([(side * 13.6, -35, 61), (side * 13.6, -35, 69)], 3.2, 0.7, BRONZE)
        s.drum((side * 26, -12, 4), 3.6, 2, 3, BRONZE); s.tube([(side * 26, -12, 6), (side * 26, -12, 24)], 1.4, 1.4, BRONZE)   # fires
        s.drum((side * 26, -12, 23), 2.4, 6, 4.6, BRONZE); s.ball((side * 26, -12, 28), (4, 4, 3), GLOW, glow=0.9); s.tube([(side * 26, -12, 28), (side * 26.6, -12, 38)], 3.2, 0.4, GLOW, glow=1.0)
    s.ring((0, -35, 60), 9, 2, BRONZE, spin(roll=90)); s.ball((0, -34, 60), (6, 3, 6), GLOW, glow=0.7)
    for i in range(5):
        a = math.pi * (0.1 + 0.2 * i)
        s.tube([(math.cos(a) * 10, -35, 60 + math.sin(a) * 10), (math.cos(a) * 15, -35, 60 + math.sin(a) * 15)], 1.6, 0.5, BRONZE)


BRONZE = ramp("3a2620 6b4a30 a07840 d0aa5c f2dc98 fff4cc")


def hoard(s):
    r = random.Random(21)
    s.ball((0, -20, 0), (31, 21, 14), GOLD, look=lambda q: grain(0.22, 2.2)(q))
    s.ball((-9, -26, 2), (19, 14, 17), GOLD, look=lambda q: grain(0.22, 2.2)(q))
    for i in range(46):
        a, u = r.uniform(0, math.tau), r.uniform(0.3, 1.12)
        x, y = math.cos(a) * 31 * u, -20 + math.sin(a) * 21 * u
        z = 14 * math.sqrt(max(0, 1 - u * u)) + 0.4
        s.drum((x, y, z), 2.3, 2.3, 1.1, GOLD, turn=spin(0, r.uniform(-30, 30), r.uniform(-30, 30)), glow=0.12)
    s.box((14, -30, 15), (26, 15, 15), WOOD, spin(-8), planks(4, 0, 2)); s.box((13, -36, 29), (26, 5, 15), WOOD, spin(-8, 0, 14), planks(4, 0, 2))
    for x in (4, 24):
        s.box((x, -30, 15), (3, 16.6, 16), BRONZE, spin(-8)); s.box((x - 1, -35.4, 29), (3, 6, 16), BRONZE, spin(-8, 0, 14))
    s.ball((14, -30, 22), (11.5, 6, 5), GOLD, look=grain(0.25)); s.box((14.6, -22, 15), (5, 2, 6), BRONZE, spin(-8))
    s.tube([(-18, -16, 10), (-24, -8, 34)], 1.3, 0.9, IRON); s.tube([(-26, -13, 25), (-18, -7, 29)], 1.2, 1.2, BRONZE); s.ball((-24.6, -7, 36), 1.8, RED)   # a sword
    s.drum((-4, -14, 15), 4.4, 5.6, 6, BRONZE, cut=lambda p: _drum(p, (-4, -14, 21), 4, 7))                                                        # a crown
    for i in range(6):
        a = i / 6 * math.tau + 0.3
        s.tube([(-4 + math.cos(a) * 5, -14 + math.sin(a) * 5, 20), (-4 + math.cos(a) * 5.8, -14 + math.sin(a) * 5.8, 25)], 1.3, 0.4, BRONZE)
    for x, y, z, c in ((-14, -7, 9, RED), (3, -4, 7, BLUE), (18, -9, 8, GLOW), (-23, -13, 8, BLUE), (9, -10, 11, ROSE), (25, -13, 6, RED)):
        s.shard((x, y, z - 2), (x + 0.5, y + 1, z + 4), 2.6, c, 0.4)
    s.drum((27, -1, 0), 4.6, 3, 2, BRONZE); s.drum((27, -1, 2), 1.4, 1.4, 5, BRONZE); s.drum((27, -1, 6), 2, 4.6, 6, BRONZE)                        # a cup


def core_forge(s, lit=False):
    """A furnace of the people before, as big as a house. `lit`: with a machine heart in it."""
    fire, warm = (MOLTEN, 0.35) if lit else (SOOT, 0.0)
    s.box((0, -24, 4), (74, 42, 8), SOOT, None, bricks(12, 8)); s.box((0, -6, 2), (40, 14, 4), IRON, None, grain(0.05))
    mouth = lambda p: _box(p, (0, -6, 24), (22, 24, 22))
    s.drum((0, -27, 8), 25, 21, 36, IRON, rings(9, 2, 0.34), flat=0.72, cut=mouth); s.ball((0, -27, 43), (21, 15, 10), RUST, look=grain(0.1))
    s.ball((0, -18, 20), (11, 8, 9), fire, glow=warm); s.ring((0, -9, 24), 12.5, 2, BRONZE, spin(roll=78))
    for i in range(8):
        a = i / 8 * math.tau
        s.ball((math.cos(a) * 12.5, -7.4, 24 + math.sin(a) * 12.5), 1.5, BRONZE)
    for side in (-1, 1):
        s.drum((side * 29, -25, 8), 7, 7, 38, RUST, rings(7, 2, 0.34)); s.ball((side * 29, -25, 46), (7, 7, 4), BRONZE)
        s.tube([(side * 29, -25, 48), (side * 29, -25, 57), (side * 14, -27, 60), (side * 12, -27, 50)], 2.5, 2.5, BRONZE)
        s.tube([(side * 29, -18, 15), (side * 20, -12, 15)], 2.2, 2.2, BRONZE)
        s.box((side * 29, -17.6, 30), (6, 2, 12), SOOT); s.box((side * 29, -16.8, 30), (3, 2, 9), fire, glow=warm)
    s.drum((0, -29, 50), 8, 6.5, 30, SOOT, rings(8, 2, 0.3)); s.drum((0, -29, 78), 8.4, 8.4, 4, BRONZE)
    if lit:
        for x, z in ((-5, 30), (1, 33), (5, 29)):
            s.tube([(x, -12, 18), (x + 1, -12, z)], 3, 0.5, MOLTEN, lambda q: -q[2] * 0.03 + 0.2, glow=0.5)
    else:
        s.ring((0, -12, 21), 4.6, 1.1, BRONZE, spin(roll=80))          # where the heart belongs


def obsidian_gate(s):
    """A door that leads nowhere any more."""
    s.box((0, -18, 2), (70, 34, 4), OBSIDIAN, None, bricks(13, 9)); s.box((0, -20, 6), (54, 24, 4), OBSIDIAN, None, bricks(13, 9))
    for side in (-1, 1):
        s.box((side * 22, -22, 34), (12, 12, 56), OBSIDIAN, None, lambda q: 0.5 * (abs((q[0] - q[2] * 0.35) % 13) < 1.5) - 0.06)
        s.box((side * 22, -22, 64), (16, 15, 5), OBSIDIAN); s.shard((side * 22, -22, 66), (side * 23, -22, 84), 4.4, OBSIDIAN, 0.1)
        s.shard((side * 34, -12, 0), (side * 39, -10, 22), 4, OBSIDIAN, 0.1)
        for z in (20, 34, 48):                                         # signs that still glow
            s.ball((side * 22, -15.6, z), (2.2, 1, 2.8), VIOLET, glow=0.4)
    s.box((0, -22, 66), (36, 11, 9), OBSIDIAN, None, lambda q: 0.4 * (abs((q[0] + q[2]) % 15) < 1.5)); s.ball((0, -16, 66), (4, 2, 4), VIOLET, glow=0.35)
    s.box((0, -25, 34), (33, 1.5, 54), VIOLET, None, lambda q: 0.28 * np_sin(q[0] * 0.35 + np_sin(q[2] * 0.22) * 2.2) - 0.40)


def np_sin(v):
    import numpy as np
    return np.sin(v)


def magma_heart(s):
    """A hill of cooled lava that still beats."""
    r = random.Random(33)
    s.ball((0, -22, 8), (30, 20, 22), MOLTEN, glow=0.15); s.ball((0, -22, 24), (17, 13, 20), MOLTEN, glow=0.2)
    for i in range(60):
        a, h = r.uniform(0, math.tau), r.uniform(-0.1, 1.0)
        w = math.sqrt(max(0.0, 1 - h * h * 0.75))
        z = 6 + h * 36
        k = 1 - 0.5 * h
        s.ball((math.cos(a) * 30 * w * k, -22 + math.sin(a) * 20 * w * k, z), (r.uniform(5, 8), r.uniform(4, 7), r.uniform(4, 7)), CINDER, look=grain(0.16))
    s.drum((0, -22, 38), 12, 9, 7, CINDER, grain(0.16), cut=lambda p: _drum(p, (0, -22, 45), 6.4, 10)); s.ball((0, -22, 40), (7, 6, 3.4), MOLTEN, glow=0.6)
    for points in ([(4, -14, 43), (9, -6, 30), (7, -1, 14), (12, 2, 1)], [(-6, -15, 42), (-13, -7, 24), (-11, -2, 8), (-16, 1, 1)]):
        s.tube(points, 2.2, 3.2, MOLTEN, glow=0.3)
    rubble(s, 7, 7, (-36, 36, -3, 4), (4, 7), CINDER)


OBSIDIAN = ramp("07050e 120d22 211a3c 372d60 6a5ca6 e0d6ff")
MOLTEN = ramp("3a0f12 86200f c8420f ee7418 ffb03a ffe48c")
VIOLET = ramp("2a0f4a 5a2490 9440cc c87cf0 eebcff fff0ff")
CINDER = ramp("120c12 2a1c20 46302f 654842 8a6858 b8927a")

PLACES = {"mine": mine, "forge": forge, "tent": tent, "nest": nest, "ice_ship": ice_ship, "ice_altar": ice_altar, "tomb": tomb, "market": market, "hut": hut,
          "toadstool": toadstool, "crates": crates, "wreck": wreck, "shroom_house": shroom_house, "spring": spring, "shelves": shelves, "geode": geode,
          "lighthouse": lighthouse, "bones": bones, "throne": throne, "hoard": hoard,
          "core_forge": core_forge, "core_forge_lit": lambda s: core_forge(s, True), "obsidian_gate": obsidian_gate, "magma_heart": magma_heart}


def draw(name):
    s = Sculpture(CELL, CELL)
    PLACES[name](s)
    return s.print()


if __name__ == "__main__":
    from concurrent.futures import ProcessPoolExecutor
    names = sys.argv[1:] or list(PLACES)
    sheet = Image.new("RGBA", (CELL * len(PLACES), CELL))
    if os.path.exists(OUT) and sys.argv[1:]:
        sheet = Image.open(OUT).convert("RGBA")
    with ProcessPoolExecutor(5) as pool:
        for name, picture in zip(names, pool.map(draw, names)):
            sheet.paste(picture, (list(PLACES).index(name) * CELL, 0))
    sheet.save(OUT)
    print("cave places")
