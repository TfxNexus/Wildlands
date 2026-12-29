"""Draws the regions of the caves (level -1) and of the Deeps (level -2). All original.

Usage (from the project folder):   python tools/draw_regions.py      Requires Pillow.
Run it after draw_rock.py. Each sheet has one part per region, in the order of REGIONS; granite, the
first region of cave_regions.gd, keeps cave_rock.png, row 9 of ground.png and row 9 of decor.png:
  assets/art/pack/region_rock.png   the layout of cave_rock.png, below each other
  assets/art/region_floor.png       the layout of a row of ground.png
  assets/art/region_decor.png       16 px, 8 things that lie on the floor of each; below them the four regions
                                    of the Deeps, the glowcap forest first
  assets/art/pack/deep_region_rock.png, assets/art/deep_region_floor.png   the same for DEEPS

The outline of the rock is the same in all of them, so a wall can change from one to the next.
"""
import math
import os
from multiprocessing import Pool

from PIL import Image

import draw_rock
from draw_holes import hexed, mix, pick, rnd
from draw_rock import EXTRA, HIGH, WIDE, nearest, points, soft
from generate_art import OUT, T, terrain_rows

REGIONS = ["root", "ice", "sand", "fungus", "sea"]
DEEPS = ["crystal", "sunless", "city"]   # the glowcap forest keeps deep_rock.png and row 17 of ground.png
FIRST = 17           # rows in the lists of generate_art.py and ground_detail.py before ours
ROCK = {
    "root": hexed("17100d", "2a1e18", "423026", "5d4635", "7c6047", "9a7d5c", "bda37e"),
    "ice": hexed("0d1a33", "1b3458", "2d5686", "4680b2", "70aed6", "a6daf0", "e8fbff"),
    "sand": hexed("2c1912", "50301e", "7a4c2e", "a46c3e", "c79354", "e2ba78", "f8e2ac"),
    "fungus": hexed("10140f", "20271c", "343f2c", "4c5a3a", "697a4a", "8b9b60", "b4c086"),
    "sea": hexed("111d28", "203542", "35515e", "50727c", "72979b", "9abdb8", "d2e8da"),
    "crystal": hexed("1a1532", "2b2552", "454078", "665fa0", "8f8ac6", "bdbce6", "eaf0ff"),
    "sunless": hexed("0b1119", "141f2a", "20303d", "324654", "4b6370", "718d96", "a9c6c8"),
    "city": hexed("1b1720", "332c35", "524951", "74696c", "968a85", "baab9a", "dfd0b6"),
}
# things that grow on or show in the rock
MORE = {
    "root": hexed("2c1a12", "6b4a30", "a87e50", "d3ae78", "2f4a22", "4f7a2e", "86ad42", "b8d468"),       # roots, moss
    "ice": hexed("5a9cca", "bfe8f8", "ffffff", "2d5686"),                                             # icicles
    "sand": hexed("3d2316", "f8e2ac", "8a4a34"),                                                      # carved lines
    "fungus": hexed("3a2030", "a04a52", "dc8258", "f6c88e", "fff0cc", "6fae3a", "b6e05a"),              # shelves, slime
    "sea": hexed("1b3a34", "2f6a52", "57a070", "f0e6d2", "b8a48e", "e07a6c", "f8b49c"),                 # weed, barnacles, coral
    "forest": hexed("14606c", "1f9a98", "4fd6bc", "a6f7d8", "6f7596", "dfe8ea"),                      # small glowcaps
    "crystal": hexed("4a4a86", "7a86cc", "a9c0f0", "e8f4ff", "7c5a96", "b48ac0", "e8c4e6"),            # shards, rose quartz
    "sunless": hexed("20303d", "4b6370", "8fb4b8", "d6ece4", "2f7f86", "66d0c4"),                      # shine, bones, glow
    "city": hexed("1b1720", "524951", "968a85", "dfd0b6", "2c4a38", "4a7552", "7ca56c", "b08a48"),      # rubble, ivy, bronze
}


# --- Rock: top(wx, wy, d) and face(wx, down) as in draw_rock.py -----------------------------------

ROOT_TOP, ROOT_FACE = points(6, 3, 111), points(6, 2, 121, high=14)
ROOTS = [(3, 11, 0.7), (10, 6, 1.9), (17, 12, 3.0), (27, 9, 4.2), (34, 12, 5.1), (43, 7, 0.2), (50, 12, 2.6), (59, 8, 3.7)]


def ring(d):
    return (d + WIDE / 2) % WIDE - WIDE / 2


def root_top(wx, wy, d):
    vein = math.sin(wx * math.pi / 16 + 1.6 * math.sin(wy * math.pi / 8 + 1)) * 5 + 8 - (wy % 16)
    if d < 11 and abs(vein) < 1.1:                            # a root that crept over it
        return EXTRA + (3 if vein > 0.4 else 2 if vein > -0.4 else 1)
    if d < 11 and -2.1 < vein <= -1.1:
        return EXTRA
    gap, dx, dy, r = nearest(wx, wy, ROOT_TOP, 1.1, 0.9, HIGH)
    tone = 3.1 - 1.8 * min(1, max(0, d - 2) / 11) + (soft(wx, wy, 131, 4) - 0.5) * 1.4 + (rnd(wx % WIDE, wy % HIGH, 7) - 0.5) * 0.7
    if r > 0.45 and gap > 2.4:                                # stones in the earth
        tone += 0.9 - 0.16 * dx - 0.2 * dy
    return tone


def root_face(wx, down):
    for x0, long, turn in ROOTS:                              # roots hang out of the earth
        at = ring(wx - x0 - 1.4 * math.sin(down * 0.55 + turn))
        if down <= long and -0.5 <= at < (1.5 if down < long * 0.6 else 0.5):
            return EXTRA + (3 if at < 0.5 and down < long - 2 else 2 if down < long else 1)
        if down <= long and 0 < at < 2.5:
            return EXTRA
    gap, dx, dy, r = nearest(wx, down, ROOT_FACE, 1.0, 0.9, 0)
    tone = 3.7 - 0.13 * down + (soft(wx, down, 141, 4) - 0.5) * 1.2 + (rnd(wx % WIDE, down, 8) - 0.5) * 0.8
    if r > 0.4 and gap > 2.2:
        tone += 1.2 - 0.25 * dx - 0.2 * dy
    return tone - max(0, 2 - down)


ICE_TOP, ICE_FACE = points(4, 2, 211), points(9, 1, 221, high=14)


def ice_top(wx, wy, d):
    gap, dx, dy, r = nearest(wx, wy, ICE_TOP, 1.0, 0.8, HIGH)
    tone = 3.4 - 1.9 * min(1, max(0, d - 2) / 11) + (r - 0.5) * 0.8
    if gap < 0.9:
        tone += 1.9                                           # white cracks
    elif gap < 2:
        tone -= 0.6
    if (wx + wy) % 32 in (3, 4, 9) and r > 0.3:                # shine
        tone += 0.9
    return tone


def ice_face(wx, down):
    pillar = nearest(wx, 0, ICE_FACE, 1.0, 99, 0)
    gap, dx, r = pillar[0], pillar[1], pillar[3]
    long = 3 + 6 * rnd(int(wx % WIDE) // 4, 231)               # icicles under the lip, 4 px each
    at = wx % 4
    if down < long and at < 3 and down < long * (1 - abs(at - 1) * 0.45):
        return EXTRA + (2 if at == 0 else 1 if at == 1 else 0)
    tone = 4.7 - 0.13 * down - 0.35 * dx + (r - 0.5) * 1.2
    if gap < 1:
        tone = 1.4
    elif dx < -1 and gap < 2.2:
        tone += 1.4
    return tone + (0.9 if (wx * 2 + down) % 23 == 0 else 0)


def sand_top(wx, wy, d):
    wave = math.sin((wy + 2.2 * math.sin(wx * math.pi / 16) + 1.2 * math.sin(wx * math.pi / 32 + 2)) * math.pi / 4)
    tone = 3.5 - 1.8 * min(1, max(0, d - 2) / 12) + wave * 0.55 + (rnd(wx % WIDE, wy % HIGH, 9) - 0.5) * 0.7
    if soft(wx, wy, 311, 8) > 0.72:
        tone -= 0.7
    return tone


def sand_face(wx, down):
    """Layers of sand turned to stone, worn by the wind."""
    y = down + 1.1 * math.sin(wx * math.pi / 32 + 1) + 0.6 * math.sin(wx * math.pi / 8)
    layer = int(y // 2.6)
    part = y / 2.6 - layer
    tone = 4.5 - 0.12 * down + (rnd(layer, 321) - 0.5) * 2.0
    tone += 0.9 if part < 0.35 else -0.9 if part > 0.72 else 0
    if 5 <= down <= 8 and wx % 32 < 14:                        # a worn frieze: steps cut by someone
        i = wx % 32
        if i in (0, 13) or down in (5, 8):
            return EXTRA + (1 if down == 8 and 0 < i < 13 else 0)
        return EXTRA + (2 if (i + (down - 6) * 2) % 4 < 2 else 1)
    if (wx + 5 * (layer % 3)) % 21 == 0 and part < 0.8:        # upright cracks
        tone -= 1.8
    return tone + (rnd(wx % WIDE, down, 8) - 0.5) * 0.5 - max(0, 2 - down)


FUNGUS_TOP, FUNGUS_FACE = points(9, 5, 411), points(8, 2, 421, high=14)
SHELVES = [(6, 5, 4), (14, 8, 3), (25, 6, 5), (37, 4, 3), (42, 8, 4), (56, 6, 4)]
DRIPS = [(1, 9), (19, 7), (20, 11), (31, 8), (48, 10), (49, 6), (61, 7)]


def fungus_top(wx, wy, d):
    gap, dx, dy, r = nearest(wx, wy, FUNGUS_TOP, 1.0, 0.9, HIGH)
    tone = 3.3 - 1.9 * min(1, max(0, d - 2) / 11) + (r - 0.5) * 0.8 - 0.24 * dx - 0.28 * dy
    if gap < 1.0:
        tone -= 1.2
    far = math.hypot(dx, dy * 1.25)
    if r > 0.86 and d < 12 and far < 3.6:                      # a cap that grows there
        return EXTRA + (0 if far > 2.8 else 4 if far < 2 and dx < 0 and dy < 0 else 3 if dx + dy < 0.5 else 2)
    return tone


def fungus_face(wx, down):
    for x0, y0, half in SHELVES:
        at = ring(wx - x0)
        if abs(at) <= half and 0 <= down - y0 <= 2 and abs(at) <= half - (down - y0 == 0) - (down - y0 == 2) * 2:
            return EXTRA + ((4 if at < 0 else 3) if down == y0 else (2 if at < half - 1 else 1) if down == y0 + 1 else 1)
        if abs(at) <= half - 1 and down == y0 + 3:
            return EXTRA
    for x0, long in DRIPS:
        if ring(wx - x0) == 0 and down <= long:
            return EXTRA + (6 if down >= long - 1 or down < 2 else 5)
    gap, dx, dy, r = nearest(wx, down, FUNGUS_FACE, 0.95, 1.0, 0)
    tone = 4.3 - 0.16 * down + (r - 0.5) * 1.1 - 0.26 * dx - 0.2 * dy
    return (0.9 if gap < 0.9 else tone) - max(0, 2 - down) + (rnd(wx % WIDE, down, 8) - 0.5) * 0.5


SEA_TOP = points(8, 5, 511)
SHELLS = [(5, 9), (8, 10), (7, 7), (22, 10), (35, 9), (38, 10), (37, 7), (52, 8)]


def sea_top(wx, wy, d):
    gap, dx, dy, r = nearest(wx, wy, SEA_TOP, 1.0, 0.8, HIGH)
    tone = 3.5 - 1.9 * min(1, max(0, d - 2) / 11) + (soft(wx, wy, 521, 8) - 0.5) * 1.2
    far = math.hypot(dx, dy * 1.3)
    if r > 0.35 and far < 1.2 + r * 1.8:                       # holes worn by the water
        tone += -1.9 if dy < 0.6 else -0.7
    elif r > 0.35 and far < 2.2 + r * 1.8 and dy > 0:
        tone += 0.9
    return tone


def sea_face(wx, down):
    for i, (x0, y0) in enumerate(SHELLS):
        at, low = ring(wx - x0), down - y0
        if abs(at) <= 1 and 0 <= low <= 2 and not (low == 0 and at):
            return EXTRA + ((0 if low == 2 and at == 0 else 3 if at <= 0 else 4) if i % 4 != 3 else (6 if at < 0 or low == 0 else 5))
    weed = 9.5 - 2.4 * soft(wx, 0, 531, 4) - (1.8 if wx % 5 == 2 else 0)
    if down > weed:                                            # weed as high as the tide comes
        return EXTRA + (2 if down < weed + 1 else 1 if (wx + down) % 3 else 0)
    y = down + 1.4 * math.sin(wx * math.pi / 16 + 2)
    tone = 4.6 - 0.14 * down + 1.1 * math.sin(y * 1.35) + (soft(wx, down, 541, 4) - 0.5) * 1.6
    return tone - max(0, 2 - down)


CRYSTAL_TOP, PRISMS = points(5, 3, 811), points(10, 1, 821, high=14)


def crystal_top(wx, wy, d):
    """Big cut faces, each with one tone, and a bright line where two meet."""
    gap, dx, dy, r = nearest(wx, wy, CRYSTAL_TOP, 1.0, 0.8, HIGH)
    side = 0.8 if dx * 0.7 + dy < -1 else -0.5 if dx - dy > 1 else 0.1
    tone = 3.2 - 1.8 * min(1, max(0, d - 2) / 11) + side * 0.9 + (r - 0.5) * 0.6
    if gap < 0.8:
        tone += 1.0 if dx + dy < 0 else -0.8
    if r > 0.8 and d < 10 and math.hypot(dx, dy) < 2.4:        # rose quartz in it
        return EXTRA + (6 if dx + dy < -1 else 5 if dx < 1 else 4)
    return tone


def crystal_face(wx, down):
    """Upright prisms: a light side, a dark side and a cut top."""
    gap, dx, dy, r = nearest(wx, 0, PRISMS, 1.0, 99, 0)
    top = 1 + 4 * r + abs(dx) * 0.8
    if down < top:
        return 1.2 + 0.2 * down
    tone = 4.6 - 0.12 * down + (1.0 if dx < -0.5 else -1.1 if dx > 1 else 0) + (r - 0.5) * 0.6
    if gap < 0.8:
        tone = 1.0
    elif down < top + 1.1:
        tone += 1.2
    return tone


BASALT, COLUMNS = points(10, 6, 911), points(12, 1, 921, high=14)


def sunless_top(wx, wy, d):
    gap, dx, dy, r = nearest(wx, wy, BASALT, 1.0, 0.85, HIGH)
    tone = 3.4 - 1.9 * min(1, max(0, d - 2) / 11) + (r - 0.5) * 1.5
    if gap < 0.9:
        tone -= 1.4
    elif gap < 1.9 and dx + dy < 0:
        tone += 0.7
    return tone


def sunless_face(wx, down):
    """Columns of black rock, wet at the foot."""
    gap, dx, dy, r = nearest(wx, 0, COLUMNS, 1.0, 99, 0)
    if down < 2.2 * r:
        return 1.4
    tone = 4.2 - 0.17 * down + (r - 0.5) * 1.4 - 0.45 * dx
    if gap < 0.8:
        tone = 0.8
    elif (down + int(r * 9)) % 6 == 0:                         # they break across
        tone -= 1.0
    if down >= 10 and (wx * 3 + down * 5) % 11 < 2:
        return EXTRA + (5 if down == 10 else 4)
    return tone


def city_top(wx, wy, d):
    """The top of a wall: slabs of cut stone."""
    row = int(wy // 8)
    x, y = (wx + (row % 2) * 8) % 16, wy % 8
    r = rnd(int(((wx + (row % 2) * 8) % WIDE) // 16), row % (HIGH // 8), 1011)
    tone = 3.5 - 1.7 * min(1, max(0, d - 2) / 11) + (r - 0.5) * 0.9 + (soft(wx, wy, 1021, 4) - 0.5) * 0.8
    if x < 1 or y < 1:
        return tone - 1.5
    if x < 2 or y < 2:
        return tone + 0.7
    return tone


IVY = [(9, 8), (12, 5), (30, 10), (33, 6), (51, 7)]


def city_face(wx, down):
    """Two courses of blocks under a cornice."""
    for x0, long in IVY:
        at = ring(wx - x0 - round(0.7 * math.sin(down + x0)))
        if down <= long and -1 <= at <= 1 and (at == 0 or (down + int(at)) % 3):
            return EXTRA + (4 if at == 1 else 6 if at == -1 and down % 2 else 5)
    if down < 3:
        return (5.6, 4.6, 1.6)[int(down)]
    y = down - 3
    row = int(y // 5)
    x = (wx + row * 5) % 11 if wx < 55 else (wx + row * 5) % 9
    tone = 4.2 - 0.13 * down + (rnd(int((wx + row * 5) // 11), row, 1031) - 0.5) * 1.1 + (rnd(wx % WIDE, down, 8) - 0.5) * 0.5
    if x == 0 or y % 5 == 4:
        return 1.3
    if x == 1 or y % 5 == 0:
        tone += 0.8
    if rnd(int(wx // 2), down, 1041) > 0.95:                   # chips
        tone -= 1.4
    return tone


LOOK = {"crystal": (crystal_top, crystal_face), "sunless": (sunless_top, sunless_face), "city": (city_top, city_face),
        "root": (root_top, root_face), "ice": (ice_top, ice_face), "sand": (sand_top, sand_face),
        "fungus": (fungus_top, fungus_face), "sea": (sea_top, sea_face)}


def edge(name):
    """The lit rim of the top: moss in root caves, snow on ice, slime in the bogs."""
    colours, more = ROCK[name], MORE[name]

    def draw(wx, wy, tone):
        spot = soft(wx, wy, 611, 4)
        if name == "root" and spot > 0.42:
            return more[int(max(4, min(7, tone + 1.2 + (rnd(wx % WIDE, wy % HIGH, 3) - 0.5))))]
        if name == "ice":
            tone += 0.8
        if name == "city" and spot > 0.72:
            return more[6 if tone > 5 else 5]
        if name == "fungus" and spot > 0.66:
            return more[6 if tone > 5 else 5]
        return pick(colours, max(0.4, min(6.4, tone)))
    return draw


def rock_of(name):
    size = draw_rock.CELL
    draw_rock.ROCK, draw_rock.MORE = ROCK[name], MORE[name]
    draw_rock.top_tone, draw_rock.face_tone = LOOK[name]
    draw_rock.edge_colour = edge(name)
    sheet = Image.new("RGBA", (size * 64, size * 32))
    for mask in filter(draw_rock.possible, range(256)):
        for ox in range(4):
            for oy in range(2):
                sheet.paste(draw_rock.rock_cell(mask, ox, oy), ((mask % 16 + 16 * ox) * size, (mask // 16 + 16 * oy) * size))
    return sheet


def rock(parts, file):
    sheet = Image.new("RGBA", (parts[0].width, parts[0].height * len(parts)))
    for i, part in enumerate(parts):
        sheet.paste(part, (0, i * part.height))
    sheet.save(os.path.join(OUT, "pack", file))


# --- Floor -------------------------------------------------------------------------------------

FLOOR = {
    "root": hexed("33241b", "443126", "574033", "6b5141", "826553"),
    "ice": hexed("4a7ba8", "639ac4", "80b6d8", "9fcfe6", "c8eaf6"),
    "sand": hexed("7d5230", "99693c", "b4834c", "c99c62", "dfba82"),
    "fungus": hexed("232a1c", "303a26", "404c30", "536040", "6b7850"),
    "sea": hexed("33484e", "455f64", "5a777a", "729090", "93aea8"),
    "crystal": hexed("38336c", "443f7f", "514c90", "635ea4", "8a88c6"),
    "sunless": hexed("34404c", "44525f", "566673", "6b7d88", "8b9ea5"),
    "city": hexed("3b343f", "4e464f", "635a60", "797072", "968b86"),
}


def floor_tile(name, v):
    img = Image.new("RGBA", (T, T))
    spots = [(rnd(i, v, 701) * T, rnd(i, v, 702) * T, rnd(i, v, 703)) for i in range(3 if name == "ice" else 5)]
    wrap = lambda d: (d + T / 2) % T - T / 2
    for x in range(T):
        for y in range(T):
            near = sorted((math.hypot(wrap(x - a), wrap(y - b) * 1.2), r, wrap(x - a), wrap(y - b)) for a, b, r in spots)
            gap, r, dx, dy = near[1][0] - near[0][0], near[0][1], near[0][2], near[0][3]
            grain = rnd(x, y, v + 40) - 0.5
            if name == "sand":
                tone = 2.1 + 0.6 * math.sin((y + 1.3 * math.sin(x * math.pi / 8 + v)) * math.pi / 4) + grain * 0.8
            elif name == "ice":
                tone = 2.2 + (r - 0.5) * 0.7 + (1.3 if gap < 0.8 else 0) + (0.6 if (x + y) % 16 in (2, 3) else 0)
            elif name == "crystal":
                tone = 1.9 + (r - 0.5) * 0.9 + (0.9 if gap < 0.8 and dx + dy < 0 else -0.6 if gap < 0.8 else 0) + (0.3 if dx * 0.7 + dy < 0 else -0.2)
            elif name == "sunless":
                tone = 1.9 + 0.7 * math.sin((y + 1.2 * math.sin((x + 3) * math.pi / 8 + v)) * math.pi / 4) * math.sin(x * math.pi / 16 + v) + grain * 0.8
            elif name == "city":                               # slabs, half a tile each, some worn
                slab = rnd(x // 8, y // 8, v + 60)
                tone = 2.1 + (slab - 0.5) * 0.9 + grain * 0.4
                if x % 8 == 0 or y % 8 == 0:
                    tone = 0.5
                elif x % 8 == 1 or y % 8 == 1:
                    tone += 0.8
                if slab > 0.8 and abs((x % 8) - (y % 8) * 0.7 - 1) < 0.8:
                    tone -= 1.3
            elif name == "root":
                tone = 1.9 + grain * 1.5 + (0.7 - 0.12 * (dx + dy) if r > 0.7 and near[0][0] < 2.4 else 0)
            elif name == "fungus":
                tone = 1.9 + grain * 0.7 - 0.10 * (dx + dy) + (-0.8 if gap < 0.8 else 0)
            else:
                tone = 1.9 + 0.5 * math.sin((x + y * 0.5) * math.pi / 8 + v) * math.sin(y * math.pi / 8) + grain * 0.9
            img.putpixel((x, y), tuple(pick(FLOOR[name], max(0, min(4, tone)))[:3]) + (255,))
    return img


def floors(names, first, file):
    terrain_rows([[floor_tile(name, v) for v in range(8)] for name in names], first).save(os.path.join(OUT, file))


# --- What lies on it ---------------------------------------------------------------------------

def stamp(img, x, y, rows, colours):
    for j, row in enumerate(rows):
        for i, c in enumerate(row):
            if c != "." and 0 <= x + i < 16 and 0 <= y + j < 16:
                img.putpixel((x + i, y + j), tuple(colours[int(c)][:3]) + (255,))


THINGS = {
    "root": [["....33......", "..33223..33.", ".32111.33221", "32100..2110.", "210....100..", "10.........."],
             ["..76..", ".7665.", "766554", "455544", ".4444."],
             [".33.......33", "3223....3321", ".11233332210", "...11222110.", ".....0000..."],
             ["...7...", "7..6.7.", "67.5.65", ".655.5.", "..544.."]],
    "ice": [["....2...", "...21...", "..2211..", "..211...", ".22110..", ".21100..", "2211003.", ".333333."],
            ["2..2...", "12.1.2.", ".112112", "2211.0.", ".01121.", "2.1..12", "...2..."],
            [".2222...", "21111220", "11110013", ".333333."],
            ["..2.....", "..21..2.", ".221.221", ".210.210", "22102110", ".333333."]],
    "sand": [["..1221..", "...20...", "..1222..", ".122222.", "11222220", "10101010", "12222220", ".222220.", "..0000.."],
             ["1.......", "21.....1", ".21...12", "..2111.0", "...00..."],
             ["..111...", ".12221..", "1222220.", "02222200", ".0000000"],
             [".1.1.1.", "121212.", ".22222.", "..000.."]],
    "fungus": [["..333...", ".34432..", "3344322.", "2222211.", "..44....", "..43....", "..00...."],
               [".44...", "4443..", "4433.4", "0330.3", ".00..0"],
               ["...6....", ".666656.", "66655565", ".555555.", "...55..."],
               ["..33..33.", ".3422.322", ".211..21.", "..4...4..", "..4...4..", "..0...0.."]],
    "sea": [["..3.3.3..", ".3434343.", ".3434343.", "..34343..", "...343...", "....0...."],
            ["2...2..", ".2..1.2", ".1.21.1", ".12.121", "..1111.", "..000.."],
            ["...6...", "...5...", "6665666", ".55555.", "..555..", ".65.56.", "55...55"],
            [".333..", "34443.", "343343", "344443", ".0000."]],
    "forest": [["..22....", ".2322...", "111111..", "..5..22.", "..4.2321", "..4..5.."],
               [".22..", "2322.", "11111", "..5..", "..4.."],
               ["....2...", ".2.23.2.", "23211122", ".5..5.5.", ".4..4.4."],
               [".3...2.", "2.2.3.2", "...2...", ".2...3."]],
    "crystal": [["...3....", "..32....", "..321.3.", "3.321.32", "321213.1", "01010100"],
                ["..66...", ".6655..", "665554.", ".55444.", "..000.."],
                ["3...2..", ".2.....", "...32.1", ".1.10.."],
                ["..3...", ".321..", ".3210.", ".3210.", "..10.."]],
    "sunless": [["333......", "3.3333333", "33.1.1.1.", ".1.1.1.1."],
                [".222..", "23221.", "222111", ".1000."],
                ["..5..5.", ".5.45..", "..44.5.", ".4..4.."],
                ["..222...", ".23221..", ".22211.2", "..111.21"]],
    "city": [["..33....", ".3322...", "3222213.", "22211322", ".1100110"],
             ["..6..6..", ".65.655.", "6556554.", ".45544.."],
             [".777.", "7...7", "7...7", ".777."],
             ["33333", "32221", "32121", "32221", "31111", "00000"]],
}


def decor():
    names = REGIONS + ["forest"] + DEEPS
    sheet = Image.new("RGBA", (16 * 8, 16 * len(names)))
    for row, name in enumerate(names):
        for v in range(8):
            cell = Image.new("RGBA", (16, 16))
            rows = THINGS[name][v % 4]
            if v > 3:                                          # the same, seen from the other side
                rows = [r.ljust(max(map(len, rows)), ".")[::-1] for r in rows]
            stamp(cell, (16 - max(map(len, rows))) // 2 + (v % 3) - 1, (16 - len(rows)) // 2 + (v % 2), rows, MORE[name])
            for x in range(15, -1, -1):                        # a soft shadow below and to the right
                for y in range(15, -1, -1):
                    if cell.getpixel((x, y))[3] == 0 and x and y and cell.getpixel((x - 1, y - 1))[3] == 255:
                        cell.putpixel((x, y), (13, 10, 31, 70))
            sheet.paste(cell, (v * 16, row * 16))
    sheet.save(os.path.join(OUT, "region_decor.png"))


if __name__ == "__main__":
    with Pool(4) as pool:                                     # each takes a while
        sheets = pool.map(rock_of, REGIONS + DEEPS, 1)
    rock(sheets[:len(REGIONS)], "region_rock.png")
    rock(sheets[len(REGIONS):], "deep_region_rock.png")
    floors(REGIONS, FIRST, "region_floor.png")
    floors(DEEPS, FIRST + len(REGIONS), "deep_region_floor.png")
    decor()
    print("%d cave regions" % len(REGIONS + DEEPS))
