"""Draws docks and the old lighthouses out at sea (3.1, D-149). All original.

    python tools/draw_docks.py        Run it after draw_boats.py and before build_icons.py.

assets/art/docks.png: 16 x 40 px cells, the deck in the middle 16 px. Columns: which sides go on (1 north,
2 east, 4 south, 8 west). Rows: four looks, by odd and even tiles. Where nothing goes on to the south
you see the front beam and the posts in the water, and posts to moor at on the outer corners.
assets/art/sea_lighthouse.png: 112 x 168 px cells, the lamp out and burning across, two steps of foam down.
"""
import math
import os
import random
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image

from draw_boats import ART, DEEP, ICONS, STONE, WEED
from draw_greenhouse import icon_of
from draw_places import CREAM, DARK, FIRE, IRON, RED, ROCK, SOOT, WOOD
from sculpt_big import Sculpture, grain, planks, ramp, rings, spin

WIDE, HIGH, TOP = 16, 40, 8
N, E, S, W = 1, 2, 4, 8
INK, NIGHT, BROWN, OAK, PALE, SHINE = [tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) for c in
                                       ("2a1c22", "4c3430", "765240", "9c7454", "bc9670", "dabb92")]
ROPE, ROPE_DARK = (222, 198, 146), (150, 116, 78)


def mix(a, b, t):
    return tuple(round(x + (y - x) * t) for x, y in zip(a, b))


def dock(mask, look):
    img = Image.new("RGBA", (WIDE, HIGH))
    rng = random.Random(7 + look * 31 + bool(mask & (N | S)) * 5)
    put = lambda x, y, c, a=255: img.putpixel((x, y), (*c, a)) if 0 <= x < WIDE and 0 <= y < HIGH else None
    across = bool(mask & (E | W)) and not mask & (N | S)   # you walk east or west: the boards lie north to south
    if not mask & S:
        for y in range(TOP + 16, TOP + 27):   # the shade under it, on the water
            for x in range(WIDE):
                put(x, y, (18, 42, 86), max(0, 150 - (y - TOP - 16) * 15))
        for x0 in ([2] if mask & E else [1, 12]) if not mask & W or look % 2 == 0 else ([] if mask & E else [12]):
            deep = 10
            for y in range(TOP + 16, TOP + 16 + deep):
                under = y - TOP - 22   # below the water line it turns blue
                for x, c in enumerate((PALE, OAK, NIGHT)):
                    c = mix(c, INK, 0.25) if under < 0 else mix(c, (44, 96, 160), min(0.85, 0.35 + under * 0.15))
                    put(x0 + x, y, c, 255 if under < 0 else 230 - under * 45)
            for x in range(-1, 4):
                if (x + look) % 4 != 1:
                    put(x0 + x, TOP + 22, (226, 244, 252), 210)
    for i in range(16):
        board = i // 4
        rng_board = random.Random(look * 17 + board * 7 + across * 3)
        tone = mix(OAK, PALE, rng_board.choice((0.15, 0.35, 0.55, 0.75)))
        if rng_board.random() < 0.2:
            tone = mix(tone, BROWN, 0.4)
        inner = i % 4
        for k in range(16):
            c = mix(tone, SHINE, 0.55) if inner == 0 else tone if inner == 1 else mix(tone, BROWN, 0.35) if inner == 2 else NIGHT
            if inner in (1, 2) and rng.random() < 0.10:
                c = mix(c, BROWN, 0.35)
            if inner == 1 and k in (3, 12):
                c = NIGHT
            put(*((i, TOP + k) if across else (k, TOP + i)), c)
    for k in range(16):   # a frame where the deck ends
        if not mask & N:
            put(k, TOP, INK); put(k, TOP + 1, mix(PALE, SHINE, 0.4))
        if not mask & W:
            put(0, TOP + k, INK); put(1, TOP + k, PALE)
        if not mask & E:
            put(15, TOP + k, INK); put(14, TOP + k, BROWN)
        if not mask & S:
            for y, c in ((14, SHINE), (15, PALE), (16, OAK), (17, BROWN), (18, NIGHT), (19, INK)):
                put(k, TOP + y, c if (k or mask & W) and (k < 15 or mask & E) else INK)
    for side, x0 in ((W, 0), (E, 11)):   # posts to moor at
        for end, y0 in ((N, TOP - 5), (S, TOP + 8)):
            if mask & side or mask & end:
                continue
            for y in range(10):
                for x in range(5):
                    if y in (0, 9) and x in (0, 4):
                        continue
                    edge = x in (0, 4) or y in (0, 9)
                    c = INK if edge else SHINE if y < 3 and x < 3 else PALE if y < 3 else (PALE, OAK, BROWN)[x - 1]
                    if not edge and y in (5, 6):
                        c = ROPE if y == 5 else ROPE_DARK
                    put(x0 + x, y0 + y, c)
    return img


ISLE = [(-20, -4, 15, 11, 9, 14), (17, -6, 17, 12, 8, -18), (0, 2, 24, 11, 9, 4), (-33, 3, 8, 6, 5, 40), (34, 3, 8, 6, 5, -35), (-10, 9, 9, 5, 4, 10)]
FOOT = (56, 142)


def tower(lit):
    """An old lighthouse on a rock in the sea: weathered, patched, its lamp out or burning."""
    s = Sculpture(112, 168, FOOT)
    for x, y, a, b, tall, turn in ISLE:
        s.box((x, y, tall * 0.25), (a * 1.8, b * 1.8, tall * 1.3), STONE, spin(turn, 5, -4), grain(0.13, 2.6), soft=2.6)
        s.box((x + 1, y - 1, tall * 0.7), (a * 1.3, b * 1.3, tall * 0.9), STONE, spin(turn + 24, -5, 5), grain(0.13, 2.6), soft=2.4)
        s.box((x, y, 0.6), (a * 1.86, b * 1.86, 3.0), WEED, spin(turn), grain(0.16, 1.6), soft=1.4)
    s.drum((0, -5, 7), 17, 15.5, 6, ROCK, grain(0.12), soft=1.5)
    worn = lambda q: 0.10 * math.sin(q[2] * 1.9 + q[0] * 0.4) * 0.5
    z = 13
    for i in range(5):   # bands of white and faded red
        r0, r1 = 13.4 - i * 1.15, 13.4 - (i + 1) * 1.15
        s.drum((0, -5, z), r0, r1, 13.6, CREAM if i % 2 == 0 else RED, grain(0.15, 2.2), soft=0.4)
        z += 13.4
    s.drum((0, -5, z), 11.6, 12.2, 3, WOOD, rings(3, 0, 0.3), soft=0.6)
    for k in range(10):   # the rail round the top
        a = k / 10 * 2 * math.pi
        s.tube([(math.cos(a) * 11.4, -5 + math.sin(a) * 11.4, z + 2), (math.cos(a) * 11.4, -5 + math.sin(a) * 11.4, z + 8)], 0.7, 0.7, DARK)
    s.ring((0, -5, z + 8), 11.4, 0.8, DARK)
    if lit:
        s.drum((0, -5, z + 3), 6.4, 6.4, 12, FIRE, None, soft=0.6, glow=0.55)
    else:
        s.drum((0, -5, z + 3), 6.4, 6.4, 12, ramp("1c2634 2c3c50 425a70 5c7a8c 88a4ae c0d4d4"), None, soft=0.6)
    for k in range(6):
        a = (k + 0.5) / 6 * 2 * math.pi
        s.tube([(math.cos(a) * 6.9, -5 + math.sin(a) * 6.9, z + 3), (math.cos(a) * 6.9, -5 + math.sin(a) * 6.9, z + 15)], 0.8, 0.8, DARK)
    s.drum((0, -5, z + 15), 9.2, 2.0, 9, RED, grain(0.12), soft=0.6)
    s.ball((0, -5, z + 25), 2.0, IRON)
    s.box((0, 8.4, 20), (8, 2.4, 15), WOOD, None, planks(2.6, 2, 0), soft=0.8)          # the door, its step, a ladder down
    s.box((0, 9.6, 12), (12, 5, 2.4), ROCK, None, grain(0.1), soft=0.8)
    for y0, zz in ((7.6, 42), (6.0, 62)):
        s.box((0, y0 - 1, zz), (4.6, 2.4, 7), SOOT, None, None, soft=0.6)
    for x in (-3.2, 3.2):
        s.tube([(x, 10, 12), (x, 17, 0)], 0.8, 0.8, WOOD)
    for i in range(4):
        s.tube([(-3.2, 11.4 + i * 1.6, 10 - i * 2.7), (3.2, 11.4 + i * 1.6, 10 - i * 2.7)], 0.7, 0.7, WOOD)
    for x, y, r in ((-12, 5, 3.4), (13, 2, 3), (22, 4, 2.6)):
        s.ball((x, y, 8), (r, r * 0.8, r * 0.6), WEED, None, grain(0.16, 1.4))
    s.drum((-19, 4, 8), 3.6, 3.6, 8, WOOD, rings(3, 2, 0.35), soft=0.6)
    return s.print()


def surf(step):
    out = Image.new("RGBA", (112, 168))
    for grow, colour in ((2.0, (24, 58, 108, 130)), (4.0 + step * 1.6, (226, 244, 252, 235 - step * 90))):
        solid = np.zeros((168, 112), bool)
        ys, xs = np.mgrid[0:168, 0:112]
        for x, y, a, b, _tall, turn in ISLE:
            t = math.radians(turn)
            u, v = xs - FOOT[0] - x, (ys - FOOT[1] - y * DEEP) / DEEP
            p, q = u * math.cos(t) + v * math.sin(t), -u * math.sin(t) + v * math.cos(t)
            solid |= (np.abs(p / (a * 0.93 + grow)) ** 3 + np.abs(q / (b * 0.93 + grow)) ** 3) < 1
        inside = solid & np.roll(solid, 1, 0) & np.roll(solid, -1, 0) & np.roll(solid, 1, 1) & np.roll(solid, -1, 1)
        for y, x in zip(*np.nonzero(solid & ~inside if grow > 3 else solid)):
            if grow < 3 or (x * 2 + y * 3 + step * 5) % 17 > 4:
                out.putpixel((int(x), int(y)), colour)
    return out


def main():
    sheet = Image.new("RGBA", (16 * WIDE, 4 * HIGH))
    for look in range(4):
        for mask in range(16):
            sheet.paste(dock(mask, look), (mask * WIDE, look * HIGH))
    sheet.save(os.path.join(ART, "docks.png"))
    icon = Image.new("RGBA", (32, 32))
    for i, mask in enumerate((E, W)):
        piece = dock(mask, 0)
        icon.alpha_composite(piece.crop((0, 3, 16, 35)), (16 * i, 0))
    small = Image.new("RGBA", (16, 16))   # as large as the pixels allow: one end of a dock
    end = dock(N, 0)
    small.paste(end.crop((0, TOP + 2, 16, TOP + 18)), (0, 0))
    small.save(os.path.join(ICONS, "dock.png"))
    with ProcessPoolExecutor(2) as pool:
        towers = list(pool.map(tower, (False, True)))
    sheet = Image.new("RGBA", (224, 336))
    for step in range(2):
        for i, one in enumerate(towers):
            sheet.paste(Image.alpha_composite(surf(step), one), (112 * i, 168 * step))
    sheet.save(os.path.join(ART, "sea_lighthouse.png"))
    print("docks and the lighthouse at sea")


if __name__ == "__main__":
    main()
