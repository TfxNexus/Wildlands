"""Draws the great works of a town (3.0): harbour, market, great hall and lighthouse, each as the
marked ground, half built, nearly there and finished. All original, sculpted with sculpt_big.py.

    python tools/draw_works.py               everything
    python tools/draw_works.py harbour       only this one, the others stay

Run it after draw_trade.py, and before build_icons.py. Writes assets/art/works.png: 160 x 160 px cells,
a row for each, a column for each stage, the foot in the middle and 6 px from the bottom; and
tools/icons/ harbour, market, great_hall, lighthouse and town_wall."""
import math
import os
import sys

from PIL import Image

from draw_greenhouse import icon_of
from draw_places import BRONZE, CREAM, DARK, FIRE, GOLD, IRON, PALE, RED, ROCK, STONE, STRAW, WOOD
from draw_trade import BLUE, GREEN, LAMP, LINEN, ROPE, SACK, crate, sack
from sculpt_big import Sculpture, bricks, grain, planks, ramp, rings, spin

SHEET, ICONS = os.path.join("assets", "art", "works.png"), os.path.join("tools", "icons")
CELL, FOOT, STAGES = 160, 6, 5
ORDER = ("harbour", "market", "great_hall", "lighthouse")
TILES = ramp("341c26 6a3034 944440 b45e4c d08460 ecb48a")          # fired roof tiles
SLATE = ramp("1c2236 34405c 4a5c7c 667c9c 8ca2ba bccad6")
PLASTER = ramp("4c3e3e 8c7a6c b8a68c d8c8a8 ece0c4 fcf6e4")
EARTH = ramp("3a2a26 5a4236 765a46 90725a aa8c70 c4a888")
PAVE = ramp("3a343c 5e5660 7c7478 989088 b4aa9c d2c8b4")
WATER = ramp("1c4a6c 2c7a9c 48a4bc 78c8cc ace4dc e4fbf2")
GLASS = ramp("4a3420 9a6a28 dca040 f8cc64 ffe898 fffbe0")


def paving(long=10.0, wide=9.0, much=0.07):
    """Slabs seen from above."""
    look = bricks(long, wide, much)
    return lambda q: look([q[0], q[0] * 0, q[1]])


def timber(s, at, count=6, long=26, turn=0):
    """Beams in a pile."""
    x, y, z = at
    t = spin(turn)
    k = 0
    for layer, wide in enumerate((3, 2, 1)):
        for i in range(wide):
            if k < count:
                p = t @ (0, (i - (wide - 1) / 2) * 4.4, 0)
                s.box((x + p[0], y + p[1], z + 2 + layer * 3.8), (long - layer * 2, 4, 3.6), PALE if (i + layer) % 2 else WOOD, t, planks(9, 1, 0, 0.06), soft=0.7)
                k += 1


def blocks(s, at, rows=3, colours=ROCK):
    """Cut stones in a pile."""
    x, y, z = at
    for layer in range(rows):
        for i in range(rows - layer):
            s.box((x + (i - (rows - layer - 1) / 2) * 8.2, y + layer * 0.4, z + 2.6 + layer * 5), (7.6, 7, 4.8), colours, spin((i * 7 + layer * 11) % 9 - 4), grain(0.08), soft=1.0)


def marks(s, wide, deep):
    """Pegs and a string around the ground that was cleared."""
    s.box((0, -deep / 2, 0.3), (wide, deep, 1.0), EARTH, None, grain(0.10, 3), soft=0.5)
    s.box((0, -deep / 2, 0.8), (wide - 12, deep - 12, 1.0), EARTH, None, grain(0.16, 4), soft=0.5)
    pegs = [(-wide / 2, 0), (0, 0), (wide / 2, 0), (wide / 2, -deep / 2), (wide / 2, -deep), (0, -deep), (-wide / 2, -deep), (-wide / 2, -deep / 2)]
    for i, (x, y) in enumerate(pegs):
        s.tube([(x, y, 0), (x, y, 9)], 1.3, 1.1, PALE)
        a, b = pegs[i - 1], (x, y)
        s.tube([(a[0], a[1], 7), ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, 5.6), (b[0], b[1], 7)], 0.5, 0.5, ROPE)


def sign(s, at, colours):
    x, y, z = at
    for k in (-6, 6):
        s.tube([(x + k, y, z), (x + k, y, z + 15)], 1.2, 1.1, WOOD)
    s.box((x, y + 1, z + 12), (18, 1.6, 10), LINEN, None, grain(0.03)); s.box((x, y + 1.9, z + 12), (11, 0.9, 5.4), colours)
    s.box((x, y + 1, z + 17.6), (20, 2.4, 1.4), WOOD)


def scaffold(s, x0, x1, y, high, floors):
    """Poles, boards to stand on, a ladder."""
    n = max(2, round((x1 - x0) / 26) + 1)
    for i in range(n):
        x = x0 + (x1 - x0) * i / (n - 1)
        s.tube([(x, y, 0), (x, y, high)], 1.15, 1.0, PALE)
    for z in floors:
        s.box(((x0 + x1) / 2, y - 2.4, z), (x1 - x0 + 5, 6, 1.4), PALE, None, planks(9, 0, 1, 0.08), soft=0.4)
        s.tube([(x0 - 2, y + 0.8, z + 6), (x1 + 2, y + 0.8, z + 6)], 0.6, 0.6, WOOD)
    s.tube([(x0 + 3, y + 1, 1), (x0 + (x1 - x0) / (n - 1) - 3, y + 1, floors[-1])], 0.7, 0.7, WOOD)
    lx = x1 - 6
    for k in (-2.8, 2.8):
        s.tube([(lx + k, y + 7, 0), (lx + k, y + 1.6, floors[0] + 7)], 0.8, 0.8, WOOD)
    for i in range(int(floors[0] / 4) + 1):
        u = i / (floors[0] / 4 + 1)
        s.tube([(lx - 2.8, y + 7 - u * 5, 3 + i * 4), (lx + 2.8, y + 7 - u * 5, 3 + i * 4)], 0.6, 0.6, WOOD)


def frame(s, at, size, high, colours, look, thick=4.0, door=None):
    """Four walls with nothing inside yet."""
    x, y, z = at
    a, b = size
    s.box((x, y, z + 0.4), (a - 2, b - 2, 0.8), DARK, None, planks(4, 0, 1, 0.1))
    s.box((x, y - b / 2 + thick / 2, z + high / 2), (a, thick, high), colours, None, look)
    for k in (-1, 1):
        s.box((x + k * (a / 2 - thick / 2), y, z + high / 2 - 0.5), (thick, b, high - 1), colours, None, look)
    s.box((x, y + b / 2 - thick / 2, z + high / 2 - 1), (a, thick, high - 2), colours, None, look, cut=door)


def slab(s, middle, size, lean, colours, wide=5.0):
    """One side of a roof, in rows of tiles; `lean` as in spin(roll)."""
    s.box(middle, size, colours, spin(0, 0, lean), lambda q: planks(wide, 0, 1, 0.05)(q) + 0.10 * (((q[0] + (q[1] // wide % 2) * 3) % 6) < 1.0) * -1, soft=0.8)


def gable(s, at, size, rise, colours, over=4.0, wide=5.0):
    """A roof with its ridge from left to right. `at` is the middle, at the top of the walls."""
    x, y, z = at
    a, b = size
    half = b / 2 + over
    long, lean = math.hypot(half, rise), math.degrees(math.atan2(rise, half))
    for k in (-1, 1):
        slab(s, (x, y + k * half / 2, z + rise / 2 - over * 0.3), (a + over * 2, long + 1.5, 3.0), -k * lean, colours, wide)
    s.box((x, y, z + rise - over * 0.3 + 1.2), (a + over * 2 + 1, 4.2, 3.0), colours, None, planks(6, 1, 0, 0.05), soft=1.2)
    for k in (-1, 1):                                           # boards along the two ends
        for j in (-1, 1):
            s.tube([(x + k * (a / 2 + over), y + j * half, z - over * 0.3 + 1), (x + k * (a / 2 + over), y, z + rise - over * 0.3 + 2)], 1.4, 1.4, WOOD)


def rafters(s, at, size, rise, n):
    x, y, z = at
    a, b = size
    s.tube([(x - a / 2, y, z + rise), (x + a / 2, y, z + rise)], 1.6, 1.6, PALE)
    for i in range(n):
        u = x - a / 2 + a * i / (n - 1)
        for k in (-1, 1):
            s.tube([(u, y + k * b / 2, z), (u, y, z + rise)], 1.3, 1.3, PALE)


def window(s, x, y, z, a=7, b=9, lit=0.35):
    s.box((x, y, z), (a + 2.4, 2, b + 2.4), WOOD, None, None, soft=0.4)
    s.box((x, y + 0.8, z), (a, 1.4, b), GLASS, None, None, soft=0.3, glow=lit)
    s.box((x, y + 1.4, z), (1.0, 1.2, b), WOOD); s.box((x, y + 1.4, z), (a, 1.2, 1.0), WOOD)


def lamp(s, x, y, high):
    s.tube([(x, y, 0), (x, y, high)], 1.3, 1.1, DARK); s.box((x, y, high + 3), (4.4, 4.4, 5.4), LAMP, glow=0.8); s.box((x, y, high + 6.4), (5.8, 5.8, 1.4), IRON); s.box((x, y, high), (5.4, 5.4, 1.2), IRON)


def pennant(s, at, colours, turn=0):
    x, y, z = at
    s.tube([(x, y, z), (x, y, z + 17)], 0.9, 0.7, WOOD); s.ball((x, y, z + 17.6), 1.3, GOLD)
    for i in range(4):
        s.box((x + 2.6 + i * 3.2, y + math.sin(i * 1.3) * 0.8, z + 12.8), (3.6, 1.1, 7.6 - i * 1.5), colours, soft=0.3)


# --- Harbour: 7 x 3 tiles ------------------------------------------------------------------------
def harbour(s, stage):
    """A quay of cut stone with a storehouse and a big crane."""
    if stage == 0:
        marks(s, 108, 60)
        blocks(s, (-30, -20, 1)); blocks(s, (-4, -38, 1), 2); timber(s, (24, -26, 1), 6, 34, 4); sign(s, (-38, -46, 1), BLUE)
        return
    s.box((0, -32, 3), (110, 62, 6), PAVE, None, paving(12, 10), soft=1.0)
    s.box((0, -2.4, 6.2), (111, 5, 2.4), ROCK, None, bricks(13, 9, 0.05), soft=1.0)
    for x in (-50, -17, 17, 50):                                # where ships are tied up
        s.drum((x, 0.8, 0), 3.0, 2.8, 11, DARK, grain(0.08)); s.ball((x, 0.8, 11.4), (3.4, 3.4, 1.8), IRON); s.ring((x, 0.8, 7), 3.0, 0.9, ROPE)
    house, size = (-25, -36, 6), (52, 36)
    door = lambda p: _hole(p, (-25, -18, 15), (18, 12, 20))
    if stage == 1:
        frame(s, house, size, 17, STONE, bricks(8, 5), door=door)
        scaffold(s, -53, 1, -12, 34, (17,))
        s.box((30, -34, 12), (18, 18, 12), STONE, None, bricks(8, 6)); timber(s, (28, -10, 6), 6, 34); blocks(s, (-40, -5, 6), 2)
        return
    if stage == 2:
        frame(s, house, size, 28, STONE, bricks(8, 5), door=door)
        rafters(s, (-25, -36, 34), (50, 38), 20, 6)
        scaffold(s, -53, 1, -12, 46, (17, 32)); timber(s, (10, -9, 6), 3, 30, 5); blocks(s, (42, -8, 6), 2)
    else:
        s.box((-25, -36, 20), (52, 36, 28), STONE, None, bricks(8, 5), cut=door)
        s.box((-25, -22, 15), (19, 2, 20), WOOD, None, planks(3.6, 2, 0, 0.1)); s.box((-25, -20.8, 15), (1.2, 1.6, 20), DARK)
        for z in (10, 20):
            s.box((-25, -20.7, z), (18, 1.2, 1.6), IRON)
        s.box((-25, -17.2, 26), (24, 3, 3), WOOD)
        for x in (-43, -7):
            window(s, x, -17.8, 19)
        gable(s, (-25, -36, 34), (52, 36), 22, SLATE)
        s.box((-25, -12.6, 34), (10, 3, 8), PALE, None, planks(9, 0, 2)); s.ring((-25, -10.8, 34), 2.6, 0.8, BLUE, spin(roll=90))
        s.tube([(-25, -10.8, 31), (-25, -10.8, 37)], 0.7, 0.7, BLUE)
        pennant(s, (-49, -36, 56), BLUE)
    s.box((30, -34, 9), (20, 20, 8), STONE, None, bricks(8, 6))   # the crane
    for x in (23, 37):
        s.tube([(x, -40, 12), (30, -34, 60)], 1.9, 1.7, WOOD); s.tube([(x, -27, 12), (30, -34, 60)], 1.9, 1.7, WOOD)
    s.box((30, -30, 26), (13, 2, 2.4), PALE); s.box((30, -31.6, 40), (8, 2, 2.4), PALE)
    s.tube([(20, -36, 50), (30, -34, 60), (47, -13, 79)], 2.3, 1.6, WOOD, grain(0.08))
    s.tube([(20, -36, 50), (30, -34, 72), (47, -13, 79)], 0.5, 0.5, ROPE); s.tube([(30, -34, 58), (30, -34, 72)], 1.3, 1.1, WOOD)
    s.drum((25, -26, 13), 4.4, 4.4, 10, PALE, rings(2.4, 2, 0.2))
    s.ring((38, -26, 20), 5.4, 1.1, IRON, spin(roll=90))
    s.tube([(47, -13, 78), (47, -13, 37)], 0.75, 0.75, ROPE)
    crate(s, (47, -13, 20), (13, 10, 11))
    for x in (41.4, 52.6):
        s.tube([(x, -13, 31), (47, -13, 37.4)], 0.7, 0.7, ROPE)
    if stage == 3:
        crate(s, (14, -11, 6), (10, 9, 9)); crate(s, (24, -9, 6), (9, 8, 8), WOOD, 6); crate(s, (17, -11, 15), (8, 7, 7), WOOD, -8)
        for x, y in ((5, -9), (10.5, -5)):
            s.drum((x, y, 6), 3.4, 3.4, 8.6, WOOD, planks(2, 2, 0, 0.12)); s.ring((x, y, 8.4), 3.4, 0.5, IRON); s.ring((x, y, 12.4), 3.4, 0.5, IRON)
        sack(s, (-46, -10, 6), 3.4); sack(s, (-40.4, -8, 6), 2.9, LINEN); s.ring((-10, -8, 7), 3.6, 1.1, ROPE); s.ring((-10, -8, 8.8), 3.0, 1.0, ROPE)
        lamp(s, 5, -56, 40); lamp(s, 33.5, -4, 27)


def _hole(p, at, size):
    import numpy as np
    q = np.abs(p - np.array(at, float)[:, None]) - np.array(size, float)[:, None] / 2
    return q.max(axis=0)


# --- Market: 7 x 5 tiles --------------------------------------------------------------------------
def stall(s, x, y, colours, goods, wide=30):
    for k in (-1, 1):
        s.tube([(x + k * wide / 2, y, 2), (x + k * wide / 2, y, 24)], 1.2, 1.1, WOOD); s.tube([(x + k * wide / 2, y - 14, 2), (x + k * wide / 2, y - 14, 31)], 1.2, 1.1, WOOD)
    s.box((x, y - 3, 7), (wide - 3, 7, 10), WOOD, None, planks(3.4, 2, 0, 0.12)); s.box((x, y - 3, 12.6), (wide, 9, 1.8), PALE, None, planks(9, 0, 1, 0.06))
    for i, c in enumerate(goods):
        u = x - wide / 2 + 5 + i * (wide - 10) / (len(goods) - 1)
        s.box((u, y - 2.6, 14.4), (6.2, 6.6, 2.6), PALE, None, planks(2, 1, 0))
        for a, b in ((-1.5, -1), (1.5, -1), (0, 1.3)):
            s.ball((u + a, y - 2.6 + b, 16.6), 1.8, c)
    n = 6
    for i in range(n):
        u = x - wide / 2 + (i + 0.5) * wide / n
        c = colours if i % 2 == 0 else LINEN
        s.box((u, y - 6, 29.4), (wide / n + 0.3, 20, 1.8), c, spin(0, 0, -20), grain(0.04), soft=0.5); s.ball((u, y + 3.4, 24.8), (wide / n / 2, 1.0, 2.4), c)


def market(s, stage):
    """A paved square with a tiled hall on pillars, two stalls and a fountain."""
    if stage == 4:   # only the ground, so people can walk between the stalls
        s.box((0, -52, 1), (110, 102, 2.4), PAVE, None, paving(9, 9, 0.08), soft=0.8)
        return
    if stage == 0:
        marks(s, 108, 100)
        blocks(s, (-32, -30, 1)); blocks(s, (4, -64, 1), 2, PAVE); timber(s, (26, -46, 1), 6, 34, -4); sign(s, (-34, -80, 1), RED)
        return
    s.box((0, -52, 1), (110, 102, 2.4), PAVE, None, paving(9, 9, 0.08), soft=0.8)
    posts = [(x, y) for y in (-98, -66) for x in (-40, -13.4, 13.4, 40)]
    high = 14 if stage == 1 else 34
    for x, y in posts:
        s.box((x, y, 5), (7, 7, 6), STONE, None, grain(0.07)); s.box((x, y, high / 2 + 4), (4.4, 4.4, high), STONE if stage == 1 else WOOD, None, bricks(5, 5) if stage == 1 else grain(0.08))
    if stage == 1:
        scaffold(s, -46, 46, -58, 26, (15,)); timber(s, (24, -22, 2), 6, 34); blocks(s, (-30, -20, 2)); s.drum((0, -32, 2), 11, 11, 4, STONE, bricks(6, 4))
        return
    for y in (-98, -66):
        s.box((0, y, 39), (90, 4.4, 4), WOOD, None, planks(20, 0, 2, 0.05))
    for x, y in posts:
        if y > -90 and x < 40:
            s.tube([(x, y, 30), (x + 8, y, 38)], 1.1, 1.1, WOOD)
        if y > -90 and x > -40:
            s.tube([(x, y, 30), (x - 8, y, 38)], 1.1, 1.1, WOOD)
    s.drum((0, -32, 2), 12.4, 12, 6.4, STONE, bricks(6, 3.4)); s.drum((0, -32, 7), 10.4, 10.4, 1.4, WATER if stage == 3 else SOIL, glow=0.25 if stage == 3 else 0)
    s.ring((0, -32, 8.6), 11.6, 1.3, PAVE)
    if stage == 2:
        rafters(s, (0, -82, 41), (90, 38), 22, 8); scaffold(s, -46, 46, -58, 50, (15, 34)); timber(s, (32, -16, 2), 5, 30, 6); blocks(s, (-34, -14, 2), 2)
        return
    s.drum((0, -32, 7), 3, 2.2, 13, PAVE); s.drum((0, -32, 19), 2.4, 6, 3, PAVE); s.drum((0, -32, 21.4), 5, 5, 1, WATER, glow=0.3); s.ball((0, -32, 24), (2, 2, 2.6), GOLD)
    for a in range(5):
        x, y = math.cos(a * 1.257 + 0.5), math.sin(a * 1.257 + 0.5)
        s.tube([(x * 5.4, -32 + y * 5.4, 21), (x * 7.4, -32 + y * 7.4, 15), (x * 7.8, -32 + y * 7.8, 8)], 0.8, 0.6, WATER, glow=0.4)
    for x, c in ((-26.6, GREEN), (0, BLUE), (26.6, RED)):      # what is for sale in the hall
        s.box((x, -76, 8), (19, 8, 11), WOOD, None, planks(3.4, 2, 0, 0.12)); s.box((x, -75.4, 14), (21, 10, 1.8), PALE)
        for k in range(3):
            s.ball((x - 6 + k * 6, -75, 16.8), (2.7, 2.4, 2.2), (c, GOLD, SACK)[k])
    gable(s, (0, -82, 41), (90, 38), 25, TILES)
    s.box((0, -82, 71), (11, 11, 12), PLASTER, None, grain(0.04)); s.box((0, -76.2, 71), (5, 1.6, 6.6), DARK); s.ball((0, -75.6, 70.6), (1.9, 1.4, 2.2), GOLD)
    for i in range(4):
        s.box((0, -82, 78 + i * 3), (15 - i * 4, 15 - i * 4, 3.4), TILES, soft=0.8)
    pennant(s, (0, -82, 88), RED)
    stall(s, -36, -9, RED, (GREEN, RED, GOLD, SACK)); stall(s, 36, -9, BLUE, (BRONZE, BLUE, LINEN, RED))
    sack(s, (-15.6, -8, 2), 3.2); crate(s, (15.4, -10, 2), (8, 7, 7))


SOIL = EARTH


# --- Great hall: 9 x 5 tiles -----------------------------------------------------------------------
def studs(s, x0, x1, y, z0, z1, n):
    """Timber in a plastered wall."""
    for i in range(n):
        x = x0 + (x1 - x0) * i / (n - 1)
        s.box((x, y, (z0 + z1) / 2), (2.6, 1.8, z1 - z0), WOOD, None, grain(0.08), soft=0.4)
    for z in (z0 + 1, z1 - 1):
        s.box(((x0 + x1) / 2, y, z), (x1 - x0 + 2.6, 1.8, 2.6), WOOD, None, grain(0.08), soft=0.4)


def front_gable(s, x, y, z, wide, deep, rise, colours):
    """A roof whose ridge runs towards you, with its end above the door."""
    half = wide / 2 + 4
    long, lean = math.hypot(half, rise), math.degrees(math.atan2(rise, half))
    for k in (-1, 1):
        s.box((x + k * half / 2, y - deep / 2, z + rise / 2), (long + 1.6, deep, 3.0), colours, spin(0, -k * lean), lambda q: planks(5, 1, 0, 0.05)(q), soft=0.8)
        s.tube([(x + k * half, y + 0.6, z), (x, y + 0.6, z + rise + 1.6)], 1.7, 1.7, WOOD)


def great_hall(s, stage):
    if stage == 0:
        marks(s, 140, 104)
        blocks(s, (-44, -34, 1)); blocks(s, (-14, -62, 1), 3); timber(s, (30, -34, 1), 6, 40, 3); timber(s, (40, -70, 1), 3, 34, -6); sign(s, (-46, -80, 1), GOLD)
        return
    s.box((0, -54, 4), (138, 100, 8), STONE, None, paving(11, 9), soft=1.0)
    for i in range(3):                                            # steps
        s.box((0, 1 - i * 3.4, 1.2 + i * 2.4), (40 - i * 3, 9, 2.8), PAVE, None, grain(0.06), soft=0.6)
    body, size = (0, -58, 8), (128, 78)
    door = lambda p: _hole(p, (0, -20, 20), (24, 16, 26))
    if stage == 1:
        frame(s, body, size, 15, PLASTER, grain(0.05), 5, door); studs(s, -62, 62, -18.4, 8, 22, 10)
        scaffold(s, -66, -22, -12, 36, (18,)); scaffold(s, 22, 66, -12, 36, (18,)); timber(s, (-44, -70, 9), 6, 40); blocks(s, (30, -60, 9))
        return
    if stage == 2:
        frame(s, body, size, 26, PLASTER, grain(0.05), 5, door); studs(s, -62, 62, -18.4, 8, 32, 10)
        rafters(s, (0, -58, 34), (124, 80), 44, 9); scaffold(s, -66, -20, -12, 48, (18, 34)); scaffold(s, 20, 66, -12, 48, (18, 34))
        for x in (-15, 15):
            s.tube([(x, -9, 8), (x, -9, 38)], 2.4, 2.2, WOOD)
        return
    s.box((0, -58, 21), (128, 78, 26), PLASTER, None, grain(0.05, 3), cut=door)
    s.box((0, -18.6, 12), (129, 2.2, 8), STONE, None, bricks(8, 4), cut=door)
    studs(s, -62, -17, -18.0, 16, 34, 5); studs(s, 17, 62, -18.0, 16, 34, 5)
    for x in (-51, -29, 29, 51):
        window(s, x, -17.4, 25, 8, 10, 0.45)
    s.box((0, -25, 20), (24, 2, 25), WOOD, None, planks(4, 2, 0, 0.1)); s.box((0, -23.6, 20), (1.4, 1.6, 25), DARK)
    for x in (-3, 3):
        s.ring((x, -23, 19), 1.5, 0.5, GOLD, spin(roll=90))
    for z in (12, 28):
        s.box((0, -23.6, z), (22, 1.4, 1.8), IRON)
    gable(s, (0, -58, 34), (128, 78), 46, TILES, 5, 6.0)
    for x in (-15, 15):                                          # the porch
        s.box((x, -8, 10), (7.4, 7.4, 5), STONE); s.tube([(x, -8, 11), (x, -8, 38)], 2.6, 2.3, WOOD, rings(7, 2, 0.12)); s.ball((x, -7, 34), (3.4, 3.2, 2), GOLD)
    s.box((0, -8, 39), (38, 4.4, 4), WOOD, None, planks(16, 0, 2, 0.05))
    front_gable(s, 0, -4, 41, 32, 50, 23, TILES)
    s.box((0, -9, 48), (20, 2, 12), PLASTER, None, grain(0.04)); s.box((0, -9, 56), (9, 2, 6), PLASTER)
    s.ball((0, -7.4, 49), (6, 1.8, 6.4), GOLD); s.ball((0, -6.2, 49), (4.2, 1.6, 4.6), RED); s.ball((0, -5.0, 49), (1.6, 1.2, 1.8), GOLD)
    s.ball((0, -3, 67), 2.2, GOLD)
    for x in (-69, 69):                                          # carved ends of the ridge
        s.tube([(x, -58, 78), (x * 1.03, -58, 85), (x * 1.0, -58, 89)], 2.0, 0.9, GOLD)
    for x in (-40, 40):
        s.tube([(x - 6, -16, 33), (x + 6, -16, 33)], 0.8, 0.8, WOOD)
        for i in range(4):
            s.box((x, -15.6, 30 - i * 4), (9.6 if i < 3 else 5, 1.1, 4.4), RED if x < 0 else BLUE, None, grain(0.04), soft=0.3)
        s.ball((x, -14.8, 24), (2.4, 0.9, 2.6), GOLD)
    s.box((44, -52, 66), (12, 11, 48), STONE, None, bricks(6, 4.4)); s.box((44, -52, 90.4), (15, 13, 3), PAVE, None, grain(0.05)); s.box((44, -52, 91.8), (8, 6.4, 1.4), DARK)
    for x in (-24.5, 24.5):                                       # bowls of fire beside the steps
        s.drum((x, 0, 0), 3.4, 2.4, 12, STONE); s.drum((x, 0, 12), 3, 5.4, 4, IRON)
        for a, h in ((-1.6, 5), (1.4, 6), (0, 9)):
            s.tube([(x + a, 0, 15), (x + a * 0.4, 0, 16 + h)], 2.3, 0.5, FIRE, lambda q: 0.12 - q[2] * 0.05, glow=0.55)


# --- Lighthouse: 5 x 4 tiles -------------------------------------------------------------------------
def lighthouse(s, stage):
    if stage == 0:
        marks(s, 76, 80)
        blocks(s, (-18, -30, 1)); blocks(s, (16, -54, 1), 3, PAVE); timber(s, (16, -20, 1), 5, 28, -5); sign(s, (-20, -62, 1), RED)
        return
    s.box((0, -42, 3), (76, 78, 6), ROCK, None, paving(10, 9), soft=1.4)
    mid = (12, -46)
    door = lambda p: _hole(p, (12, -22, 16), (11, 18, 20))
    radius = lambda z: 21.5 - z * 0.092
    ends = ((6, 24), (24, 42), (42, 60), (60, 78), (78, 94))
    for i, (a, b) in enumerate(ends[:(1, 3, 5)[stage - 1]]):
        s.drum((mid[0], mid[1], a), radius(a), radius(b), b - a + 0.6, RED if i % 2 else CREAM, lambda q, c=i: bricks(8, 6, 0.04)([_round(q), q[0] * 0, q[2]]) * 0.55, cut=door)
    s.drum((mid[0], mid[1], 6), 23.6, 22.8, 5, ROCK, lambda q: bricks(8, 5)([_round(q), q[0] * 0, q[2]]), cut=door)
    frame_y = mid[1] + 26
    if stage < 3:
        top = (24, 60)[stage - 1]
        s.drum((mid[0], mid[1], top - 0.4), radius(top) - 4, radius(top) - 4, 1.4, DARK)
        scaffold(s, -12, 36, frame_y, top + 16, (20,) if stage == 1 else (20, 40, 58)); blocks(s, (-26, -22, 6)); timber(s, (-25, -56, 6), 5, 20)
        return
    s.box((12, -25.6, 15), (11, 2, 18), WOOD, None, planks(3, 2, 0)); s.ball((15, -24.2, 14), 0.9, GOLD)
    s.tube([(5.4, -22.8, 6), (5.4, -23, 21), (12, -23.2, 26.4), (18.6, -23, 21), (18.6, -22.8, 6)], 1.6, 1.6, PAVE)
    for z in (39, 60, 80):
        y = mid[1] + radius(z) - 0.6
        s.box((12, y, z), (6.6, 2.4, 9), PAVE); s.box((12, y + 1, z), (4, 1.8, 6.4), GLASS, glow=0.4)
    s.drum((mid[0], mid[1], 93), 15, 19, 4, PAVE); s.drum((mid[0], mid[1], 97), 19.4, 19.4, 2, IRON)      # the gallery
    for i in range(14):
        a = i / 14 * math.tau
        s.tube([(12 + math.cos(a) * 18, mid[1] + math.sin(a) * 18, 98), (12 + math.cos(a) * 18, mid[1] + math.sin(a) * 18, 105)], 0.75, 0.75, IRON)
    s.ring((mid[0], mid[1], 105), 18, 0.9, IRON)
    s.drum((mid[0], mid[1], 99), 10.4, 10.4, 15, GLASS, None, glow=0.85)
    for i in range(8):
        a = i / 8 * math.tau + 0.2
        s.tube([(12 + math.cos(a) * 10.6, mid[1] + math.sin(a) * 10.6, 99), (12 + math.cos(a) * 10.6, mid[1] + math.sin(a) * 10.6, 114)], 0.9, 0.9, IRON)
    s.drum((mid[0], mid[1], 113), 13.4, 9, 5, TILES, rings(3, 2, 0.12)); s.drum((mid[0], mid[1], 118), 9, 2, 6, TILES, rings(3, 2, 0.12)); s.ball((12, mid[1], 125), 2.4, GOLD)
    s.box((-22, -34, 16), (28, 30, 20), PLASTER, None, grain(0.05)); studs(s, -35, -9, -18.4, 7, 25, 3)                      # the keeper's house
    window(s, -28, -17.8, 16, 6, 7, 0.45); s.box((-16, -18, 14), (8, 2, 15), WOOD, None, planks(2.6, 2, 0)); s.ball((-13.6, -16.6, 13), 0.8, GOLD)
    gable(s, (-22, -34, 26), (28, 30), 15, SLATE, 3)
    s.box((-30, -42, 42), (6, 6, 14), STONE, None, bricks(5, 4)); s.box((-30, -42, 49.4), (8, 8, 2), ROCK)
    s.drum((32, -10, 6), 3.4, 3.4, 8.6, WOOD, planks(2, 2, 0, 0.12)); s.ring((32, -10, 9), 3.4, 0.5, IRON); s.ring((32, -10, 12.6), 3.4, 0.5, IRON)
    s.ring((24, -7, 7), 3.4, 1.0, ROPE); s.ring((24, -7, 8.6), 2.8, 0.9, ROPE)


def town_wall(s):
    """For its icon: a gate between two towers."""
    gate = lambda p: _hole(p, (0, 0, 9), (14, 40, 20))
    s.box((0, -8, 14), (36, 9, 28), STONE, None, bricks(8, 5), cut=gate)
    s.box((0, -9, 9), (14, 2, 20), WOOD, None, planks(3.5, 2, 0, 0.1))
    for z in (5, 14):
        s.box((0, -7.6, z), (14, 1.4, 1.8), IRON)
    for i in range(4):
        s.box((-12 + i * 8, -8, 30), (5, 9, 6), PAVE, None, grain(0.06))
    for x in (-21, 21):
        s.drum((x, -8, 0), 9, 8.4, 38, STONE, lambda q: bricks(7, 5)([_round(q) * 0.5, q[0] * 0, q[2]])); s.drum((x, -8, 37), 10.4, 10.4, 4, PAVE)
        for i in range(8):
            a = i / 8 * math.tau
            s.box((x + math.cos(a) * 8.6, -8 + math.sin(a) * 8.6, 43), (4, 4, 5), PAVE)
    s.ball((0, -2.4, 24), (4, 1.4, 4.4), GOLD)


def _round(q):
    """How far around a drum."""
    import numpy as np
    return np.arctan2(q[0], q[1]) * 20


def picture(job):
    name, stage = job
    s = Sculpture(CELL, CELL, (CELL / 2, CELL - FOOT))
    globals()[name](s, stage)
    return s.print()


def main():
    from concurrent.futures import ProcessPoolExecutor
    wanted = sys.argv[1:] or ORDER
    old = Image.open(SHEET).convert("RGBA") if sys.argv[1:] and os.path.exists(SHEET) else Image.new("RGBA", (CELL * STAGES, CELL * len(ORDER)))
    jobs = [(name, stage) for name in wanted for stage in range(STAGES) if stage < 4 or name == "market"]
    with ProcessPoolExecutor(6) as pool:
        for (name, stage), img in zip(jobs, pool.map(picture, jobs)):
            old.paste(img, (stage * CELL, ORDER.index(name) * CELL))
            if stage == 3:
                icon_of(img).save(os.path.join(ICONS, name + ".png"))
    old.save(SHEET)
    s = Sculpture(64, 64, (32, 58))
    town_wall(s)
    icon_of(s.print()).save(os.path.join(ICONS, "town_wall.png"))
    print(len(jobs), "pictures of great works")


if __name__ == "__main__":
    main()
