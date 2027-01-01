"""Draws what power moves (3.2): pressure plate, shock trap and the electric door. All original, sculpted
with sculpt_big.py. Electric rails are in draw_mine_things.py (sheet: draw_paths.py).

Usage (from the project folder):   python tools/draw_signals.py      Requires Pillow and numpy.
Run it after draw_power.py, and before build_icons.py. It writes:
  assets/art/signals.png         24 px cells. Rows: pressure plate (up, down), shock trap (no power or
                                 charging, ready, flash)
  assets/art/electric_door.png   24 x 34 px cells like doors.png: shut, open, and the same in a wall
                                 that runs north-south
  tools/icons/                   one for each
"""
import math
import os

from PIL import Image

from draw_greenhouse import COPPER, icon_of
from draw_places import BRONZE, DARK, IRON, RED, ROCK, SOOT
from draw_power import LIVE
from sculpt_big import Sculpture, grain, planks, ramp

ART, ICONS = os.path.join("assets", "art"), os.path.join("tools", "icons")
STEEL = ramp("262c3e 56607a 7e8aa2 a8b4c6 d0dae4 f6fafc")
YELLOW = ramp("5c3418 94581c cc8828 ecb43c fcd868 fff4b0")
SPARK = ramp("2a58a8 4c8ce0 7cc0ff b4e4ff e4f8ff ffffff")
T = 24


def plate(down):
    s = Sculpture(T, T, (12, 23))
    s.box((0, -11, 0.5), (15.4, 21.4, 1.4), IRON, None, grain(0.08), soft=0.4)
    for x in (-6.8, 6.8):
        for y in (-20.4, -1.6):
            s.ball((x, y, 1.4), 0.9, BRONZE)
    high = 0.8 if down else 2.4
    s.box((0, -11, high), (11.4, 15.4, 1.8), ROCK, None, grain(0.14), soft=0.6)
    s.box((0, -11, high + 0.7), (6.4, 8.8, 0.8), LIVE if down else COPPER, soft=0.4, glow=0.3 if down else 0)
    return s.print()


def shock(state):
    """0: dark, 1: charged, 2: lightning."""
    s = Sculpture(T, T, (12, 23))
    s.box((0, -11, 0.5), (15.4, 21.4, 1.4), DARK, None, planks(3.0, 1, 0, 0.14), soft=0.4)
    for a in (-7.0, 7.0):
        s.box((a, -11, 0.9), (1.7, 22, 2.0), IRON, None, grain(0.06)); s.box((0, a * 1.44 - 11, 0.9), (16, 2.2, 2.0), IRON, None, grain(0.06))
    for y in (-16.4, -11.0, -5.6):
        s.tube([(-5.6, y, 1.4), (5.6, y, 1.4)], 0.95, 0.95, COPPER)
    for x, y in ((-3.4, -13.7), (3.4, -13.7), (-3.4, -8.3), (3.4, -8.3)):
        s.ball((x, y, 2.2), (1.5, 1.8, 1.7), SPARK if state else SOOT, glow=0.1 if state else 0)
    if state == 2:
        for a in range(2):
            points = [(-6 + k * 2.4, -14 + a * 8 + (2.2 if (k + a) % 2 else -2.2), 5 + (k % 3) * 2.4) for k in range(6)]
            s.tube(points, 0.6, 0.45, SPARK, glow=0.3)
    return s.print()


def door(side, opened):
    """A steel plate that slides into the frame."""
    s = Sculpture(T, 34, (12, 31))
    if not side:
        for x in (-7.2, 7.2):
            s.box((x, -6, 12), (2.6, 9, 24), IRON, None, grain(0.06), soft=0.5)
        s.box((0, -6, 24.6), (17, 9.4, 3.4), IRON, soft=0.5); s.box((0, -1.4, 24.8), (6.4, 1.0, 1.9), SOOT); s.ball((0, -0.8, 24.8), (1.5, 0.7, 1.0), LIVE if opened else RED, glow=0.3)
        if opened:
            s.box((0, -6, 0.3), (12, 9, 0.6), STEEL, None, lambda q: -0.2 * ((q[1] + 20) % 3 < 1)); s.box((-5.4, -6, 11.6), (1.4, 3.0, 22.4), STEEL); s.box((5.4, -6, 11.6), (1.4, 3.0, 22.4), STEEL)
        else:
            for x in (-3.0, 3.0):
                s.box((x, -5, 11.6), (5.8, 3.6, 22.6), STEEL, soft=0.5)
                s.box((x, -3.1, 17), (3.4, 0.6, 6), STEEL[1:] + STEEL[-1:], soft=0.3)
            s.box((0, -3.0, 7.4), (11.8, 0.8, 4.2), YELLOW, None, lambda q: -0.9 * (((q[0] + q[2]) % 3.6) < 1.7))
            s.box((0, -3.0, 11.6), (0.5, 0.7, 22.6), SOOT)
    else:
        for y in (-13.6, -0.8):
            s.box((0, y, 12), (8.4, 2.6, 24), IRON, None, grain(0.06), soft=0.5)
        s.box((0, -7.2, 24.6), (8.8, 15.6, 3.4), IRON, soft=0.5); s.box((0, 0.7, 24.6), (4.6, 0.8, 1.9), SOOT); s.ball((0, 1.2, 24.6), (1.4, 0.6, 1.0), LIVE if opened else RED, glow=0.3)
        if opened:
            s.box((0, -7.2, 0.3), (8, 11, 0.6), STEEL)
        else:
            s.box((0, 0.2, 11.6), (5.4, 1.2, 22.4), STEEL, soft=0.5); s.box((0, 0.9, 7.4), (5.4, 0.6, 4.2), YELLOW, None, lambda q: -0.9 * (((q[0] + q[2]) % 3.6) < 1.7))
    return s.print()


def main():
    small, doors = Image.new("RGBA", (T * 3, T * 2)), Image.new("RGBA", (T * 4, 34))
    for col in range(2):
        small.paste(plate(col), (col * T, 0))
    for col in range(3):
        small.paste(shock(col), (col * T, T))
    for col in range(4):
        doors.paste(door(col > 1, col % 2), (col * T, 0))
    small.save(os.path.join(ART, "signals.png"))
    doors.save(os.path.join(ART, "electric_door.png"))
    icon_of(small.crop((0, 0, T, T))).save(os.path.join(ICONS, "pressure_plate.png"))
    icon_of(small.crop((T, T, T * 2, T * 2))).save(os.path.join(ICONS, "shock_trap.png"))
    icon_of(doors.crop((0, 0, T, 34))).save(os.path.join(ICONS, "electric_door.png"))
    print("plate, shock trap and electric door")


if __name__ == "__main__":
    main()
