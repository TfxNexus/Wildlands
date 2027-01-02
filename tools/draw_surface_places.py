"""Draws what stands in the places on the surface (2.8, D-130). All original, sculpted with
sculpt_big.py.

    python tools/draw_surface_places.py              everything
    python tools/draw_surface_places.py windmill     only this one, the rest stays

Writes assets/art/surface_places.png and data/place_things.json, which says where each thing is on
the sheet: [left, top, wide, high, foot x, foot y], how much of it is solid [wide, deep] and its
pictures ("frames", side by side). Where things stand is in data/surface_places.json."""
import json
import math
import os
import random
import sys

from PIL import Image

from draw_places import (BLUE, BONE, BRONZE, CLOTH, CREAM, DARK, DUSK, FIRE, FROST, GLOW, GOLD, ICE, IRON, LILAC, MOSS, PALE,
                         RED, ROCK, ROSE, RUST, SAND, SOOT, STONE, STRAW, WEED, WOOD, _ball, _box, _drum, bones, lighthouse, rubble, tent)
from sculpt_big import Sculpture, bricks, grain, planks, ramp, rings, spin

SHEET, INFO = "assets/art/surface_places.png", "data/place_things.json"
WIDE = 1024
LEAF = ramp("16301c 28562a 3c7a34 5a9c40 86bc54 bcdc7c")
BARK = ramp("241a1c 463230 644a3e 866852 a88a6c ccb08c")
MARBLE = ramp("32303c 6c6e7c 9698a2 babcc0 d8d8d6 f4f2ea")
SNOW = ramp("6a7c9c 94a8c4 b8cade d6e4f0 ecf4fa ffffff")
PURPLE = ramp("231634 42285c 66408a 8c62b0 b48cd0 dcc0ec")
WATER = ramp("1c4a6c 2c7a9c 48a4bc 78c8cc ace4dc e4fbf2")
EARTH = ramp("2c2020 503a30 6e5240 8c6c52 a88868 c8aa86")
GHOST = ramp("1c3a24 347a3c 5cb84c 98e46c d0fc9c ffffe0")
STRIPE = ramp("3c1c24 7c3034 a84440 c8604e de8264 f0aa86")

THINGS = {}


def thing(wide, high, solid=(0, 0), frames=1, foot=5):
    """`solid`: px wide and deep on the screen, from the foot up. `foot`: px kept below it."""
    def keep(draw):
        THINGS[draw.__name__] = (draw, wide, high, solid, frames, foot)
        return draw
    return keep


def flame(s, at, tall, seed, big=1.0):
    x, y, z = at
    r = random.Random(seed)
    for i in range(5):
        a, h = r.uniform(-3, 3) * big, tall * r.uniform(0.6, 1.0)
        s.tube([(x + a, y + r.uniform(-2, 2), z), (x + a * 0.4 + r.uniform(-1.5, 1.5), y, z + h)], 3.0 * big, 0.5, FIRE,
               lambda q: 0.12 - q[2] * 0.045, glow=0.42)


def tufts(s, places, colours=LEAF):
    for x, y, h in places:
        for lean in (-1.6, 0, 1.6):
            s.tube([(x + lean * 0.4, y, 0), (x + lean, y, h)], 0.9, 0.4, colours)


# --- The big ones --------------------------------------------------------------------------------
@thing(72, 74, (40, 18))
def shrine(s):
    s.box((0, -16, 2), (50, 32, 4), STONE, None, bricks(10, 8)); s.box((0, -18, 6), (38, 24, 4), STONE, None, bricks(10, 8))
    s.box((0, 0, 1), (18, 8, 2), STONE, None, grain(0.08))
    for x in (-15, 15):
        for y in (-27, -9):
            s.drum((x, y, 8), 2.4, 2.1, 28, RED, rings(9, 2, 0.12)); s.drum((x, y, 8), 3.4, 3.4, 3, STONE)
    s.box((0, -18, 37), (40, 26, 3), DARK)
    for i in range(5):                                          # a curved roof, layer on layer
        u = i / 4
        s.box((0, -18, 40 + i * 3.4), (52 * (1 - u) ** 0.8 + 6, 36 * (1 - u) ** 0.8 + 4, 3.8), WEED if i % 2 else MOSS, None, planks(3.2, 2, 0, 0.08), soft=1)
    s.ball((0, -18, 57), 2.6, GOLD); s.tube([(0, -18, 58), (0, -18, 63)], 1.2, 0.4, GOLD)
    s.drum((0, -19, 8), 6, 4.5, 7, STONE); s.ball((0, -19, 20), (5, 4.6, 6), GOLD); s.ball((0, -18, 28), (3.4, 3.4, 3.6), GOLD)   # who is honoured
    for x in (-8, 8):
        s.drum((x, -8, 8), 1.4, 1.4, 4, CREAM); s.ball((x, -8, 13.6), (1.1, 1.1, 1.8), FIRE, glow=1.0)
    s.tube([(-13, -7, 34), (-6, -5, 31), (0, -5, 30), (6, -5, 31), (13, -7, 34)], 1.0, 1.0, CREAM)


@thing(64, 136, (34, 16), 1, 10)
def watchtower(s):
    for x in (-15, 15):
        for y in (-28, -2):
            s.tube([(x, y, 0), (x * 0.78, -15 + (y + 15) * 0.78, 62)], 2.3, 2.0, WOOD, grain(0.1))
    for y in (-28, -2):
        for z in (3, 32):
            s.tube([(-14, y, z), (13, y, z + 26)], 1.2, 1.2, DARK); s.tube([(14, y, z), (-13, y, z + 26)], 1.2, 1.2, DARK)
    for z in (30, 60):
        s.box((0, -2 - (z > 40) * 2, z), (30, 2.4, 2.6), WOOD)
    s.box((0, -15, 63), (38, 34, 3), PALE, None, planks(4.4, 0, 1))
    for x in (-17, 17):
        for y in (-30, 0):
            s.tube([(x, y, 63), (x, y, 90)], 1.6, 1.5, WOOD)
    for z in (69, 74):
        s.box((0, 0.6, z), (36, 1.8, 2.6), WOOD, None, grain(0.12))
        for x in (-17, 17):
            s.box((x, -15, z), (1.8, 32, 2.6), WOOD)
    for i in range(5):
        u = i / 4
        s.box((0, -15, 91 + i * 4), (46 * (1 - u) + 5, 42 * (1 - u) + 5, 4.4), STRAW, None, planks(2.4, 2, 0, 0.16), soft=1)
    s.tube([(0, -15, 108), (0, -15, 118)], 0.9, 0.7, WOOD); s.box((5.5, -15, 114.6), (10, 1.2, 5.4), RED, None, rings(4, 0, 0.12))
    for x in (-4.5, 4.5):                                       # the ladder
        s.tube([(x, 7, 0), (x, 1, 66)], 1.2, 1.2, PALE)
    for i in range(12):
        s.tube([(-4.5, 7 - i * 0.55, 4 + i * 5.2), (4.5, 7 - i * 0.55, 4 + i * 5.2)], 0.9, 0.9, PALE)


@thing(104, 88, (82, 24))
def old_barn(s):
    """Half of the roof has fallen in."""
    door = lambda p: _box(p, (0, 0, 12), (20, 16, 30))
    s.box((0, -20, 16), (76, 36, 32), STRIPE, None, planks(4.4, 2, 0, 0.14), cut=door)
    s.box((0, -6, 12), (19, 2, 26), DARK, None, grain(0.05))
    s.tube([(-9, 0, 1), (-9, 0, 27)], 1.7, 1.7, CREAM); s.tube([(9, 0, 1), (9, 0, 27)], 1.7, 1.7, CREAM); s.box((0, -0.4, 27.4), (22, 3, 3), CREAM)
    s.box((-14, 0.6, 12), (12, 2, 24), WOOD, spin(0, 5), planks(3, 2, 0)); s.tube([(-19, 2, 2), (-9, 2, 22)], 1.1, 1.1, CREAM)
    for x in (-27, 27):
        s.box((x, -1.4, 18), (9, 2, 9), DARK); s.box((x, -0.6, 18), (1.6, 1.8, 10), CREAM); s.box((x, -0.6, 18), (10, 1.8, 1.6), CREAM)
    for i in range(6):                                          # the front half of the roof, with a hole
        y, z = 2 - i * 4.0, 32 + i * 4.2
        for x0, x1 in (((-42, 42),) if i < 2 else ((-42, 8 - i * 3), (30, 42)) if i < 5 else ((-42, -14),)):
            s.box(((x0 + x1) / 2, y, z), (x1 - x0, 6, 3), RUST if i % 2 else BARK, spin(0, 0, -30), planks(5, 1, 0, 0.18))
    for x in (12, 20, 27):
        s.tube([(x, 0, 31), (x, -20, 53)], 1.3, 1.3, WOOD)
    s.tube([(-40, -20, 55), (30, -20, 53)], 1.7, 1.5, WOOD)
    s.box((34, 5, 2), (18, 5, 2), RUST, spin(24, 6), planks(4)); s.box((22, 7, 1.6), (12, 4, 2), BARK, spin(-30), planks(4))
    tufts(s, ((-36, 3, 9), (-31, 4, 6), (40, 1, 8), (13, 5, 6)), LEAF)


def mill_sails(s, turn):
    """Four sails, `turn` degrees on."""
    hub = (0, 3, 72)
    s.tube([(0, -8, 72), (0, 4, 72)], 2.6, 2.6, WOOD)
    for k in range(4):
        a = math.radians(turn + k * 90)
        way, side = (math.cos(a), math.sin(a)), (-math.sin(a), math.cos(a))
        at = lambda along, out: (hub[0] + way[0] * along + side[0] * out, hub[1], hub[2] + way[1] * along + side[1] * out)
        s.tube([at(2, 0), at(39, 0)], 1.4, 1.1, WOOD)
        for i in range(6):
            p = at(13 + i * 4.7, 4.6)
            s.box((p[0], hub[1] - 1.4, p[2]), (4.9, 1.2, 8), CREAM, spin(0, turn + k * 90), grain(0.05), soft=0.3)
        for i in range(4):
            s.tube([at(11 + i * 9, 0), at(11 + i * 9, 9)], 0.8, 0.8, WOOD)
        s.tube([at(10.5, 9), at(38, 9)], 0.8, 0.8, WOOD)
    s.ball((0, 5, 72), 3.4, IRON)


@thing(96, 116, (44, 20), 6)
def windmill(s, frame=0):
    door = lambda p: _box(p, (0, -4, 10), (13, 18, 24))
    s.drum((0, -22, 0), 24, 22.4, 10, STONE, bricks(8, 5), flat=0.92, cut=door)
    s.drum((0, -22, 10), 21.6, 14, 52, CREAM, grain(0.06, 3), flat=0.92, cut=door)
    s.box((0, -3.6, 10), (12, 2, 22), WOOD, None, planks(3.2, 2, 0)); s.ball((4, -2, 10), 1.0, GOLD)
    s.tube([(-7, -1.4, 0), (-7, -2, 21), (0, -2.4, 25), (7, -2, 21), (7, -1.4, 0)], 1.4, 1.4, DARK)
    for x, z in ((0, 42), (-11, 28), (11, 28)):
        s.box((x, -5.6 - abs(x) * 0.22, z), (6.4, 3, 8), DARK); s.box((x, -4.4 - abs(x) * 0.22, z), (4.4, 2.4, 6), GOLD, glow=0.45); s.box((x, -4 - abs(x) * 0.22, z), (1.2, 2.6, 7), DARK)
    for i in range(6):
        u = i / 5
        s.drum((0, -22, 61 + i * 3.4), 17 * (1 - u ** 1.6) + 2.4, 16 * (1 - ((i + 1) / 6) ** 1.6) + 1.4, 4, STRIPE if i % 2 else RED, grain(0.12), flat=0.95)
    mill_sails(s, frame * 15 + 8)


@thing(96, 100, (62, 22))
def workshop(s):
    """An open shed with a forge that still works."""
    s.box((0, -20, 1.4), (72, 38, 2.8), STONE, None, bricks(9, 8))
    for x in (-33, 33):
        for y in (-36, -3):
            s.tube([(x, y, 2), (x, y, 42 if y > -9 else 52)], 2.2, 2.0, WOOD, grain(0.1))
    s.box((0, -38, 22), (66, 3, 40), WOOD, None, planks(4.6, 0, 2))
    s.box((-15, -26, 11), (26, 18, 18), ROCK, None, bricks(7, 5), cut=lambda p: _box(p, (-15, -16, 11), (14, 12, 11)))
    for x in (-19, -15, -11):
        s.ball((x, -19, 7), 3.2, FIRE, glow=0.6)
    s.box((-15, -28, 34), (14, 12, 30), ROCK, None, bricks(7, 5)); s.box((-15, -28, 64), (17, 15, 28), ROCK, None, bricks(7, 5)); s.box((-15, -28, 79), (20, 18, 3), SOOT)
    for i in range(7):
        x = -39 + i * 13
        if i == 1:
            continue
        s.box((x, -18, 50), (13.4, 48, 2.6), RUST if i % 2 else BARK, spin(0, 0, -17), planks(5, 1, 0, 0.18))
    s.box((14, -14, 6), (9, 8, 9), WOOD); s.box((14, -14, 12), (15, 7, 4), IRON); s.tube([(20, -14, 12.5), (26, -14, 12.5)], 2.4, 0.8, IRON)
    for i, x in enumerate((4, 11, 18, 25)):
        s.tube([(x, -35, 22 + i % 2 * 3), (x, -35, 34)], 0.9, 0.9, WOOD); s.box((x, -34.6, 21 + i % 2 * 3), (5.4, 2, 3.4), IRON if i % 2 else BRONZE)
    s.drum((29, -1, 0), 5, 5.6, 9, WOOD, planks(3, 2, 0)); s.drum((29, -1, 8.4), 4.4, 4.4, 1, WATER, glow=0.2)
    tufts(s, ((-34, 2, 8), (-29, 3, 6), (37, -4, 7)), MOSS)


@thing(88, 84, (58, 24))
def crypt(s):
    door = lambda p: _box(p, (0, 0, 11), (15, 14, 26))
    s.box((0, -21, 2), (64, 42, 4), ROCK, None, bricks(10, 8))
    s.box((0, -22, 18), (52, 34, 30), STONE, None, bricks(9, 6), cut=door)
    s.box((0, -8, 13), (14, 1.6, 24), SOOT); s.tube([(-7.6, -4, 4), (-7.6, -4, 24)], 1.6, 1.6, MARBLE); s.tube([(7.6, -4, 4), (7.6, -4, 24)], 1.6, 1.6, MARBLE)
    for x in (-4, 0, 4):
        s.tube([(x, -5, 4), (x, -5, 24)], 0.7, 0.7, IRON)
    s.box((0, -5, 15), (13, 1.4, 1.6), IRON)
    for x in (-22, 22):
        s.drum((x, -3.4, 4), 3.0, 2.6, 27, MARBLE, rings(3, 0, 0.12)); s.box((x, -3.4, 5), (8, 7, 3), MARBLE); s.box((x, -3.4, 32), (8, 7, 3), MARBLE)
    s.box((0, -20, 35), (60, 42, 4), MARBLE, None, grain(0.07))
    for i in range(6):
        s.box((0, -20, 38 + i * 2.8), (56 - i * 9.6, 40, 3.2), STONE, None, grain(0.09))
    s.ball((0, -0.8, 43), (4, 2.6, 4.4), BONE); s.dot((-1.4, 1.6, 43.6), {(0, 0): SOOT[0], (3, 0): SOOT[0]})
    s.tube([(0, -20, 54), (0, -20, 65)], 1.6, 1.4, MARBLE); s.tube([(-4.4, -20, 61), (4.4, -20, 61)], 1.4, 1.4, MARBLE)
    for x, y, z, r in ((-24, -2, 37, 4), (-18, 0, 35, 3), (25, -9, 37, 4), (-27, 0, 4, 4), (27, -1, 3, 3)):
        s.ball((x, y, z), (r, r * 0.7, r * 0.6), MOSS, look=grain(0.15))
    s.box((0, 1, 1), (22, 7, 2), ROCK, None, grain(0.08))


@thing(96, 84, (64, 26))
def crypt_gate(s):
    """The way down into a dungeon (dungeons.gd): the door of this one stands open."""
    door = lambda p: _box(p, (0, -10, 13), (17, 44, 30))
    s.box((0, -20, 2), (78, 42, 4), ROCK, None, bricks(10, 8))
    s.box((0, -24, 20), (62, 32, 34), STONE, None, bricks(9, 6), cut=door)
    for i in range(5):                                       # steps down, into green light
        s.box((0, -6 - i * 3, 9 - i * 2.4), (17, 3.4, 2), ROCK if i % 2 else DUSK)
    s.box((0, -24, 14), (18, 2, 30), GHOST, None, lambda p: 0.1 - p[2] * 0.02, glow=0.3)
    for x in (-1, 1):
        s.box((x * 12.5, -7, 17), (6, 7, 28), MARBLE, None, rings(7, 2, 0.2)); s.box((x * 12.5, -6.6, 32), (8, 9, 3), MARBLE)
        s.drum((x * 30, -7, 3), 4.6, 4, 32, MARBLE, rings(4, 0, 0.13)); s.box((x * 30, -7, 5), (11, 10, 3), MARBLE); s.box((x * 30, -7, 36), (11, 10, 3), MARBLE)
        s.ball((x * 30, -7, 42), (4.6, 4.2, 4.8), BONE); s.dot((x * 30 - 2, -2.6, 42.6), {(0, 0): SOOT[0], (1, 0): SOOT[0], (3, 0): SOOT[0], (4, 0): SOOT[0]})
        s.drum((x * 21, -1, 0), 2.6, 3.8, 9, IRON); flame(s, (x * 21, -1, 9), 8, 11 + x, 0.8)
    s.box((0, -22, 38), (72, 42, 4), MARBLE, None, grain(0.07))
    for i in range(5):
        s.box((0, -22, 41 + i * 2.8), (62 - i * 12, 38, 3.2), STONE, None, grain(0.09))
    s.ball((0, -1.4, 44.6), (5.4, 3, 5.8), BONE); s.ball((0, -0.6, 40.6), (3.4, 2.4, 2.4), BONE)
    s.dot((-3, 1.6, 45.4), {(0, 0): SOOT[0], (1, 0): SOOT[0], (0, 1): SOOT[0], (1, 1): SOOT[0], (4, 0): SOOT[0], (5, 0): SOOT[0], (4, 1): SOOT[0], (5, 1): SOOT[0]})
    for x, y, z, r in ((-34, -2, 40, 5), (-26, 0, 38, 3.4), (33, -9, 40, 4.4), (-36, 0, 4, 4), (35, -1, 3, 4)):
        s.ball((x, y, z), (r, r * 0.7, r * 0.6), MOSS, look=grain(0.15))
    s.tube([(33, 0, 39), (34.4, 0.6, 30), (33.4, 0.8, 22)], 1.3, 0.5, MOSS); s.tube([(-33, 0, 39), (-34.4, 0.6, 33), (-33, 0.8, 27)], 1.3, 0.5, MOSS)


@thing(104, 84, (76, 18))
def wagon(s):
    """The merchant's: a house on wheels, with a shutter that folds down to a counter."""
    for x in (-24, 24):
        for y in (-29, -3):
            s.ring((x, y, 9), 7.4, 1.6, WOOD, spin(roll=90)); s.drum((x, y + 1, 9), 2.4, 2.4, 2, IRON, turn=spin(roll=90))
            for k in range(4):
                a = k * math.pi / 4
                s.tube([(x - math.cos(a) * 7, y, 9 - math.sin(a) * 7), (x + math.cos(a) * 7, y, 9 + math.sin(a) * 7)], 0.8, 0.8, PALE)
    window = lambda p: _box(p, (2, 0, 33), (34, 14, 17))
    s.box((0, -17, 13), (74, 26, 4), DARK)
    s.box((0, -17, 29), (70, 25, 30), WEED, None, planks(5, 2, 0, 0.08), cut=window)
    s.box((2, -10, 33), (33, 1.4, 16), SOOT)
    for i, (x, c) in enumerate(((-10, RED), (-4, GOLD), (2, BLUE), (8, ROSE), (14, GOLD))):
        s.drum((x, -8, 27), 2.4, 1.8, 5 + i % 3 * 2, c)
    s.box((2, 1, 25), (36, 9, 2), PALE, None, planks(3, 0, 1)); s.tube([(-14, 4.4, 24), (-14, -3, 16)], 0.9, 0.9, WOOD); s.tube([(18, 4.4, 24), (18, -3, 16)], 0.9, 0.9, WOOD)
    for x in (-15.6, 19.6):
        s.box((x, -3.6, 33), (2, 2.4, 19), GOLD)
    for i in range(8):                                          # a striped awning
        s.box((-15.5 + i * 5, 1.6, 43), (5, 12, 1.6), RED if i % 2 else CREAM, spin(0, 0, -24), grain(0.04))
    s.box((27, -3.8, 28), (10, 2, 22), PURPLE, None, planks(3.4, 2, 0)); s.ball((30, -2.4, 27), 0.9, GOLD)
    s.box((-27, -3.8, 34), (9, 2, 9), GOLD, glow=0.4); s.box((-27, -3.2, 34), (1.4, 2.4, 10), WOOD); s.box((-27, -3.2, 34), (10, 2.4, 1.4), WOOD)
    for i in range(7):                                          # the round roof
        a = math.pi * (i + 0.5) / 7
        s.box((0, -17 + math.cos(a) * 15, 44 + math.sin(a) * 10), (78, 8, 2.4), PURPLE if i % 2 else ROSE, spin(0, 0, math.degrees(a) - 90), planks(9, 1, 0, 0.05))
    s.drum((22, -22, 52), 2.4, 2.4, 13, IRON); s.drum((22, -22, 64), 3.8, 2.4, 3, IRON)
    s.tube([(-37, 0, 43), (-37, 0, 37)], 0.6, 0.6, IRON); s.ball((-37, 0, 34), (2.8, 2.8, 3.4), GOLD, glow=0.8)
    s.tube([(37, -8, 12), (48, -6, 3)], 1.6, 1.4, WOOD); s.tube([(37, -24, 12), (48, -22, 3)], 1.6, 1.4, WOOD)


@thing(128, 132, (30, 14))
def great_oak(s):
    r = random.Random(12)
    hole = lambda p: _ball(p, (1, 6, 14), (5.6, 9, 9))
    s.drum((0, -14, 0), 17, 10.5, 24, BARK, planks(4, 2, 0, 0.22), cut=hole)
    s.drum((0, -14, 23), 10.6, 12, 26, BARK, planks(4, 2, 0, 0.22)); s.ball((1, -10, 14), (6, 4, 9), SOOT)
    for a in range(0, 360, 40):
        x, y = math.cos(math.radians(a)), math.sin(math.radians(a))
        if not (60 < a < 120):
            s.tube([(x * 11, -14 + y * 9, 8), (x * 20, -14 + y * 15, 2), (x * 28, -14 + y * 20, 0)], 4.4, 1.6, BARK, grain(0.16))
    for x, y, z in ((-34, -14, 62), (34, -16, 60), (-16, -10, 74), (18, -10, 76), (0, -24, 80)):
        s.tube([(0, -14, 40), (x * 0.5, y, z - 12), (x, y, z)], 6, 2.4, BARK, grain(0.16))
    for x, y, z, big in ((-40, -14, 64, 17), (40, -16, 62, 17), (-24, -8, 76, 19), (24, -8, 78, 19), (0, -18, 92, 23), (0, -4, 74, 17), (-32, -22, 88, 15), (32, -22, 88, 15)):
        s.ball((x, y, z), (big, big * 0.9, big * 0.8), LEAF, look=lambda q: grain(0.26, 3.2)(q))
        for _ in range(9):
            a, b = r.uniform(0, math.tau), r.uniform(-0.3, 1.2)
            d = big * 0.86
            s.ball((x + math.cos(a) * math.cos(b) * d, y + abs(math.sin(a)) * math.cos(b) * d * 0.9, z + math.sin(b) * d * 0.8), r.uniform(4, 6.4), LEAF, look=grain(0.24, 2.4))
    for x, y in ((-20, 3), (15, 5), (24, -1)):
        s.drum((x, y, 0), 1.0, 0.9, 3, CREAM); s.ball((x, y, 3.6), (2.6, 2.6, 1.7), RED)


@thing(72, 96, (38, 16))
def old_king(s):
    s.box((0, -14, 3), (44, 28, 6), STONE, None, bricks(9, 7)); s.box((0, -14, 12), (32, 20, 14), MARBLE, None, grain(0.07)); s.box((0, -14, 20), (36, 24, 3), MARBLE)
    s.box((0, -3.4, 12), (18, 1.4, 7), BRONZE); s.dot((-6, -2.6, 13), {(i, j): BRONZE[1] for i in range(0, 13, 2) for j in (0, 2)})
    for x in (-4, 4):
        s.tube([(x, -14, 21), (x, -14, 38)], 3.6, 4, MARBLE, grain(0.05))
    s.drum((0, -14, 32), 10, 7.4, 26, MARBLE, planks(3.4, 2, 0, 0.05)); s.box((0, -20, 42), (22, 5, 40), MARBLE, None, planks(4, 2, 0, 0.06), soft=2)
    s.ball((0, -14, 57), (9.6, 6.4, 5.4), MARBLE); s.ball((0, -13, 68), (5.4, 5, 6.4), MARBLE); s.ball((0, -9.4, 63.6), (4, 3, 5), MARBLE, look=grain(0.14))
    s.drum((0, -13, 72), 5.4, 6.2, 4, GOLD, cut=lambda p: _drum(p, (0, -13, 77), 4, 7))
    for i in range(6):
        a = i / 6 * math.tau
        s.tube([(math.cos(a) * 5.6, -13 + math.sin(a) * 5.6, 75), (math.cos(a) * 6, -13 + math.sin(a) * 6, 79)], 1.2, 0.4, GOLD)
    s.tube([(-9, -13, 57), (-11, -6, 48), (-2, -4, 45)], 3, 2.4, MARBLE); s.tube([(9, -13, 57), (11, -6, 48), (2, -4, 45)], 3, 2.4, MARBLE)
    s.tube([(0, -3.4, 50), (0, -3.4, 22)], 1.8, 1.2, IRON); s.box((0, -3.4, 47), (11, 2.6, 2.4), BRONZE); s.ball((0, -3.4, 52), 1.8, BRONZE)
    for x, y, z, r in ((-16, -4, 21, 4), (15, -3, 6, 4.4), (-20, -2, 5, 3.4), (8, -12, 58, 3), (-9, -16, 34, 3)):
        s.ball((x, y, z), (r, r * 0.8, r * 0.6), MOSS, look=grain(0.15))


@thing(56, 100, (30, 14))
def obelisk(s):
    s.box((0, -13, 2.6), (40, 26, 5.2), SAND, None, bricks(9, 7)); s.box((0, -13, 7.6), (28, 20, 5), SAND, None, bricks(9, 7))
    for i in range(14):
        w = 17 - i * 0.62
        s.box((0, -13, 12 + i * 4.8), (w, w * 0.9, 5.2), SAND, None, grain(0.05), soft=0.4)
    for i in range(4):
        s.box((0, -13, 80 + i * 2.4), (8.6 - i * 2.2, 8 - i * 2, 2.8), GOLD, soft=0.4)
    for i, (z, mark) in enumerate(((66, "x.x.x"), (58, ".xxx."), (50, "x...x"), (42, "xx.xx"), (34, "..x.."), (26, "x.x.x"))):
        for k, m in enumerate(mark):
            if m == "x":
                s.dot((k * 2 - 4.5, -4.6, z), {(0, 0): GLOW[4], (0, 1): GLOW[3], (0, 2): RUST[1]})
    s.ball((14, 0, 0), (11, 6, 4), SAND, look=grain(0.1)); s.ball((-18, -2, 0), (8, 5, 3), SAND, look=grain(0.1))


@thing(96, 72, (72, 34), 1, 14)
def fallen_star(s):
    """A crater with what fell from the sky."""
    for i in range(30):
        a = i / 30 * math.tau
        big = 5.4 + 1.6 * math.sin(i * 2.3)
        s.ball((math.cos(a) * 36, -14 + math.sin(a) * 27, 0), (big + 2, big, big * 0.85), EARTH, look=grain(0.16))
    s.ball((0, -14, -5), (36, 27, 5.8), SOOT, look=grain(0.2, 2.6))
    s.ball((0, -15, 5), (12, 10, 9), PURPLE, spin(20), grain(0.14))
    for foot, tip, r, c in (((0, -14, 6), (3, -14, 38), 5.4, LILAC), ((-6, -12, 6), (-15, -10, 26), 4, ROSE), ((7, -11, 5), (17, -8, 23), 4, LILAC), ((-1, -8, 5), (-4, 0, 16), 3.2, ROSE), ((4, -20, 8), (11, -26, 28), 3.4, ROSE)):
        s.shard(foot, tip, r, c, 0.45)
    for x, y, h in ((-24, -8, 8), (24, -18, 9), (20, 0, 7)):
        s.shard((x, y, -2), (x + 1.4, y, h), 2.2, LILAC, 0.45)


@thing(104, 104, (52, 20))
def witch_hut(s):
    """On chicken legs? Nearly: on roots."""
    door = lambda p: _box(p, (2, 2, 25), (13, 18, 24))
    for x, y in ((-18, -4), (18, -5), (-16, -32), (17, -32), (0, -18)):
        s.tube([(x * 0.7, y, 15), (x, y + 1, 7), (x * 1.4, y + 4, 0)], 4.4, 2.6, BARK, grain(0.18))
    s.box((0, -18, 14), (46, 34, 4), WOOD, None, planks(4, 0, 1))
    s.drum((0, -18, 15), 20, 21, 26, BARK, planks(4.6, 2, 0, 0.16), flat=0.86, cut=door)
    s.box((2, -4.6, 25), (12, 2, 21), PURPLE, None, planks(3.2, 2, 0)); s.ball((5.6, -3, 25), 1, GOLD)
    s.drum((-13, -3.6, 25), 4, 4, 3, DARK, turn=spin(-30) @ spin(roll=90)); s.drum((-13, -2.4, 25), 2.9, 2.9, 2.6, WEED, turn=spin(-30) @ spin(roll=90), glow=0.9)
    for i in range(10):                                         # a crooked hat of a roof
        u = i / 9
        s.drum((u * u * 13, -18, 39 + i * 4.8), 29 * (1 - u) ** 0.9 + 2, 27 * (1 - min(1, u + 0.1)) ** 0.9 + 1.4, 6, PURPLE if i % 3 else ROSE, grain(0.14, 1.8), flat=0.86)
    s.tube([(13, -18, 84), (18, -18, 88), (17, -18, 83)], 1.6, 1.0, PURPLE); s.ball((17, -18, 81), 1.9, GOLD)
    s.drum((-14, -26, 50), 3.2, 3.2, 17, ROCK, bricks(4, 3.6)); s.drum((-14, -26, 66), 4.2, 4.2, 2, SOOT)
    for i in range(4):
        s.box((2, 1 + i * 2.6, 12 - i * 3.4), (14, 4, 2.4), PALE)
    s.tube([(20, 0, 34), (20, 0, 27)], 0.5, 0.5, IRON); s.ball((20, 0, 24.6), (2.4, 2.4, 3), WEED, glow=0.85)
    for x, z in ((-22, 30), (-24, 26), (24, 32)):
        s.tube([(x, -6, z + 6), (x, -6, z - 2)], 1.6, 0.6, MOSS)


@thing(88, 80, (58, 24), 1, 10)
def igloo(s):
    dome = lambda q: bricks(10, 7, 0.03)(q) * 0.62
    s.ball((0, -26, 0), (31, 25, 41), FROST, look=dome)
    s.ball((0, -9, 0), (15, 14, 23), FROST, look=dome); s.ball((0, 1, 0), (9.4, 6, 16), SOOT); s.ball((0, 4.4, 0), (5, 3, 6), FIRE, glow=0.35)
    for k in range(7):                                          # blocks around the way in
        a = math.pi * k / 6
        s.box((math.cos(a) * 12, 3.4, math.sin(a) * 17.5), (6, 6, 5.4), SNOW, spin(0, math.degrees(a)), grain(0.04))
    for x, y, d in ((-31, -2, 6), (31, -4, 7), (22, 4, 4), (-20, 5, 4)):
        s.ball((x, y, 0), (d * 1.4, d, d * 0.7), SNOW)
    s.tube([(-24, 3, 0), (-27, -4, 24)], 1.0, 0.8, WOOD); s.tube([(-29, 4, 0), (-28, -4, 24)], 1.0, 0.8, WOOD)


def totem(s, order):
    faces = {"bear": (BARK, DARK), "owl": (PALE, WEED), "frog": (WEED, GOLD), "bird": (RED, CREAM)}
    s.ball((0, -8, 0), (13, 9, 3), EARTH, look=grain(0.12))
    z = 1
    for i, kind in enumerate(order):
        main, extra = faces[kind]
        s.drum((0, -8, z), 8.2, 7.8, 18, main, planks(5, 2, 0, 0.08), soft=1.4)
        for x in (-3.4, 3.4):
            s.drum((x, -1.6, z + 11), 2.7, 2.7, 2.4, CREAM, turn=spin(roll=90)); s.dot((x, 0.8, z + 11.4), {(-1, -1): SOOT[0], (0, -1): SOOT[0], (-1, 0): SOOT[0], (0, 0): SOOT[0]})
        if kind in ("owl", "bird"):
            s.tube([(0, -1, z + 8), (0, 3.4, z + 5)], 2.4, 0.7, GOLD)
        else:
            s.box((0, -0.4, z + 4), (9, 2.4, 3.6), extra); s.dot((-4, 1, z + 5), {(k, 0): CREAM[5] for k in range(0, 9, 2)})
        for side in (-1, 1):
            if kind == "bird" or (kind == "owl" and i == len(order) - 1):
                s.box((side * 14, -8, z + 11), (15, 2.6, 7), extra, spin(0, side * -14), planks(3, 0, 2, 0.2))
            else:
                s.ball((side * 6, -8, z + 18), (2.6, 2.4, 3), main)
        s.drum((0, -8, z + 17.4), 8.8, 8.8, 2, extra)
        z += 19


@thing(56, 74, (18, 10))
def totem_tall(s):
    totem(s, ("bear", "frog", "owl"))


@thing(56, 58, (18, 10))
def totem_low(s):
    totem(s, ("frog", "bird"))


@thing(96, 72, (64, 16))
def lost_wagon(s):
    """What is left of a caravan."""
    s.ring((-22, -4, 8), 8, 1.7, WOOD, spin(roll=90))
    for k in range(4):
        a = k * math.pi / 4 + 0.2
        s.tube([(-22 - math.cos(a) * 7.4, -4, 8 - math.sin(a) * 7.4), (-22 + math.cos(a) * 7.4, -4, 8 + math.sin(a) * 7.4)], 0.9, 0.9, PALE)
    s.ring((32, 3, 1.6), 8, 1.7, WOOD); s.tube([(25, 3, 1.6), (39, 3, 1.6)], 0.9, 0.9, PALE); s.tube([(32, -4, 1.6), (32, 10, 1.6)], 0.9, 0.9, PALE)
    tip = spin(0, -8)
    s.box((0, -15, 11), (58, 22, 3), WOOD, tip, planks(4, 0, 1)); s.box((0, -4.6, 16), (58, 2.4, 9), BARK, tip, planks(4, 0, 2)); s.box((0, -26, 16), (58, 2.4, 9), BARK, tip, planks(4, 0, 2))
    for i, x in enumerate((-22, -6, 10, 24)):
        if i != 2:
            z = 17 - x * 0.14
            s.tube([(x, -4, z), (x, -6, z + 14), (x, -15, z + 20), (x, -24, z + 14), (x, -26, z)], 1.1, 1.1, PALE)
    for i in range(4):
        a = math.pi * (0.5 + i) / 5 + 0.5
        s.box((-14, -15 + math.cos(a) * 12, 20 + math.sin(a) * 17), (19, 10, 1.6), CLOTH, spin(0, -8, math.degrees(a) - 90), grain(0.07))
    s.box((22, -15, 9), (8, 9, 8), PALE, spin(20), planks(3, 0, 2)); s.ball((38, -9, 3), (7, 5, 4), SAND, look=grain(0.1)); s.ball((-36, -6, 0), (12, 7, 5), SAND, look=grain(0.1))
    s.ball((8, 3, 0), (12, 5, 3), SAND, look=grain(0.1))


@thing(96, 104, (54, 16))
def quarry_crane(s):
    s.box((0, -14, 2), (56, 26, 4), WOOD, None, planks(5, 0, 1))
    for x in (-18, 6):
        s.tube([(x, -14, 3), (-6, -14, 74)], 2.6, 2.2, WOOD, grain(0.1))
    s.tube([(-22, -14, 14), (38, -10, 84)], 2.6, 2.0, WOOD, grain(0.1)); s.tube([(-12, -14, 36), (2, -14, 36)], 1.6, 1.6, DARK)
    s.drum((37, -7, 82), 4, 4, 3, IRON, turn=spin(roll=90))
    s.tube([(38, -7, 80), (38, -7, 34)], 0.8, 0.8, STRAW); s.box((38, -7, 24), (18, 14, 14), ROCK, spin(10), grain(0.08))
    s.tube([(38, -7, 34), (30, -2, 24), (30, -2, 18)], 0.8, 0.8, STRAW); s.tube([(38, -7, 34), (46, -2, 26), (46, -2, 18)], 0.8, 0.8, STRAW)
    s.drum((-14, -3, 13), 7, 7, 4, PALE, turn=spin(roll=90)); s.drum((-14, 1, 13), 1.8, 1.8, 4, IRON, turn=spin(roll=90))
    for k in range(4):
        a = k * math.pi / 2 + 0.5
        s.tube([(-14, 0, 13), (-14 + math.cos(a) * 10, 0, 13 + math.sin(a) * 10)], 1.0, 1.0, WOOD)
    s.tube([(-14, -8, 18), (-8, -12, 60), (36, -8, 85)], 0.7, 0.7, STRAW)
    s.box((14, -4, 9), (14, 11, 10), ROCK, spin(-8), grain(0.08)); s.box((-28, -2, 6), (12, 10, 11), MARBLE, spin(14), grain(0.06))


@thing(112, 80, (0, 0), 1, 20)
def spring_pool(s):
    """Warm water between stones; you can walk in."""
    r = random.Random(5)
    s.ball((0, -20, -3), (42, 30, 4.4), WATER, look=grain(0.08, 4))
    s.ball((-4, -22, -2.4), (26, 17, 4.4), WATER, look=lambda q: grain(0.07, 3)(q) + 0.16)
    for i in range(26):
        a = i / 26 * math.tau + r.uniform(-0.08, 0.08)
        if 1.15 < a < 1.95:
            continue                                            # where you step in
        big = r.uniform(4.6, 7.6)
        s.ball((math.cos(a) * 44, -20 + math.sin(a) * 32, 0), (big * 1.2, big, big * 0.8), ROCK if i % 3 else DUSK, spin(r.uniform(0, 90)), grain(0.12))
        if i % 4 == 0:
            s.ball((math.cos(a) * 44, -20 + math.sin(a) * 32 + 1, big * 0.6), (big * 0.7, big * 0.6, big * 0.3), MOSS, look=grain(0.14))


@thing(100, 60, (72, 16))
def giant_bones(s):
    bones(s)


@thing(68, 100, (32, 14))
def lighthouse_white(s):
    lighthouse(s)


@thing(72, 60, (34, 16))
def bandit_tent(s):
    tent(s)


# --- The small ones --------------------------------------------------------------------------------
def headstone(s, kind):
    s.ball((0, -3, 0), (9, 6, 2.2), EARTH, look=grain(0.14))
    if kind == 0:
        s.box((0, -4, 8), (12, 4, 16), ROCK, spin(0, 4), grain(0.08), soft=1); s.ball((-0.8, -4, 16), (6.2, 2.4, 5), ROCK, spin(0, 4), grain(0.06))
    elif kind == 1:
        s.box((0, -4, 11), (4.4, 4, 21), MARBLE, spin(0, -5), grain(0.06)); s.box((0.8, -4, 14), (14, 4, 4.4), MARBLE, spin(0, -5), grain(0.06))
    else:
        s.box((0, -4, 6), (14, 4.4, 12), STONE, spin(0, 9), grain(0.1), soft=1); s.box((-6, 1, 1.4), (7, 5, 3), STONE, spin(30))
    if kind != 1:
        s.box((0, -1.6, 10 - kind), (7, 0.8, 1.2), SOOT, spin(0, 4 + kind * 2)); s.box((0, -1.6, 7 - kind), (5, 0.8, 1.2), SOOT, spin(0, 4 + kind * 2))
    s.ball((5, -1, 2), (3, 2, 2), MOSS, look=grain(0.14))
    if kind == 1:
        for x, c in ((-5, RED), (-3, GOLD), (-6.4, ROSE)):
            s.tube([(x, 1, 0), (x, 1, 3.6)], 0.5, 0.5, LEAF); s.ball((x, 1.4, 4.4), 1.4, c)


@thing(28, 32, (12, 6))
def grave_round(s):
    headstone(s, 0)


@thing(28, 36, (10, 6))
def grave_cross(s):
    headstone(s, 1)


@thing(28, 28, (13, 6))
def grave_broken(s):
    headstone(s, 2)


def menhir(s, tall, wide, lean, seed):
    s.drum((0, -7, 0), wide * 0.56, wide * 0.42, tall, ROCK, grain(0.1), soft=3, turn=spin(0, lean), flat=0.66)
    s.ball((math.sin(math.radians(-lean)) * tall, -7, tall - 2), (wide * 0.42, wide * 0.3, 5), ROCK, look=grain(0.1))
    for i, (x, y) in enumerate(((-wide * 0.5, -2), (wide * 0.5, -3), (0, 0))):
        s.ball((x, y, 0), (4, 3, 2.6), ROCK if (i + seed) % 2 else MOSS, look=grain(0.12))
    s.ball((-wide * 0.3, -4, tall * 0.55), (wide * 0.2, 2.4, 5), MOSS, look=grain(0.16))


@thing(36, 58, (18, 8))
def stone_tall(s):
    menhir(s, 40, 20, 3, 0)


@thing(36, 50, (18, 8))
def stone_low(s):
    menhir(s, 31, 21, -5, 1)


@thing(72, 60, (50, 10))
def stone_gate(s):
    for x in (-17, 17):
        s.box((x, -9, 15), (12, 10, 32), ROCK, spin(0, x * 0.1), grain(0.1), soft=2.4)
        s.ball((x + 4, -3, 0), (6, 4, 3), MOSS, look=grain(0.14))
    s.box((0, -9, 34), (52, 12, 9), ROCK, spin(0, 1.5), grain(0.1), soft=2.4); s.ball((-12, -5, 39), (9, 5, 2.4), MOSS, look=grain(0.16))
    for i, mark in enumerate(((0, 0), (2, 0), (1, 1), (0, 2), (2, 2))):
        s.dot((mark[0] * 1 - 1, -2.6, 35 - mark[1]), {(0, 0): GLOW[4]})


@thing(40, 48, (10, 6))
def scarecrow(s):
    s.tube([(0, -4, 0), (0, -4, 30)], 1.5, 1.4, WOOD); s.tube([(-14, -4, 22), (14, -4, 23)], 1.3, 1.3, WOOD)
    s.drum((0, -4, 10), 6.4, 5, 15, STRIPE, planks(3.4, 0, 2, 0.12)); s.tube([(-4, -4, 22), (-12, -4, 21.4)], 3.4, 3, STRIPE); s.tube([(4, -4, 22), (12, -4, 22.4)], 3.4, 3, STRIPE)
    for x in (-14, 14):
        for d in (-1.6, 0, 1.6):
            s.tube([(x, -4, 22), (x * 1.18, -4 + d, 19 + d)], 0.8, 0.5, STRAW)
    s.ball((0, -3.6, 31), (4.8, 4.4, 5), CREAM, look=grain(0.08)); s.dot((-1.8, 0, 32), {(0, 0): SOOT[0], (3, 0): SOOT[0], (1, 2): SOOT[1], (2, 2): SOOT[1]})
    s.drum((0, -4, 34), 8.4, 8, 1.6, STRAW, grain(0.16)); s.drum((0, -4, 35), 4.6, 2.4, 7, STRAW, grain(0.16)); s.ball((0, -3.4, 36.4), (4.8, 4.6, 1.2), RED)


@thing(40, 34, (24, 10))
def hay(s):
    s.drum((0, -9, 0), 12, 12, 16, STRAW, rings(2.6, 2, 0.2), flat=0.8, soft=2); s.ball((0, -9, 15), (11.6, 9, 4), STRAW, look=grain(0.2))
    s.drum((0, -9, 5), 12.6, 12.6, 1.6, RUST, flat=0.8); s.drum((0, -9, 11), 12.6, 12.6, 1.6, RUST, flat=0.8)
    s.tube([(9, 0, 0), (13, -6, 24)], 1.0, 0.8, WOOD); s.box((13.4, -6.4, 25), (6, 1.2, 1.2), IRON, spin(0, -10))


@thing(36, 26, (0, 0))
def pumpkins(s):
    for x, y, r in ((-7, -5, 5.4), (5, -8, 4.6), (6, 0, 4)):
        s.ball((x, y, r * 0.7), (r, r * 0.9, r * 0.8), ramp("5a2414 9c4a18 cc6e20 e8943a f6b860 fcdc98"), look=rings(3, 0, 0.2)); s.tube([(x, y, r * 1.4), (x + 1, y, r * 1.4 + 2.6)], 0.9, 0.6, LEAF)
    s.tube([(-10, -2, 0.6), (-2, 2, 0.8), (3, -4, 0.8), (12, -5, 0.6)], 0.8, 0.6, LEAF)
    for x, y in ((-1, 2), (11, -7), (-12, -8)):
        s.ball((x, y, 1.4), (3.4, 2.8, 1), LEAF, look=grain(0.16))


@thing(48, 34, (30, 8))
def broken_fence(s):
    for x, h in ((-18, 17), (-4, 14), (10, 18)):
        s.box((x, -3, h / 2), (3.6, 3.4, h), BARK, spin(0, x % 5 - 2), grain(0.12))
    s.box((-10, -1.6, 11), (22, 1.8, 3), PALE, spin(0, 3), grain(0.12)); s.box((-10, -1.6, 5), (20, 1.8, 3), PALE, spin(0, -4), grain(0.12)); s.box((11, -1, 7), (20, 1.8, 3), PALE, spin(4, -28), grain(0.12))


@thing(56, 48, (36, 12))
def crates(s):
    for x, y, z, d, c in ((-10, -9, 8, 16, WOOD), (8, -8, 7, 14, PALE), (-4, -10, 22, 13, PALE)):
        s.box((x, y, z), (d, d * 0.9, d), c, spin(x), planks(3.6, 0, 2)); s.box((x, y + d * 0.46, z), (d * 1.05, 1.4, 2.4), DARK, spin(x, 42)); s.box((x, y, z + d / 2), (d * 1.06, d * 0.96, 1.6), DARK, spin(x))
    s.ball((20, -3, 5), (6, 5, 6), CLOTH, look=grain(0.1)); s.tube([(20, -3, 9), (20, -3, 13)], 1.6, 2.6, CLOTH)


@thing(48, 38, (32, 12))
def log_pile(s):
    for row, n in enumerate((4, 3, 2)):
        for i in range(n):
            y, z = 0, 4 + row * 6
            x = (i - (n - 1) / 2) * 8.2
            s.tube([(x, -18, z), (x, -2, z)], 4.1, 4.1, BARK, grain(0.14)); s.drum((x, 0.6, z), 3.5, 3.5, 1.4, PALE, grain(0.1), turn=spin(roll=90)); s.drum((x, 1.0, z), 1.6, 1.6, 1.4, BARK, turn=spin(roll=90))


@thing(32, 30, (14, 8))
def chopping_block(s):
    s.drum((0, -6, 0), 7.4, 6.6, 8, BARK, planks(3, 2, 0, 0.2)); s.drum((0, -6, 7.4), 6, 6, 1.2, PALE, grain(0.1))
    s.tube([(1, -5, 11), (10, -4, 20)], 1.1, 1.0, WOOD); s.box((0, -5, 10.6), (3, 6, 7), IRON, spin(0, 42)); s.box((-9, 1, 1.6), (6, 4, 3), PALE, spin(20)); s.box((9, 2, 1.6), (7, 3, 3), PALE, spin(-14))


@thing(56, 32, (38, 10))
def rowing_boat(s):
    """Upside down on two logs."""
    for x in (-12, 12):
        s.tube([(x, -14, 2.6), (x, 1, 2.6)], 2.6, 2.6, BARK)
    s.ball((0, -7, 5), (24, 9.4, 11), WEED, look=planks(3, 0, 2, 0.06), cut=lambda p: p[2] - 5); s.tube([(-21, -7, 10), (-8, -7, 16), (8, -7, 16), (21, -7, 10)], 1.4, 1.4, CREAM)
    s.tube([(-22, 3, 1), (20, 5, 1.4)], 1.0, 1.0, PALE); s.box((23, 5, 1.4), (8, 3.4, 1.4), PALE)


@thing(48, 40, (34, 6))
def fish_rack(s):
    for x in (-17, 17):
        s.tube([(x - 3, 0, 0), (x, -4, 27)], 1.3, 1.1, WOOD); s.tube([(x + 3, -8, 0), (x, -4, 27)], 1.3, 1.1, WOOD)
    s.tube([(-20, -4, 26), (20, -4, 26)], 1.2, 1.2, WOOD)
    for i, x in enumerate((-13, -7, -1, 5, 11)):
        c = (BLUE, DUSK, RUST)[i % 3]
        s.ball((x, -3, 17.6), (2.2, 1.6, 5.4), c); s.tube([(x, -3, 12.6), (x, -3, 10)], 0.6, 2.2, c); s.tube([(x, -3, 25), (x, -3, 23)], 0.5, 0.5, STRAW)


@thing(24, 48, (6, 5))
def lantern_post(s):
    s.tube([(0, -3, 0), (0, -3, 34)], 1.6, 1.4, WOOD, grain(0.1)); s.tube([(0, -3, 33), (7, -3, 33)], 1.2, 1.0, WOOD); s.tube([(0, -3, 26), (5, -3, 33)], 0.8, 0.8, WOOD)
    s.box((7, -3, 27), (6, 6, 7), GOLD, glow=0.85); s.box((7, -3, 31.6), (7.4, 7.4, 2), IRON); s.box((7, -3, 23), (7, 7, 1.4), IRON)


@thing(40, 40, (18, 10), 4)
def cauldron(s, frame=0):
    for x in (-9, -3, 3, 9):
        s.tube([(x, -14, 1.4), (-x * 0.4, 1, 1.8)], 1.7, 1.5, BARK)
    flame(s, (0, -5, 1), 9, frame, 1.3)
    s.ball((0, -7, 14), (11, 9.4, 9), IRON, cut=lambda p: _box(p, (0, -7, 26), (40, 40, 12)))
    s.ring((0, -7, 20), 9.4, 1.5, IRON); s.drum((0, -7, 18), 8.6, 8.6, 1.6, WEED, glow=0.5)
    r = random.Random(frame + 9)
    for _ in range(3):
        s.ball((r.uniform(-5, 5), -7 + r.uniform(-4, 4), 20.4), r.uniform(1.2, 2.4), GLOW, glow=0.6)


@thing(40, 36, (18, 10), 4)
def campfire(s, frame=0):
    for i in range(9):
        a = i / 9 * math.tau
        s.ball((math.cos(a) * 11, -8 + math.sin(a) * 9, 1), (3.2, 2.8, 2.6), ROCK, look=grain(0.1))
    for a in (20, 100, 160):
        c, d = math.cos(math.radians(a)) * 7, math.sin(math.radians(a)) * 6
        s.tube([(c, -8 + d, 1.4), (-c, -8 - d, 4)], 1.7, 1.5, BARK)
    flame(s, (0, -8, 2), 18, frame + 20, 1.3)


@thing(44, 34, (0, 0))
def bone_pile(s):
    for x, y, a in ((-8, -6, 20), (4, -10, -30), (6, -1, 10), (-6, 0, -15)):
        t = spin(a) @ (7, 0, 0)
        s.tube([(x - t[0], y - t[1], 1.6), (x + t[0], y + t[1], 1.6)], 1.3, 1.3, BONE)
        for k in (-1, 1):
            s.ball((x + k * t[0], y + k * t[1], 1.8), 2.1, BONE)
    s.ball((0, -7, 5), (5, 4.6, 5), BONE); s.box((0.6, -3.4, 2.4), (5, 3, 3), BONE); s.dot((-1.6, -2.4, 6), {(0, 0): SOOT[0], (3, 0): SOOT[0], (0, 1): SOOT[0], (3, 1): SOOT[0]})


@thing(40, 34, (28, 10))
def stone_blocks(s):
    s.box((-6, -8, 6), (17, 13, 12), MARBLE, spin(8), grain(0.06)); s.box((9, -5, 5), (13, 11, 10), ROCK, spin(-14), grain(0.08)); s.box((-3, -8, 16), (13, 10, 8), ROCK, spin(-10), grain(0.08))


@thing(24, 58, (6, 5))
def war_banner(s):
    s.tube([(0, -3, 0), (0, -3, 48)], 1.4, 1.2, WOOD); s.ball((0, -3, 49), 2, IRON); s.tube([(-7, -2, 44), (7, -2, 44)], 1.0, 1.0, WOOD)
    for i in range(6):
        s.box((0, -1, 42 - i * 4), (13 - max(0, i - 3) * 4, 1.2, 4.6), RED, None, grain(0.06), soft=0.3)
    s.ball((0, 0, 35), (3, 1, 3), BONE); s.dot((-1, 1, 35.6), {(0, 0): SOOT[0], (2, 0): SOOT[0]})


@thing(28, 28, (0, 0))
def ring_mushroom(s):
    s.drum((0, -5, 0), 3.4, 2.6, 8, CREAM); s.drum((0, -5, 7), 8, 8.6, 2, CREAM); s.ball((0, -5, 9), (9.4, 8.6, 6.4), RED, cut=lambda p: p[2] - 8.4)
    for x, y, z in ((-4, 0, 12), (4, -2, 13), (0.6, 1.6, 11), (0, -6, 15)):
        s.ball((x, y, z), 1.5, CREAM)
    s.drum((7, 1, 0), 1.4, 1.2, 3.6, CREAM); s.ball((7, 1, 4), (3.4, 3.2, 2.4), RED)


@thing(48, 44, (20, 10))
def fairy_stone(s):
    s.drum((0, -9, 0), 11, 9, 7, STONE, bricks(6, 4), flat=0.8); s.drum((0, -9, 6.6), 11.6, 11.6, 2, MARBLE, flat=0.8)
    s.ball((0, -9, 17), (5.4, 5, 7.4), LILAC, glow=0.55); s.ball((0, -9, 17), (3, 6, 4.4), GLOW, glow=0.9)
    for x, y in ((-12, -2), (12, -4), (-9, 2), (9, 2)):
        s.tube([(x, y, 0), (x, y, 4)], 0.5, 0.5, LEAF); s.ball((x, y, 5), 1.6, ROSE if x < 0 else LILAC)


@thing(48, 40, (30, 8))
def crate_table(s):
    """A plank on two barrels, with a map and a mug."""
    for x in (-13, 13):
        s.drum((x, -7, 0), 5, 5, 12, WOOD, planks(2.6, 2, 0)); s.drum((x, -7, 8), 5.6, 5.6, 1.4, IRON)
    s.box((0, -7, 13), (42, 15, 2.4), PALE, None, planks(4, 0, 1)); s.box((-4, -7, 14.6), (17, 9, 0.9), CREAM, spin(8)); s.dot((-8, -7, 15), {(0, 0): RED[2], (2, 1): RUST[2], (4, 0): RUST[2], (6, -1): RED[2]})
    s.drum((13, -7, 14), 2.6, 2.6, 5, WOOD); s.drum((13, -7, 18.6), 2, 2, 0.8, CREAM); s.tube([(-17, -5, 15), (-9, -3, 15)], 0.8, 0.6, IRON)


# --- The homes of bosses (3.3, D-160) --------------------------------------------------------------
SLIME = ramp("26154a 45278c 5f3ab4 7e54d2 a07cea cbb2fa")
MUD = ramp("20161a 3c2a26 5a4234 785c46 98785c ba9a78")
TIDE = ramp("10283c 1a4a68 2a6e8c 4496aa 78bec4 b8e6dc")


def puddle(s, x, y, wide, deep, colours, tone=0.0):
    s.ball((x, y, 0), (wide, deep, 1.8), colours, look=lambda q: tone + grain(0.05, 3)(q))


@thing(88, 92, (44, 18), 1, 9)
def slime_throne(s):
    """A chair of stone that slime runs down, with a crown on its back."""
    puddle(s, 0, -8, 40, 15, SLIME)
    s.box((0, -12, 4), (44, 24, 8), STONE, None, bricks(9, 5)); s.box((0, -13, 11), (32, 19, 7), STONE, None, bricks(9, 5))
    s.box((0, -20, 34), (30, 7, 42), STONE, None, bricks(9, 6)); s.box((0, -16.2, 34), (21, 2, 34), PURPLE, None, grain(0.08))
    s.box((0, -11, 16), (21, 13, 4), PURPLE, None, grain(0.08), soft=1.6)
    for x in (-13, 13):
        s.box((x, -12, 20), (6, 17, 4), STONE, None, grain(0.06)); s.box((x, -5, 15), (6, 4, 11), STONE, None, grain(0.06)); s.ball((x, -4, 22.6), 3.2, GOLD)
        s.drum((x * 1.12, -20, 52), 2.6, 0.6, 9, STONE)
    for k in range(5):                                          # the crown
        x = (k - 2) * 5
        s.box((x, -20, 57.4), (5.4, 5, 5), GOLD); s.tube([(x, -20, 59), (x, -20, 66 - abs(k - 2) * 1.4)], 2.0, 0.5, GOLD); s.ball((x, -17.4, 57.6), 1.3, RED if k % 2 else BLUE)
    for x, y, z, l in ((-11, -15, 50, 15), (-5, -15, 52, 8), (9, -15, 51, 20), (14, -3, 21, 12), (-15, -3, 20, 9), (4, -4, 15, 9)):   # slime that runs down
        s.tube([(x, y, z), (x, y + 0.6, z - l)], 2.0, 2.6, SLIME); s.ball((x, y + 0.6, z - l), 3.0, SLIME)
    for x, y, r in ((-25, -2, 4.6), (27, -6, 5.6), (-19, 2, 2.8), (19, 3, 2.4)):
        s.ball((x, y, r * 0.6), (r, r, r * 0.9), SLIME)


@thing(60, 36, (0, 0))
def slime_pool(s):
    puddle(s, 0, -8, 25, 11, SLIME); puddle(s, 13, -2, 11, 6, SLIME)
    for x, y, r in ((-9, -9, 4.0), (4, -11, 5.2), (11, -5, 2.8), (-2, -4, 2.2)):
        s.ball((x, y, 1), (r, r, r * 0.8), SLIME)
    s.tube([(-14, -5, 2), (-6, -3, 2.4)], 1.1, 1.1, BONE); s.ball((-15, -5, 2), 1.7, BONE); s.ball((-5, -3, 2.4), 1.7, BONE)


@thing(112, 90, (76, 22), 1, 11)
def boar_den(s):
    """Under a fallen trunk, with a mud bath before it and tusks on both sides."""
    hole = lambda p: _ball(p, (0, 2, 4), (17, 17, 17))
    for x, y, z, r in ((-27, -18, 6, 17), (27, -18, 6, 17), (-12, -24, 20, 17), (13, -24, 20, 17), (0, -28, 14, 22)):
        s.ball((x, y, z), (r, r * 0.9, r * 0.9), EARTH, look=grain(0.14, 3), cut=hole)
    for x, y, z, r in ((-28, -20, 17, 12), (27, -21, 17, 12), (-10, -27, 32, 12), (12, -27, 32, 12), (0, -29, 34, 11)):
        s.ball((x, y, z), (r, r * 0.9, r * 0.55), MOSS, look=grain(0.16, 2.5))
    s.ball((0, -10, 5), (16, 12, 15), SOOT, look=lambda q: -0.9 + 0 * q[0])
    s.tube([(-44, -6, 24), (-10, -7, 31), (40, -12, 36)], 6.4, 5.0, BARK, rings(5, 0, 0.14)); s.ball((-44, -6, 24), (1.6, 5.8, 5.8), STRAW, look=rings(2, 1, 0.2))
    s.tube([(18, -9, 35), (24, -4, 46), (30, -4, 52)], 2.2, 1.0, BARK); s.tube([(-22, -6, 29), (-28, -2, 40)], 2.0, 0.9, BARK)
    for x in (-1, 1):                                            # tusks
        s.tube([(x * 21, 0, 0), (x * 26, 2, 12), (x * 22, 3, 23), (x * 14, 3, 29)], 3.6, 0.8, BONE, rings(5, 2, 0.08))
    puddle(s, 3, 3, 21, 7, MUD, -0.1)
    for x, y in ((-7, 2), (2, 5), (12, 2)):
        s.ball((x, y, 1), (3, 1.8, 1.2), MUD)
    tufts(s, ((-38, 2, 9), (-33, 4, 7), (38, 0, 9), (33, 3, 6)))


@thing(80, 64, (44, 18))
def crab_altar(s):
    """A slab on two shells, with a pearl in the middle and weed hanging from it."""
    for x in (-15, 15):
        for k in range(4):
            s.drum((x, -11, k * 4), 8.4 - k * 0.7, 7.6 - k * 0.7, 4.4, CREAM if k % 2 else ROSE, rings(3, 0, 0.1))
    s.box((0, -11, 19), (48, 20, 6), DUSK, None, grain(0.1, 2.4), soft=2)
    s.box((0, -11, 23), (38, 14, 2.4), SAND, None, grain(0.1))
    s.ball((0, -11, 26), (10, 8, 4.6), CREAM, look=rings(3, 0, 0.16)); s.ball((0, -11, 30.5), 4.4, LILAC, glow=0.25)
    for k in range(5):
        a = (k - 2) * 0.5
        s.tube([(math.sin(a) * 6, -15, 26), (math.sin(a) * 15, -18, 37 - abs(k - 2) * 2)], 2.6, 3.6, CREAM if k % 2 else ROSE)
    for x, l in ((-21, 12), (-12, 7), (-2, 10), (9, 8), (20, 13)):
        s.tube([(x, -0.6, 19), (x + 1, 0.4, 19 - l)], 1.5, 0.7, WEED)
    for x, y, c in ((-20, -6, RED), (21, -8, RED)):
        s.tube([(x, y, 22), (x + 1, y, 31)], 1.5, 1.0, c); s.tube([(x, y, 25), (x - 4, y, 30)], 1.3, 0.9, c); s.tube([(x + 1, y, 27), (x + 5, y, 33)], 1.2, 0.8, c)
    for x, y, r in ((-29, 0, 2.6), (27, 2, 2.2), (-24, 3, 1.8)):
        s.ball((x, y, 1), (r, r * 0.8, r * 0.8), ROSE, look=rings(1.4, 0, 0.2))


@thing(44, 50, (22, 9))
def giant_shell(s):
    for k in range(7):                                           # a tower shell, leaning
        u = k / 6
        s.ball((-2 + u * 7, -8, 7 + u * 27), (12.4 * (1 - u) + 1.6, 9.4 * (1 - u) + 1.4, 6.2 - u * 2.6), ROSE if k % 2 else CREAM, look=grain(0.05))
    s.ball((-7, 0, 6), (5.6, 2.4, 5.4), SOOT, look=lambda q: -0.7 + 0 * q[0]); s.tube([(-13, 0, 4), (-9, 1, 12), (-2, 1, 12)], 1.5, 1.5, CREAM)
    s.ball((12, 0, 1.4), (3, 2.4, 2), SAND, look=grain(0.1))


@thing(88, 88, (46, 18), 1, 9)
def toad_idol(s):
    """A toad of stone on a step, mossy, with wet eyes and a bowl between its feet."""
    s.box((0, -13, 3), (52, 26, 6), ROCK, None, bricks(10, 6)); s.box((0, -14, 8), (42, 20, 5), ROCK, None, bricks(10, 5))
    s.ball((0, -18, 26), (19, 13, 17), WEED, look=grain(0.12, 2.5)); s.ball((0, -11, 22), (13, 9, 12), STONE, look=rings(5, 2, 0.14))
    for x in (-1, 1):
        s.ball((x * 18, -15, 16), (8, 9, 8), WEED, look=grain(0.12)); s.ball((x * 19, -6, 11.6), (6, 5, 2.8), WEED, look=grain(0.1))
        s.tube([(x * 11, -9, 24), (x * 12, -4, 12)], 3.6, 3.0, WEED, grain(0.1)); s.ball((x * 12, -2, 11.6), (4.4, 3.4, 2.4), WEED)
        s.ball((x * 11, -13, 47), (6.4, 6, 6.4), WEED, look=grain(0.1)); s.ball((x * 11.4, -8.4, 47.4), (4.2, 3, 4.2), GLOW, glow=0.5); s.box((x * 11.4, -5.2, 47.4), (1.6, 1.2, 5), SOOT)
    s.ball((0, -13, 40), (20, 12, 9), WEED, look=grain(0.12, 2.5)); s.box((0, -2.4, 37), (27, 3, 1.6), SOOT, soft=0.3)
    s.ball((0, -14, 48), (8, 7, 4), MOSS, look=grain(0.2)); s.ball((-15, -12, 31), (6, 6, 3.4), MOSS, look=grain(0.2))
    s.drum((0, 1, 0), 7, 9, 7, STONE, rings(4, 2, 0.1)); s.ball((0, 1, 7), (7.6, 7.6, 1.2), WATER)
    for x, y, h in ((-32, 1, 20), (-29, 3, 14), (32, 0, 18), (28, 3, 12)):
        s.tube([(x, y, 0), (x + 1, y, h)], 0.9, 0.7, LEAF); s.tube([(x + 1, y, h - 1), (x + 1, y, h + 5)], 1.7, 1.5, BARK)


@thing(64, 40, (0, 0))
def lily_pool(s):
    puddle(s, 0, -9, 28, 13, WATER, -0.25)
    for x, y, r, flower in ((-11, -12, 7.6, True), (6, -6, 9, False), (15, -14, 5.6, False), (-8, -2, 5, False), (20, -5, 4, True)):
        s.drum((x, y, 1.4), r, r, 1.4, LEAF, grain(0.08), flat=0.8); s.box((x + r * 0.5, y + r * 0.55, 2.8), (r * 0.9, 1.5, 1.2), WATER, spin(38))
        if flower:
            for k in range(6):
                a = k / 6 * math.tau
                s.ball((x + math.cos(a) * 2, y + math.sin(a) * 1.8, 4), (1.5, 1.5, 2), ROSE)
            s.ball((x, y, 5), 1.3, GOLD)


@thing(124, 96, (84, 24), 1, 10)
def ice_den(s):
    """A cave of ice and snow. Something big goes in and out."""
    hole = lambda p: _ball(p, (0, 2, 6), (19, 19, 19))
    for x, y, z, r in ((-30, -20, 8, 19), (31, -20, 8, 19), (-14, -26, 24, 19), (15, -26, 25, 19), (0, -30, 20, 24)):
        s.ball((x, y, z), (r, r * 0.9, r), ICE, look=grain(0.12, 4), cut=hole)
    for x, y, z, r in ((-32, -23, 20, 14), (33, -23, 20, 14), (-14, -29, 39, 14), (14, -29, 40, 14), (0, -31, 43, 12), (-43, -14, 5, 9), (44, -14, 5, 9)):
        s.ball((x, y, z), (r, r * 0.9, r * 0.6), SNOW, look=grain(0.05))
    s.ball((0, -10, 6), (18, 12, 17), BLUE, look=lambda q: -0.9 + 0 * q[0])
    for x, l in ((-14, 9), (-9, 14), (-3, 10), (3, 8), (8, 13), (13, 9)):       # icicles over the way in
        z = 6 + math.sqrt(max(0, 19 * 19 - x * x)) + 1
        s.tube([(x, -3, z), (x, -2, z - l)], 2.3, 0.3, FROST)
    for x, h in ((-22, 30), (22, 27)):                            # claw marks in the ice
        for k in range(3):
            s.tube([(x + k * 3 - 3, -4, h), (x + k * 3 - 5, -2, h - 11)], 0.9, 0.5, BLUE)


@thing(44, 48, (24, 9))
def ice_spikes(s):
    for x, y, a, h, r in ((0, -10, 2, 36, 7), (-9, -7, -5, 24, 5.4), (9, -7, 5, 27, 5.6), (-3, -2, -3, 14, 4), (6, -1, 4, 11, 3.4)):
        s.tube([(x, y, 0), (x + a, y, h)], r, 0.4, ICE, rings(6, 2, 0.1))
    s.ball((0, -6, 0), (17, 9, 3.4), SNOW, look=grain(0.05))


@thing(112, 64, (46, 24), 1, 10)
def worm_pit(s):
    """A funnel in the sand with a ring of teeth."""
    s.ball((0, -18, 0), (50, 27, 5.6), SAND, look=grain(0.08, 3))
    for k, (wide, tone) in enumerate(((39, -0.10), (32, -0.24), (25, -0.40), (18, -0.62))):
        s.ball((0, -17 + k, 1.6 + k * 1.1), (wide, wide * 0.56, 4.4), SAND, look=lambda q, tone=tone: tone + grain(0.06, 2)(q))
    s.ball((0, -13, 5.6), (12, 7, 3.2), SOOT, look=lambda q: -0.9 + 0 * q[0])
    for k in range(14):
        a = k / 14 * math.tau
        x, y = math.cos(a) * 20, -14 + math.sin(a) * 12
        s.tube([(x, y, 4), (x * 0.92, y * 0.95 - 0.5, 11), (x * 0.66, -14 + math.sin(a) * 7.6, 15)], 2.6, 0.4, BONE)
    for x, y, r in ((-41, -8, 5), (40, -12, 6), (34, -1, 3.4), (-32, -1, 3)):
        s.ball((x, y, 1), (r, r * 0.8, r * 0.7), SAND, look=grain(0.14))


@thing(44, 44, (24, 9))
def worm_teeth(s):
    """Teeth that somebody set up as a warning."""
    for x, y, h, lean in ((-11, -6, 24, 3), (0, -9, 34, -2), (11, -6, 21, -4)):
        s.tube([(x, y, 0), (x + lean, y, h * 0.6), (x + lean * 2.6, y, h)], 4.4, 0.5, BONE, rings(5, 2, 0.1)); s.ball((x, y, 1), (6, 5, 2.6), SAND, look=grain(0.1))
    s.tube([(-9, -3, 9), (1, -4, 12), (9, -3, 8)], 1.0, 1.0, RED)


@thing(128, 124, (78, 24), 1, 7)
def giant_seat(s):
    """A seat of whole rocks, with signs that glow."""
    for x in (-1, 1):
        s.box((x * 27, -19, 20), (17, 30, 40), ROCK, spin(x * 4), grain(0.12, 5), soft=3); s.ball((x * 27, -17, 41), (9, 14, 4), MOSS, look=grain(0.18))
        s.box((x * 46, -12, 8), (16, 16, 17), DUSK, spin(x * 17), grain(0.1, 4), soft=3)
    s.box((0, -17, 13), (40, 26, 26), DUSK, None, grain(0.1, 5), soft=2.4)
    s.box((0, -31, 46), (46, 13, 78), ROCK, None, grain(0.12, 6), soft=4)
    for x, z, h in ((-17, 84, 17), (-5, 86, 23), (8, 86, 20), (18, 83, 13)):
        s.box((x, -31, z), (11, 11, h), ROCK, spin(x), grain(0.1, 4), soft=2.4)
    s.ball((-10, -29, 97), (7, 6, 3), MOSS, look=grain(0.2)); s.ball((14, -27, 88), (9, 6, 3.4), MOSS, look=grain(0.2)); s.ball((-20, -24, 70), (4, 3, 8), MOSS, look=grain(0.2))
    for line in (((-7, 62), (0, 70), (7, 62), (0, 54), (-7, 62)), ((0, 70), (0, 78)), ((0, 54), (0, 44)), ((-12, 50), (-7, 46)), ((12, 50), (7, 46))):
        s.tube([(x, -24, z) for x, z in line], 1.3, 1.3, FIRE, glow=0.55)
    for x in (-27, 27):
        s.tube([(x - 4, -3.4, 24), (x, -3.2, 30), (x + 4, -3.4, 24)], 1.1, 1.1, FIRE, glow=0.5)
    rubble(s, 8, 9, (-54, 54, -1, 3), (1.6, 3.6), ROCK)


def picture(job):
    name, frame = job
    draw, wide, high, _solid, frames, foot = THINGS[name]
    s = Sculpture(wide, high, (wide / 2, high - foot))
    if frames > 1:
        draw(s, frame)
    else:
        draw(s)
    return s.print()


def main():
    from concurrent.futures import ProcessPoolExecutor
    wanted = sys.argv[1:] or list(THINGS)
    old, info = None, {}
    if sys.argv[1:] and os.path.exists(SHEET):
        old, info = Image.open(SHEET).convert("RGBA"), json.load(open(INFO))
    jobs = [(name, frame) for name in wanted for frame in range(THINGS[name][4])]
    with ProcessPoolExecutor(6) as pool:
        made = dict(zip(jobs, pool.map(picture, jobs)))
    order = sorted(THINGS, key=lambda name: (-THINGS[name][2], name))   # tall ones first
    x = y = row = 0
    out, places = {}, []
    for name in order:
        _draw, wide, high, solid, frames, foot = THINGS[name]
        if x + wide * frames > WIDE:
            x, y, row = 0, y + row, 0
        out[name] = {"at": [x, y, wide, high, wide // 2, high - foot], "solid": list(solid), "frames": frames}
        for frame in range(frames):
            img = made.get((name, frame))
            if img is None:
                a = info[name]["at"]
                img = old.crop((a[0] + frame * wide, a[1], a[0] + (frame + 1) * wide, a[1] + high))
            places.append((img, (x + frame * wide, y)))
        x, row = x + wide * frames, max(row, high)
    sheet = Image.new("RGBA", (WIDE, y + row))
    for img, at in places:
        sheet.paste(img, at)
    sheet.save(SHEET)
    with open(INFO, "w", newline="\n") as f:
        f.write("{\n" + ",\n".join('\t"%s": %s' % (name, json.dumps(out[name])) for name in out) + "\n}\n")
    print(len(out), "things for places,", sheet.size)


if __name__ == "__main__":
    main()
