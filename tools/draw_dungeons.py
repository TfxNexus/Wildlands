"""Draws the dungeons (level -4, D-167). All original.

Usage (from the project folder):   python tools/draw_dungeons.py      Requires Pillow and numpy.
Run it after draw_core.py and draw_surface_places.py, before draw_cracks.py and build_icons.py. The
crypt comes first and has sheets of its own, the temple and the vault share one:
  assets/art/pack/dungeon_rock.png, dungeon_region_rock.png   the layout of cave_rock.png
  assets/art/ground.png                 row 20, the floor of the crypt
  assets/art/dungeon_region_floor.png   the layout of a row of ground.png
  assets/art/region_decor.png           three more rows, below those of the Core
  assets/art/dungeon_things.png         48 x 64 px cells, the tile is the 16 px square at (16, 46): the gates of
                                        the temple and the vault, the stairs out, three locked doors, the statue
                                        that shoots, the chest of a key shut and open, a tomb, candles, an idol, a lamp
  assets/art/spikes.png                 16 x 24 px: holes, points, half out, all the way out
  assets/art/keys.png                   16 px: copper, silver and great key
  assets/art/creatures/                 those who live there, and the three bosses
  tools/icons/                          what the bosses give"""
import math
import os
import random
import sys
from multiprocessing import Pool

from PIL import Image

import draw_bosses
import draw_cave_creatures as caves
import draw_core
import draw_creatures as base
import draw_regions
from draw_accessories import COLOURS, drawn
from draw_creatures import giant, turn, wave
from draw_holes import hexed, pick, rnd
from draw_places import BLUE, BONE, BRONZE, DUSK, FIRE, GOLD, IRON, ROCK, RUST, SOOT, STONE, WEED, WOOD
from draw_regions import OUT, ring
from draw_rock import EXTRA, HIGH, WIDE, soft
import generate_art
from generate_art import T, terrain_rows
from sculpt_big import Sculpture, bricks, grain, planks, ramp, rings, spin

ICONS = draw_core.ICONS
NAMES = ["crypt", "temple", "vault"]
FIRST = 19           # rows of ground.png above ours
GREEN = ramp("1c3a24 347a3c 5cb84c 98e46c d0fc9c ffffe0")
TIDE = ramp("0e3040 1c6478 2ca0b4 5ad4e0 a8f4f0 f4ffff")
AMBER = ramp("4a200c 94480f d4821c f8b83c ffe488 fffbd8")
SILVER = ramp("2a3040 5c6880 8c9cb4 b8c8d8 dce8f0 ffffff")
COPPER = ramp("3a1a18 74382c a85c3c d4845a f0b48c ffe0c0")
CROWN = ramp("3a3040 7c7060 b0a078 d8cc98 f4ecc4 fffdf0")

draw_regions.ROCK.update({
    "crypt": hexed("15121d", "272433", "3d394b", "575266", "767083", "9a93a2", "c6bfc4"),
    "temple": hexed("0a1c24", "143440", "20505a", "337272", "56968c", "88bca8", "c4e4cc"),
    "vault": hexed("1a1214", "33221e", "52362a", "754f36", "9c7048", "c69a62", "f0d092"),
})
draw_regions.MORE.update({
    "crypt": hexed("4a4048", "857a78", "c4b8a4", "f0e8d0", "15121d", "98e46c"),
    "temple": hexed("123a2e", "247050", "54a468", "98d084", "0a1c24", "5ad4e0", "c8fff4"),
    "vault": hexed("14161c", "2c303c", "565c6c", "8c94a4", "c4ccd4", "f8b83c", "fff0b0"),
})


# --- Rock: walls that somebody built ---------------------------------------------------------------

def slabs(wx, wy, d, wide, high, seed, chips=0.6):
    """The top of a wall, of cut stone."""
    row = int(wy // high)
    x, y = (wx + (row % 2) * wide / 2) % wide, wy % high
    r = rnd(int(((wx + (row % 2) * wide / 2) % WIDE) // wide), row % int(HIGH // high), seed)
    tone = 3.5 - 1.8 * min(1, max(0, d - 2) / 11) + (r - 0.5) * 0.9 + (soft(wx, wy, seed + 1, 4) - 0.5) * chips
    return tone + (-1.5 if x < 1 or y < 1 else 0.8 if x < 2 or y < 2 else -0.4 if x >= wide - 1 or y >= high - 1 else 0)


def crypt_top(wx, wy, d):
    return slabs(wx, wy, d, 16, 16, 2011, 1.0)


SKULL = [".3333.", "333332", "344342", "344342", ".3232.", ".2323."]


def crypt_face(wx, down):
    """Blocks with a niche now and then, and a skull in it."""
    if down < 3:
        return (5.4, 4.4, 1.4)[int(down)]
    x = wx % 32
    if 10 <= x < 20 and 3 <= down < 12:
        i, j = int(x - 12), int(down - 5)
        if 0 <= i < 6 and 0 <= j < 6 and SKULL[j][i] != ".":
            tone = int(SKULL[j][i])
            return EXTRA + (4 if tone == 4 else tone)
        return 0.4 if x not in (10, 19) or down > 3 else 1.5
    if 9 <= x < 21 and 3 <= down < 13:
        return 5.0 if x == 9 or down == 12 else 3.0
    y, row = down - 3, int((down - 3) // 5)
    x = (wx + row * 5) % 11 if wx < 55 else (wx + row * 5) % 9
    tone = 4.0 - 0.13 * down + (rnd(int((wx + row * 5) // 11), row, 2031) - 0.5) * 1.0 + (rnd(wx % WIDE, down, 8) - 0.5) * 0.5
    return 1.1 if x == 0 or y % 5 == 4 else tone + (0.8 if x == 1 or y % 5 == 0 else 0)


def temple_top(wx, wy, d):
    tone = slabs(wx, wy, d, 16, 8, 2111)
    if soft(wx, wy, 2121, 8) > 0.66 and d < 12:                # weed on it
        return EXTRA + (2 if rnd(wx % WIDE, wy % HIGH, 2122) > 0.72 else 1)
    return tone


WEEDS = [(4, 9), (7, 6), (23, 11), (41, 7), (44, 10), (59, 8)]


def temple_face(wx, down):
    """A row of carved waves under the edge, big blocks below, and weed that hangs down."""
    for x0, long in WEEDS:
        at = ring(wx - x0 - round(0.9 * math.sin(down * 0.8 + x0)))
        if down <= long and -1 <= at <= 1 and (at == 0 or (down + int(at)) % 3):
            return EXTRA + (3 if at == -1 and down % 2 else 1 if at == 1 else 2)
    if down < 2:
        return (5.6, 4.4)[int(down)]
    if down < 8:                                              # the waves
        far = math.hypot((wx % 8) - 3.5, (down - 7.5) * 1.1)
        return 5.4 if 2.9 <= far < 4.0 else 2.0 if far < 2.9 else 3.2 if far < 5 else 1.6
    if down == 8:
        return 1.0
    x = (wx + 5) % 16
    tone = 4.0 - 0.14 * down + (rnd(int(((wx + 5) % WIDE) // 16), 1, 2131) - 0.5) * 1.0 + (soft(wx, down, 2141, 4) - 0.5)
    return 1.1 if x < 1 else tone + (0.9 if x < 2 or down == 9 else 0)


def vault_top(wx, wy, d):
    """Sheets of brass over each other, with a rivet in every corner."""
    x, y = wx % 16, wy % 16
    tone = slabs(wx, wy, d, 16, 16, 2211, 0.8)
    if (wy // 16) % 2:
        x = (x + 8) % 16
    for a, b in ((4, 4), (12, 4), (4, 12), (12, 12)):
        if (x, y) == (a, b):
            return 6.0 if d < 14 else 3.4
        if (x, y) in ((a + 1, b), (a, b + 1), (a + 1, b + 1)):
            return 1.2
    return tone


def vault_face(wx, down):
    """Toothed wheels behind an opening, and a lamp between two of them."""
    if down < 2:
        return 5.6 - 1.4 * down
    x = wx % 32
    if 3 <= down <= 11 and 2 <= x < 22:
        for cx, cy, size, turned in ((7.0, 7.0, 4.6, 0.2), (15.5, 7.6, 3.9, 0.7)):
            dx, dy = x - cx, down - cy
            far = math.hypot(dx, dy)
            edge = size if math.cos(7 * math.atan2(dy, dx) + turned * 7) > 0 else size - 1.2
            if far < edge:
                return EXTRA + (1 if far < 1.0 else 4 if dx + dy < -2.4 and far > 2 else 2 if 1.9 < far < 2.7 else 3)
        return EXTRA
    if 2 <= down <= 12 and 1 <= x < 23:
        return 5.0 if down == 12 or x == 1 else 1.0
    if 5 <= down <= 8 and 26 <= x <= 28:
        return EXTRA + (6 if x == 27 and down < 8 else 5)
    if 4 <= down <= 9 and 25 <= x <= 29:
        return 1.2
    tone = 3.9 - 0.13 * down + (soft(wx, down, 2241, 4) - 0.5) * 1.0
    return tone + (0.9 if x in (23, 30) else 0)


draw_regions.LOOK.update({"crypt": (crypt_top, crypt_face), "temple": (temple_top, temple_face), "vault": (vault_top, vault_face)})


def rock_of(name):           # of this file, so that the other processes know our colours too
    return draw_regions.rock_of(name)


# --- Floor -------------------------------------------------------------------------------------

FLOOR = {
    "crypt": hexed("292634", "383444", "494556", "5c576a", "787284"),
    "temple": hexed("173840", "224c54", "326368", "487e7e", "6c9f96"),
    "vault": hexed("2b201e", "3e2e28", "544034", "6c5442", "927656"),
}


def floor_tile(name, v):
    img = Image.new("RGBA", (T, T))
    for x in range(T):
        for y in range(T):
            grained = rnd(x, y, v + 80) - 0.5
            if name == "crypt":                                # flagstones, worn
                x1, y1 = (x + 4 * (v % 2) * 0) % 16, y % 16
                split = v % 3 == 0 and 7 <= y1 < 8
                tone = 2.1 + (rnd(v, int(y > 7) if v % 3 == 0 else 0, 2301) - 0.5) * 0.7 + grained * 0.5
                if x1 == 0 or y1 == 0 or split:
                    tone = 0.3
                elif x1 == 1 or y1 == 1 or (v % 3 == 0 and y1 == 8):
                    tone += 0.8
                elif v % 4 == 1 and abs(x - 4 - y * 0.5 - math.sin(y) * 1.1) < 0.6:
                    tone -= 1.4
            elif name == "temple":                             # small tiles, some with a wave
                i, j = x % 8, y % 8
                tone = 2.0 + (rnd(x // 8 + v * 2, y // 8, 2311) - 0.5) * 1.0 + grained * 0.4
                if i == 0 or j == 0:
                    tone = 0.5
                elif i == 1 or j == 1:
                    tone += 0.7
                if v % 4 == 2 and 3.0 < math.hypot(x - 8, y - 8) < 4.2:
                    tone += 1.2
            else:                                              # a grating between two sheets
                tone = 2.1 + (rnd(v, 1, 2321) - 0.5) * 0.5 + grained * 0.35
                if x == 0 or y == 0:
                    tone = 0.3
                elif x == 1 or y == 1:
                    tone += 0.9
                elif (x in (3, 13) and y in (3, 13)):
                    tone = 4.0
                elif v % 4 == 3 and 5 <= y < 12 and 3 <= x < 14:
                    tone = 0.0 if y % 2 else 2.7
            img.putpixel((x, y), tuple(pick(FLOOR[name], max(0, min(4, tone)))[:3]) + (255,))
    return img


def ground():
    path = os.path.join(OUT, "ground.png")
    generate_art.detailed = lambda level, v, picture: picture
    old = Image.open(path).convert("RGBA").crop((0, 0, 56 * T, FIRST * T))
    ours = terrain_rows([[floor_tile("crypt", v) for v in range(8)]], 16)
    done = Image.new("RGBA", (old.width, old.height + T))
    done.paste(old, (0, 0))
    done.paste(ours, (0, old.height))
    done.save(path)
    terrain_rows([[floor_tile(name, v) for v in range(8)] for name in NAMES[1:]], 15).save(os.path.join(OUT, "dungeon_region_floor.png"))


LYING = {
    "crypt": [[".22..22.", "23322332", ".222222.", "23322332", ".22..22."],          # bones
              ["..222..", ".23332.", ".34343.", ".23332.", "..232.."],
              ["2..", "32.", ".32", "..2"],
              ["..1..1.", ".12121.", "1.....1"]],
    "temple": [["..3.....", ".323..3.", "3212.323", ".1211212", "..1..11."],
               ["..6..", ".656.", "65556", ".555."],
               ["3.3.", ".232", "212.", ".1.."],
               ["..2..2..", ".121121.", "1......1"]],
    "vault": [["..3.3...", ".34443..", "33...43.", ".3.1.3..", "33...32.", ".22222..", "..2.2..."],
              [".33.", "3443", "3113", ".22."],
              ["33333333", "22222211", "0......0"],
              ["4....", ".43..", "..32.", "...2."]],
}


def decor():
    path = os.path.join(OUT, "region_decor.png")
    above = 16 * (len(draw_regions.REGIONS) + 1 + len(draw_regions.DEEPS) + len(draw_core.NAMES))
    old = Image.open(path).convert("RGBA").crop((0, 0, 128, above))
    sheet = Image.new("RGBA", (128, above + 16 * len(NAMES)))
    sheet.paste(old, (0, 0))
    for row, name in enumerate(NAMES):
        for v in range(8):
            cell = Image.new("RGBA", (16, 16))
            rows = LYING[name][v % 4]
            wide = max(map(len, rows))
            if v > 3:                                          # the same, seen from the other side
                rows = [r.ljust(wide, ".")[::-1] for r in rows]
            draw_regions.stamp(cell, (16 - wide) // 2 + (v % 3) - 1, (16 - len(rows)) // 2 + (v % 2), rows, draw_regions.MORE[name])
            for x in range(15, -1, -1):
                for y in range(15, -1, -1):
                    if cell.getpixel((x, y))[3] == 0 and x and y and cell.getpixel((x - 1, y - 1))[3] == 255:
                        cell.putpixel((x, y), (13, 10, 31, 90))
            sheet.paste(cell, (v * 16, above + row * 16))
    sheet.save(path)


# --- What stands there ---------------------------------------------------------------------------

def cell():
    return Sculpture(48, 64, (24, 60))


def opening(wide, high):
    """What is missing where a doorway is."""
    import numpy as np

    def distance(p):
        q = np.abs(p - np.array((0, 0, high / 2 - 3))[:, None]) - np.array((wide / 2, 30, high / 2 + 3))[:, None]
        return np.linalg.norm(np.maximum(q, 0), axis=0) + np.minimum(q.max(axis=0), 0)
    return distance


def gate_of_temple():
    s = cell()
    way = opening(16, 31)
    s.box((0, -12, 1.5), (42, 24, 3), STONE, None, grain(0.08, 4))
    s.box((0, -13, 21), (34, 15, 40), TEAL, None, bricks(8, 6), cut=way)
    s.box((0, -14, 17), (17, 3, 30), TIDE, None, lambda p: -0.05 * abs(p[0]) + 0.02 * p[2], glow=0.35)
    for x in (-15, 15):
        s.drum((x, -3.5, 3), 3.9, 3.2, 31, STONE, rings(4, 0, 0.16)); s.box((x, -3.5, 4), (9, 8, 3), STONE); s.box((x, -3.5, 35), (9, 8, 3), STONE)
    s.box((0, -9, 40), (42, 18, 5), STONE, None, grain(0.08, 4)); s.box((0, -10, 45), (32, 15, 5), TEAL, None, grain(0.08, 4)); s.box((0, -11, 49), (20, 12, 4), STONE, None, grain(0.08, 4))
    for i, x in enumerate((-12, -4, 4, 12)):                   # waves over the door
        s.ring((x, 0.6, 39.4), 2.6, 0.9, TIDE, spin(roll=90), glow=0.25)
    s.ball((0, -2.6, 46.6), (3.6, 2.4, 3.6), GOLD); s.ball((0, -0.6, 46.6), (2, 1.2, 2), TIDE, glow=0.5)
    for x, y, z, r in ((-19, 0, 36, 3.2), (-16, -3, 43, 3), (18, -2, 42, 2.6), (19, 1, 4, 3)):
        s.ball((x, y, z), (r, r * 0.8, r * 0.6), WEED, look=grain(0.16))
    s.tube([(-19, 1.6, 35), (-19.4, 2, 29), (-18.6, 2, 23)], 1.2, 0.5, WEED); s.tube([(17, 1.4, 41), (18, 2, 33)], 1.1, 0.5, WEED)
    return s.print()


TEAL = ramp("0a1c24 1c4650 2e6a6c 4e8e88 84b8a4 c4e4cc")


def gate_of_vault():
    s = cell()
    way = opening(17, 30)
    s.box((0, -12, 1.5), (42, 24, 3), SOOT, None, grain(0.06, 4))
    s.box((0, -13, 23), (38, 15, 44), IRON, None, bricks(12, 11), cut=way)
    s.box((0, -12, 16), (18, 3, 30), BRONZE, None, rings(5, 2, 0.22))
    for x in (-5, 5):                                        # two leaves, with wheels on them
        draw_core.cog(s, (x, -8.6, 14 if x < 0 else 21), 4.4, BRONZE, spin(roll=90), 8, 2.4)
    s.box((0, -9.6, 16), (1.4, 2, 29), SOOT)
    for x in (-16, 16):
        s.box((x, -4, 20), (7, 9, 36), BRONZE, None, rings(9, 2, 0.3)); s.box((x, -4, 39), (9, 11, 3), IRON); s.ball((x, 1, 31), (2, 1.2, 3), AMBER, glow=0.5)
    s.box((0, -7, 41), (42, 16, 6), BRONZE, None, rings(40, 0, 0)); s.box((0, -9, 45.5), (34, 12, 3), IRON)
    s.drum((0, 2.4, 42), 6.6, 6.6, 2.4, GOLD, turn=spin(roll=-90)); s.ball((0, 4, 42), (4.8, 1.2, 4.8), ramp("2a2024 6e665c a89e8c d4cab0 f0e8d0 fffaea"))
    s.tube([(0, 5.4, 42), (0, 5.4, 45)], 0.7, 0.6, SOOT); s.tube([(0, 5.4, 42), (2.4, 5.4, 41)], 0.7, 0.6, SOOT)
    return s.print()


def stairs():
    """Steps up into the light."""
    s = cell()
    for side in (-1, 1):
        s.box((side * 13, -10, 11), (5, 20, 22), ROCK, None, bricks(7, 6)); s.box((side * 13, -10, 23), (6.4, 21.4, 2.6), STONE)
        s.ball((side * 13, -2, 27), 2.8, AMBER, glow=0.4)
    for i in range(6):
        s.box((0, -1.8 - i * 3.2, (3 + i * 3.4) / 2), (21, 3.6, 3 + i * 3.4), STONE, None, grain(0.06, 3))
    s.box((0, -21, 30), (24, 2, 26), SILVER, None, lambda p: 0.35 - abs(p[0]) * 0.03, glow=0.75)
    s.box((0, -21, 44), (32, 7, 4), ROCK, None, bricks(8, 5))
    for side in (-1, 1):
        s.box((side * 13.6, -21, 32), (5, 7, 24), ROCK, None, bricks(7, 6))
    return s.print()


def lock(metal, grand=False):
    """A door as thick as the wall. The keyhole is two pixels wide, so that it can be in the middle."""
    s = cell()
    s.box((0, -7.5, 11), (16, 13, 22), WOOD if not grand else SOOT, None, planks(4) if not grand else grain(0.05, 4))
    for z in (4, 18):
        s.box((0, -7.5, z), (16.8, 14, 3), metal, None, None, soft=0.6)
        for x in (-6, 6):
            s.ball((x, 0, z), 1.2, metal)
    for y in (-13.4, -1.6):
        s.box((0, y, 22.4), (16.8, 2.4, 2), metal)
    for x in (-7.2, 7.2):
        s.box((x, -7.5, 22.4), (2.4, 14, 2), metal)
    if grand:
        for x in (-6.4, 6.4):
            s.box((x, -1, 11), (2.6, 2, 18), metal)
        s.ball((0, -0.4, 19.4), (3.4, 2, 3.0), BONE); s.dot((-2, 2, 19.6), {(0, 0): SOOT[0], (3, 0): SOOT[0]})
    s.drum((0, -2, 10.6), 4.6, 4.6, 2.6, metal, turn=spin(roll=-90)); s.ring((0, 0.7, 10.6), 4.2, 0.8, metal, spin(roll=90))
    made = s.print()
    x0, y0 = 23, 60 - 11                                     # the keyhole, by hand
    for x, y in ((0, 0), (1, 0), (0, 1), (1, 1), (0, 2), (1, 2), (0, 3), (1, 3)):
        made.putpixel((x0 + x, y0 + y), (16, 12, 20, 255))
    for side in (-1, 2):
        made.putpixel((x0 + side, y0), (16, 12, 20, 255)); made.putpixel((x0 + side, y0 + 1), (16, 12, 20, 255))
    return made


def statue():
    """The head of a beast on a block. It shoots from its mouth."""
    s = cell()
    s.box((0, -6, 4), (15, 11, 8), ROCK, None, bricks(7, 4)); s.box((0, -6, 9), (16.4, 12.4, 2.4), STONE)
    s.ball((0, -6, 18), (7.4, 6, 8), ROCK, look=grain(0.1, 3)); s.ball((0, -1.4, 16.6), (5, 4, 4.4), ROCK, look=grain(0.08, 3))
    s.ball((0, 1.6, 15.4), (3.2, 2, 2.8), SOOT); s.ball((0, 2.4, 15.2), (1.8, 1.4, 1.6), FIRE, glow=0.35)
    for x in (-1, 1):
        s.tube([(x * 2.2, 2.8, 18), (x * 2.0, 3.6, 15.4)], 0.8, 0.4, BONE); s.ball((x * 4.4, -1, 21.4), (2.6, 2, 1.2), STONE)
        s.ball((x * 3.0, 0.9, 20), (1.3, 1, 1.1), AMBER, glow=0.5)
        s.tube([(x * 5, -6, 23), (x * 9, -6, 27), (x * 8.4, -5, 31)], 2.0, 0.7, STONE)
    return s.print()


def key_chest(open_):
    s = cell()
    s.box((0, -6, 1), (20, 13, 2), ROCK, None, grain(0.06, 3))
    s.box((0, -6, 6), (17, 10, 9), ROCK, None, grain(0.08, 4))
    for x in (-7, 7):
        s.box((x, -6, 6), (2.4, 11, 9.6), GOLD)
    if open_:
        s.box((0, -6, 10.4), (13, 6.6, 1.2), SOOT); s.box((0, -11.6, 15), (17, 3, 10), ROCK, None, grain(0.08, 4))
        for x in (-7, 7):
            s.box((x, -11.4, 15), (2.4, 3.6, 10.6), GOLD)
    else:
        s.drum((8.5, -6, 10), 5.2, 5.2, 17, ROCK, grain(0.06, 4), turn=spin(pitch=90)); s.box((0, -6, 10.8), (18, 11.4, 1.6), GOLD)
        for x in (-7, 7):
            s.ring((x, -6, 10), 5.3, 0.9, GOLD, spin(pitch=90))
        s.box((0, -0.4, 10), (5.4, 2, 5.4), GOLD)
    made = s.print()
    if not open_:
        for x, y in ((0, 0), (1, 0), (0, 1), (1, 1)):
            made.putpixel((23 + x, 51 + y), (16, 12, 20, 255))
    return made


def tomb():
    s = cell()
    s.box((0, -8, 1.5), (26, 17, 3), ROCK, None, grain(0.06, 4)); s.box((0, -8, 7), (22, 13, 9), STONE, None, grain(0.06, 4))
    for x in (-7, 0, 7):
        s.box((x, -1.2, 7), (4.6, 1.4, 6), ROCK)
    s.box((1.4, -8, 13), (25, 15, 3.4), STONE, spin(5), grain(0.05, 4))
    s.ball((-7, -8, 15.6), (3.2, 3.2, 2.4), BONE); s.ball((2, -8, 15), (7, 4, 2.6), BONE, look=rings(3, 0, 0.1)); s.box((3, -8, 17.4), (12, 1.6, 1.2), IRON); s.box((-1.6, -8, 17.4), (1.6, 5.4, 1.2), GOLD)
    return s.print()


def candles():
    s = cell()
    s.ball((0, -5, 2), (8, 5, 3), BONE, look=grain(0.14, 2)); s.ball((-4.4, -2.6, 4.4), (3.2, 3, 3.2), BONE); s.ball((4.6, -2.4, 4), (3, 2.8, 3), BONE); s.ball((0, -5.4, 7), (3.6, 3.4, 3.6), BONE)
    for x in (-4.4, 4.6):
        s.dot((x - 1.6, 0.4, 4.6), {(0, 0): SOOT[0], (2, 0): SOOT[0]})
    s.dot((-1.6, -2, 7.4), {(0, 0): SOOT[0], (3, 0): SOOT[0]})
    for x, y, z, tall in ((0, -5.4, 10, 7), (-5, -3.6, 7, 5), (5.4, -3.6, 6.6, 4), (-8.4, -5, 0, 7), (8.6, -5, 0, 6)):
        s.drum((x, y, z), 1.7, 1.4, tall, CROWN); s.tube([(x, y, z + tall + 1), (x + 0.3, y, z + tall + 5)], 1.5, 0.4, GREEN, glow=0.55)
    return s.print()


def idol():
    """A god with the head of a squid, and a bowl in its hands."""
    s = cell()
    s.box((0, -8, 2.5), (22, 15, 5), STONE, None, bricks(8, 5)); s.box((0, -8, 6.6), (18, 12, 4), TEAL, None, grain(0.06, 3))
    s.ball((0, -9, 14), (8, 6, 7), TEAL, look=grain(0.07, 3)); s.ball((0, -9, 22), (6, 5, 6), TEAL, look=grain(0.07, 3)); s.ball((0, -9, 33), (6.2, 5.4, 8.4), TEAL, look=grain(0.07, 3))
    for x in (-1, 1):
        s.tube([(x * 6, -8, 23), (x * 9, -5, 18), (x * 3.4, -1, 16)], 2.4, 1.8, TEAL); s.ball((x * 2.7, -4.0, 31.4), (1.6, 1, 1.9), TIDE, glow=0.6)
        for k in (0.7, 2.2, 3.8):
            s.tube([(x * k, -4.6, 28), (x * (k + 0.9), -3.0, 23.6), (x * (k + 0.1), -2.6, 20)], 1.1, 0.6, TEAL)
    s.drum((0, -1, 15), 3, 5, 3.4, GOLD); s.ball((0, -1, 18.4), (4, 4, 1.3), TIDE, glow=0.5)
    s.ring((0, -9, 37.4), 5.6, 1.1, GOLD)
    for x, y, z, r in ((-9, -3, 8, 2.4), (8, -3, 5, 2.6), (-5, -6, 25, 2)):
        s.ball((x, y, z), (r, r * 0.8, r * 0.6), WEED, look=grain(0.18))
    return s.print()


def tide_lamp():
    s = cell()
    s.drum((0, -5, 0), 6.4, 5, 3.4, STONE); s.drum((0, -5, 3), 2.6, 2.1, 17, TEAL, rings(4, 0, 0.2)); s.drum((0, -5, 20), 2.4, 6.4, 5, STONE)
    s.ball((0, -5, 29), 5.4, TIDE, glow=0.5)
    for a in range(5):
        t = a / 5 * math.tau + 0.3
        s.tube([(math.cos(t) * 5.4, -5 + math.sin(t) * 5.4, 23), (math.cos(t) * 6.6, -5 + math.sin(t) * 6.6, 28), (math.cos(t) * 4, -5 + math.sin(t) * 4, 34)], 1.0, 0.5, GOLD)
    return s.print()


def spikes():
    """Five holes, and what comes out of them."""
    sheet = Image.new("RGBA", (64, 24))
    steel = [tuple(c[:3]) + (255,) for c in hexed("14161f", "4c566c", "8494ac", "ccd8e6", "ffffff")]
    for frame, tall in enumerate((0, 2, 6, 11)):
        for cx, cy in ((3, 11), (12, 11), (7, 15), (3, 19), (12, 19)):
            at = lambda x, y, c: sheet.putpixel((frame * 16 + x, y), c) if 0 <= x < 16 and 0 <= y < 24 else None
            for dx in range(-2, 3):                            # the hole, with a lit rim below
                for dy in range(-1, 3):
                    if abs(dx) == 2 and dy in (-1, 2):
                        continue
                    at(cx + dx, cy + dy, (168, 160, 170, 170) if dy == 2 else (10, 8, 16, 255))
            for up in range(tall):
                left = tall - up                               # wide below, one pixel at the tip
                wide = 0 if left <= 3 else 1
                y = cy + 1 - up
                for dx in range(-wide - 1, wide + 2):
                    if abs(dx) == wide + 1:
                        at(cx + dx, y, steel[0]) if tall > 3 else None
                    else:
                        at(cx + dx, y, steel[3] if dx == 0 and wide == 0 else steel[3 if dx < 0 else 2 if dx == 0 else 1])
            if tall > 3:
                at(cx, cy + 1 - tall, steel[0]); at(cx, cy + 2 - tall, steel[4])
                if (cx + cy) % 3 == 0:                         # those who came before
                    at(cx, cy + 3 - tall, (176, 52, 56, 255)); at(cx, cy + 4 - tall, (140, 36, 48, 255))
    sheet.save(os.path.join(OUT, "spikes.png"))


KEY = {
    0: """
................
..kkkkk.........
.k33322k........
k33kkk22k.......
k3k...k2k.......
k3k...k2k.......
k33kkk22k.......
.k333222k.......
..kkk322kk......
....kk322kk.....
.....kk322kk....
......kk32222k..
.......kk22k2k..
........k2kkk...
........kkk.....
................""",
    2: """
................
.kkkkkkk........
k4433332k.......
k4kk3kk2k.......
k4kk3kk2k.......
k4333322k.......
.k4k3k2k........
.k43332k........
..kkk322k.......
....kk322k......
.....kk322kkk...
......kk322221k.
.......kk22kk2k.
........k221k2k.
........kkkkkk..
................""",
}


def keys():
    sheet = Image.new("RGBA", (48, 16))
    for i, metal in enumerate((COPPER, SILVER, CROWN)):
        for y, row in enumerate(KEY[2 if i == 2 else 0].strip("\n").split("\n")):
            for x, mark in enumerate(row):
                if mark != ".":
                    sheet.putpixel((i * 16 + x, y), (metal[0] if mark == "k" else metal[int(mark) + 1]) + (255,))
    sheet.save(os.path.join(OUT, "keys.png"))


# --- Who lives there ---------------------------------------------------------------------------

NEW = {
    "royal": "24102c 4a1c50 742c6c a04484 cc70a0 f0acc4", "ghostly": "1c3a24 347a3c 5cb84c 98e46c d0fc9c ffffe0", "oldgold": "4a2614 8a5a1c bc8c2c e4bc48 f8e07c fff8c0",
    "rusty": "2a1a1c 54342e 7c5040 a07058 c09478 e0bea0", "scaly": "0e2a30 1c5058 2c7874 50a08c 8cc8a4 d0f0c8", "scalylight": "2a4a44 6c9884 98c0a0 c0dcb4 e0f0cc f8ffe8",
    "finny": "3a1a34 7a2c50 b04464 dc7078 f4a48c ffd8b0", "robe": "14183a 28306a 3c4c98 5870bc 88a0d8 c0d0f0", "robelight": "1c4450 2e8090 4cb4b8 84dcd0 bcf4e4 f4fff8",
    "tideglow": "0e5068 1c90a8 3cc8d8 84ecec c8fcf8 ffffff",
}
base.RAMPS.update({k: [tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) for c in v.split()] for k, v in NEW.items()})


def body(f, state, t, draw_legs=True):
    """Where everything of someone on two legs is: a function that mixes standing with lying down."""
    down = t if state == "die" else 0.0
    mix = lambda a, b: tuple(x + (y - x) * down for x, y in zip(a, b))
    bob = {"idle": wave(t) * 0.25, "walk": abs(wave(t)) * 0.8}.get(state, 0.0)
    return down, mix, bob, caves.lunge(state, t, 1.2, 3.0)


def arm_of(state, t, go, bob, mix, long=9.0):
    """The right hand and the tip of what it holds."""
    if state == "windup":
        return (go - 1.0, -5.6, 13 + 6 * t), (go - 1.0 - long * 0.7 * t, -5.8, 13 + 6 * t + long * 0.8)
    if state == "strike":
        return (go + 5.4, -3.4, 11.0), (go + 5.4 + long, -1.6, 8.4)
    swing = wave(t) * 1.8 if state == "walk" else 0.0
    return mix((go + 2.4 + swing, -5.2, 9.6 + bob), (3.6, -6.4, 1.2)), mix((go + 2.4 + swing + long * 0.5, -6.4, 9.6 + long * 0.8 + bob), (3.6 + long, -8.6, 1.0))


def skeleton(f, state, t, weapon="sword", coat=None, cape=None, crown=None, eye=(152, 228, 108)):
    down, mix, bob, go = body(f, state, t)
    for s in (1, -1):
        k = 0.5 if s > 0 else 0.0
        step = wave(t, k) * 3.0 if state == "walk" else 0.0
        lift = max(0.0, wave(t, k + 0.25)) * 1.6 if state == "walk" else 0.0
        a, b = mix((0, s * 1.6, 8.2), (-2.0, s * 2.0, 1.2)), mix((step, s * 1.9, 1.2 + lift), (-7.4, s * 2.8, 0.9))
        knee = tuple((p + q) / 2 + d for p, q, d in zip(a, b, (0.8 * (1 - down), 0, 0)))
        if coat:
            f.tube([a, b], 1.7, 1.4, coat, "leg%d" % s, grain=0.06)
        else:
            f.tube([a, knee, b], 0.95, 0.85, "bone", "leg%d" % s); f.egg(knee, 1.15, "bone", "leg%d" % s)
        f.egg((b[0] + 0.9, b[1], b[2] - 0.2), (2.0, 1.2, 0.9), coat or "bone", "leg%d" % s)
    hip, chest = mix((go * 0.6, 0, 8.8 + bob), (-1.0, 0, 1.4)), mix((go, 0, 13.4 + bob), (3.0, 0, 1.9))
    f.egg(hip, (1.8, 2.6, 1.4), coat or "bone", "hip")
    f.tube([hip, chest], 0.9, 0.9, "bonedark", "spine")
    if coat:
        f.egg(chest, (2.9, 3.9, 3.5), coat, "body", grain=0.08); f.egg((chest[0] + 1.4, chest[1], chest[2] + 0.4), (2.0, 2.9, 2.5), coat, "body", tone=0.16)
        for s in (1, -1):
            f.egg((chest[0], s * 4.2, chest[2] + 2.2 * (1 - down)), (2.2, 1.9, 1.7), coat, "pad%d" % s, tone=0.2)
    else:
        f.egg(chest, (1.7, 2.5, 3.2), "bonedark", "heart", tone=-1.8)
        for k in range(4):                                       # ribs
            at = k * 1.75 - 2.7
            p = (chest[0] + (0 if not down else at), 0, chest[2] + (at if not down else 0))
            for s in (1, -1):
                wide = 2.9 + 0.35 * k
                f.tube([(p[0] - 1.6, s * 0.4, p[2] + 0.4), (p[0] - 0.4, s * wide, p[2]), (p[0] + 1.7, s * wide * 0.72, p[2] - 0.3), (p[0] + 2.1, s * 0.3, p[2] - 0.4)], 0.5, 0.45, "bone", "rib%d" % k, tone=0.06)
    if cape:
        back = mix((go - 2.6, 0, 11.5 + bob), (-1.0, 0, 1.0))
        f.egg(back, (1.2, 4.5, 6.4) if down < 0.5 else (6.4, 5.0, 0.8), cape, "cape", grain=0.1)
        f.egg(mix((go - 3.4, 0, 5.4 + bob), (-5.0, 0, 0.8)), (1.4, 4.9, 4.6) if down < 0.5 else (5.0, 5.0, 0.8), cape, "cape", tone=-0.1, grain=0.1)
        for s in (1, -1):
            f.egg(mix((go - 0.6, s * 3.6, 16.4 + bob), (4.4, s * 3.6, 2.0)), (1.9, 1.9, 1.3), "cream", "fur%d" % s, tone=0.1, grain=0.2)
    head = mix((go + 1.0, 0, 18.8 + bob), (8.4, 0.4, 2.6))
    f.egg(head, (3.0, 3.0, 3.0), "bone", "head", tone=0.12)
    f.egg((head[0] + 1.3, head[1], head[2] - 2.1), (1.7, 1.8, 1.3), "bone", "jaw")
    f.egg((head[0] + 2.5, head[1], head[2] - 1.7 - (0.5 if state == "strike" else 0)), (1.2, 1.5, 0.5), "bonedark", "teeth", tone=-1.6)
    for s in (1, -1):
        f.egg((head[0] + 2.1, head[1] + s * 1.25, head[2] + 0.1), (1.15, 0.95, 1.1), "bonedark", "socket%d" % s, tone=-1.6)
        if down < 0.9:
            f.mark((head[0] + 3.2, head[1] + s * 1.3, head[2] + 0.1), {(0, 0): eye, (0, -1): (30, 22, 34), (0, 1): (30, 22, 34)}, 2.4)
    if coat and not crown:                                   # a helm with a nose guard
        f.egg((head[0] - 0.5, head[1], head[2] + 1.3), (3.2, 3.2, 2.6), coat, "helm", tone=0.15)
        f.tube([(head[0] + 2.6, head[1], head[2] + 2.0), (head[0] + 3.2, head[1], head[2] - 0.6)], 0.6, 0.5, coat, "helm", tone=0.3)
        for s in (1, -1):
            f.tube([(head[0] - 0.6, head[1] + s * 2.8, head[2] + 2.2), (head[0] - 0.4, head[1] + s * 4.6, head[2] + 3.4), (head[0] + 0.4, head[1] + s * 4.8, head[2] + 5.4)], 0.95, 0.35, "ivory", "horn%d" % s)
    if crown:
        f.egg((head[0] - 0.2, head[1], head[2] + 2.0), (2.7, 2.7, 1.9), "royal", "cap")
        for k in range(18):
            a = k / 18 * math.tau
            f.egg((head[0] - 0.2 + math.cos(a) * 2.7, head[1] + math.sin(a) * 2.7, head[2] + 2.3), (0.7, 0.7, 0.75), crown, "crown")
        for k in range(7):
            a = k / 7 * math.tau
            p = (head[0] - 0.2 + math.cos(a) * 2.8, head[1] + math.sin(a) * 2.8, head[2] + 2.6)
            f.tube([p, (p[0] + math.cos(a) * 0.4, p[1] + math.sin(a) * 0.4, p[2] + 2.5)], 0.7, 0.25, crown, "crown", tone=0.15)
        f.egg((head[0] + 2.7, head[1], head[2] + 2.5), 0.8, "ghostly", "gem", tone=0.5)
    swing = wave(t) * 1.8 if state == "walk" else 0.0
    left = mix((go + 1.8 - swing, 4.8, 9.4 + bob), (3.0, 6.4, 0.9))
    if weapon == "bow":
        pull = {"windup": t, "strike": 0.0}.get(state, 0.0)
        held = state in ("windup", "strike")
        left = (go + 5.6, 1.8, 13.4) if held else left
        string = (go + 4.0 - 4.4 * pull, 1.4, 13.4) if held else (left[0] + 0.4, left[1], left[2])
        top, low = (left[0] - 1.6, left[1], left[2] + 5.4), (left[0] - 1.6, left[1], left[2] - 5.4)
        if down > 0.5:
            top, low = (left[0] - 5, left[1], 0.9), (left[0] + 5, left[1], 0.9)
        f.tube([top, (left[0] + 0.5, left[1], left[2] + 2.4 * (1 - down)), (left[0] + 0.5, left[1], left[2] - 2.4 * (1 - down)), low], 0.75, 0.7, "rusty", "bow")
        f.tube([top, string, low], 0.3, 0.3, "cream", "string")
        right = (string[0], string[1] - 0.6, string[2]) if held else mix((go + 1.8 + swing, -4.8, 9.4 + bob), (3.6, -6.4, 0.9))
        if pull:
            f.tube([string, (string[0] + 8, string[1], string[2])], 0.45, 0.4, "cream", "arrow", tone=0.3)
        for k in (-1, 0, 1):                                    # the quiver
            f.tube([mix((go - 2.4, -1.6 + k * 0.7, 13 + bob), (-2, -3, 1)), mix((go - 3.2, -2.6 + k * 0.9, 18.4 + bob), (3, -4 + k, 1))], 0.8, 0.5, "rusty" if k else "finny", "quiver")
    else:
        long = {"sword": 8.0, "great": 13.0, "mace": 8.0}[weapon]
        right, tip = arm_of(state, t, go, bob, mix, long)
        blade = "rusty" if weapon == "sword" else "steel"
        guard = tuple(p + (q - p) * 0.14 for p, q in zip(right, tip))
        f.tube([right, guard], 0.7, 0.7, "rusty", "sword")
        f.tube([guard, tip], 1.35 if weapon == "great" else 0.95, 0.5, blade, "sword", tone=0.2)
        for s in (1, -1):
            f.tube([guard, (guard[0], guard[1] + s * (2.6 if weapon == "great" else 1.6), guard[2])], 0.7, 0.5, "oldgold" if weapon == "great" else "rusty", "sword")
    for s, hand in ((1, left), (-1, right)):
        shoulder = mix((go, s * 3.5, 15.6 + bob), (4.0, s * 3.4, 2.0))
        elbow = tuple((p + q) / 2 + d for p, q, d in zip(shoulder, hand, (-0.6, s * 0.9, -0.6 * (1 - down))))
        f.tube([shoulder, elbow, hand], 1.5 if coat else 0.85, 1.2 if coat else 0.75, coat or "bone", "arm%d" % s)
        f.egg(hand, 1.15, "bone", "hand%d" % s, tone=0.1)
    if coat and weapon != "great":                             # a shield with a skull on it
        face = (1.0, 3.5, 4.3) if down < 0.5 else (4.3, 3.5, 0.8)
        f.egg((left[0] + 1.3, left[1] + 0.8, left[2] + 1.4), face, "steel", "shield", tone=-0.1)
        f.egg((left[0] + 1.9, left[1] + 0.9, left[2] + 1.6), tuple(v * 0.45 for v in face), "bone", "shield")


def fish_guard(f, state, t):
    """Scales, a fin over its head, and a trident."""
    down, mix, bob, go = body(f, state, t)
    for s in (1, -1):
        k = 0.5 if s > 0 else 0.0
        step = wave(t, k) * 3.0 if state == "walk" else 0.0
        lift = max(0.0, wave(t, k + 0.25)) * 1.6 if state == "walk" else 0.0
        a, b = mix((0, s * 1.9, 7.8), (-2.0, s * 2.0, 1.8)), mix((step, s * 2.2, 1.3 + lift), (-7.4, s * 2.8, 1.2))
        f.tube([a, b], 1.9, 1.3, "scaly", "leg%d" % s, grain=0.14); f.egg((b[0] + 1.3, b[1], b[2] - 0.4), (2.7, 1.9, 0.8), "finny", "foot%d" % s)
    f.egg(mix((go * 0.6, 0, 8.8 + bob), (-1.0, 0, 2.2)), (2.9, 3.4, 2.6), "oldgold", "skirt", grain=0.12)
    f.egg(mix((go, 0, 12.8 + bob), (2.6, 0, 2.6)), (3.1, 4.0, 3.8), "scaly", "body", grain=0.16)
    f.egg(mix((go + 1.5, 0, 12.6 + bob), (2.8, 0, 3.8)), (2.1, 2.8, 3.3), "scalylight", "body")
    f.egg(mix((go + 0.5, 0, 15.8 + bob), (4.6, 0, 3.4)), (3.1, 3.8, 1.1), "oldgold", "collar", grain=0.1)
    head = mix((go + 1.4, 0, 18.6 + bob), (8.2, 0.4, 3.0))
    f.egg(head, (3.5, 2.9, 2.8), "scaly", "head", grain=0.1); f.egg((head[0] + 1.9, head[1], head[2] - 1.0), (2.1, 2.3, 1.5), "scalylight", "snout")
    f.egg((head[0] + 2.9, head[1], head[2] - 1.0), (1.3, 1.9, 0.4), "finny", "mouth", tone=-0.9)
    for k in range(6):                                         # the fin
        x = head[0] + 2.0 - k * 1.3
        f.tube([(x, head[1], head[2] + 2.0 - 0.1 * k * k), (x - 1.8, head[1], head[2] + 5.2 - 0.28 * k * k)], 0.9, 0.35, "finny", "fin", tone=0.1 * (k % 2))
    for s in (1, -1):
        for k in (-1, 0, 1):
            f.tube([(head[0] - 1.4, head[1] + s * 2.5, head[2]), (head[0] - 3.4, head[1] + s * 4.8, head[2] + k * 1.8)], 0.7, 0.3, "finny", "ear%d" % s)
        f.eye((head[0] + 2.2, head[1] + s * 1.9, head[2] + 0.9), big=True, shut=down > 0.5, glow=(255, 236, 130))
    swing = wave(t) * 1.8 if state == "walk" else 0.0
    left = mix((go + 1.8 - swing, 5.2, 9.6 + bob), (3.0, 6.4, 1.4))
    if state == "windup":
        right, tip, end = (go - 3.0 * t, -5.2, 12.5), (go + 9.0 - 3.0 * t, -4.4, 12.6), (go - 9 - 3.0 * t, -5.8, 12.4)
    elif state == "strike":
        right, tip, end = (go + 4.6, -4.0, 11.6), (go + 15.5, -2.2, 10.4), (go - 4, -5.4, 12.8)
    else:
        right = mix((go + 2.6 + swing * 0.4, -5.6, 10.4 + bob), (3.6, -6.4, 1.4))
        tip, end = mix((right[0] + 0.8, -5.9, 22.6 + bob), (13, -8.6, 1.2)), mix((right[0] - 0.6, -5.4, 1.0 + bob), (-6, -5, 1.2))
    f.tube([end, tip], 0.75, 0.75, "rusty", "shaft")
    along = [b - a for a, b in zip(end, tip)]
    size = math.sqrt(sum(v * v for v in along)); along = [v / size for v in along]
    for k in (-1, 0, 1):
        foot = (tip[0], tip[1] + k * 1.9, tip[2])
        f.tube([tip, foot, tuple(p + d * (4.4 if k == 0 else 3.4) for p, d in zip(foot, along))], 0.75, 0.35, "oldgold", "fork%d" % k, tone=0.2)
    for s, hand in ((1, left), (-1, right)):
        f.tube([mix((go, s * 3.9, 15.0 + bob), (4.0, s * 3.4, 2.8)), hand], 1.6, 1.2, "scaly", "arm%d" % s, grain=0.12); f.egg(hand, 1.3, "scalylight", "hand%d" % s)


def priest(f, state, t, robe="robe", great=False):
    """A robe that floats over the ground, a mask, and water that follows its hands."""
    down = t if state == "die" else 0.0
    z = ({"idle": 0.8 * t, "walk": wave(t) * 0.7}.get(state, 0.0) + 2.0) * (1 - down)
    go = {"windup": -1.2 * t, "strike": 2.2, "hurt": -1.8}.get(state, 0.0)
    flat = 1 - 0.78 * down
    f.egg((go - 0.6, 0, (5.0) * flat + z), (4.0 + 2.5 * down, 4.8 + 2 * down, 5.0 * flat), robe, "robe", grain=0.08)
    for k in range(9):                                         # its hem
        a = k / 9 * math.tau
        flow = wave(t, k * 0.23) * 0.9 if state in ("walk", "idle") else 0.0
        f.tube([(go - 0.6 + math.cos(a) * 3.2, math.sin(a) * 4.0, 4.0 * flat + z), (go - 1.6 + flow + math.cos(a) * (4.4 + 2 * down), math.sin(a) * (4.9 + 2 * down), 0.6 + z * 0.5)], 1.5, 0.7, robe, "hem%d" % (k % 3), tone=-0.12 + 0.1 * (k % 2))
    f.egg((go, 0, 11.4 * flat + z), (3.1, 4.1, 4.2 * flat), robe, "robe", tone=0.06, grain=0.08)
    f.tube([(go + 2.9, 0, 14 * flat + z), (go + 3.8, 0, 4.5 * flat + z)], 1.3, 1.5, "robelight", "stole", flat=1.2)
    f.egg((go + 0.3, 0, 14.6 * flat + z), (3.6, 4.7, 1.3), "oldgold", "collar", grain=0.1)
    head = (go + 0.9 + 3 * down, 0, 18.4 * flat + z)
    f.egg(head, (3.2, 3.2, 3.3), robe, "hood", tone=0.05)
    f.egg((head[0] + 1.6, 0, head[2] - 0.2), (1.9, 2.3, 2.7), "robelight", "mask", tone=0.15)
    for s in (1, -1):
        if down < 0.7:
            f.eye((head[0] + 3.4, s * 1.05, head[2] + 0.4), glow=(255, 244, 170))
        f.egg((head[0] + 2.9, s * 1.05, head[2] + 0.4), (0.7, 0.8, 0.8), "robe", "socket%d" % s, tone=-1.2)
    points = 7 if great else 3
    for k in range(points):                                    # a crown of shells
        a = (k - (points - 1) / 2) * (0.5 if great else 0.55)
        f.tube([(head[0] + math.cos(a) * 1.4, math.sin(a) * 2.9, head[2] + 2.3), (head[0] + math.cos(a) * 1.0 - 0.5, math.sin(a) * 4.4, head[2] + (6.4 if k == points // 2 else 5.0))], 0.9, 0.35, "oldgold", "crown", tone=0.12)
    f.egg((head[0] + 2.0, 0, head[2] + 2.9), 0.9, "tideglow", "gem", tone=0.3)
    lift = {"windup": 1.0 * t, "strike": 0.5}.get(state, 0.0)
    for s in (1, -1):
        drift = wave(t, 0.25 * s) * 0.8 if state in ("walk", "idle") else 0.0
        hand = (go + 2.6 + (3.4 if state == "strike" else 0) + drift * 0.5, s * (5.8 - lift), (10.0 + 7.5 * lift) * flat + z)
        f.tube([(go, s * 3.8, 14.0 * flat + z), (go + 0.6, s * 6.0, (11.4 + 3 * lift) * flat + z), hand], 1.5, 2.0, robe, "sleeve%d" % s, tone=0.08)
        f.egg(hand, 1.1, "scalylight", "hand%d" % s)
        if not down and not (great and s < 0):
            f.egg((hand[0] + 1.4, hand[1], hand[2] + 1.8 + drift * 0.3), 1.5 + 1.1 * lift, "tideglow", "orb%d" % s, tone=0.35 + 0.3 * lift)
        if great and s < 0:                                   # a staff with a moon on it
            top, low = ((hand[0] + 0.5, hand[1], hand[2] + 11), (hand[0] - 0.4, hand[1], 0.8 + z * 0.5)) if not down else ((go + 9, -8, 1), (go - 8, -6, 1))
            f.tube([low, top], 0.8, 0.8, "oldgold", "staff")
            for k in range(13):
                a = (k / 12 * 1.5 - 0.25) * math.pi
                f.egg((top[0], top[1] + math.cos(a) * 2.7, top[2] + 2.6 + (math.sin(a) * 2.7 if not down else 0)), 0.85, "oldgold", "moon", tone=0.2)
            f.egg((top[0], top[1], top[2] + 2.8), 1.3, "tideglow", "moonlight", tone=0.5)
    if great:                                                  # arms of the sea under its robe
        for k in range(6):
            a = k / 6 * math.tau + 0.4
            w = wave(t, k * 0.17) * 1.4 if state in ("walk", "idle") else 0.0
            r = 6.4 if state != "windup" else 5.0
            f.tube([(go + math.cos(a) * 3, math.sin(a) * 3, 2.4 + z * 0.4), (go + math.cos(a) * r, math.sin(a) * r, 1.3), (go + math.cos(a + 0.35) * (r + 3 + w), math.sin(a + 0.35) * (r + 3 + w), 1.6 + 1.6 * (1 - down))], 1.6, 0.5, "finny", "arm%d" % k, grain=0.06)


def warden(f, state, t):
    """A man of iron as wide as a door, with a boiler for a chest and a hammer for a hand."""
    down = t if state == "die" else 0.0
    mix = lambda a, b: tuple(x + (y - x) * down for x, y in zip(a, b))
    bob = {"idle": -0.3 * t, "walk": abs(wave(t)) * 0.7}.get(state, 0.0)
    go = caves.lunge(state, t, 1.0, 2.4)
    hot = {"windup": 0.45 * t, "strike": 0.5}.get(state, 0.1) - down * 0.9
    for s in (1, -1):
        k = 0.5 if s > 0 else 0.0
        step = wave(t, k) * 2.4 if state == "walk" else 0.0
        lift = max(0.0, wave(t, k + 0.25)) * 1.4 if state == "walk" else 0.0
        a, b = mix((0, s * 2.8, 7.4), (-1.0, s * 3.4, 2.0)), mix((step, s * 3.2, 2.0 + lift), (-5.0, s * 4.2, 1.8))
        f.tube([a, b], 1.9, 1.9, "gun", "leg%d" % s); f.egg(tuple((p + q) / 2 for p, q in zip(a, b)), 2.3, "brass", "leg%d" % s)
        f.egg((b[0] + 1.0, b[1], b[2] - 0.8), (3.2, 2.5, 1.5), "gun", "foot%d" % s, tone=0.1)
    f.egg(mix((go * 0.5, 0, 8.0 + bob), (-1, 0, 2.6)), (3.4, 4.4, 2.2), "gun", "hips")
    chest = mix((go, 0, 13.6 + bob), (2.0, 0, 4.0))
    f.egg(chest, (4.8, 6.3, 5.0 - down), "gun", "chest", grain=0.05); f.egg((chest[0] - 0.4, 0, chest[2] + 2.2), (4.6, 6.2, 3.0), "gun", "chest", tone=0.14)
    for k in range(26):                                        # a brass hoop round it
        a = k / 26 * math.tau
        f.egg((chest[0] + math.cos(a) * 4.9, math.sin(a) * 6.4, chest[2] + 1.6), (0.9, 0.9, 0.8), "brass", "hoop", tone=0.1)
    f.egg((chest[0] + 4.2, 0, chest[2] - 1.0), (1.3, 3.0, 2.5), "brass", "door"); f.egg((chest[0] + 5.0, 0, chest[2] - 1.0), (1.1, 2.2, 1.7), "hot", "fire", tone=hot)
    for y in (-1.3, 0.0, 1.3):
        f.tube([(chest[0] + 6.1, y, chest[2] + 0.8), (chest[0] + 6.1, y, chest[2] - 2.8)], 0.4, 0.4, "gun", "grate")
    for s in (1, -1):                                          # chimneys on its back, a wheel between them
        f.tube([mix((go - 3.2, s * 3.0, 16 + bob), (-3, s * 3, 5)), mix((go - 4.0, s * 3.2, 23.5 + bob), (-9, s * 3.4, 5))], 1.4, 1.4, "brass", "pipe%d" % s)
        f.egg(mix((go - 4.0, s * 3.2, 23.8 + bob), (-9.4, s * 3.4, 5)), (1.8, 1.8, 0.7), "gun", "pipe%d" % s)
    for k in range(10):
        a = k / 10 * math.tau + (t * math.tau / 10 if state in ("walk", "idle") else 0)
        f.egg((chest[0] - 5.2, math.cos(a) * 3.0, chest[2] + math.sin(a) * 3.0 * (1 - 0.6 * down)), (0.8, 1.0, 1.0), "brass", "wheel", tone=0.1 * (k % 2))
    head = mix((go + 1.6, 0, 20.0 + bob), (7.6, 0, 3.2))
    f.egg(head, (3.0, 3.1, 2.7), "gun", "head", tone=0.12); f.egg((head[0] - 0.2, 0, head[2] + 1.7), (2.8, 3.0, 1.4), "brass", "cap")
    f.egg((head[0] + 2.2, 0, head[2] + 0.1), (1.2, 2.2, 0.8), "hot", "visor", tone=hot + 0.35); f.egg((head[0] + 1.6, 0, head[2] - 1.6), (1.9, 2.3, 1.0), "gun", "jaw", tone=-0.1)
    swing = wave(t) * 1.4 if state == "walk" else 0.0
    left = mix((go + 2.6 - swing, 8.6, 8.0 + bob), (2, 9.4, 2.0))
    if state == "windup":
        right, tip = (go + 0.5, -7.4, 17 + 6 * t), (go - 4.0 * t, -6.4, 25 + 5 * t)
    elif state == "strike":
        right, tip = (go + 6.4, -5.0, 9.6), (go + 12.4, -3.0, 4.0)
    else:
        right, tip = mix((go + 2.8 + swing, -8.8, 8.6 + bob), (2, -9.6, 2)), mix((go + 7.0 + swing, -9.4, 15.0 + bob), (9, -10, 2.6))
    for s, hand in ((1, left), (-1, right)):
        shoulder = mix((go, s * 6.4, 16.2 + bob), (2.6, s * 6.2, 4.0))
        f.egg(shoulder, (3.0, 2.8, 2.8), "brass", "shoulder%d" % s, tone=0.1)
        f.tube([shoulder, tuple((p + q) / 2 + d for p, q, d in zip(shoulder, hand, (-0.8, s * 1.2, 0))), hand], 1.7, 2.0, "gun", "arm%d" % s)
        f.egg(hand, 2.3, "gun", "hand%d" % s, tone=0.1)
    f.tube([right, tip], 1.0, 1.0, "rusty", "haft")
    f.egg(tip, (3.3, 2.5, 2.7), "gun", "hammer", tone=0.05)
    for s in (1, -1):
        f.egg((tip[0] + s * 2.6, tip[1], tip[2] - s * 0.5), (1.2, 2.8, 2.9), "brass", "hammer%d" % s, tone=0.1)


CREATURES = {      # id: (figure, cell)
    "bone_walker": (skeleton, 64),
    "bone_archer": (lambda f, s, t: skeleton(f, s, t, "bow", eye=(255, 190, 90)), 64),
    "bone_knight": (giant(lambda f, s, t: skeleton(f, s, t, "sword", "steel"), 1.2), 72),
    "temple_guard": (giant(fish_guard, 1.08), 72),
    "temple_priest": (priest, 64),
    "bone_king": (giant(lambda f, s, t: skeleton(f, s, t, "great", None, "royal", "oldgold"), 2.0), 128),
    "tide_priest": (giant(lambda f, s, t: priest(f, s, t, "robe", True), 2.0), 128),
    "iron_warden": (giant(warden, 1.9), 128),
}
base.CREATURES.update({k: (kind, size, False) for k, (kind, size) in CREATURES.items()})
base.FLOATS += ("temple_priest", "tide_priest", "iron_warden")


# --- What the bosses give ------------------------------------------------------------------------

COLOURS.update({"1": "3a3040", "2": "7c7060", "3": "b0a078", "4": "d8cc98", "5": "f4ecc4", "6": "347a3c", "7": "98e46c", "8": "ffffe0",
                "q": "0e3040", "e": "1c6478", "a": "2ca0b4", "j": "5ad4e0", "i": "c8fff4", "v": "7c4a1c", "x": "b07a26", "z": "f6d468",
                "A": "3a2620", "B": "6b4a30", "D": "a07840", "E": "d0aa5c", "F": "f2dc98", "H": "2c303c", "M": "8e98a6", "V": "e4ecf4"})
DRAWN = {
    "kings_signet": """
................
.....111111.....
....15444431....
...1546776431...
...1467887641...
...1467777641...
...1346776331...
....13444321....
...1133333311...
..145111111321..
.1451......1321.
.143........131.
.143........131.
.1343......1321.
..134331133321..
...1111111111...""",
    "tide_amulet": """
..vv........vv..
.vz..........zv.
.vz..........xv.
..vz........xv..
..vxz......xxv..
...vxz....xxv...
....vxzzzzxv....
....qvzxxzvq....
...qeajjjjaeq...
..qeajiijjaaeq..
..qajiijjjjaeq..
..qajijjijjaeq..
..qeajjjijaaeq..
...qeajjjaaeq...
....qqeaaeqq....
......qqqq......""",
    "wardens_spring": """
................
...AAAAAAAAAA...
..AFEEEEEEEDDA..
...AAAAAAAAAA...
...AVMMMMMMHA...
....AAAMMMMHA...
..AAVMMMMAAA....
..AVMMMAAAAA....
...AAAMMMMMHA...
..AAVMMMMMAA....
..AVMMMAAAAA....
...AAAMMMMMHA...
...AVMMMMAAA....
...AAAAAAAAAA...
..AFEEEEEEEDDA..
...AAAAAAAAAA...""",
}


def main():
    wanted = sys.argv[1:]
    for name, rows in DRAWN.items():
        drawn(rows).save(os.path.join(ICONS, name + ".png"))
    with Pool(6) as pool:
        if not wanted or "creatures" in wanted or wanted[0] in CREATURES:
            pool.map(base.draw, [w for w in wanted if w in CREATURES] or list(CREATURES), 1)
        if not wanted or "things" in wanted:
            jobs = [(gate_of_temple, ()), (gate_of_vault, ()), (stairs, ()), (lock, (COPPER,)), (lock, (SILVER,)), (lock, (CROWN, True)), (statue, ()), (key_chest, (False,)),
                    (key_chest, (True,)), (tomb, ()), (candles, ()), (idol, ()), (tide_lamp, ())]
            sheet = Image.new("RGBA", (48 * len(jobs), 64))
            for i, made in enumerate([pool.apply_async(*job) for job in jobs]):
                sheet.paste(made.get(), (i * 48, 0))
            sheet.save(os.path.join(OUT, "dungeon_things.png"))
            spikes(); keys()
        if not wanted or "rock" in wanted:
            sheets = pool.map(rock_of, NAMES, 1)
            draw_regions.rock(sheets[:1], "dungeon_rock.png")
            draw_regions.rock(sheets[1:], "dungeon_region_rock.png")
        if not wanted or "floor" in wanted:
            ground(); decor()
    print("dungeons")


if __name__ == "__main__":
    main()
