"""Draws the machines and what carries things between them (3.2). All original, sculpted with sculpt_big.py.

Usage (from the project folder):   python tools/draw_machines.py      Requires Pillow and numpy.
Run it after draw_power.py, and before build_icons.py. It writes:
  assets/art/machines.png            48 x 64 px cells, the tile at the bottom in the middle. Rows: auto-miner,
                                     sawmill, auto-furnace, harvester (still, then 4 at work), hopper (giving
                                     to the north, east, south, west)
  assets/art/electric_sprinkler.png  48 px cells: 4 steps of the turning head, then one without power
  assets/art/conveyor.png            16 px cells. Rows: running north, east, south, west. Columns: straight,
                                     fed from its left, fed from its right; 4 steps of moving each
  tools/icons/                       one for each
"""
import math
import os
from concurrent.futures import ProcessPoolExecutor

from PIL import Image, ImageDraw

from draw_greenhouse import COPPER, head, icon_of
from draw_places import BRONZE, CREAM, DARK, FIRE, IRON, PALE, RED, ROCK, SOOT, WOOD
from draw_power import FULL, LIVE
from draw_trade import BLUE
from sculpt_big import Sculpture, bricks, grain, planks, ramp, spin

ART, ICONS = os.path.join("assets", "art"), os.path.join("tools", "icons")
STEEL = ramp("2c3444 4c586c 74849a 9caec0 c4d2dc f0f8fc")
YELLOW = ramp("5c3418 94581c cc8828 ecb43c fcd868 fff4b0")
SIDE = spin(0, 90)


def lamp(s, at, on):
    s.ball(at, (1.1, 0.7, 1.1), LIVE if on else SOOT, glow=0.3 if on else 0)


def miner(s, f):
    """A derrick with a drill that goes up and down."""
    on = f > 0
    low = (0, 2.4, 4.4, 1.6)[f - 1] if on else 0
    s.box((0, -5, 1.4), (23, 12, 2.8), IRON, None, planks(5.6, 0, 2, 0.08))
    for x, y in ((-9, -9), (9, -9), (-9.6, -0.6), (9.6, -0.6)):
        s.tube([(x, y, 2), (x * 0.42, -5 + (y + 5) * 0.4, 33)], 1.25, 1.05, YELLOW)
    for z, w in ((12, 15.2), (22, 11.2)):
        s.tube([(-w / 2, -1.6, z), (w / 2, -1.6, z)], 0.75, 0.75, YELLOW)
    s.box((0, -5, 34), (11, 8, 3.4), IRON, soft=0.7); s.box((0, -5, 37.6), (6.6, 6, 4.4), RED, soft=0.9); s.drum((0, -5, 39.6), 2.1, 1.8, 2.4, BRONZE)
    s.tube([(0, -3.4, 33), (0, -3.4, 19 - low)], 1.0, 1.0, STEEL)
    s.box((0, -3.2, 18.6 - low), (6, 5.4, 4.4), COPPER, soft=0.8)
    for k in range(5):                                                            # the drill, turning
        r = 3.1 - k * 0.5
        s.drum((0, -3.2, 14.6 - low - k * 2.5), r * 0.8, r, 1.5, STEEL if (k + f) % 2 else IRON)
    s.ball((0, -2.6, 2.6), (6.2, 3.4, 1.9), ROCK, look=grain(0.2))
    if on:
        for k, (x, y) in enumerate(((-5, 0), (5.4, 0.6), (-3, 2), (3.6, 2.2))):
            s.ball((x * (1 + 0.14 * ((f + k) % 3)), y, 3 + (f + k) % 4 * 1.2), 0.95, ROCK)
    s.box((8.6, 0.8, 7), (4.4, 3, 6), IRON, soft=0.5); lamp(s, (8.6, 2.5, 8), on)


def saw(s, f):
    """A bench with a big round blade and a log on its way through."""
    on = f > 0
    for x in (-9.6, 9.6):
        for y in (-9.4, -0.6):
            s.box((x, y, 4), (2.4, 2.4, 8), DARK)
    s.box((0, -5, 9), (23.6, 12.4, 2.6), WOOD, None, planks(4.1, 1, 0, 0.12)); s.box((0, 1.3, 5), (19, 1.2, 1.8), DARK)
    shift = (f - 1) * 1.7 - 2 if on else -2
    bark = ramp("2c1c1c 4a3028 6c4834 8c6444 ac8458 d0ac78")
    s.drum((-6.4 + shift, -4.2, 13.4), 2.9, 2.9, 11.6, bark, None, turn=spin(0, -90))
    s.drum((-6.9 + shift + 0.5, -4.2, 13.4), 2.3, 2.3, 11.8, CREAM, lambda q: -0.25 * ((q[0] ** 2 + q[1] ** 2) ** 0.5 % 1.3 < 0.5), turn=spin(0, -90))
    turn = (f % 4) * 0.2
    s.drum((3.2, -7, 14), 7.8, 7.8, 1.0, STEEL, lambda q: -0.3 * (((q[0] ** 2 + q[1] ** 2) ** 0.5) < 2.6), turn=FULL)
    for i in range(12):
        a = turn + i * math.tau / 12
        s.ball((3.2 + math.cos(a) * 7.9, -6.6, 14 + math.sin(a) * 7.9), 1.0, STEEL)
    s.drum((3.2, -6.0, 14), 2.0, 2.0, 1.4, BRONZE, turn=FULL)
    s.box((9.2, -8.4, 14.6), (5.2, 6, 9), RED, soft=0.9); s.drum((9.2, -8.4, 19), 1.7, 1.5, 3.4, IRON); lamp(s, (9.2, -5.2, 15.4), on)
    s.ball((3, 2.2, 0.8), (5.4, 2.4, 1.5), ramp("7c5430 a87844 d0a060 ecc888 f8e0ac fff4d4"))
    if on:
        for k in range(4):
            s.ball((-1.5 - ((f + k) % 4) * 1.6, -2 + k % 2, 17 + ((f * 2 + k) % 4) * 1.3), 0.8, CREAM, glow=0.3)


def furnace(s, f):
    """A brick furnace with a hopper on top, pipes and a mouth that gives."""
    on = f > 0
    s.box((0, -5.4, 1.2), (23.4, 12.6, 2.4), ROCK, None, grain(0.1)); s.box((0, -5.6, 12), (20.4, 11, 20), RED, None, bricks(5.6, 3.3, 0.1), soft=1.0)
    for x in (-9.9, 9.9):
        s.box((x, -5.6, 12), (1.9, 12, 20.6), IRON)
    s.box((0, -5.6, 22.4), (22, 12.2, 2.2), IRON, soft=0.5)
    s.drum((-3.4, -5.6, 23), 3.6, 6.2, 6, COPPER, None, soft=0.5); s.drum((-3.4, -5.6, 28.4), 5.0, 5.0, 0.8, SOOT)
    s.drum((6.8, -7.4, 23), 2.5, 2.1, 13, IRON); s.drum((6.8, -7.4, 35.4), 3.0, 3.0, 1.8, BRONZE)
    s.box((0, 0.2, 10), (11.4, 1.6, 9.6), IRON, soft=0.5)
    s.box((0, 0.9, 10.2), (8.6, 1.4, 6.8), FIRE if on else SOOT, glow=0.25 if on else 0)
    if on:
        for k, x in enumerate((-2.8, -0.9, 1.1, 2.9)):
            s.ball((x, 1.7, 8.6 + (f + k * 2) % 4 * 0.9), (1.0, 0.5, 1.9), ramp("e06a20 f8a030 ffd464 ffe898 fff8c8 ffffff"), glow=0.35)
        for k in range(2):
            up = (f + k * 2) % 4
            s.ball((6.8 + up * 0.7, -7.4, 38.6 + up * 2.6), 1.5 + up * 0.5, ramp("6c6876 8c8894 a8a4ae c0bcc4 d4d0d6 e8e4e8"))
    for x in (-3, 0, 3):
        s.box((x, 2, 10.2), (0.7, 0.7, 7), IRON)
    s.box((0, 1.6, 3.6), (9.4, 3.6, 1.8), IRON); s.box((7.4, 0.6, 17.4), (3.4, 1.4, 3.4), IRON); lamp(s, (7.4, 1.6, 17.4), on)


def harvester(s, f):
    """A box on wheels with a long arm and a claw with a blade."""
    on = f > 0
    sway = (-0.3, 0.15, 0.6, 0.15)[f - 1] if on else 0.1
    for x in (-7.4, 7.4):
        s.drum((x, -0.6, 4), 4, 4, 2.2, DARK, None, turn=FULL); s.drum((x, 0.6, 4), 1.7, 1.7, 2, BRONZE, turn=FULL)
    s.box((0, -5.4, 8.4), (19, 9.6, 9), YELLOW, None, lambda q: -0.22 * (abs(q[2]) > 3.6), soft=0.9); s.box((0, -0.5, 8.6), (11, 0.9, 5), DARK)
    for x in (-3.6, -1.2, 1.2, 3.6):
        s.box((x, 0, 8.6), (0.8, 0.6, 4.4), IRON)
    lamp(s, (7.4, -0.2, 10.4), on)
    s.drum((0, -6, 12.6), 4, 3.4, 3.4, IRON)
    top = (math.sin(sway) * 9 + 1, -5, 29)
    tip = (math.sin(sway) * 18 + 7.4, -1.6, 20 - abs(sway) * 3)
    s.tube([(0, -6, 15), top], 1.9, 1.6, STEEL); s.ball(top, 2.4, BRONZE); s.tube([top, tip], 1.6, 1.3, STEEL); s.ball(tip, 1.9, BRONZE)
    for a in (-0.7, 0.7):
        s.tube([tip, (tip[0] + math.sin(a) * 4.6, tip[1] + 1, tip[2] - 3.4), (tip[0] + math.sin(a) * 2.2, tip[1] + 1.4, tip[2] - 7)], 1.0, 0.6, IRON)
    s.ball((-5.6, -6, 14), (3, 2.8, 2.2), ramp("7c5a1c b48828 dcb440 f4d868 fcec9c fffcd8"))


def hopper(s, way):
    """A funnel on a frame, with a spout on the side it gives to."""
    for x in (-6.8, 6.8):
        for y in (-9.4, -0.6):
            s.box((x, y, 4.6), (1.9, 1.9, 9.2), DARK)
    dx, dy = ((0, -1), (1, 0), (0, 1), (-1, 0))[way]
    spout = [(0, -5, 6.4), (dx * 5, -5 + dy * 4.4, 4.4), (dx * 9.4, -5 + dy * 7.6, 3)]
    if way == 0:
        s.tube(spout, 2.4, 2.6, COPPER)
    s.drum((0, -5, 5), 2.9, 7.4, 8, STEEL, None, soft=0.6)
    if way != 0:
        s.tube(spout, 2.4, 2.6, COPPER); s.ball(spout[-1], 2.0, SOOT)
    s.box((0, -5, 14.4), (18, 12.6, 3), IRON, soft=0.6); s.box((0, -5, 15.6), (14.4, 9.2, 1.6), SOOT)
    tip, back = (dx * 3.6, -5 + dy * 2.6, 17), (-dx * 3.4, -5 - dy * 2.4, 17)          # an arrow shows where it goes
    s.tube([back, tip], 0.9, 0.9, YELLOW, glow=0.3)
    for side in (-1, 1):
        s.tube([tip, (tip[0] - dx * 2.8 + dy * side * 3, tip[1] - dy * 2.2 + dx * side * 2.4, 17)], 0.9, 0.8, YELLOW, glow=0.3)


def sprinkler(s, f):
    """A blue pump with a wide head."""
    on = f < 4
    s.drum((0, -4, 0), 6.6, 6.0, 2, ROCK, grain(0.1)); s.drum((0, -4, 2), 5.2, 4.8, 9, BLUE, None, soft=1.5)
    for z in (4, 9.4):
        s.drum((0, -4, z), 5.6, 5.6, 1.1, STEEL)
    s.box((0, 0.9, 6.8), (3.8, 1.4, 3.6), IRON); lamp(s, (0, 1.9, 6.8), on)
    s.tube([(0, -4, 11), (0, -4, 19)], 1.4, 1.2, COPPER if on else IRON)
    head(s, 19, 8.6, 4, f % 4 / 4 * math.tau / 4 + 0.3, STEEL, BRONZE)


THINGS = [(miner, 5), (saw, 5), (furnace, 5), (harvester, 5), (hopper, 4)]
NAMES = ["auto_miner", "sawmill", "auto_furnace", "harvester", "hopper"]


def picture(job):
    row, column = job
    s = Sculpture(48, 64, (24, 61)) if row < 5 else Sculpture(48, 48, (24, 45))
    (THINGS[row][0] if row < 5 else sprinkler)(s, column)
    return s.print()


def belt():
    """Seen from above: dark rubber with lighter ribs, between two steel rails."""
    rail, shine, edge = (116, 132, 154, 255), (176, 194, 208, 255), (44, 40, 56, 255)
    rubber, rib, arrow = (58, 54, 72, 255), (80, 76, 98, 255), (232, 172, 60, 255)
    sheet = Image.new("RGBA", (16 * 12, 16 * 4))
    for way in range(4):
        for shape in range(3):
            for frame in range(4):
                c = Image.new("RGBA", (16, 16))
                for y in range(16):
                    for x in range(16):
                        if shape == 0:
                            across, along = x, 15 - y
                        else:                          # round the corner at the top, on the side it comes from
                            px = x if shape == 1 else 15 - x
                            r = math.hypot(px + 0.5, y + 0.5)
                            if r >= 16:
                                continue
                            across = int(r)
                            along = (math.pi / 2 - math.atan2(y + 0.5, px + 0.5)) / (math.pi / 2) * 16
                        mid = abs(across - 7.5)
                        step = (along - frame * 2) % 8     # eight px is half a tile: two steps of 0.25 s
                        if mid > 7:
                            p = edge
                        elif mid > 6:
                            p = shine if across < 8 else rail
                        elif mid > 5:
                            p = edge
                        elif step < 1.0:
                            p = rib
                        else:
                            p = rubber
                        if shape == 0 and mid < 3 and (along - frame * 2 + int(mid)) % 8 == 4:
                            p = arrow
                        c.putpixel((x, y), p)
                c = c.rotate(-90 * way)
                sheet.paste(c, ((shape * 4 + frame) * 16, way * 16))
    sheet.save(os.path.join(ART, "conveyor.png"))


def belt_icon():
    s = Sculpture(16, 16, (8, 14))
    s.box((0, -4, 2.6), (15, 9.4, 3.6), STEEL, soft=1.2); s.box((0, -4, 4.2), (13.4, 6.4, 1.6), DARK, None, lambda q: 0.2 * ((q[0] % 3.4) < 1))
    s.box((-0.4, -4, 7.6), (6, 5, 5.4), WOOD, None, planks(2.2, 2, 0, 0.15))
    for x in (-5, 0, 5):
        s.ball((x, 0.8, 2.2), 1.2, BRONZE)
    return s.print()


def main():
    jobs = [(r, c) for r, (_, n) in enumerate(THINGS) for c in range(n)] + [(5, c) for c in range(5)]
    big, wet = Image.new("RGBA", (48 * 5, 64 * 5)), Image.new("RGBA", (48 * 5, 48))
    with ProcessPoolExecutor(6) as pool:
        for (row, col), img in zip(jobs, pool.map(picture, jobs)):
            if row < 5:
                big.paste(img, (col * 48, row * 64))
                if col == 1:
                    icon_of(img).save(os.path.join(ICONS, NAMES[row] + ".png"))
            else:
                wet.paste(img, (col * 48, 0))
                if col == 0:
                    icon_of(img).save(os.path.join(ICONS, "electric_sprinkler.png"))
    big.save(os.path.join(ART, "machines.png"))
    wet.save(os.path.join(ART, "electric_sprinkler.png"))
    belt()
    belt_icon().save(os.path.join(ICONS, "conveyor.png"))
    print("machines, hoppers and conveyors")


if __name__ == "__main__":
    main()
