"""Draws the grey master icons in tools/masters/ (original art) that tools/recolour.py paints.
Blocks, boards, stones, cloth and gems are small 3D shapes, printed as pixels by sculpt.py.
A few are typed: digits 1 to 5 are the material, dark to light; letters are fixed colours. The
weapons, tools and armour come from the finished icons: what differs between two metals is the metal.
A master named shape_material.png is used for that one material (birch bark, ice, gravel).
Only needed again when a shape changes:   python tools/draw_masters.py"""
import json
import math
import os
import random

from PIL import Image

from recolour import GREYS, MASTERS, ROOT
from sculpt import ROCK, WOOD, Solid, box, cylinder, draw, inked

FIXED = {"#": "1d1626", "c": "845230", "d": "ae7845", "e": "d8a66a", "b": "5e3820", "z": "c23a3a", "Z": "7c1f2c", "R": "e2605a", "W": "fbf6ea",
         "g": "8a4a12", "h": "c87a1c", "i": "f0ac2c", "j": "ffd95c", "q": "3e4660", "r": "68728e", "s": "9aa6bc", "t": "ced8e4"}
MASTERPIECES = {
    "nails": ["", ".######", "#554433#", ".######", "..#53#..######", "..#53#.#554433#", "..#53#..######", "..#53#...#53#", "..#53#...#53#", "..#43#...#53#",
              "..#42#...#53#", "...##....#43#", ".........#42#", "..........##"],
    "shovel": ["...........####", "..........#3445#", ".........#34453#", "........#344532#", ".......#4445322#", "........#44322#", ".......#ed322#", "......#edc#2#", ".....#edc#.#", "....#edc#", "..##edc#", ".#eedc#", "#R##c#", "#zz#c#", ".#zZ#", "..##"],
    "arrow": ["...........####", ".........##554#", "........#55432#", ".........##432#", "........#ed#3#", ".......#ed#.#", "......#ed#", ".....#ed#", "....#ed#", ".###ed#", "#zzRd#", "#WzzR#", ".#WzzZ#", "..#WWZ#", "...###"],
    "tunic": ["....###..###", "..##54#..#43##", ".#5544#dd#4433#", "#55444#dc#44332#", "#54444#cd#44332#", "#5444444444332##", ".##44443443332#", "..#4444344332#", "..#eddeedddcb#",
              "..#bcbejhcbbb#", "..#4443444332#", "..#5444344332#", ".#544434443322#", ".#443433433222#", ".##############"],
    "vest": ["...###....###", "..#554#..#443#", ".#55444##44332#", ".#54444#d44332#", ".#5444d#dc4332#", ".#5444dc#d4332#", ".#54444#d44332#", ".#5444d#dc4332#", ".#5444dc#d4332#",
             ".#54444#444332#", ".#bccbejhcbbb##", ".#54444#444332#", ".#54443#443322#", ".#44333#332221#", "..############"],
    "ring": ["", "......####", ".....#5432#", ".....#4432#", "....##4321##", "...#jj#32#ih#", "..#ji#.##.#ih#", ".#ji#......#ih#", ".#ji#......#ih#", ".#ii#......#hh#", ".#ii#......#hg#", "..#ih#....#hg#", "...#ihhhhhhg#", "....########"],
}
FROM_ICONS = {"sword": ("iron_sword", "copper_sword"), "axe": ("iron_axe", "copper_axe"), "pickaxe": ("iron_pickaxe", "gold_pickaxe"),
              "helmet": ("iron_helmet", "gold_helmet"), "chestplate": ("iron_chestplate", "gold_chestplate"), "boots": ("iron_boots", "gold_boots"),
              "ingot": ("gold_ingot", "copper_ingot")}


def light(c):
    return c[0] * 0.3 + c[1] * 0.6 + c[2] * 0.1


def grey(level):
    return (GREYS[level],) * 3 + (255,)


def from_rows(rows):
    img = Image.new("RGBA", (16, 16))
    for y, row in enumerate(rows):
        assert len(row) <= 16, row
        for x, key in enumerate(row):
            if key != ".":
                img.putpixel((x, y), grey(int(key) - 1) if key.isdigit() else tuple(int(FIXED[key][i:i + 2], 16) for i in (0, 2, 4)) + (255,))
    return img


def from_icons(one, other):
    """Grey where two icons of the same shape differ, from their lightest to their darkest colour."""
    out = one.copy()
    spots = [(x, y) for x in range(16) for y in range(16) if one.getpixel((x, y))[3] and one.getpixel((x, y)) != other.getpixel((x, y))]
    shades = [light(one.getpixel(p)) for p in spots]
    low, high = min(shades), max(shades)
    for p, shade in zip(spots, shades):
        out.putpixel(p, grey(round((shade - low) / (high - low) * 4)))
    return out


# --- 3D shapes ----------------------------------------------------------------
GREY = ["%02x%02x%02x" % ((g,) * 3) for g in GREYS]


DARK_ROCK = ["262a3c", "3a4158", "525b74", "6e7890", "929cb2"]


def speck(*at):
    """The same random number from 0 to 1 for the same place."""
    return random.Random(str([math.floor(v) for v in at])).random()


def end_grain(p, radius):
    ring = math.hypot(p[1], p[2])
    return -1.2 if ring > radius - 0.8 else -1.6 if ring < 0.9 else (0.2 if int(ring + 0.3) % 2 else 1.7)


def bark(kind):
    def grain(p, n):
        if abs(n[0]) > 0.9:
            return end_grain(p, 4.6) - 0.4
        turn = math.atan2(p[1], p[2]) * 4
        if kind == "birch":      # pale, with dark dashes across
            return -3.4 if speck(p[0] / 1.3, turn / 2.2, 5) < 0.2 else 0.5
        if kind == "palm":       # rings where leaves have been
            return -1.3 if int(p[0] + 20) % 3 == 0 else 0.3
        if kind == "glowcap":
            return 2.4 if speck(p[0] / 1.5, turn / 2, 3) < 0.2 else -0.5
        return (-1.1 if speck(turn, p[0] / 5, 1) < 0.35 else 0.3) - 0.2
    return grain


def log(kind=""):
    twig = cylinder(5, 1.4, "y", at=(2.6, 4.4, 1.0), turn=(0, 20, -25))
    return draw([cylinder(12.5, 4.6, grain=bark(kind)), twig], (50, 24, 0), GREY)


def lengthwise(seed):
    return lambda p, n: (-0.9 if abs(n[0]) > 0.9 and int(p[1] * 2 + p[2] + 20) % 2 else
                         -0.8 if speck(p[2] / 1.1, p[0] / 5, seed) < 0.3 else 0.15)


def plank():
    boards = [box(14.5, 2.7, 6.4, at=(0.6, -2.6, 0.6), grain=lengthwise(1)), box(14.5, 2.7, 6.4, at=(-0.6, 1.5, -0.6), grain=lengthwise(4))]
    return draw(boards, (40, 36, 0), GREY)


def stick():
    streak = lambda p, n: -0.9 if speck(p[0] / 3, p[1], 7) < 0.3 else 0.2
    return draw([cylinder(16, 1.25, turn=(0, 0, 47), at=(-0.7, 0.4, 0), grain=streak), cylinder(15, 1.15, turn=(0, 0, 24), at=(0.4, -1.6, -2.4), grain=streak),
                 cylinder(4.6, 0.95, turn=(0, 0, 95), at=(-1.7, 1.6, 0.4))], (0, 0, 0), GREY)


def beam():
    def grain(p, n):
        if abs(n[0]) > 0.9:
            ring = max(abs(p[1]), abs(p[2]))
            return 1.2 if ring > 2.5 else -0.9 if ring < 1.0 else 0.0 if ring < 1.9 else 1.9
        return -0.9 if speck(p[1] + p[2], p[0] / 4, 9) < 0.28 else 0.1
    return draw([box(16, 6.6, 6.6, grain=grain)], (50, 30, 0), GREY)


def stone(seed, size, at, ramp=None, flat=0.8):
    """A broken stone: cut by random planes."""
    rng = random.Random(seed)
    sides = [((0, -1, 0), size * 0.62)]
    for k in range(11):
        n = (rng.uniform(-1, 1), rng.uniform(-0.25, 1) * 1.2, rng.uniform(-1, 1))
        sides.append((n, size * rng.uniform(flat, 1.0)))
    sides += [((1, 0.2, 0), size), ((-1, 0.2, 0), size), ((0, 1, 0.1), size * 0.85), ((0, 0.1, 1), size), ((0, 0, -1), size)]
    return Solid(sides, at=at, ramp=ramp, grain=lambda p, n: -0.7 if speck(p[0], p[1], p[2], seed) < 0.12 else 0.1)


def chunk():
    return draw([stone(5, 5.3, (-0.8, 0.6, -1)), stone(11, 3.1, (4.4, -2.2, 3.4)), stone(23, 2.2, (-4.0, -2.6, 4.4))], (0, 26, 0), GREY)


def brick():
    def grain(p, n):
        if n[1] > 0.9 and abs(p[0]) < 3.9 and abs(p[2]) < 1.7:      # the hollow on top
            return -1.5 if p[2] < -0.6 or p[0] < -3.0 else -0.4
        return -0.9 if speck(p[0], p[1], p[2], 3) < 0.13 else 0.1
    return draw([box(12.6, 5.0, 6.8, grain=grain)], (36, 36, 0), GREY)


def slab():
    def paved(p, n):
        if n[1] > 0.9 and (abs(p[0]) < 0.5 or abs(p[2]) < 0.5):
            return -2.0
        return -0.8 if speck(p[0], p[1], p[2], 2) < 0.12 else 0.1
    return draw([box(11, 3.4, 11, grain=paved)], (-45, 38, 0), GREY)


def block(kind=""):
    def grain(p, n):
        top = n[1] > 0.9
        a, b = (p[0], p[2]) if top else (p[0] + p[2], p[1])
        r = speck(a, b, 3 if top else 4)
        if kind == "ice":        # clear, with long shines
            return 1.6 if int(a - b * (1 if top else -1) + 30) % 7 in (0, 1) else -0.1
        if kind == "snow":
            return 0.5 if r > 0.15 else -0.5
        if kind == "sand":       # ripples
            return -0.6 if top and int(a + math.sin(b) + 20) % 3 == 0 else -0.6 if r < 0.12 else 0.2
        if kind == "gravel":     # pebbles
            return (speck(a / 2.1, b / 1.7, 8) - 0.5) * 3.4
        if kind == "clay":       # smooth, cut with a wire
            return -0.5 if not top and int(b + 20) % 4 == 0 else 0.2
        if kind == "mud":        # wet, with shining spots
            return 1.7 if speck(a / 2, b / 1.5, 6) < 0.16 else -0.2
        return -1.1 if r < 0.17 else 1.2 if r > 0.9 else 0.0
    return draw([box(9.4, 8.6, 9.4, grain=grain)], (-45, 33, 0), GREY)


def plate():
    def riveted(p, n):
        if n[1] < 0.9:
            return 0.0
        corner = abs(abs(p[0]) - 3.6) < 0.8 and abs(abs(p[2]) - 3.6) < 0.8
        return -2.4 if corner else 1.0 if -1.2 < p[0] - p[2] < 1.8 else -0.6
    return draw([box(10.4, 1.9, 10.4, at=(0, h, 0), grain=riveted) for h in (-2.3, 1.6)], (-45, 38, 0), GREY)


def ore():
    parts = [stone(9, 5.9, (0, 0, 0), DARK_ROCK, 0.9)]
    for seed, size, at in ((31, 2.5, (-2.7, 2.2, 3.4)), (32, 2.2, (2.6, 0.2, 4.4)), (33, 1.9, (-1.6, -2.4, 5.0)), (34, 1.9, (2.6, 4.0, 1.2))):
        parts.append(stone(seed, size, at))
    return draw(parts, (0, 26, 0), GREY)


def thread():
    wound = lambda p, n: -1.0 if int(p[1] * 1.0 + math.atan2(p[0], p[2]) * 0.8 + 20) % 2 else 0.4
    return draw([cylinder(1.7, 4.9, "y", at=(0, -5, 0), ramp=WOOD), cylinder(8.6, 3.9, "y", grain=wound), cylinder(1.7, 4.9, "y", at=(0, 5, 0), ramp=WOOD),
                 cylinder(0.5, 1.6, "y", at=(0, 5.9, 0), ramp=["1d1626"] * 5)], (0, 30, 0), GREY)


def cloth():
    def rolled(p, n):
        if abs(n[0]) > 0.9:
            return 0.9 if int(math.hypot(p[1], p[2]) * 1.0 + math.atan2(p[1], p[2]) / 6.28 + 9) % 2 else -1.4
        return 0.2
    fold = lambda p, n: (-0.9 if int(p[0] + 20) % 4 == 0 else 0.2) + (-1.2 if p[2] > 3.4 else 0)
    return draw([cylinder(11, 3.4, at=(0, 0.6, -2.4), grain=rolled), box(11, 1.0, 8.4, at=(0, -2.5, 2.4), grain=fold)], (38, 32, 0), GREY, (0, 0.8))


def cut_gem():
    ring = [(math.cos(math.radians(a)), math.sin(math.radians(a))) for a in range(22, 382, 45)]
    sides = [((0, 1, 0), 2.6)] + [((a, 0.95, b), 4.9) for a, b in ring] + [((a, -0.85, b), 4.6) for a, b in ring]
    shine = lambda p, n: (1.0 if n[0] * n[2] > 0.05 else -0.6) if n[1] < 0.9 else (0.6 if p[0] + p[2] < -0.5 else -0.9 if p[0] - p[2] > 1.5 else -0.2)
    return draw([Solid(sides, grain=shine)], (12, 24, 0), GREY, (0, 1.2))


def rough():
    def crystal(x, z, tall, wide, lean):
        ring = [(math.cos(math.radians(a)), math.sin(math.radians(a))) for a in range(0, 360, 60)]
        return Solid([((a, 0, b), wide) for a, b in ring] + [((a, 0.8, b), tall * 0.42 + wide * 0.5) for a, b in ring] + [((0, -1, 0), tall / 2)],
                     at=(x, tall / 2 - 5, z), turn=(20, 0, lean))
    return draw([crystal(0.2, 0, 12, 2.5, 0), crystal(-3.6, 1.4, 8, 1.9, 20), crystal(3.8, 1.2, 8.6, 2.0, -18),
                 stone(3, 3.2, (-3.2, -4.6, 3), ROCK), stone(8, 3.4, (2.4, -4.8, 3.4), ROCK)], (0, 20, 0), GREY, (0, 0.8))


def hide():
    """A pelt lying flat: fur in tufts, lighter where the light falls, a dark line down the back."""
    shape = ["", "..##......##", ".####.##.####", ".############", "..##########", "...#########", "...########", "..#########", "..##########", "..##########",
             ".############", "##############", ".####.##.####", "..##......##"]
    img = Image.new("RGBA", (16, 16))
    inside = {(x + 1, y) for y, row in enumerate(shape) for x, ch in enumerate(row) if ch == "#"}
    for x, y in inside:
        level = 2.6 - (x - 7.5) * 0.09 - (y - 7) * 0.1
        level += 1.1 if (x - 1, y) not in inside or (x, y - 1) not in inside else 0
        level -= 1.2 if (x + 1, y) not in inside or (x, y + 1) not in inside else 0
        level -= 1.2 if x in (7, 8) and 2 < y < 12 and (x + y) % 3 else 0
        level += 0.9 if (x * 2 + y * 3) % 7 == 0 else -0.7 if (x + y * 2) % 5 == 0 else 0
        img.putpixel((x, y), grey(max(0, min(4, round(level)))))
    return img


SCULPTED = {"plank": plank, "stick": stick, "beam": beam, "chunk": chunk, "brick": brick, "slab": slab, "plate": plate, "ore": ore,
            "thread": thread, "cloth": cloth, "gem": cut_gem, "rough": rough, "hide": hide, "log": log, "block": block}
SPECIAL = {"log": (log, ["birch", "palm", "glowcap"]), "block": (block, ["ice", "snow", "sand", "gravel", "clay", "mud"])}


if __name__ == "__main__":
    os.makedirs(MASTERS, exist_ok=True)
    for name, rows in MASTERPIECES.items():
        from_rows(rows).save(os.path.join(MASTERS, name + ".png"))
    for name, make in SCULPTED.items():
        inked(make()).save(os.path.join(MASTERS, name + ".png"))
    for name, (make, kinds) in SPECIAL.items():
        for kind in kinds:
            inked(make(kind)).save(os.path.join(MASTERS, "%s_%s.png" % (name, kind)))
    with open(os.path.join(ROOT, "data", "icons.json"), encoding="utf-8") as f:
        names = json.load(f)
    grid = Image.open(os.path.join(ROOT, "assets", "art", "pack", "icon_grid.png")).convert("RGBA")

    def icon(name):
        x, y = names.index(name) % 16 * 16, names.index(name) // 16 * 16
        return grid.crop((x, y, x + 16, y + 16))
    for name, (one, other) in FROM_ICONS.items():
        from_icons(icon(one), icon(other)).save(os.path.join(MASTERS, name + ".png"))
