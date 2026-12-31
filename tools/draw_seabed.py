"""Draws what lies on the bottom of clear water (3.1). All original, sculpted with sculpt_big.py and
then tinted as if water lay over it.   python tools/draw_seabed.py

Run it after draw_trade.py, and before build_icons.py. Writes
assets/art/seabed.png   32 x 32 px cells, a row for each of ROWS, 4 steps of swaying across
assets/art/shoal.png    pale sand under water: the shapes of the deep patches in water.png (row 1 + mask)
assets/art/sunken.png   96 x 80 px cells: three wrecks
tools/icons/            seaweed, dried_seaweed, shell, coral, pearl, pearl_ring"""
import math
import os
from concurrent.futures import ProcessPoolExecutor

from PIL import Image, ImageDraw

from draw_greenhouse import icon_of
from draw_places import GOLD, IRON, PALE, ROCK, WOOD
from draw_trade import LINEN
from sculpt_big import Sculpture, grain, planks, ramp, rings, spin

ART, ICONS = os.path.join("assets", "art"), os.path.join("tools", "icons")
KELP = ramp("12302c 1f5038 347440 58984a 8cbc58 c4dc80")
GRASS = ramp("103430 1c5c48 2c8458 50a868 88cc80 c4eca4")
POND = ramp("1a3018 2c5024 46742c 6c9c38 9cc454 d0e48c")
REDC = ramp("4c1430 8c2440 c83c50 ec6460 fc9880 ffd0b0")
PINK = ramp("50204c 8c3470 c85494 ec80b0 fcb0cc ffe0e8")
SUN = ramp("5c2c1c 98501c d08028 f0ac44 fcd078 fff0b8")
LILAC = ramp("2c2050 4c3c88 7460b8 a088dc c8b4f4 ece0ff")
SHELL = ramp("5c3c44 9c6c68 d0a08c ecc8ac fce8d0 fffaf0")
PEARL = ramp("545878 8088a8 b0b8d0 d8dcec f0f0fa ffffff")
CLAY = ramp("402018 74382a a85a3c d08058 eca880 fcd4b0")
WATER = (44, 112, 188)
FRAMES, CELL = 4, 32
ROWS = ["seaweed 1", "seaweed 2", "kelp 1", "kelp 2", "coral 1", "coral 2", "coral 3", "shell 1", "shell 2", "clam", "starfish",
        "pebbles 1", "pebbles 2", "rock", "ripples 1", "ripples 2", "pond weed 1", "pond weed 2", "jar",
        "sponge", "fan", "sunken chest", "vent"]   # these four only a diver finds (D-147)


def blade(s, x, y, high, lean, phase, colours, thick=1.5, leaves=False):
    """A stalk that sways."""
    points = []
    n = 5
    for i in range(n + 1):
        u = i / n
        points.append((x + lean * u + math.sin(phase + u * 2.6) * 2.4 * u, y, high * u))
    s.tube(points, thick, thick * 0.45, colours, grain(0.06))
    if leaves:
        for i in range(1, n + 1):
            a = points[i]
            k = 1 if i % 2 else -1
            s.tube([a, (a[0] + k * 3.4, a[1] + 0.4, a[2] + 1.4), (a[0] + k * 5.0, a[1] + 0.6, a[2] + 0.2)], 1.25, 0.4, colours)


def thing(s, name, phase):
    kind, _, number = name.partition(" ") if name[-1].isdigit() and not name.startswith("pond") else (name, "", "")
    if name.startswith("pond"):
        many = ((-6, 0, 11, -3), (-2, 2, 15, 0), (3, 0, 13, 2), (7, 2, 9, 4)) if name.endswith("1") else ((-4, 1, 9, -4), (0, 0, 12, 1), (5, 2, 10, 3))
        for i, (x, y, high, lean) in enumerate(many):
            blade(s, x, y, high, lean, phase + i, POND, 1.1, True)
    elif kind == "seaweed":
        many = ((-7, 0, 9, -4), (-4, 2, 13, -2), (-1, 0, 15, 0), (2, 3, 11, 1), (5, 1, 14, 3), (8, 2, 8, 5)) if number == "1" else ((-5, 2, 9, -4), (-2, 0, 12, -2), (1, 3, 9, 1), (4, 1, 12, 3))
        for i, (x, y, high, lean) in enumerate(many):
            blade(s, x, y, high, lean, phase + i * 0.8, GRASS, 1.5)
    elif kind == "kelp":
        many = ((-5, 1, 21, -2), (1, 0, 24, 1), (6, 2, 17, 3)) if number == "1" else ((-3, 0, 20, -2), (4, 2, 23, 2))
        for i, (x, y, high, lean) in enumerate(many):
            blade(s, x, y, high, lean, phase + i, KELP, 1.4, True)
    elif name == "coral 1":                                     # a branching one
        s.ball((0, 0, 1), (6, 5, 2.4), REDC, look=grain(0.1))
        for x, z, a, b in ((-1, 12, -8, 14), (1, 14, 1, 17), (1, 11, 8, 13), (-2, 8, -9, 7), (2, 7, 10, 7)):
            s.tube([(x * 0.6, 0, 1), (x + a * 0.3, 0.4, z * 0.55), (a, 0.8, b)], 2.0, 1.3, REDC, grain(0.1)); s.ball((a, 0.8, b), 1.8, REDC)
    elif name == "coral 2":                                     # round heads with folds
        for x, y, r, c in ((-5, 0, 6.4, SUN), (5, 1, 5.2, PINK), (0, 5, 4.2, SUN)):
            s.ball((x, y, r * 0.45), (r, r * 0.9, r * 0.85), c, look=lambda q: 0.16 * _folds(q))
    elif name == "coral 3":                                     # tubes
        for x, y, h, r in ((-6, 0, 9, 2.6), (-1, -2, 14, 3.0), (5, 0, 11, 2.7), (1, 4, 6, 2.4), (8, 4, 5, 2.0)):
            s.drum((x, y, 0), r * 0.8, r, h, LILAC, rings(3, 2, 0.1)); s.drum((x, y, h - 0.4), r * 0.6, r * 0.6, 0.8, ramp("1c1434 1c1434 2c2050 2c2050 3c3068 3c3068"))
    elif kind == "shell":
        spots = ((-3, 1, -20, 5.0), (6, 4, 30, 3.4)) if number == "1" else ((1, 1, 15, 4.4), (-7, 5, -35, 3.0), (7, 7, 60, 2.6))
        for x, y, turn, r in spots:
            scallop(s, x, y, turn, r, SHELL if number == "1" or x > 0 else PINK)
    elif kind == "clam":
        s.ball((0, 1, 2.6), (9, 6.4, 3.6), LILAC, look=lambda q: 0.18 * _fan(q)); s.ball((0, 3, 4.4), (7.4, 4.4, 2.0), PINK)
        s.ball((0, -2.4, 8.6), (9.4, 3.4, 6.4), LILAC, look=lambda q: 0.18 * _fan(q)); s.ball((0, 4.2, 6.6), 2.3, PEARL)
    elif kind == "starfish":
        for i in range(5):
            a = i / 5 * math.tau - 1.4
            s.tube([(0, 0, 1.6), (math.cos(a) * 7.4, math.sin(a) * 7.4, 0.9)], 2.5, 1.1, SUN, grain(0.14, 2))
        s.ball((0, 0, 1.8), 2.8, SUN, look=grain(0.14, 2))
    elif kind == "pebbles":
        for x, y, r in ((-7, 1, 2.6), (-1, 4, 2.0), (4, -1, 3.0), (8, 4, 1.8), (-4, -4, 1.7)) if number == "1" else ((-5, 3, 2.2), (0, 0, 2.8), (6, 3, 2.1)):
            s.ball((x, y, r * 0.4), (r * 1.2, r, r * 0.8), ROCK, look=grain(0.08))
    elif kind == "rock":
        for x, y, r in ((-4, 0, 6.4), (5, 2, 4.8), (0, 5, 3.2)):
            s.ball((x, y, r * 0.5), (r * 1.15, r, r * 0.95), ROCK, look=grain(0.12, 3))
        for i, x in enumerate((-7, -4, 3)):
            blade(s, x, 1, 9 - i, -1 + i, phase + i, GRASS, 1.0)
    elif kind == "jar":
        s.drum((-1, 0, 4), 3.4, 5.4, 6, CLAY, rings(3, 2, 0.1), turn=spin(0, 65, 0)); s.ball((4.6, 0.6, 6), (5.4, 4.6, 4.8), CLAY, look=grain(0.06)); s.ring((-3.4, 0.2, 3.4), 3.0, 1.0, CLAY, spin(0, 65, 0))
        blade(s, 9, 3, 8, 2, phase, GRASS, 1.0); s.ball((-7, 4, 0.8), (3, 2, 1.0), SHELL)
    elif kind == "sponge":
        for x, y, h, r in ((-6, 1, 7, 3.4), (0, -1, 11, 4.0), (6, 2, 6, 3.2)):
            s.drum((x, y, 0), r * 0.75, r, h, SUN, lambda q: 0.2 * _holes(q)); s.drum((x, y, h - 0.5), r * 0.55, r * 0.5, 0.9, ramp("3c1c14 4c2418 5c2c1c 70381c 884820 98501c"))
    elif kind == "fan":
        for i in range(9):                                       # one flat fan, a little bent by the water
            a = (i - 4) * 0.27 + math.sin(phase) * 0.05
            tip = (math.sin(a) * 11 + math.sin(phase) * 0.8, 0.4, math.cos(a) * 17)
            s.tube([(0, 0, 1), (tip[0] * 0.45, 0.2, tip[2] * 0.55), tip], 1.3, 0.75, PINK, grain(0.1))
        for r in (7.5, 12.0):
            s.tube([(math.sin((i - 4) * 0.27) * r * 0.7, 0.6, math.cos((i - 4) * 0.27) * r) for i in range(9)], 0.7, 0.7, PINK)
        s.ball((0, 1, 0.8), (3.4, 2.6, 1.6), ROCK, look=grain(0.1))
    elif kind == "sunken chest":
        chest(s, 0, 0); s.ball((-9, 3, 0.8), (3.4, 2.4, 1.2), GOLD, look=grain(0.16, 2)); blade(s, 10, -1, 9, 2, phase, GRASS, 1.1); blade(s, -9, -2, 7, -2, phase + 1, GRASS, 1.0)
    elif kind == "vent":
        for x, y, r in ((-5, 1, 4.0), (5, 1, 3.8), (0, -3, 3.6), (-1, 4, 2.8)):
            s.ball((x, y, r * 0.4), (r * 1.15, r, r * 0.8), ROCK, look=grain(0.12, 3))


def _folds(q):
    import numpy as np
    return np.sign(np.sin(q[0] * 1.9 + np.sin(q[1] * 1.3) * 1.6 + q[2] * 0.6)) * 1.0


def _holes(q):
    import numpy as np
    return np.sign(np.sin(q[0] * 2.3 + q[1]) * np.sin(q[2] * 2.1) + 0.35)


def _fan(q):
    import numpy as np
    return np.sign(np.sin(np.arctan2(q[0], q[2] + 5.0) * 13))


def scallop(s, x, y, turn, r, colours):
    t = spin(turn)
    import numpy as np
    look = lambda q: 0.16 * np.sign(np.sin(np.arctan2(q[0], q[1] + r) * 11))
    s.ball((x, y, 0.8), (r, r * 0.9, r * 0.42), colours, t, look)
    p = t @ (0, -r * 0.9, 0)
    s.box((x + p[0], y + p[1], 0.8), (r * 0.9, r * 0.4, 1.4), colours, t)


def ripples(name):
    """Lines of sand."""
    img = Image.new("RGBA", (CELL, CELL))
    lines = ((7, 9, 14), (5, 14, 10), (13, 18, 13)) if name.endswith("1") else ((10, 11, 12), (6, 17, 11))
    for x, y, n in lines:
        for i in range(n):
            up = round(math.sin(i / n * math.pi) * 1.6)
            fade = min(i, n - 1 - i) < 2
            img.putpixel((x + i, y - up), (236, 226, 190, 70 if fade else 125)); img.putpixel((x + i, y - up + 1), (30, 84, 150, 50 if fade else 90))
    return img


def wet(img, much=0.36, solid=0.92):
    """As seen through water: bluer, softer, and with a dark blue instead of a black line around it."""
    out = img.copy()
    for y in range(img.height):
        for x in range(img.width):
            r, g, b, a = img.getpixel((x, y))
            if a == 0:
                continue
            k = much + (0.26 if r + g + b < 170 else 0.0)
            out.putpixel((x, y), tuple(round(c * (1 - k) + w * k) for c, w in zip((r, g, b), WATER)) + (round(a * solid),))
    return out


def picture(job):
    name, frame = job
    if name.startswith("ripples"):
        return ripples(name)
    s = Sculpture(CELL, CELL, (CELL / 2, 23))
    thing(s, name, frame / FRAMES * math.tau)
    img = wet(s.print())
    return bubbles(img, frame) if name == "vent" else img


def bubbles(img, frame):
    """Rising from the middle of a vent, one after the other."""
    draw = ImageDraw.Draw(img)
    for i in range(3):
        up = ((frame + i * FRAMES / 3) / FRAMES) % 1.0
        x, y, r = 16 + round(math.sin(i * 2.1 + up * 5) * 2.4), round(20 - up * 17), 1 + (i + 1) % 2 + (up > 0.5)
        draw.ellipse((x - r, y - r, x + r, y + r), (150, 214, 240, 120), (214, 244, 255, 230))
        img.putpixel((x - (r > 1), y - (r > 1)), (255, 255, 255, 255))
    return img


def ribs(s, x0, x1, y, wide, high, gone=()):
    n = 6
    for i in range(n):
        if i in gone:
            continue
        x = x0 + (x1 - x0) * i / (n - 1)
        w = wide * (1 - 0.35 * abs(i / (n - 1) - 0.45) * 2)
        for k in (-1, 1):
            s.tube([(x, y, 1), (x, y + k * w * 0.8, 3), (x, y + k * w, high * (0.6 if k > 0 else 1.0))], 1.7, 1.1, WOOD, grain(0.1))


def sunken(n):
    s = Sculpture(96, 80, (48, 56))
    if n == 0:                                                   # on its side, planks and ribs
        s.tube([(-38, 0, 2), (0, 0, 1), (36, 0, 3), (42, 0, 14)], 2.6, 2.0, WOOD, grain(0.1))
        ribs(s, -32, 32, 0, 14, 15, (4,))
        s.box((-14, -12, 9), (38, 2, 9), WOOD, spin(0, 0, 14), planks(3, 2, 0, 0.12)); s.box((14, 12, 4), (34, 2, 6), WOOD, spin(3, 0, -20), planks(3, 2, 0, 0.12))
        s.tube([(4, -2, 2), (-10, 14, 5), (-26, 22, 3)], 2.0, 1.5, PALE, grain(0.08)); chest(s, -4, 4)
    elif n == 1:                                                 # the bow, standing up, and a mast
        s.box((-12, 0, 5), (44, 24, 9), WOOD, spin(8, 0, 6), planks(4, 2, 0, 0.12)); s.box((-12, 0, 9.6), (38, 18, 1.4), PALE, spin(8, 0, 6), planks(4, 1, 0, 0.12))
        s.tube([(8, -2, 6), (20, -4, 10), (26, -4, 20)], 3.6, 1.6, WOOD, grain(0.1))
        s.tube([(-14, 0, 10), (-6, -4, 30), (2, -6, 42)], 2.0, 1.4, PALE, grain(0.08)); s.tube([(-16, -6, 31), (8, -2, 35)], 1.1, 1.0, PALE)
        for i in range(4):
            s.box((-11 + i * 5, -4, 27 - (i % 2) * 2), (5, 0.9, 9 - i), LINEN)
        s.box((-26, 13, 2), (18, 3, 2), PALE, spin(24)); chest(s, 24, 12)
    else:                                                        # broken in two
        ribs(s, -36, -8, -4, 13, 13, (5,)); ribs(s, 10, 38, 6, 12, 12, (0, 1))
        s.tube([(-40, -4, 12), (-36, -4, 3), (-6, -4, 1)], 2.4, 1.8, WOOD, grain(0.1)); s.tube([(10, 6, 1), (40, 6, 2)], 2.2, 1.6, WOOD, grain(0.1))
        s.box((-22, -14, 7), (30, 2, 8), WOOD, spin(0, 0, 16), planks(3, 2, 0, 0.12)); s.box((26, 17, 3), (24, 2, 5), WOOD, spin(-6, 0, -20), planks(3, 2, 0, 0.12))
        s.tube([(-2, 14, 1), (12, 20, 1)], 1.6, 1.4, PALE); s.ring((-6, 12, 2), 4.4, 1.2, IRON); chest(s, 2, 2)
    for x, y, c in ((-30, 14, GRASS), (30, -8, GRASS), (-2, -14, KELP)):
        for i in range(3):
            blade(s, x + i * 3 - 3, y, 11 + i % 2 * 4, i * 2 - 2, i + x, c, 1.4)
    s.ball((36, 18, 1.4), (5, 4, 3), REDC, look=grain(0.12, 2)); s.ball((-38, 8, 1.4), (4, 3.4, 2.6), SUN, look=grain(0.12, 2))
    return wet(s.print(), 0.28)


def chest(s, x, y):
    s.box((x, y, 4), (13, 9, 7), WOOD, spin(8), planks(3, 2, 0, 0.1)); s.box((x, y, 8.6), (13.6, 9.6, 3), PALE, spin(8), planks(4, 0, 0, 0.1), soft=1.2)
    s.box((x, y + 4.8, 6), (3, 1.4, 4), GOLD, spin(8)); s.ball((x + 9, y + 3, 1), (2.2, 1.8, 1), GOLD)


def shoal():
    """The shapes of water.png's deep patches, filled with sand you see through the water."""
    water = Image.open(os.path.join(ART, "water.png")).convert("RGBA")
    out = Image.new("RGBA", water.size)
    for y in range(16, water.height):
        for x in range(water.width):
            if water.getpixel((x, y))[3] > 0:
                u, v = x % 16, y % 16
                line = (v + (1 if (u + v * 3) % 16 < 6 else 0)) % 8 == 3 and (u * 3 + v) % 16 < 9
                out.putpixel((x, y), (206, 226, 196, 105) if line else (150, 214, 206, 78))
    out.save(os.path.join(ART, "shoal.png"))


def icons():
    def make(name, draw):
        s = Sculpture(48, 48, (24, 38))
        draw(s)
        icon_of(s.print()).save(os.path.join(ICONS, name + ".png"))

    def weed(colours, lean):
        def draw(s):
            for i, (x, high) in enumerate(((-9, 20), (-3, 30), (4, 26), (10, 17))):
                blade(s, x * 0.6, i % 2, high, x * lean, i, colours, 3.4)
        return draw
    make("seaweed", weed(GRASS, 0.7))

    def dried(s):
        for i in range(4):
            s.box((0, 0, 4 + i * 6), (28 - i % 2 * 3, 12, 5), KELP, spin(i * 5 - 8), grain(0.16, 2), soft=1.6)
        s.box((0, 0.6, 13), (6, 13.4, 25), SUN, None, grain(0.06), soft=1.0)
    make("dried_seaweed", dried)

    def shell(s):
        import numpy as np
        s.ball((0, 0, 17), (16, 6, 15), SHELL, look=lambda q: 0.2 * np.sign(np.sin(np.arctan2(q[0], q[2] + 15) * 11)))
        s.box((0, 1, 3), (14, 6, 6), PINK, soft=1.5)
    make("shell", shell)

    def coral(s):
        s.ball((0, 0, 3), (11, 7, 4.4), REDC)
        for a, b, c in ((-14, 24, 13), (0, 33, 17), (14, 26, 13), (-7, 30, 18), (9, 15, 8)):
            s.tube([(0, 0, 3), (a * 0.35, 0.6, c), (a, 1, b)], 3.8, 2.8, REDC)
    make("coral", coral)
    make("pearl", lambda s: s.ball((0, 0, 15), 12.5, PEARL))

    def ring(s):
        s.ring((0, 0, 13), 10.5, 2.7, GOLD, spin(roll=90)); s.ball((0, 1, 28), 7.4, PEARL); s.box((0, 0, 22), (10, 6, 3.4), GOLD)
    make("pearl_ring", ring)


def main():
    sheet = Image.new("RGBA", (CELL * FRAMES, CELL * len(ROWS)))
    jobs = [(name, frame) for name in ROWS for frame in range(FRAMES)]
    with ProcessPoolExecutor(4) as pool:
        wrecks = pool.map(sunken, range(3))
        for (name, frame), img in zip(jobs, pool.map(picture, jobs)):
            sheet.paste(img, (frame * CELL, ROWS.index(name) * CELL))
        big = Image.new("RGBA", (96 * 3, 80))
        for i, img in enumerate(wrecks):
            big.paste(img, (i * 96, 0))
    sheet.save(os.path.join(ART, "seabed.png"))
    big.save(os.path.join(ART, "sunken.png"))
    shoal()
    icons()
    print(len(ROWS), "things on the seabed, 3 wrecks, 6 icons")


if __name__ == "__main__":
    main()
