"""Draws the Core, the level below the Deeps (level -3, D-165). All original.

Usage (from the project folder):   python tools/draw_core.py      Requires Pillow and numpy.
Run it after draw_rock.py, draw_regions.py and draw_isles.py (ground.png), before draw_cracks.py and
build_icons.py. The magma fields come first and have sheets of their own, the other two share one:
  assets/art/pack/core_rock.png, core_region_rock.png   the layout of cave_rock.png
  assets/art/ground.png              row 19, the ash of the magma fields
  assets/art/core_region_floor.png   the layout of a row of ground.png
  assets/art/region_decor.png        three more rows, below those of the Deeps
  assets/art/pack/veins.png, ore_glow.png   the two ores that are only found here
  assets/art/magma.png               16 px cells, the shape of a pool. Columns: which of N, E, S, W are magma
                                     too; rows: NE, SE, SW, NW. Red: how far from the shore. magma.gdshader paints it
  assets/art/core_things.png         48 x 64 px cells, the tile is the 16 px square at (16, 46): two glowing
                                     rocks, two spires of obsidian, an engine, a press, a lamp, a heap of scrap,
                                     the shaft down to here
  tools/icons/                       obsidian, old_gear, machine_heart
"""
import math
import os
import random
from multiprocessing import Pool

from PIL import Image

import draw_regions
import draw_rock
from draw_holes import hexed, pick, rnd
from draw_places import BRONZE, FIRE, IRON, RUST, SOOT
from draw_regions import OUT, ring
from draw_rock import CELL, EXTRA, GLOW, HIGH, WIDE, nearest, points, soft
import generate_art
from generate_art import T, terrain_rows
from sculpt_big import Sculpture, grain, ramp, rings, spin

ICONS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "icons")
NAMES = ["magma", "obsidian", "foundry"]
FIRST = 18           # rows of ground.png above ours
VEINS = 11           # rows of veins.png above ours
GLASS = ramp("07050e 120d22 211a3c 372d60 6a5ca6 e0d6ff")
HOT = ramp("3a0f12 86200f c8420f ee7418 ffb03a ffe48c")
METALS = [hexed("082c30", "125250", "24897e", "58c8b0", "c4fae2"),           # adamant
          hexed("200c3a", "451d70", "7434a8", "ab62d8", "ecb8fc")]           # nightsteel

draw_regions.ROCK.update({
    "magma": hexed("120b10", "241619", "3c2425", "583632", "7a4e44", "a06e5c", "cf9d80"),
    "obsidian": hexed("08060f", "130f22", "231c3c", "392f5e", "5a4d8c", "8f82c4", "e4dcff"),
    "foundry": hexed("141318", "25252d", "3a3a44", "555560", "757580", "9c9aa0", "ccc8c4"),
})
draw_regions.MORE.update({
    "magma": hexed("5c1612", "a8300f", "ec6a1c", "ffb03c", "ffe690", "7a4e44"),
    "obsidian": hexed("231c3c", "5a4d8c", "a89ae0", "f4f0ff", "7a3c8c"),
    "foundry": hexed("3a2418", "6e4526", "a8743a", "dcae64", "f6e0a4", "14161c", "ec7a2c", "ffc860"),
})

PLATES, COLUMNS = points(6, 4, 1211), points(9, 1, 1221, high=14)


def magma_top(wx, wy, d):
    """Cooled plates. Here and there the gap between two still glows."""
    gap, dx, dy, r = nearest(wx, wy, PLATES, 1.0, 0.85, HIGH)
    if gap < 1.1:
        return EXTRA + (3 if gap < 0.5 else 2) if soft(wx, wy, 1231, 8) > 0.6 and d < 13 else 0.9
    tone = 3.3 - 1.9 * min(1, max(0, d - 2) / 11) + (r - 0.5) * 1.1 - 0.13 * dx - 0.17 * dy + (rnd(wx % WIDE, wy % HIGH, 7) - 0.5) * 0.7
    return tone + (0.8 if gap < 2.1 and dx + dy < 0 else 0)


def magma_face(wx, down):
    """Columns with a run of lava in some of the gaps."""
    gap, dx, dy, r = nearest(wx, 0, COLUMNS, 1.0, 99, 0)
    if gap < 1.0:
        hot = rnd(int(wx % WIDE) // 5, 1241)
        if hot > 0.5 and down > 2 + 5 * (1 - hot):
            return EXTRA + (3 if gap < 0.45 else 2 if down < 11 else 1)
        return 0.8
    tone = 4.3 - 0.15 * down + (r - 0.5) * 1.3 - 0.35 * dx + (rnd(wx % WIDE, down, 8) - 0.5) * 0.7
    if (down + int(r * 11)) % 7 == 0:
        tone -= 1.1
    return tone - max(0, 2 - down)


SHARDS, BREAKS = points(4, 3, 1311), points(7, 1, 1321, high=14)


def obsidian_top(wx, wy, d):
    """Glass: big dark faces, each with one clean streak of light."""
    gap, dx, dy, r = nearest(wx, wy, SHARDS, 1.0, 0.8, HIGH)
    tone = 2.8 - 1.5 * min(1, max(0, d - 2) / 10) + (r - 0.5) * 1.2
    if gap < 0.9:
        return tone + (2.2 if dx + dy < 0 else -1.4)
    shine = (dx - dy * 0.6 + r * 4) % 11
    if shine < 1.4 and d < 12:
        tone += 1.6
    return tone + (0.5 if dx * 0.7 + dy < -1 else -0.2)


def obsidian_face(wx, down):
    """Broken into curved shells, as glass breaks."""
    gap, dx, dy, r = nearest(wx, 0, BREAKS, 1.0, 99, 0)
    if gap < 0.9:
        return 0.7
    bow = math.hypot(dx, down - 2 - 9 * r)
    tone = 3.5 - 0.11 * down + (1.1 if dx < -1 else -0.9 if dx > 1.5 else 0) + (r - 0.5)
    if bow % 4.2 < 0.9:
        tone += 1.5 if dx < 1 else 0.5
    return tone - max(0, 2 - down)


def foundry_top(wx, wy, d):
    """Plates of iron with rivets at their corners."""
    row = int(wy // 16)
    x, y = (wx + row * 8) % 16, wy % 16
    r = rnd(int(((wx + row * 8) % WIDE) // 16), row % 2, 1411)
    if x < 1 or y < 1:
        return 0.9
    if x in (3, 13) and y in (3, 13) and d < 14:
        return EXTRA + 3
    if (x in (4, 14) and y in (3, 13)) or (x in (3, 13) and y in (4, 14)):
        return 1.2
    tone = 3.3 - 1.6 * min(1, max(0, d - 2) / 11) + (r - 0.5) * 0.9 + (soft(wx, wy, 1421, 4) - 0.5) * 1.0
    if soft(wx, wy, 1431, 8) > 0.68 and d < 11:                # rust
        return EXTRA + (1 if rnd(wx % WIDE, wy % HIGH, 9) > 0.45 else 0)
    return tone + (0.9 if x < 2 or y < 2 else 0)


def foundry_face(wx, down):
    """Two brass pipes, a grating and lights that never went out."""
    x = wx % 32
    if down < 2:
        return 4.6 - 1.8 * down
    if 3 <= down <= 5 or 11 <= down <= 12:                    # pipes, with a flange now and then
        first = 3 if down < 7 else 11
        if (wx + first * 3) % 21 < 3:
            return EXTRA + (4 if down == first else 2)
        return EXTRA + ((3, 2, 1)[down - first] if first == 3 else (2, 0)[down - first])
    if 7 <= down <= 9 and 6 <= x < 20:                         # the grating
        return EXTRA + 5 if x % 2 else 3.4 - (down - 7) * 0.5
    if 7 <= down <= 9 and x in (25, 26, 27):
        return 1.0 if down == 9 and x == 25 else EXTRA + (7 if x == 26 and down < 9 else 6)
    tone = 3.4 - 0.12 * down + (soft(wx, down, 1441, 4) - 0.5) * 1.2
    return tone - (1.6 if down in (6, 10, 13) else 0)


draw_regions.LOOK.update({"magma": (magma_top, magma_face), "obsidian": (obsidian_top, obsidian_face), "foundry": (foundry_top, foundry_face)})


def rock_of(name):           # of this file, so that the other processes know our colours too
    return draw_regions.rock_of(name)


# --- Floor -------------------------------------------------------------------------------------

FLOOR = {
    "magma": hexed("2b1e22", "3a2a2d", "4b3839", "5e4947", "7e665e"),
    "obsidian": hexed("1b172e", "26203e", "332b52", "43396a", "695c98"),
    "foundry": hexed("222229", "313139", "42424b", "55545d", "7a7779"),
}


def floor_tile(name, v):
    img = Image.new("RGBA", (T, T))
    spots = [(rnd(i, v, 1501) * T, rnd(i, v, 1502) * T, rnd(i, v, 1503)) for i in range(4 if name == "obsidian" else 6)]
    wrap = lambda d: (d + T / 2) % T - T / 2
    for x in range(T):
        for y in range(T):
            near = sorted((math.hypot(wrap(x - a), wrap(y - b) * 1.2), r, wrap(x - a), wrap(y - b)) for a, b, r in spots)
            gap, r, dx, dy = near[1][0] - near[0][0], near[0][1], near[0][2], near[0][3]
            grained = rnd(x, y, v + 50) - 0.5
            if name == "magma":                                # ash over cracked ground
                tone = 2.0 + (r - 0.5) * 0.7 + grained * 0.9 - (0.9 if gap < 0.8 else 0) + (0.5 if 0.8 <= gap < 1.7 and dx + dy < 0 else 0)
            elif name == "obsidian":
                tone = 1.9 + (r - 0.5) * 0.9 + (0.9 if gap < 0.8 and dx + dy < 0 else -0.7 if gap < 0.8 else 0) + (0.8 if (x + y * 2 + int(r * 9)) % 15 == 0 else 0)
            else:                                              # plates to walk on, with a raised pattern
                tone = 2.0 + (rnd(x // 16, y // 16, v + 60) - 0.5) * 0.5 + grained * 0.35
                i, j = x % 4, y % 4
                if (x // 4 + y // 4) % 2 and i == j and i in (1, 2):
                    tone += 1.2
                elif (x // 4 + y // 4) % 2 and (i, j) in ((1, 2), (2, 3)):
                    tone -= 0.7
                elif not (x // 4 + y // 4) % 2 and i + j == 3 and i in (1, 2):
                    tone += 0.9
                if x == 0 or y == 0:
                    tone = 0.3
                elif v % 3 == 1 and soft(x, y, 1511 + v, 4) > 0.7:
                    tone -= 0.8
            img.putpixel((x, y), tuple(pick(FLOOR[name], max(0, min(4, tone)))[:3]) + (255,))
    return img


def ground():
    path = os.path.join(OUT, "ground.png")
    generate_art.detailed = lambda level, v, picture: picture        # its pebbles are violet
    old = Image.open(path).convert("RGBA").crop((0, 0, 56 * T, FIRST * T))
    ours = terrain_rows([[floor_tile("magma", v) for v in range(8)]], 16)   # the edges of the floor of the Deeps
    done = Image.new("RGBA", (old.width, old.height + T))
    done.paste(old, (0, 0))
    done.paste(ours, (0, old.height))
    done.save(path)
    terrain_rows([[floor_tile(name, v) for v in range(8)] for name in NAMES[1:]], 15).save(os.path.join(OUT, "core_region_floor.png"))


THINGS = {
    "magma": [["..55....", ".5525.5.", "55325552", ".5235525", "..55.55."],
              ["....3...", "..2.2.3.", ".52525..", "5255525.", ".55555.."],
              ["5...", ".55.", "5325", ".552", "..5."],
              [".555..", "552555", "525535", ".5555.", "..55.."]],
    "obsidian": [["...3....", "..32....", "..321.3.", "3.321.32", "321013.1", ".0000000"],
                 ["..33...", ".3211..", "321110.", ".11100.", "..000.."],
                 ["3..2...", ".2...1.", "...32..", ".1.10.."],
                 ["..3...", ".321..", ".3210.", ".3210.", "..10.."]],
    "foundry": [["..3.3...", ".34443..", "33...43.", ".3.5.3..", "33...32.", ".22222..", "..2.2..."],
                ["33333333", "22222211", "0......0"],
                ["55...", ".55..", "..555", "...55"],
                [".33.", "3443", "3443", ".22."]],
}


def decor():
    path = os.path.join(OUT, "region_decor.png")
    above = 16 * (len(draw_regions.REGIONS) + 1 + len(draw_regions.DEEPS))
    old = Image.open(path).convert("RGBA").crop((0, 0, 128, above))
    sheet = Image.new("RGBA", (128, above + 16 * len(NAMES)))
    sheet.paste(old, (0, 0))
    for row, name in enumerate(NAMES):
        for v in range(8):
            cell = Image.new("RGBA", (16, 16))
            rows = THINGS[name][v % 4]
            wide = max(map(len, rows))
            if v > 3:                                          # the same, seen from the other side
                rows = [r.ljust(wide, ".")[::-1] for r in rows]
            draw_regions.stamp(cell, (16 - wide) // 2 + (v % 3) - 1, (16 - len(rows)) // 2 + (v % 2), rows, draw_regions.MORE[name])
            for x in range(15, -1, -1):
                for y in range(15, -1, -1):
                    if cell.getpixel((x, y))[3] == 0 and x and y and cell.getpixel((x - 1, y - 1))[3] == 255:
                        cell.putpixel((x, y), (13, 10, 31, 70))
            sheet.paste(cell, (v * 16, above + row * 16))
    sheet.save(path)


def veins():
    path = os.path.join(OUT, "pack", "veins.png")
    sheet = Image.new("RGBA", (CELL * 6, CELL * (VEINS + len(METALS))))
    sheet.paste(Image.open(path).convert("RGBA").crop((0, 0, CELL * 6, CELL * VEINS)), (0, 0))
    lit_path = os.path.join(OUT, "pack", "ore_glow.png")
    lit = Image.new("RGBA", (GLOW * (VEINS + len(METALS)), GLOW))
    lit.paste(Image.open(lit_path).convert("RGBA").crop((0, 0, GLOW * VEINS, GLOW)), (0, 0))
    for i, tones in enumerate(METALS):
        ore = VEINS + i
        for col in range(6):
            cell = Image.new("RGBA", (CELL, CELL))
            put = lambda x, y, c: cell.putpixel((x, y), tuple(c[:3]) + (255,)) if 4 <= x < 20 and 2 <= y < 24 else None
            draw_rock.seams(put, tones, 16 if col < 2 else 15, ore, col)
            sheet.paste(cell, (col * CELL, ore * CELL))
        for x in range(GLOW):
            for y in range(GLOW):
                light = 1 - math.hypot(x - 39.5, y - 39.5) / 34
                step = int(max(0, light) ** 1.4 * 5 + (((x + y) % 2) * 0.5 + 0.25)) / 5
                if light > 0 and step > 0:
                    lit.putpixel((ore * GLOW + x, y), tuple(tones[3][:3]) + (int(80 * step),))
    sheet.save(path)
    lit.save(lit_path)


# --- Magma -------------------------------------------------------------------------------------

def magma():
    """Only the shape: alpha where the pool is, red for the distance to its shore (16 a pixel), green
    where the shore is above it, so that it throws a shadow on the pool."""
    sheet = Image.new("RGBA", (16 * T, 16 * T))
    for mask in range(16):
        for corners in range(16):
            for x in range(T):
                for y in range(T):
                    far = [99.0] * 4                           # N, E, S, W
                    wave = lambda at, k: 1.2 * math.sin(at * math.tau / 16 + k) + 0.7 * math.sin(at * math.tau / 8 + k * 2)
                    if not mask & 1: far[0] = y - 2.2 - wave(x, 1)
                    if not mask & 2: far[1] = 13.0 - x - wave(y, 2)
                    if not mask & 4: far[2] = 13.0 - y - wave(x, 3)
                    if not mask & 8: far[3] = x - 2.0 - wave(y, 4)
                    for a, b in ((0, 1), (0, 3), (2, 1), (2, 3)):
                        if far[a] < 6 and far[b] < 6:
                            far[a] = far[b] = 6 - math.hypot(6 - far[a], 6 - far[b])
                    d = min(far)
                    for bit, a, b, cx, cy in ((8, 1, 8, -0.5, -0.5), (1, 1, 2, 15.5, -0.5), (4, 4, 8, -0.5, 15.5), (2, 4, 2, 15.5, 15.5)):
                        if mask & a and mask & b and not corners & bit:
                            d = min(d, math.hypot(x - cx, y - cy) - 3.0)
                    if d >= -1.6:
                        north = far[0] < 3.2 and far[0] <= d + 1.5
                        sheet.putpixel((mask * T + x, corners * T + y), (max(0, min(255, int((d + 2) * 16))), 255 if north else 0, 0, 255))
    sheet.save(os.path.join(OUT, "magma.png"))


# --- What stands there ---------------------------------------------------------------------------

CHAR = ramp("120c12 2a1c20 46302f 654842 8a6858 b8927a")


def glowing_rock(look):
    s = Sculpture(48, 64, (24, 60))
    rng = random.Random(60 + look)
    for at, size in ((((-5, -4, 7), (10, 8, 11)), ((7, -3, 5), (8, 7, 8)), ((-1, 1, 3), (9, 5, 5))) if look == 0 else
                     (((3, -5, 9), (8.5, 7, 14)), ((-7, -2, 4.5), (7.5, 6, 7)), ((10, 0, 3), (5, 4, 4.5)))):
        s.ball((at[0] - 0.4, at[1] + 0.9, at[2] + 0.2), [v * 0.94 for v in size], HOT, glow=0.3)
        for _ in range(15):                                    # the crust lies over it in lumps
            a, h = rng.uniform(0, math.tau), rng.uniform(-0.35, 1.0)
            r = math.sqrt(1 - h * h)
            s.ball((at[0] + math.cos(a) * r * size[0] * 0.66, at[1] + math.sin(a) * r * size[1] * 0.66, at[2] + h * size[2] * 0.66),
                   (size[0] * 0.44, size[1] * 0.48, size[2] * 0.38), CHAR, look=grain(0.16))
    return s.print()


def spire(look):
    s = Sculpture(48, 64, (24, 60))
    for foot, tip, r in (([(-9, -6, 0), (-13, -8, 30), 5], [(8, -7, 0), (14, -9, 24), 5], [(0, -4, 0), (1, -6, 58), 7.5], [(-6, 1, 0), (-10, 3, 15), 3.6], [(7, 1, 0), (10, 2, 13), 3.4]) if look == 0 else
                         ([(6, -7, 0), (10, -9, 46), 7], [(-7, -6, 0), (-11, -7, 38), 6], [(0, -1, 0), (-1, 0, 20), 5], [(11, 0, 0), (16, 1, 14), 3.4], [(-11, 0, 0), (-15, 1, 12), 3.2])):
        s.shard(foot, tip, r, GLASS, 0.1)
    return s.print()


def cog(s, at, big, colours, turn, teeth=10, thick=3.0):
    """A toothed wheel; `turn` is how it faces."""
    import numpy as np
    at = np.array(at, float)
    s.ring(at, big - 1.6, 1.9, colours, turn)
    for i in range(4):
        a = i / 4 * math.pi + 0.4
        arm = turn @ np.array((math.cos(a), math.sin(a), 0)) * (big - 2)
        s.tube([at - arm, at + arm], 1.1, 1.1, colours)
    s.ball(at, 2.8, colours)
    for i in range(teeth):
        a = i / teeth * math.tau
        out = turn @ np.array((math.cos(a), math.sin(a), 0))
        s.box(at + out * (big + 1.4), (3.4, 2.6, thick), colours, turn @ spin(math.degrees(a)))


def engine():
    s = Sculpture(48, 64, (24, 60))
    s.box((0, -10, 2), (34, 20, 4), SOOT, None, grain(0.06))
    s.drum((-5, -12, 4), 10, 10, 26, RUST, rings(8, 2, 0.35), flat=0.9); s.ball((-5, -12, 30), (10, 9, 6), BRONZE)
    s.tube([(-5, -12, 34), (-5, -12, 42), (5, -12, 44), (11, -12, 40), (11, -12, 20)], 2.4, 2.4, BRONZE)
    s.box((11, -12, 11), (11, 13, 15), IRON, None, grain(0.06)); s.ball((-5, -2.4, 21), (3.6, 1.4, 3.6), BRONZE); s.ball((-5, -1.6, 21), (2.5, 1.2, 2.5), PALE_DIAL)
    s.dot((-5, 0, 22), {(0, 0): (60, 30, 30), (1, -1): (60, 30, 30)})
    s.box((-5, -2.6, 10), (8, 2, 6), SOOT); s.box((-5, -1.8, 10), (6, 2, 3.4), HOT, glow=0.4)
    cog(s, (11, -3.6, 12), 6.5, BRONZE, spin(roll=90), 8)
    return s.print()


PALE_DIAL = ramp("2a2024 6e665c a89e8c d4cab0 f0e8d0 fffaea")


def press():
    s = Sculpture(48, 64, (24, 60))
    s.box((0, -9, 4), (32, 19, 8), IRON, None, grain(0.06)); s.box((0, -9, 8.6), (22, 13, 2), SOOT)
    for side in (-1, 1):
        s.box((side * 13, -10, 28), (5, 8, 42), IRON, None, rings(10, 2, 0.3)); s.ball((side * 13, -5.6, 44), 1.8, BRONZE); s.ball((side * 13, -5.6, 16), 1.8, BRONZE)
    s.box((0, -10, 51), (36, 12, 8), RUST, None, grain(0.12)); s.box((0, -10, 55.6), (30, 9, 2), BRONZE)
    s.tube([(0, -10, 50), (0, -10, 30)], 3.2, 3.2, BRONZE); s.box((0, -10, 27), (20, 12, 9), SOOT, None, grain(0.08)); s.box((0, -10, 22), (17, 10, 2), IRON)
    s.box((-2, -8, 11), (9, 7, 2.6), HOT, spin(12), glow=0.15)
    return s.print()


def lamp():
    s = Sculpture(48, 64, (24, 60))
    s.drum((0, -5, 0), 6.5, 5, 4, IRON); s.tube([(0, -5, 3), (0, -5, 26)], 2, 1.7, BRONZE, rings(7, 2, 0.35))
    s.drum((0, -5, 25), 3, 5.4, 3, BRONZE); s.drum((0, -5, 28), 4.2, 4.2, 11, HOT, glow=0.45); s.ball((0, -5, 39), (4.2, 4.2, 2.6), HOT, glow=0.45)
    for a in (0.9, 2.3, 3.9, 5.4):
        s.tube([(math.cos(a) * 5, -5 + math.sin(a) * 5, 27), (math.cos(a) * 5, -5 + math.sin(a) * 5, 40)], 0.8, 0.8, IRON)
    s.drum((0, -5, 40), 6, 2, 4, IRON); s.ball((0, -5, 45), 1.6, BRONZE)
    return s.print()


def scrap():
    s = Sculpture(48, 64, (24, 60))
    rng = random.Random(9)
    s.ball((0, -6, 0), (15, 9, 7), RUST, look=grain(0.2))
    for _ in range(9):
        a, u = rng.uniform(0, math.tau), rng.uniform(0.2, 1)
        at = (math.cos(a) * 13 * u, -6 + math.sin(a) * 7 * u, 6 * math.sqrt(1 - u * u) + 1)
        s.box(at, (rng.uniform(5, 9), rng.uniform(3, 6), 2.2), rng.choice((IRON, RUST, SOOT)), spin(rng.uniform(0, 180), rng.uniform(-35, 35), rng.uniform(-30, 30)), grain(0.1))
    cog(s, (6, -3, 9), 6, BRONZE, spin(20, 20, 62), 9); cog(s, (-9, 0, 4), 3.6, IRON, spin(0, -12, 20), 7, 2.2)
    s.tube([(-10, -8, 4), (-5, -8, 15), (1, -9, 17)], 1.8, 1.8, BRONZE)
    return s.print()


def shaft():
    """The shaft of the caves (draw_deeps.py), with the light of magma at its bottom instead."""
    cell = Image.new("RGBA", (48, 64))
    cell.paste(Image.open(os.path.join(OUT, "deeps.png")).convert("RGBA").crop((0, 0, 48, 48)), (0, 16))
    for x in range(48):
        for y in range(64):
            r, g, b, a = cell.getpixel((x, y))
            if a and g > r + 8 and max(g, b) - r > max(g, b) * 0.34:
                deep = min(1.0, max(0.0, (y - 42) / 18))
                cell.putpixel((x, y), pick(HOT[:5], g / 255 * 3.4 - 0.4 + deep * 2.8)[:3] + (a,))
    return cell


# --- Icons ---------------------------------------------------------------------------------------

def small(s):
    """A 16 px icon of a sculpture, cut out and put in the middle."""
    big = s.print()
    x0, y0, x1, y1 = big.getbbox()
    w, h = x1 - x0, y1 - y0
    assert w <= 16 and h <= 16, "icon too big: %d x %d" % (w, h)
    out = Image.new("RGBA", (16, 16))
    out.paste(big.crop((x0, y0, x1, y1)), ((16 - w) // 2, (16 - h) // 2))
    return out


def icons():
    s = Sculpture(32, 32, (16, 26))
    s.shard((-1, 0, 0), (2, 0, 12), 3.8, GLASS, 0.12); s.shard((3, 2, 0), (7, 3, 7), 2.4, GLASS, 0.12); s.shard((-3, 2, 0), (-5, 3, 7), 2.4, GLASS, 0.12)
    small(s).save(os.path.join(ICONS, "obsidian.png"))
    gear = Image.new("RGBA", (16, 16))                         # seen from the front, or nobody knows what it is
    inside = lambda x, y: 2.0 < math.hypot(x - 7.5, y - 7.5) < (7.4 if math.cos(8 * math.atan2(y - 7.5, x - 7.5)) > 0.15 else 5.6)
    for x in range(16):
        for y in range(16):
            dx, dy = x - 7.5, y - 7.5
            far = math.hypot(dx, dy)
            if inside(x, y) and not any(not inside(x + a, y + b) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                tone = 3.0 - 0.28 * (dx + dy) + (-1.3 if 3.9 < far < 4.9 and dx + dy < 0 else 1.0 if 3.9 < far < 4.9 else 0)
                gear.putpixel((x, y), BRONZE[max(1, min(5, round(tone)))] + (255,))
            elif inside(x, y):
                gear.putpixel((x, y), BRONZE[0] + (255,))
    gear.save(os.path.join(ICONS, "old_gear.png"))
    s = Sculpture(32, 32, (16, 26))
    s.ball((0, 0, 7), 4.8, HOT, glow=0.3); s.ring((0, 0, 7), 5.2, 1.1, BRONZE, spin(roll=8)); s.ring((0, 0, 7), 5.4, 1.1, BRONZE, spin(90, 0, 90)); s.ball((0, 0, 13), 1.7, BRONZE)
    small(s).save(os.path.join(ICONS, "machine_heart.png"))


if __name__ == "__main__":
    with Pool(3) as pool:
        sheets = pool.map(rock_of, NAMES, 1)
    draw_regions.rock(sheets[:1], "core_rock.png")
    draw_regions.rock(sheets[1:], "core_region_rock.png")
    ground()
    decor()
    veins()
    magma()
    cells = [glowing_rock(0), glowing_rock(1), spire(0), spire(1), engine(), press(), lamp(), scrap(), shaft()]
    sheet = Image.new("RGBA", (48 * len(cells), 64))
    for i, cell in enumerate(cells):
        sheet.paste(cell, (i * 48, 0))
    sheet.save(os.path.join(OUT, "core_things.png"))
    icons()
    print("the Core")
