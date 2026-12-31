"""Draws what defends a settlement (3.0): the guard tower and traps. All original, sculpted with
sculpt_big.py. The raiders are in draw_cave_creatures.py.

Usage (from the project folder):   python tools/draw_defence.py      Requires Pillow and numpy.
Run it after draw_settlement.py, and before build_icons.py. It writes:
  assets/art/guard_tower.png    48 x 96 px cells, the tile at the bottom in the middle: ready, no arrows
  assets/art/defence.png        24 px cells, the tile in the middle of the bottom. Rows: spike trap
                                (waiting, half out, out), sticky trap (3 looks)
  tools/icons/                  guard_tower, spike_trap, sticky_trap
"""
import os

import numpy as np
from PIL import Image

from draw_greenhouse import icon_of
from draw_places import BRONZE, DARK, GOLD, IRON, PALE, RED, ROCK, WOOD
from sculpt_big import Sculpture, bricks, grain, noise, planks, ramp

ART, ICONS = os.path.join("assets", "art"), os.path.join("tools", "icons")
SLATE = ramp("1c2238 303a5a 485680 6678a4 90a4c6 c4d2e4")
AMBER = ramp("3a1c14 6e3a1a a4601e d08c2c f0bc54 fff0b0")
STEEL = ramp("262c3e 56607a 7e8aa2 a8b4c6 d0dae4 f6fafc")
T = 24


def shingles(row):
    """One row of a roof: every shingle a little lighter or darker."""
    def look(q):
        at = (q[0] + q[1] * 0.6) / 4.2 + (row % 2) * 0.5
        one = np.floor(at)
        return (noise(one, one * 0 + row) - 0.5) * 0.34 - 0.30 * (at - one < 0.2)
    return look


def tower(armed):
    s = Sculpture(48, 96, (24, 90))
    s.box((0, -7, 5), (19, 14, 10), ROCK, None, bricks(6.0, 3.6, 0.10), soft=1)          # stone foot
    s.box((0, -7, 10.6), (21, 16, 2.0), ROCK, None, grain(0.10))
    for i in range(6):                                                                   # boards, narrower upwards
        s.box((0, -7, 14.5 + i * 6), (16.4 - i * 0.45, 12 - i * 0.3, 6.2), WOOD, None, planks(3.4, 2, 0, 0.12), soft=0.8)
    for x in (-7.6, 7.6):
        s.tube([(x, -0.8, 11), (x * 0.84, -1.6, 48)], 1.2, 1.1, DARK)
    for z in (22, 36):
        s.box((0, -0.8, z), (16.2, 1.6, 2.0), DARK)
    s.box((0, -0.6, 29.4), (3.2, 1.2, 8), [DARK[0]] * 6)                                 # a slit to shoot from
    s.box((0, -0.2, 34.2), (5.0, 1.2, 1.4), PALE)
    for x in (-8, 8):                                                                    # what carries the platform
        s.tube([(x * 0.8, -1.4, 41), (x * 1.35, 1.6, 49)], 1.1, 1.1, DARK)
    s.box((0, -7, 50), (27, 21, 2.6), PALE, None, planks(3.6, 1, 0, 0.12))
    for x in (-11.6, 11.6):
        for y in (-15.4, 1.6):
            s.tube([(x, y, 50), (x, y, 76)], 1.2, 1.1, WOOD)
        s.box((x, -7, 55.4), (1.8, 18, 6.4), WOOD, None, planks(3.2, 1, 2, 0.1))
    s.box((0, 2.2, 55.0), (25, 1.8, 5.6), WOOD, None, planks(3.6, 2, 0, 0.14))
    s.box((0, 2.4, 58.4), (26, 2.4, 1.6), PALE)
    s.box((0, 3.4, 54.4), (6.4, 1.2, 5.4), RED)                                          # a shield on the front
    s.ball((0, 4.4, 54.6), (1.5, 1.0, 1.5), GOLD)
    s.tube([(0, -5, 58), (0, -3, 62)], 1.2, 1.0, DARK)                                   # the crossbow
    s.tube([(0, -6, 62.4), (0, 5.4, 61.2)], 1.2, 1.0, WOOD)
    s.tube([(-7.4, -0.6, 61.0), (-4, 2.6, 62.0), (0, 3.4, 62.2), (4, 2.6, 62.0), (7.4, -0.6, 61.0)], 0.85, 0.85, IRON)
    if armed:
        s.tube([(0, -3, 63.8), (0, 7.4, 62.4)], 0.6, 0.6, PALE); s.ball((0, 7.6, 62.4), 1.1, IRON)
        for i in range(4):                                                               # a quiver full of arrows
            s.tube([(7.4 + i * 0.9, -4 - i % 2, 56), (7.0 + i * 1.3, -4 - i % 2, 64.6 + i % 2)], 0.5, 0.5, PALE)
            s.ball((7.0 + i * 1.3, -4 - i % 2, 65), (0.9, 0.8, 1.4), RED)
    for i in range(7):                                                                   # the roof, in rows of shingles
        u = i / 6
        s.box((0, -8, 76 + i * 2.5), (31 * (1 - u) + 3, 20 * (1 - u) + 3, 3.4), SLATE, None, shingles(i), soft=0.9)
    s.tube([(0, -8, 90), (0, -8, 98)], 0.8, 0.6, WOOD); s.ball((0, -8, 98.4), 1.4, GOLD)
    return s.print()


def spikes(out):
    """An iron frame in the ground; `out` from 0 to 1 is how far the spikes are up."""
    s = Sculpture(T, T, (12, 23))
    s.box((0, -11, 0.5), (15, 21, 1.4), DARK, None, planks(3.0, 1, 0, 0.14), soft=0.4)
    for a in (-7.0, 7.0):
        s.box((a, -11, 0.9), (1.8, 22, 2.0), IRON, None, grain(0.08)); s.box((0, a * 1.44 - 11, 0.9), (16, 2.2, 2.0), IRON, None, grain(0.08))
    for x in (-7.0, 7.0):
        for y in (-21.0, -1.0):
            s.ball((x, y, 2.0), 1.1, BRONZE)
    high = 2.0 + out * 8.5
    for y in (-16.5, -11.0, -5.5):
        for x in (-4.4, 0, 4.4):
            s.tube([(x, y, 0.4), (x, y, high)], 1.75, 0.3, STEEL, glow=0.12)
    return s.print()


def sticky(look):
    """Boards smeared with resin."""
    s = Sculpture(T, T, (12, 23))
    s.box((0, -11, 0.4), (15.4, 21, 1.2), WOOD, None, planks(3.8, 0, 1, 0.14), soft=0.4)
    for x in (-6.4, 6.4):
        s.box((x, -11, 0.9), (1.6, 21.6, 1.6), DARK)
    shapes = (((-1.6, -8.8, 5.0, 4.0), (2.6, -5.0, 3.6, 3.0), (-3.4, -3.6, 1.8, 1.4)),
              ((1.4, -9.0, 4.6, 3.6), (-2.2, -5.4, 4.0, 3.2), (4.2, -3.2, 1.6, 1.3)),
              ((0, -7.4, 5.4, 4.6), (-4.0, -11.4, 1.7, 1.3), (3.8, -11.2, 2.0, 1.4)))[look]
    for x, y, a, b in shapes:
        y, b = y * 1.45, b * 1.4
        s.ball((x, y, 0.7), (a, b, 1.5), AMBER, glow=0.12)
        s.ball((x - a * 0.35, y - b * 0.3, 1.5), (a * 0.3, b * 0.24, 0.8), [AMBER[4]] * 4 + [AMBER[5]] * 2, glow=0.5)
    return s.print()


def main():
    sheet = Image.new("RGBA", (96, 96))
    ready = tower(True)
    sheet.paste(ready, (0, 0)); sheet.paste(tower(False), (48, 0))
    sheet.save(os.path.join(ART, "guard_tower.png"))
    small = Image.new("RGBA", (T * 3, T * 2))
    rows = [[spikes(0), spikes(0.5), spikes(1)], [sticky(i) for i in range(3)]]
    for y, row in enumerate(rows):
        for x, img in enumerate(row):
            small.paste(img, (x * T, y * T))
    small.save(os.path.join(ART, "defence.png"))
    icon_of(ready.crop((4, 0, 44, 58))).save(os.path.join(ICONS, "guard_tower.png"))
    icon_of(rows[0][2]).save(os.path.join(ICONS, "spike_trap.png"))
    icon_of(rows[1][0]).save(os.path.join(ICONS, "sticky_trap.png"))
    print("tower and traps")


if __name__ == "__main__":
    main()
