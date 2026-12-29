"""Draws the rock of the caves and the ore in it. All original.

Usage (from the project folder):   python tools/draw_rock.py      Requires Pillow.
Run it after import_pixel_crawler.py and draw_depth.py, before build_icons.py. It writes, in
assets/art/pack/:
  cave_rock.png  24 px cells, the tile is the 16 px square at (4, 8). Columns: which of N, E, S, W
                 are rock too, for each of the 4 tiles of the pattern across; rows: NE, SE, SW, NW,
                 for each of the 2 tiles of the pattern down
  veins.png      24 px cells, one row per ore: in a face, on top of solid rock
  ore_glow.png   80 px cells, one per ore: the light it throws on the rock around it
  rocks.png      row 1: boulders with iron in them
and the shadow at the foot of a wall, assets/art/rock_foot.png.

Rock is a solid block that you see from above and from the front: a top of worn stones that is
bright along its edge and darker further in, a lip, and a face of upright stones below it.
"""
import math
import os

from PIL import Image

from draw_holes import hexed, mix, pick, rnd
from import_pixel_crawler import CELL, E, GEMS_FROM, GLOW, N, NE, NW, ORES, S, SE, SW, W, possible, rgb

ART = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "art")
PACK = os.path.join(ART, "pack")
ROCK = hexed("191a24", "2a2c39", "3a3e4d", "4d5362", "656d7b", "7b8591", "98a3aa")
INK = (14, 13, 21)
WIDE, HIGH = 64, 32         # the pattern repeats after this many px
BACK, LIP = -6, 3           # where the top begins and ends in a tile, in px from its corner


def ring(d, size):
    return (d + size / 2) % size - size / 2


def soft(x, y, seed, step):
    """Smooth noise that repeats with the pattern."""
    i, j = math.floor(x / step), math.floor(y / step)
    f, g = x / step - i, y / step - j
    f, g = f * f * (3 - 2 * f), g * g * (3 - 2 * g)
    v = lambda a, b: rnd(a % (WIDE // step), b % (HIGH // step), seed)
    return (v(i, j) * (1 - f) + v(i + 1, j) * f) * (1 - g) + (v(i, j + 1) * (1 - f) + v(i + 1, j + 1) * f) * g


def points(across, down, seed, wide=WIDE, high=HIGH):
    return [((i + 0.5 * (j % 2) + 0.7 * rnd(i, j, seed)) * wide / across, (j + 0.7 * rnd(j, i, seed + 1)) * high / down, rnd(i, j, seed + 2))
            for j in range(down) for i in range(across)]


TOP_STONES = points(7, 4, 11)
FACE_STONES = points(8, 2, 21, high=14)


def nearest(x, y, stones, sx, sy, high):
    """The stone a point is on: (px to its border, x and y from its middle, its own number)."""
    near = sorted((math.hypot(ring(x - a, WIDE) / sx, (ring(y - b, high) if high else y - b) / sy), ring(x - a, WIDE), (ring(y - b, high) if high else y - b), r)
                  for a, b, r in stones)[:2]
    return near[1][0] - near[0][0], near[0][1], near[0][2], near[0][3]


def top_tone(wx, wy, d):
    gap, dx, dy, r = nearest(wx, wy, TOP_STONES, 1.0, 0.85, HIGH)
    tone = 3.5 - 1.9 * min(1.0, max(0.0, d - 2) / 11) + (r - 0.5) * 0.9
    tone += -0.10 * dx - 0.14 * dy                         # each stone is worn round
    if gap < 1.1:
        tone -= 1.5
    elif gap < 2.4 and dx + dy < 0:
        tone += 0.6
    return tone + 0.5 * (rnd(wx % WIDE, wy % HIGH, 5) - 0.5)


def face_tone(wx, down):
    """`down`: 0 under the lip to 12 at the foot."""
    gap, dx, dy, r = nearest(wx, down, FACE_STONES, 0.85, 1.25, 0)
    tone = 4.9 - 0.16 * down + (r - 0.5) * 1.3 - 0.20 * dx - 0.10 * dy
    if gap < 1.0:
        tone = 0.7
    elif gap < 2.2:
        tone += 1.0 if dx < 0 else -0.9
    if down < 2:
        tone -= 2.6 - down                                  # in the shade of the lip
    return tone + 0.6 * (rnd(wx % WIDE, down, 8) - 0.5)


def rock_cell(mask, ox, oy):
    px = {}
    for x in range(-1, 17):
        for y in range(-8, 16):
            if (x < 0 and mask & W) or (x > 15 and mask & E) or (y < 0 and mask & N):
                continue
            wx, wy = ox * 16 + x, oy * 16 + y
            rough = 2.4 * (soft(wx, wy, 31, 4) - 0.5)
            far = [99.0] * 4                                 # px to the open sides: N, E, S, W
            if not mask & N:
                far[0] = y - BACK + 1 + 2.0 * (soft(wx, 3, 33, 4) - 0.5)
            if not mask & E:
                far[1] = 15 - x + rough * 0.7
            if not mask & W:
                far[3] = x + rough * 0.7
            lip = LIP + round(1.8 * (soft(wx, 9, 35, 4) - 0.5))
            if not mask & S:
                far[2] = lip - y + 0.5
            # round corners
            for a, b in ((0, 1), (0, 3), (2, 1), (2, 3)):
                if far[a] < 4 and far[b] < 4 and (a == 0 or y <= lip):
                    far[a] = far[b] = 4 - math.hypot(4 - far[a], 4 - far[b])
            on_face = not mask & S and y > lip
            d = min(far[0], far[1], far[3]) if on_face else min(far)
            # open ground beyond a corner
            if mask & N and mask & W and not mask & NW:
                d = min(d, math.hypot(max(0, x), max(0, y - BACK)))
            if mask & N and mask & E and not mask & NE:
                d = min(d, math.hypot(max(0, 15 - x), max(0, y - BACK)))
            if mask & S and mask & W and not mask & SW:
                d = min(d, math.hypot(max(0, x), max(0, lip - y)))
            if mask & S and mask & E and not mask & SE:
                d = min(d, math.hypot(max(0, 15 - x), max(0, lip - y)))
            if on_face:
                down = y - lip - 1
                foot = 0.8 if down > 9 else 0
                side = min(far[1], far[3]) - foot
                if side < 0:
                    continue
                if side < 1 or y == 15:
                    px[x, y] = INK
                    continue
                tone = face_tone(wx, down)
                if far[3] - foot < 2.4:
                    tone += 0.8
                if far[1] - foot < 3:
                    tone -= 1.4
                px[x, y] = pick(ROCK, max(0, tone))
                continue
            if min(far) < 0 or (min(far) < 1 and far[2] > 1):
                if min(far) >= -0.3:
                    px[x, y] = INK
                continue
            tone = top_tone(wx, wy, d)
            if d < 2.6:                                      # the worn edge catches the light
                tone = 5.9 if far[0] < 2.8 or far[3] < 2.8 else 5.5 if far[2] < 2.8 else 4.4
                tone -= 1.0 if nearest(wx, wy, TOP_STONES, 1.0, 0.85, HIGH)[0] < 1.0 else 0
                tone += 0.8 * (soft(wx, wy, 41, 2) - 0.5)
            elif d < 4.2:
                tone = max(tone, 3.7)
            px[x, y] = pick(ROCK, max(0.4, min(6.4, tone)))
    img = Image.new("RGBA", (CELL, CELL))
    for (x, y), c in px.items():
        img.putpixel((x + 4, y + 8), tuple(c[:3]) + (255,))
    return img


def rocks():
    sheet = Image.new("RGBA", (CELL * 64, CELL * 32))
    for mask in filter(possible, range(256)):
        for ox in range(4):
            for oy in range(2):
                sheet.paste(rock_cell(mask, ox, oy), ((mask % 16 + 16 * ox) * CELL, (mask // 16 + 16 * oy) * CELL))
    sheet.save(os.path.join(PACK, "cave_rock.png"))
    foot = Image.new("RGBA", (20, 8))        # darkest right at the wall, a little to the east
    for x in range(20):
        for y in range(8):
            side = min(x, 19 - x) / 3
            foot.putpixel((x, y), (13, 10, 24, int(150 * min(1, side + 0.34) * (1 - (y // 2) / 4))))
    foot.save(os.path.join(ART, "rock_foot.png"))


# --- Ore ------------------------------------------------------------------------------------

def chunks(put, solid, lumps, tones, seed, cracks=(), shade=lambda x, y: 0.0):
    """Ore that breaks out of the rock: a few big lumps with flat faces, drawn from the back to
    the front. `lumps`: (x, y, half width, half height). `cracks`: lines in the rock around it."""
    for (x0, y0), (x1, y1) in cracks:
        steps = int(max(abs(x1 - x0), abs(y1 - y0)))
        for i in range(steps + 1):
            x = round(x0 + (x1 - x0) * i / steps + (rnd(i // 2, seed) - 0.5) * 1.6)
            y = round(y0 + (y1 - y0) * i / steps)
            if (x, y) in solid:
                put(x, y, tones[0])
    for n, (cx, cy, rx, ry) in enumerate(lumps):
        corners = 6 if rx > 2 else 5
        turn = rnd(n, seed) * 1.0
        ends = []
        for i in range(corners):
            a = turn + i * math.tau / corners
            far = 0.88 + 0.24 * rnd(i, n, seed + 1)
            ends.append((cx + rx * far * math.cos(a), cy + ry * far * math.sin(a)))
        peak = (cx - rx * 0.22, cy - ry * 0.3)               # where the faces meet, towards the light
        inside = {}
        for x in range(int(cx - rx - 2), int(cx + rx + 3)):
            for y in range(int(cy - ry - 2), int(cy + ry + 3)):
                if (x, y) not in solid:
                    continue
                way = math.atan2(y - peak[1], x - peak[0])
                for i in range(corners):
                    (ax, ay), (bx, by) = ends[i], ends[(i + 1) % corners]
                    side = lambda px, py, qx, qy: (qx - px) * (y - py) - (qy - py) * (x - px)
                    if side(*peak, ax, ay) >= 0 and side(ax, ay, bx, by) >= 0 and side(bx, by, *peak) >= 0:
                        mx, my = (ax + bx) / 2 - peak[0], (ay + by) / 2 - peak[1]
                        light = -(mx * 0.6 + my * 0.8) / math.hypot(mx, my)
                        inside[x, y] = 2.6 + 2.1 * light
                        break
        for x, y in inside:
            for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1)):
                if (x + a, y + b) not in inside and (x + a, y + b) in solid:
                    put(x + a, y + b, tones[0])
        for (x, y), tone in inside.items():
            if (x - 1, y) not in inside and (x, y - 1) not in inside:
                tone += 0.8
            put(x, y, pick(tones, max(1, min(4, tone - shade(x, y)))))
        if rx > 2:
            x, y = round(peak[0]), round(peak[1])
            put(x, y, tones[4])
            if rx > 3:
                put(x - 1, y, tones[4])


def crystals(put, tones, spots):
    """Cut stones that grow out of one place: (x, y of the foot, lean, height, half width)."""
    for x0, y0, lean, tall, half in spots:
        shape = {}
        for i in range(tall):
            y = y0 - i
            mid = x0 + lean * i / tall
            w = half if i < tall - half * 1.6 else (tall - i) / 1.6
            for x in range(math.ceil(mid - w), math.floor(mid + w) + 1):
                side = (x - mid) / max(half, 1)
                shape[x, y] = 3.6 if side < -0.25 else 2.5 if side < 0.3 else 1.3
                if i > tall - half * 1.6 and side < 0.2:
                    shape[x, y] = 4
        for x, y in shape:
            for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                if (x + a, y + b) not in shape:
                    put(x + a, y + b, tones[0])
        for (x, y), tone in shape.items():
            put(x, y, pick(tones, tone))


def veins():
    sheet = Image.new("RGBA", (CELL * 2, CELL * len(ORES)))
    for ore, colours in enumerate(ORES):
        tones = [rgb(c) for c in colours]
        for col in (0, 1):
            cell = Image.new("RGBA", (CELL, CELL))
            put = lambda x, y, c: cell.putpixel((x, y), tuple(c[:3]) + (255,)) if 4 <= x < 20 and 2 <= y < 24 else None
            y0 = 12 if col == 0 else 9                       # in the face, or on the top
            if ore >= GEMS_FROM:
                y = 21 if col == 0 else 20
                crystals(put, tones, [(8, y - 1, -2, 7, 1.5), (15, y - 1, 3, 8, 1.5), (11, y, 0, 11, 2.2), (14, y + 1, 1, 5, 1.2), (7, y + 1, -1, 4, 1.0)])
            else:
                solid = {(x, y) for x in range(4, 20) for y in range(y0 - 1, 23)}
                y = 17 if col == 0 else 16
                swap = ore % 2 * 2
                chunks(put, solid, [(15, y - 2 + swap, 3.0, 2.6), (7.5, y + 1 - swap, 2.8, 2.6), (11, y, 4.9, 4.4), (16, y + 3 - swap, 2.0, 1.8), (6, y - 3 + swap * 2, 1.4, 1.3)],
                       tones, 70 + ore * 2 + col, [((11, y), (5, y - 5)), ((13, y), (19, y - 4)), ((12, y), (18, y + 5))])
            sheet.paste(cell, (col * CELL, ore * CELL))
    sheet.save(os.path.join(PACK, "veins.png"))


def glow():
    """Only light: the stones of the rock show through."""
    sheet = Image.new("RGBA", (GLOW * len(ORES), GLOW))
    for ore, colours in enumerate(ORES):
        tint = rgb(colours[3])
        for x in range(GLOW):
            for y in range(GLOW):
                light = 1 - math.hypot(x - 39.5, y - 39.5) / 34
                step = int(max(0, light) ** 1.4 * 5 + (((x + y) % 2) * 0.5 + 0.25)) / 5
                if light > 0 and step > 0:
                    sheet.putpixel((ore * GLOW + x, y), tint[:3] + (int(64 * step),))
    sheet.save(os.path.join(PACK, "ore_glow.png"))


def boulders():
    """Iron in the boulders of the other rocks: one thick seam, and a crumb of it at the foot."""
    tones = hexed("2b1a1c", "7c3a28", "c06c40", "ecaa78", "fff0d2")
    path = os.path.join(PACK, "rocks.png")
    sheet = Image.open(path).convert("RGBA")
    stones = Image.open(os.path.join(PACK, "stones.png")).convert("RGBA")
    for column in range(6):
        rock = stones.crop((column * 32, 0, column * 32 + 32, 32))
        solid = {(x, y) for x in range(32) for y in range(32) if rock.getpixel((x, y))[3] > 200}
        solid = {p for p in solid if all((p[0] + a, p[1] + b) in solid for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)))}
        put = lambda x, y, c: rock.putpixel((x, y), tuple(c[:3]) + (255,)) if (x, y) in solid else None
        light = {p: sum(rock.getpixel(p)[:3]) / 3 for p in solid}
        shade = lambda x, y: 0.9 if light.get((x, y), 200) < 120 else 0.0
        xs, ys = [p[0] for p in solid], [p[1] for p in solid]
        x0, x1, y0, y1 = min(xs), max(xs), min(ys), max(ys)
        big = min(1.0, (x1 - x0) / 24)
        at = lambda u, v: (x0 + (x1 - x0) * u, y0 + (y1 - y0) * v)
        u, v = [(0.42, 0.55), (0.55, 0.6), (0.5, 0.5)][column % 3]
        cx, cy = at(u, v)
        lumps = [(cx + 5 * big, cy - 3.4 * big, 3.2, 2.9), (cx - 4.6 * big, cy + 2.6 * big, 3.1, 2.8), (cx, cy, 4.8 * big + 0.4, 4.2 * big + 0.4),
                 (cx + 5 * big, cy + 3.6 * big, 2.4, 2.2), (*at(0.2, 0.32), 1.9, 1.7), (*at(0.82, 0.86), 1.8, 1.6), (*at(0.6, 0.14), 1.5, 1.4)]
        chunks(put, solid, lumps, tones, 130 + column, [((cx, cy), at(0.05, 0.3)), ((cx, cy), at(0.98, 0.35)), ((cx, cy), at(0.75, 1.0)), ((cx, cy), at(0.6, 0.05))], shade)
        sheet.paste(rock, (column * 32, 32))
    sheet.save(path)


if __name__ == "__main__":
    rocks()
    veins()
    glow()
    boulders()
    print("cave rock, ore, boulders")
