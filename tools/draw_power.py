"""Draws what makes, carries and uses power (3.2). All original, sculpted with sculpt_big.py.

Usage (from the project folder):   python tools/draw_power.py      Requires Pillow and numpy.
Run it after draw_trade.py, and before build_icons.py. It writes:
  assets/art/power_big.png     64 x 96 px cells, the tile at the bottom in the middle. Rows: water wheel,
                               windmill; 6 pictures of each turning
  assets/art/power_small.png   32 x 48 px cells. Rows: burner (cold, then 4 with a fire), solar panel,
                               battery (empty to full in 5), switch (off, on), lamp and street lamp (dark, lit)
  assets/art/wires.png         16 px cells: a column for each way to join up (1 north, 2 east, 4 south,
                               8 west), a row without and one with power
  tools/icons/                 one for each, and wire
"""
import math
import os
from concurrent.futures import ProcessPoolExecutor

from PIL import Image

from draw_greenhouse import COPPER, icon_of
from draw_places import BRONZE, CREAM, DARK, FIRE, IRON, PALE, RED, ROCK, SOOT, WOOD
from draw_trade import BLUE, LAMP, LINEN
from sculpt_big import Sculpture, bricks, grain, planks, ramp, spin

ART, ICONS = os.path.join("assets", "art"), os.path.join("tools", "icons")
CELLS = ramp("141c34 20345c 2c508a 4478b4 78acd8 c8e8f8")
MILK = ramp("3c3a44 6c6c78 9a9ca6 bcc0c4 d8dcd8 f0f0e8")
LIVE = ramp("1c3a24 2c7a3c 4cb44c 84dc60 c0f48c f4ffdc")
FULL = spin(0, 0, 90)                # a ring or drum that faces you
TURN = 6


def water_wheel(s, frame):
    """A wheel in a wooden frame with its dynamo in front."""
    turn = frame / TURN * math.tau / 8
    for x in (-19, 19):                                                          # the frame, legs in the water
        s.tube([(x, -3, -1), (x * 0.96, -3, 27)], 1.7, 1.5, DARK)
        s.tube([(x * 1.16, 1.5, -1), (x * 0.97, -2, 20)], 1.2, 1.1, WOOD)
    s.box((0, -9.5, 29), (43, 2.6, 3), WOOD, None, planks(9, 1, 0, 0.1))
    z = 19.5
    for y in (-8.0, -3.0):
        s.ring((0, y, z), 15.0, 1.25, WOOD, FULL)
        s.ring((0, y, z), 6.0, 0.8, PALE, FULL)
    for i in range(8):
        a = turn + i * math.tau / 8
        c, d = math.cos(a), math.sin(a)
        s.tube([(0, -3, z), (c * 15, -3, z + d * 15)], 0.95, 0.85, PALE)
        s.box((c * 16.6, -5.5, z + d * 16.6), (6.4, 8.4, 1.5), PALE, spin(0, math.degrees(a)), planks(3, 0, 1, 0.1), soft=0.3)
    s.box((0, -2.6, z), (40, 2.2, 2.2), IRON)
    s.drum((0, 1.2, z), 4.6, 4.6, 5, COPPER, None, soft=1.0, turn=FULL); s.drum((0, 1.8, z), 2.0, 2.0, 2, BRONZE, turn=FULL)
    s.box((16.5, 0.8, 22.5), (6.6, 5, 7), IRON, soft=0.9); s.ball((16.5, 3.6, 24), (1.3, 0.8, 1.3), LIVE, glow=0.3)
    for x in (-17, -8, 2, 11, 18):                                                # where it meets the water
        s.ball((x, 1.5, -0.4), (3.0, 1.6, 0.9), ramp("48a4bc 78c8cc ace4dc c8f0e8 e4fbf2 ffffff"), glow=0.5)


def windmill(s, frame):
    """A round tower of stone with a boarded cap and four sails of cloth."""
    s.drum((0, -7, 0), 12.0, 7.6, 46, ROCK, bricks(8, 5, 0.07), soft=1.0)
    s.drum((0, -7, 0), 12.9, 12.4, 3, ROCK, grain(0.1))
    for z, r in ((17, 10.7), (34, 9.0)):
        s.drum((0, -7, z), r + 0.5, r + 0.3, 1.8, WOOD)
    s.box((0, 3.6, 7.4), (7.6, 3.4, 13), DARK); s.box((0, 4.5, 6.8), (5.6, 2.6, 11.2), WOOD, None, planks(1.9, 2, 0, 0.1)); s.ball((1.7, 6.0, 6.8), 0.7, BRONZE)
    s.box((0, 2.0, 23.5), (4.6, 2.2, 6), DARK); s.box((0, 2.6, 23.5), (3.0, 1.8, 4.4), LAMP, glow=0.4)
    s.drum((0, -7, 46), 9.2, 8.4, 3, WOOD); s.drum((0, -7, 48.5), 8.6, 1.4, 11, RED, lambda q: -0.35 * ((q[2] % 3.2) < 0.9)); s.ball((0, -7, 60), 1.4, BRONZE)
    hub = (0, 5.2, 47.5)
    s.tube([(0, -6, 47.5), hub], 1.9, 1.7, IRON)
    turn = frame / TURN * math.tau / 4 + 0.22
    for i in range(4):
        a = turn + i * math.tau / 4
        c, d = math.cos(a), math.sin(a)
        t = spin(0, math.degrees(a))
        at = lambda u, v, y=5.6: (c * u - d * v, y, hub[2] + d * u + c * v)
        s.box(at(14, 0), (25, 1.5, 1.5), DARK, t)
        s.box(at(16, 3.3, 5.0), (18.5, 0.9, 5.4), LINEN, t, lambda q: -0.22 * ((q[0] % 4.6) < 1.0), soft=0.3, glow=0.42)
        s.box(at(16, 6.1, 5.3), (19, 1.1, 1.0), WOOD, t); s.box(at(25.2, 3, 5.3), (1.0, 1.1, 6.6), WOOD, t); s.box(at(6.9, 3, 5.3), (1.0, 1.1, 6.6), WOOD, t)
    s.ball((hub[0], hub[1] + 1.4, hub[2]), (2.9, 2.0, 2.9), BRONZE)


def burner(s, frame):
    """A boiler over a firebox, with a flywheel and a chimney."""
    lit = frame > 0
    s.box((0, -5.5, 4.6), (18, 11, 9.4), ROCK, None, bricks(6, 3.2, 0.08), soft=0.8)
    s.box((-1.5, 0.2, 4.4), (8.6, 1.4, 6.6), IRON); s.box((-1.5, 0.9, 4.2), (6.2, 1.2, 4.6), FIRE if lit else SOOT, glow=0.25 if lit else 0)
    if lit:
        for k, x in enumerate((-3.4, -1.5, 0.5)):
            s.ball((x, 1.5, 3.4 + (frame + k * 2) % 4 * 0.5), (0.9, 0.5, 1.4), ramp("e06a20 f8a030 ffd464 ffe898 fff8c8 ffffff"), glow=0.35)
    s.drum((-9.2, -5.5, 14.2), 5.4, 5.4, 18.4, COPPER, None, soft=1.4, turn=spin(0, 0, 0) @ spin(0, -90) @ spin(180))
    for x in (-5.6, 0, 5.6):
        s.ring((x, -5.5, 14.2), 5.5, 0.55, BRONZE, spin(0, 90))
    s.drum((-5.6, -7, 18.4), 2.3, 1.9, 12, IRON, None); s.drum((-5.6, -7, 30), 2.9, 2.9, 1.8, BRONZE)
    s.ball((3.6, -5.5, 20.4), (1.8, 1.8, 1.8), BRONZE)
    a = frame * 0.4
    s.ring((8.6, 1.0, 11.4), 4.2, 0.95, IRON, FULL)
    for i in range(3):
        b = a + i * math.pi / 3
        s.tube([(8.6 - math.cos(b) * 4, 1.0, 11.4 - math.sin(b) * 4), (8.6 + math.cos(b) * 4, 1.0, 11.4 + math.sin(b) * 4)], 0.5, 0.5, IRON)
    s.ball((8.6, 1.6, 11.4), 1.3, BRONZE); s.ball((-7, 0.2, 7.8), (1.1, 0.7, 1.1), LIVE if lit else SOOT, glow=0.3 if lit else 0)
    if lit:                                                                          # smoke
        for k in range(2):
            up = (frame + k * 2) % 4
            s.ball((-5.6 + up * 0.7, -7, 33.5 + up * 2.4), 1.4 + up * 0.45, ramp("6c6876 8c8894 a8a4ae c0bcc4 d4d0d6 e8e4e8"))


def solar_panel(s, _frame):
    """Blue cells in a copper frame that leans to the sun."""
    lean = spin(0, 0, -38)
    s.drum((0, -7, 0), 5, 4.2, 2.2, ROCK, grain(0.1)); s.tube([(0, -7, 1), (0, -7, 11)], 1.6, 1.4, IRON)
    s.tube([(-8, -1, 0), (-8, -3, 8)], 0.9, 0.8, IRON); s.tube([(8, -1, 0), (8, -3, 8)], 0.9, 0.8, IRON)

    def cells(q):
        u, v = (q[0] + 10.4) % 5.2, (q[1] + 7.5) % 5.0
        sky = abs((q[0] - q[1] * 0.8 + 3) % 15 - 2) < 1.6
        return -0.45 * ((u < 0.9) | (v < 0.9)) + 0.30 * sky
    s.box((0, -5.5, 13), (24, 18.4, 1.8), COPPER, lean); s.box((0, -5.1, 13.6), (20.8, 15, 1.9), CELLS, lean, cells, soft=0.2, glow=0.12)
    s.box((0, 0.6, 3), (4.4, 2.6, 4), IRON); s.ball((0, 2.2, 3.4), (0.9, 0.6, 0.9), LIVE, glow=0.3)


def battery(s, level):
    """Three jars of copper in a crate, and a gauge that shows how full it is."""
    s.box((0, -5, 4.4), (19, 10.6, 8.8), WOOD, None, planks(4.4, 0, 2, 0.1), soft=0.6)
    for x in (-8.8, 8.8):
        s.box((x, -5, 4.6), (2.0, 11.6, 9.4), IRON)
    for x in (-5.8, 0, 5.8):
        s.drum((x, -6, 8.4), 2.75, 2.75, 7.6, COPPER, None, soft=0.9); s.drum((x, -6, 15.4), 2.0, 1.8, 1.4, CREAM); s.ball((x, -6, 17.4), 1.0, BRONZE)
    s.tube([(-5.8, -6, 17.6), (-2.9, -6, 19.4), (0, -6, 17.6), (2.9, -6, 19.4), (5.8, -6, 17.6)], 0.55, 0.55, IRON)
    s.box((0, 0.5, 4.5), (14, 1.2, 4.8), IRON, soft=0.3)
    for i in range(4):
        on = i < level
        s.box((-4.9 + i * 3.25, 1.2, 4.5), (2.5, 1.0, 3.0), LIVE if on else SOOT, soft=0.2, glow=0.25 if on else 0)


def switch(s, on):
    """A lever on a post."""
    s.drum((0, -3, 0), 4.4, 3.8, 1.8, ROCK, grain(0.1)); s.tube([(0, -3, 1), (0, -3, 7)], 1.7, 1.5, WOOD)
    s.box((0, -2.6, 11.5), (9.6, 4, 9.8), IRON, soft=0.9); s.box((0, -0.4, 11.5), (7, 1, 7.4), CREAM, soft=0.3)
    s.box((0, 0.3, 11.5), (1.8, 0.8, 5.6), SOOT)
    tip = 15.8 if on else 7.2
    s.tube([(0, 0.4, 11.5), (0, 3.2, tip)], 0.8, 0.8, BRONZE); s.ball((0, 3.6, tip), 1.7, RED if not on else LIVE, glow=0.15)
    s.ball((0, -2.6, 17.6), (1.7, 1.7, 1.5), LIVE if on else RED, glow=0.3 if on else 0.1)


def electric_lamp(s, lit):
    """For indoors: a slim stand with a round glass."""
    glass = LAMP if lit else MILK
    s.drum((0, -3, 0), 4.6, 3.6, 1.8, BRONZE); s.tube([(0, -3, 1), (0, -3, 15)], 0.95, 0.85, IRON); s.ball((0, -3, 8), 1.4, BRONZE)
    s.drum((0, -3, 14.6), 2.4, 2.9, 2, COPPER)
    s.ball((0, -3, 20), (4.5, 4.5, 4.7), glass, glow=0.75 if lit else 0.1)
    s.drum((0, -3, 23.4), 2.5, 1.2, 2.4, COPPER); s.ball((0, -3, 26.2), 0.9, BRONZE)


def street_lamp(s, lit):
    """A tall post with a lantern under an iron hood."""
    glass = LAMP if lit else MILK
    s.drum((0, -3, 0), 4.4, 3.4, 3, ROCK, grain(0.08)); s.drum((0, -3, 2.6), 2.3, 1.7, 4, IRON); s.tube([(0, -3, 5), (0, -3, 33)], 1.2, 1.05, IRON)
    s.ball((0, -3, 7), 1.9, BRONZE); s.ball((0, -3, 29), 1.6, BRONZE)
    s.tube([(-5, -3, 30.5), (0, -3, 28.6), (5, -3, 30.5)], 0.6, 0.6, IRON)
    s.drum((0, -3, 33), 3.0, 4.6, 8, glass, lambda q: -0.45 * (abs(q[0]) % 4.0 < 0.55), glow=0.7 if lit else 0.1, soft=0.4)
    s.drum((0, -3, 32.2), 3.5, 3.5, 1.2, IRON); s.drum((0, -3, 41), 6.0, 1.6, 4.6, IRON); s.ball((0, -3, 46.4), 1.1, BRONZE)


BIG = [(water_wheel, TURN), (windmill, TURN)]
SMALL = [(burner, 5), (solar_panel, 1), (battery, 5), (switch, 2), (electric_lamp, 2), (street_lamp, 2)]
NAMES = {0: ("water_wheel", "windmill"), 1: ("burner", "solar_panel", "battery", "power_switch", "electric_lamp", "street_lamp")}
SHOWN = {"battery": 4, "power_switch": 1, "burner": 2, "electric_lamp": 1, "street_lamp": 1}    # which picture is the icon


def picture(job):
    small, row, frame = job
    s = Sculpture(32, 48, (16, 45)) if small else Sculpture(64, 96, (32, 91))
    (SMALL if small else BIG)[row][0](s, frame)
    return s.print()


def wires():
    """A cable with clips. With power it is bright."""
    sheet = Image.new("RGBA", (16 * 16, 32))
    for row, (line, light, dark, clip) in enumerate((("3a2424", "b4714c", "824a34", "6e7688"), ("4a2c1c", "ffe08a", "e89a3c", "bcc4d0"))):
        c = [tuple(int(v[i:i + 2], 16) for i in (0, 2, 4)) + (255,) for v in (line, light, dark, clip)]
        for mask in range(16):
            cell = Image.new("RGBA", (16, 16))
            core = set((x, y) for x in (7, 8) for y in (7, 8))
            for bit, (dx, dy) in enumerate(((0, -1), (1, 0), (0, 1), (-1, 0))):
                if mask >> bit & 1:
                    core |= set((7 + k if dx == 0 else (8 + i if dx > 0 else 7 - i), 7 + k if dy == 0 else (8 + i if dy > 0 else 7 - i)) for i in range(9) for k in (0, 1))
            core = {p for p in core if 0 <= p[0] < 16 and 0 <= p[1] < 16}
            for x, y in core:
                for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    if 0 <= x + a < 16 and 0 <= y + b < 16 and (x + a, y + b) not in core:
                        cell.putpixel((x + a, y + b), c[0])
            for x, y in core:
                up = (x, y - 1) not in core or (x - 1, y) not in core
                cell.putpixel((x, y), c[1] if up else c[2])
            for bit, spots in enumerate((((6, 3), (9, 3)), ((12, 6), (12, 9)), ((6, 12), (9, 12)), ((3, 6), (3, 9)))):   # clips to the ground
                if mask >> bit & 1:
                    for spot in spots:
                        cell.putpixel(spot, c[3])
            if bin(mask).count("1") != 2 or mask in (3, 6, 9, 12):                # a joint
                for x in range(5, 11):
                    for y in range(5, 11):
                        edge = x in (5, 10) or y in (5, 10)
                        if (x in (5, 10)) and (y in (5, 10)):
                            continue
                        cell.putpixel((x, y), c[0] if edge else c[1] if x + y < 15 else c[2])
            sheet.paste(cell, (mask * 16, row * 16))
    sheet.save(os.path.join(ART, "wires.png"))
    icon = Image.new("RGBA", (16, 16))                                             # a coil
    ink, hues = (74, 32, 26, 255), [(252, 220, 176, 255), (238, 172, 120, 255), (208, 128, 80, 255), (168, 90, 58, 255), (116, 56, 42, 255)]
    for y in range(16):
        for x in range(16):
            r = math.hypot((x - 7) * 1.0, (y - 7.5) * 1.12)
            if 2.6 <= r <= 7.2:
                tone = 2 + (x + y > 15) - (x + y < 11) + (1 if int(r * 1.5) % 2 else 0)
                icon.putpixel((x, y), ink if r > 6.4 or r < 3.3 else hues[max(0, min(4, tone))])
    for x, y in ((12, 11), (13, 12), (14, 13), (14, 14)):
        icon.putpixel((x, y), hues[1]); icon.putpixel((x - 1, y), ink)
    icon.save(os.path.join(ICONS, "wire.png"))


def small_wheel():
    s = Sculpture(16, 16, (8, 17))
    s.ring((0, 0, 10.6), 5.0, 1.15, WOOD, FULL, glow=0.15)
    for i in range(4):
        c, d = math.cos(0.39 + i * math.pi / 4), math.sin(0.39 + i * math.pi / 4)
        s.tube([(-c * 7.6, 0, 10.6 - d * 7.6), (c * 7.6, 0, 10.6 + d * 7.6)], 0.62, 0.62, PALE)
    s.drum((0, 0.6, 10.6), 1.8, 1.8, 2, COPPER, turn=FULL)
    return s.print()


def small_mill():
    s = Sculpture(16, 16, (8, 15.4))
    s.drum((0, -2, 0), 4.4, 2.7, 10, ROCK, glow=0.15); s.drum((0, -2, 10), 3.2, 0.5, 4.4, RED); s.box((0, 2, 2), (2, 2, 3.6), WOOD)
    for i in range(4):
        a = 0.785 + i * math.tau / 4
        c, d = math.cos(a), math.sin(a)
        s.box((c * 5.0, 3.0, 10.6 + d * 5.0), (6.6, 1, 2.3), LINEN, spin(0, math.degrees(a)), glow=0.45, soft=0.2)
    s.ball((0, 4, 10.6), 1.2, BRONZE)
    return s.print()


def main():
    jobs = [(0, r, f) for r, (_, n) in enumerate(BIG) for f in range(n)] + [(1, r, f) for r, (_, n) in enumerate(SMALL) for f in range(n)]
    sheets = [Image.new("RGBA", (64 * TURN, 96 * len(BIG))), Image.new("RGBA", (32 * 5, 48 * len(SMALL)))]
    with ProcessPoolExecutor(6) as pool:
        for (small, row, frame), img in zip(jobs, pool.map(picture, jobs)):
            w, h = ((64, 96), (32, 48))[small]
            sheets[small].paste(img, (frame * w, row * h))
            name = NAMES[small][row]
            if frame == SHOWN.get(name, 0):
                if name == "street_lamp":
                    img = img.crop((7, 2, 25, 24))
                icon = small_wheel() if name == "water_wheel" else small_mill() if name == "windmill" else icon_of(img)
                icon.save(os.path.join(ICONS, name + ".png"))
    sheets[0].save(os.path.join(ART, "power_big.png"))
    sheets[1].save(os.path.join(ART, "power_small.png"))
    wires()
    print("wheels, mills, wires and lamps")


if __name__ == "__main__":
    main()
