"""Draws what cave-ins need (original art). The stones are sculpted (sculpt_big.py).

    python tools/draw_cracks.py       after draw_rock.py, draw_deeps.py and draw_regions.py

- assets/art/cracks.png: 24 px cells that lie over cave_rock.png, one crack network that runs on from
  tile to tile and repeats every 4 across and 2 down: rows 0 and 1 solid rock, 2 and 3 a face.
  See-through dark and light only, so they fit rock of any colour
- assets/art/rubble.png: 32 px cells, a row for each kind of cave and region of the Deeps, in the colours
  of its rock: 3 heaps, then a falling stone"""
import math
import random

from PIL import Image

from sculpt_big import Sculpture, grain, ramp, spin

CELL, T = 24, 16
WIDE, HIGH = 64, 32
DEEP, LIT, PALE = (10, 8, 16, 235), (255, 246, 230, 150), (232, 222, 206, 52)
KINDS = [("cave_rock", 1), ("region_rock", 5), ("deep_rock", 1), ("deep_region_rock", 3), ("core_rock", 1), ("core_region_rock", 2)]   # sheets and how many each holds


def network():
    """{(x, y)} of the cracks: the borders between uneven slabs, some of them closed again."""
    rng = random.Random(8)
    slabs = [((i + 0.5 * (j % 2) + rng.uniform(0.1, 0.9)) * WIDE / 6, (j + rng.uniform(0.1, 0.9)) * HIGH / 3) for j in range(3) for i in range(6)]
    shut = {frozenset((a, b)) for a in range(18) for b in range(18) if a < b and rng.random() < 0.22}
    ring = lambda d, size: (d + size / 2) % size - size / 2
    wave = lambda x, y: (1.3 * math.sin(y * math.tau / 16 + 1) + 0.8 * math.sin(x * math.tau / 8), 1.2 * math.sin(x * math.tau / 16) + 0.7 * math.sin(y * math.tau / 8 + 2))
    out = set()
    owner = {}
    for x in range(WIDE):
        for y in range(HIGH):
            a, b = wave(x, y)
            near = sorted((math.hypot(ring(x + a - sx, WIDE), ring(y + b - sy, HIGH) * 1.1), i) for i, (sx, sy) in enumerate(slabs))
            owner[x, y] = (near[0][1], near[1][0] - near[0][0], frozenset((near[0][1], near[1][1])))
    for (x, y), (mine, gap, pair) in owner.items():
        if pair in shut:
            continue
        if owner[(x + 1) % WIDE, y][0] != mine or owner[x, (y + 1) % HIGH][0] != mine:
            out.add((x, y))
        elif gap < 0.9 and math.sin(x * 0.4) + math.sin(y * 0.55 + 1) > 0.2:   # it gapes here
            out.add((x, y))
    return out


def cell(cracks, ox, oy, face):
    img = Image.new("RGBA", (CELL, CELL))
    is_deep = lambda x, y: ((ox * T + x) % WIDE, (oy * T + y) % HIGH) in cracks
    for y in range(4 if face else 0, 15 if face else T):
        for x in range(T):
            if is_deep(x, y):
                c = DEEP
            elif is_deep(x - 1, y) or is_deep(x, y - 1):
                c = LIT
            elif any(is_deep(x + a, y + b) for a in (-2, -1, 0, 1, 2) for b in (-2, -1, 0, 1, 2) if abs(a) + abs(b) < 4):
                c = PALE
            else:
                continue
            img.putpixel((x + 4, y + 8), c)
    return img


def tones(sheet, row, rows):
    """Six tones of the rock on part of a sheet, dark to bright."""
    img = Image.open("assets/art/pack/%s.png" % sheet).convert("RGBA")
    high = img.height // rows
    x, y = 11 * CELL, row * high                                   # a face with rock on both sides
    found = sorted((c for ox in range(4) for c in img.crop((x + ox * 16 * CELL + 4, y + 8, x + ox * 16 * CELL + 20, y + 23)).get_flattened_data() if c[3] == 255),
                   key=lambda c: c[0] * 3 + c[1] * 6 + c[2])
    pick = [found[int(len(found) * k)] for k in (0.03, 0.22, 0.42, 0.62, 0.82, 0.97)]
    return "".join(" %02x%02x%02x" % c[:3] for c in pick).strip()


def stone(s, at, size, colours, rng, look):
    turn = spin(rng.uniform(0, 90), rng.uniform(-25, 25), rng.uniform(-25, 25))
    s.box(at, size, colours, turn, look, soft=1.3)


def heap(name, number):
    rng = random.Random(number * 7 + 3)
    s = Sculpture(32, 32, (16, 26))
    c = ramp(PALETTE[name])
    look = grain(0.12)
    big = [((-3, -1, 4), (9, 8, 8)), ((5, 1, 3), (8, 7, 6)), ((0, -3, 8), (8, 7, 7))]
    big = [big, [((3, -2, 5), (11, 9, 10)), ((-5, 1, 3), (7, 7, 6)), ((-2, 3, 2), (5, 4, 4))],
           [((-1, -2, 4), (13, 9, 7)), ((-4, 2, 2.4), (6, 5, 5)), ((5, 2, 2.6), (6, 5, 5)), ((2, -2, 9), (6, 6, 5))]][number]
    for at, size in big:
        stone(s, at, size, c, rng, look)
    for _ in range(5):
        a = rng.uniform(0, math.tau)
        stone(s, (math.cos(a) * 8.5, math.sin(a) * 4 + 1, 1), (2.6, 2.4, 2.2), c, rng, look)
    return s.print()


def falling(name):
    rng = random.Random(5)
    s = Sculpture(32, 32, (16, 20))
    c = ramp(PALETTE[name])
    for at, size in (((-1, 0, 5), (10, 8, 8)), ((2, 0, 6), (8, 8, 9)), ((0, 1, 3), (8, 7, 6))):
        stone(s, at, size, c, rng, grain(0.12))
    return s.print()


PALETTE = [tones(sheet, row, rows) for sheet, rows in KINDS for row in range(rows)]

if __name__ == "__main__":
    cracks = network()
    sheet = Image.new("RGBA", (4 * CELL, 4 * CELL))
    for ox in range(4):
        for oy in range(4):
            sheet.paste(cell(cracks, ox, oy % 2, oy > 1), (ox * CELL, oy * CELL))
    sheet.save("assets/art/cracks.png")
    rubble = Image.new("RGBA", (4 * 32, len(PALETTE) * 32))
    for row in range(len(PALETTE)):
        for col in range(4):
            rubble.paste(heap(row, col) if col < 3 else falling(row), (col * 32, row * 32))
    rubble.save("assets/art/rubble.png")
    print("cracks and rubble")
