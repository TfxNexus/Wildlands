"""Draws what belongs to the island chains and the kraken (3.1, D-150). All original.

    python tools/draw_isles.py     Run it after draw_deeps.py (ground.png) and before build_icons.py.

ground.png            row 18: the black sand of the fire isles, with edges like sand
isle_things.png       32 px cells, four rocks of cooled lava with glowing cracks
tools/icons/          kraken_bait, kraken_ring"""
import math
import os
import random

import numpy as np
from PIL import Image

from draw_boats import ART, ICONS
from draw_greenhouse import icon_of
from draw_places import FIRE
import generate_art
from generate_art import T, terrain_rows
from sculpt_big import Sculpture, grain, ramp, spin

FIRST = 17            # rows of ground.png above ours
SAND = [(46, 42, 52), (57, 52, 63), (67, 62, 73), (79, 73, 84), (98, 92, 100)]
LAVA = ramp("17131b 2b242e 40363f 574a50 746367 9a8684")
MEAT = ramp("3a1020 7a2638 a83c48 cc5c58 e88a78 f8beA4".lower())
FISH = ramp("18303e 2c5664 46808a 6caaaa 9cd0c6 d2f0e0")
TWINE = ramp("3a2618 6a4a2c 967044 bc9660 dcbc86 f2dcb0")
GOLD = ramp("4a2614 8a4e1a c07a20 e8a82e fcd45a fff2a8")
EYE = ramp("6a2c08 b8700c e8a41c fccc3c ffec80 ffffd8")
SKIN = ramp("2a1030 521e46 7a2e54 a24860 c86c6e eca294")


def black_sand(v):
    img = Image.new("RGBA", (T, T), SAND[2] + (255,))
    rng = random.Random(6100 + v)
    put = lambda x, y, c: img.putpixel((x % T, y % T), c + (255,))
    for _ in range(16):
        put(rng.randrange(T), rng.randrange(T), SAND[1])
    for _ in range(11):
        put(rng.randrange(T), rng.randrange(T), SAND[3])
    for _ in range(2):                      # ripples the wind left
        x, y = rng.randrange(T), rng.randrange(T)
        for k in range(rng.randrange(4, 8)):
            put(x + k, y + (k // 3) % 2, SAND[3]); put(x + k, y + 1 + (k // 3) % 2, SAND[1])
    for _ in range(1 + v % 2):              # a grain that shines
        x, y = rng.randrange(T), rng.randrange(T)
        put(x, y, SAND[4]); put(x, y + 1, SAND[0])
    if v == 3:
        x, y = rng.randrange(T), rng.randrange(T)
        for dx, dy, c in ((0, 0, SAND[4]), (1, 0, SAND[3]), (0, 1, SAND[1]), (1, 1, SAND[0]), (2, 1, SAND[0])):
            put(x + dx, y + dy, c)
    return img


def ground():
    path = os.path.join(ART, "ground.png")
    old = Image.open(path).convert("RGBA").crop((0, 0, 56 * T, FIRST * T))
    generate_art.detailed = lambda level, v, picture: picture        # no shells and ripples of yellow sand
    ours = terrain_rows([[black_sand(v) for v in range(8)]], 0)      # 0: a coast, like sand
    done = Image.new("RGBA", (old.width, old.height + T))
    done.paste(old, (0, 0))
    done.paste(ours, (0, old.height))
    done.save(path)


def lava_rock(look):
    s = Sculpture(32, 32, (16, 24))
    rng = random.Random(40 + look * 7)
    wide = (10.5, 9.0, 10.0, 8.5)[look]
    seams = [(rng.uniform(0, math.pi), rng.uniform(-2, 2)) for _ in range(3)]

    def seam(q):                          # cracks that follow slanting planes, wobbling
        wob = np.sin(q[0] * 0.9 + look) * 0.9 + np.sin(q[2] * 1.1 + look * 2) * 0.8
        near = np.min([np.abs(q[0] * math.cos(a) + q[1] * math.sin(a) + q[2] * 0.45 + o + wob) for a, o in seams], axis=0)
        return near - 0.55                # below 0 inside the crack
    look_of = grain(0.16, 2.0)
    lumps = [((0, 0, 4.5), (wide, 6.6, 8.0)), ((wide * 0.55, 1.5, 2.6), (5.0, 4.6, 5.2)), ((-wide * 0.55, 0.5, 3.0), (5.0, 4.8, 5.8))]
    if look % 2:
        lumps.append(((1.5, -1.0, 9.0), (4.5, 4.0, 5.0)))
    for at, size in lumps:
        turn = spin(yaw=rng.uniform(-35, 35), roll=rng.uniform(-12, 12))
        s.ball(at, size, LAVA, turn, look_of, cut=lambda p: seam(p))
        s.ball(at, [c - 0.7 for c in size], FIRE, turn, glow=0.35)
    return s.print()


def things():
    sheet = Image.new("RGBA", (32 * 4, 32))
    for i in range(4):
        sheet.paste(lava_rock(i), (i * 32, 0))
    sheet.save(os.path.join(ART, "isle_things.png"))


def bait(s):
    s.tube([(-13, 0, 6), (-6, 1, 7), (4, 0, 8), (11, 0, 10)], 5.0, 7.5, FISH, grain(0.08))
    s.ball((13, 0, 11), (7, 6.5, 7), FISH)
    s.ball((-1, -4.5, 6), (9, 3, 4.5), MEAT, glow=0.05)
    s.tube([(-13, 0, 6), (-20, 0, 12)], 2.0, 4.0, FISH)
    s.tube([(-13, 0, 6), (-20, 0, 1)], 2.0, 3.6, FISH)
    for x in (-7, 1, 8):
        s.ring((x, 0, 7.6 + x * 0.08), 7.0 + x * 0.12, 1.1, TWINE, spin(pitch=84))
    s.tube([(1, 0, 15), (3, 0, 22), (9, 0, 26), (13, 0, 23)], 1.1, 1.0, TWINE)
    s.dot((16, 5, 15), {(0, 0): (20, 14, 26), (1, 0): (20, 14, 26), (0, 1): (20, 14, 26), (1, 1): (20, 14, 26), (0, -1): (244, 250, 240)})


def ring(s):
    s.ring((0, 0, 11), 10.0, 2.4, GOLD, spin(roll=90))
    s.ball((0, 0, 24), (8.6, 7.0, 7.4), SKIN)
    s.ball((0, 3.0, 25), (6.0, 5.4, 5.2), EYE, glow=0.35)
    for a in (-1, 1):
        s.tube([(a * 9, 0, 17), (a * 11, 1, 23), (a * 7, 1, 30)], 2.0, 0.9, SKIN)
    ink = (26, 14, 24)
    s.dot((0, 8, 26), {(x, y): ink for x in (0, 1) for y in range(-3, 4)})


if __name__ == "__main__":
    ground()
    things()
    for name, make in (("kraken_bait", bait), ("kraken_ring", ring)):
        s = Sculpture(64, 64, (32, 50))
        make(s)
        icon_of(s.print()).save(os.path.join(ICONS, name + ".png"))
    print("black sand, 4 lava rocks, 2 icons")
