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
EXTRA = 20                  # a tone from here on is a colour of its own: MORE[tone - EXTRA] (draw_regions.py)
MORE = []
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


def edge_colour(wx, wy, tone):
    """The worn edge of the top; draw_regions.py lets things grow there."""
    return pick(ROCK, max(0.4, min(6.4, tone)))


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
                if tone >= EXTRA:
                    px[x, y] = MORE[int(tone) - EXTRA]
                    continue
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
            if tone >= EXTRA and d >= 2.6:
                px[x, y] = MORE[int(tone) - EXTRA]
                continue
            if d < 2.6:                                      # the worn edge catches the light
                tone = 5.9 if far[0] < 2.8 or far[3] < 2.8 else 5.5 if far[2] < 2.8 else 4.4
                tone -= 1.0 if nearest(wx, wy, TOP_STONES, 1.0, 0.85, HIGH)[0] < 1.0 else 0
                tone += 0.8 * (soft(wx, wy, 41, 2) - 0.5)
                px[x, y] = edge_colour(wx, wy, tone)
                continue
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

def seams(put, tones, y0, ore, col):
    """Metal that runs through the rock: one thick seam with thinner ones that branch off it. The
    rock shows in between. The stone above throws its shade on it, the lower lip catches light."""
    turn = -1 if ore % 2 else 1
    paths = [(-9, 9, 0.0, 0.38, 2.7), (-3, 9, -3.6, -0.55, 1.5), (-9, 3, 4.4, -0.30, 1.3)]
    inside = {}
    for n, (start, end, at, lean, half) in enumerate(paths):
        for step in range(start * 2, end * 2 + 1):
            along = step / 2
            middle = y0 + at + along * lean * turn + 0.9 * math.sin(along * 0.8 + ore * 1.7 + n * 2)
            taper = min(1, (end - along) / 5 + 0.25, (along - start) / 5 + 0.25)
            wide = half * taper * (0.75 + 0.5 * rnd(int(along + 20) // 2, n + ore * 5, col))
            x = int(math.floor(12 + along))
            for y in range(int(middle - wide - 1), int(middle + wide + 2)):
                if abs(y - middle) <= wide:
                    inside[x, y] = max(inside.get((x, y), 0), 1 - abs(y - middle) / (wide + 0.5))
    for (x, y), deep in inside.items():
        tone = 1.7 + 1.1 * deep + (rnd(x // 2, y, ore + 40) - 0.45) * 1.8
        if (x, y - 1) not in inside:
            tone = 0.5                                        # sunk into the rock
        elif (x, y + 1) not in inside:
            tone += 0.6
        put(x, y, pick(tones, max(0, min(4, tone))))
    for n in range(3):                                        # glints
        best = [p for p, deep in sorted(inside.items()) if deep > 0.55 and 5 < p[0] < 18]
        if best:
            x, y = best[int(rnd(n, ore, 90 + col) * len(best))]
            put(x, y, tones[4])
            put(x + 1, y, tones[3])


# soft, clean colours, dark to light; the first is the line round a stone
GEMS = [hexed("3b3450", "665c84", "9288b4", "beb6d8", "e2ddf0", "fbf9ff"),      # quartz
        hexed("4a2620", "8c4a24", "c67c30", "eaac4c", "f8d68a", "fff6d8"),      # amber
        hexed("46182e", "82284a", "bc4664", "e07484", "f4aeb0", "ffeceb"),      # ruby
        hexed("232a56", "3c508e", "5c7cc0", "86a8e0", "bcd4f6", "f2f9ff"),      # sapphire
        hexed("16383a", "24685a", "3e9c78", "70c896", "b4e8bc", "f0ffee")]      # emerald
# (x, y of the foot, which way it points in degrees from up, length, half its width), the back ones
# first. Two for the face of a wall, then four for the top of the rock.
GEM_SPOTS = [
    [(8, 20, -28, 6, 1.6), (15, 20, 24, 7, 1.8), (11.5, 21, -4, 8, 2.5)],
    [(14, 20, 14, 8, 2.4), (9, 21, -18, 6, 2.0), (17, 21, 44, 4, 1.3)],
    [(9, 18, -34, 7, 1.9), (15, 17, 30, 8, 2.1), (12, 19, -3, 11, 2.9), (16.5, 20, 58, 5, 1.5)],
    [(10, 14, 62, 9, 2.4), (14, 19, -48, 10, 2.8), (8.5, 19, -80, 4, 1.4)],
    [(9.5, 19, -14, 9, 2.7), (15, 20, 22, 6, 2.0), (6.5, 20, -50, 4, 1.4)],
    [(13, 15, 18, 8, 2.3), (9, 20, -60, 5, 1.7), (12, 20, 76, 7, 2.1)]]


def gem(tones, x0, y0, turn, tall, half):
    """One cut stone lying or standing at any angle: three long faces, a cut tip, light from the
    north west. {(x, y): colour}, with a line round it."""
    way = (math.sin(math.radians(turn)), -math.cos(math.radians(turn)))
    side = (-way[1], way[0])
    lit = -(side[0] * 0.75 + side[1] * 0.65)                  # how much its right face looks at the light
    tip = half * 1.5
    shape = {}
    for x in range(CELL):
        for y in range(CELL):
            dx, dy = x + 0.5 - x0, y + 0.5 - y0
            up, off = dx * way[0] + dy * way[1], dx * side[0] + dy * side[1]
            wide = half * (0.88 + 0.12 * min(1, max(0, up) / (tall * 0.5))) if up < tall - tip else half * (tall - up) / tip
            if not -0.4 <= up <= tall or abs(off) > wide:
                continue
            at = off / max(half, 0.1)
            tone = 2.9 + (0.95 * lit if at > 0.34 else -0.95 * lit if at < -0.3 else 0.25) + 0.7 * (up / tall - 0.5)
            if up > tall - tip:
                tone += 0.75 if at * lit > -0.2 else 0.2       # the cut tip catches the light
            shape[x, y] = pick(tones, max(1, min(4.6, tone)))
    ridge = [(math.floor(x0 + way[0] * u - side[0] * half * 0.3 * (1 if lit < 0 else -1)), math.floor(y0 + way[1] * u - side[1] * half * 0.3 * (1 if lit < 0 else -1)))
             for u in (tall * 0.62, tall * 0.74)]
    if half >= 1.9:
        for p in ridge:
            if p in shape:
                shape[p] = tones[5]
    line = {(x + a, y + b): tones[0] for x, y in shape for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)) if (x + a, y + b) not in shape}
    return {**line, **shape}


def pocket(cell, spots, seed):
    """The hollow in the rock that they sit in: only shade, so it takes the colour of any rock."""
    def inside(x, y):
        best = 9.0
        for x0, y0, turn, tall, half in spots:
            for u in (0, 0.3, 0.6):
                cx, cy = x0 + math.sin(math.radians(turn)) * tall * u, y0 - math.cos(math.radians(turn)) * tall * u
                best = min(best, math.hypot((x + 0.5 - cx) * 0.9, y + 0.5 - cy) - half - 1.5 + u)
        return best + 1.6 * (rnd(x // 2, y // 2, seed) - 0.5)
    for x in range(4, 20):
        for y in range(3, 23):
            d = inside(x, y)
            if d < 0:
                cell.putpixel((x, y), (12, 9, 24, 150 if d < -1 else 105))


def gems(cell, tones, spots, seed):
    spots = [(x, y - 1.5, turn, tall, half) for x, y, turn, tall, half in spots]
    pocket(cell, spots, seed)
    for spot in spots:
        for (x, y), c in gem(tones, *spot).items():
            if 4 <= x < 20 and 2 <= y < 23:
                cell.putpixel((x, y), tuple(c[:3]) + (255,))


def veins():
    """Six pictures of each: two for the face of a wall, four for the top of the rock."""
    sheet = Image.new("RGBA", (CELL * 6, CELL * len(ORES)))
    for ore, colours in enumerate(ORES):
        tones = [rgb(c) for c in colours]
        for col in range(6):
            cell = Image.new("RGBA", (CELL, CELL))
            put = lambda x, y, c: cell.putpixel((x, y), tuple(c[:3]) + (255,)) if 4 <= x < 20 and 2 <= y < 24 else None
            if ore >= GEMS_FROM:
                gems(cell, GEMS[ore - GEMS_FROM], GEM_SPOTS[col], col)
            else:
                seams(put, tones, 16 if col < 2 else 15, ore, col)
            sheet.paste(cell, (col * CELL, ore * CELL))
    sheet.save(os.path.join(PACK, "veins.png"))


def glow():
    """Only light: the stones of the rock show through."""
    sheet = Image.new("RGBA", (GLOW * len(ORES), GLOW))
    for ore, colours in enumerate(ORES):
        tint = GEMS[ore - GEMS_FROM][3] if ore >= GEMS_FROM else rgb(colours[3])
        for x in range(GLOW):
            for y in range(GLOW):
                light = 1 - math.hypot(x - 39.5, y - 39.5) / 34
                step = int(max(0, light) ** 1.4 * 5 + (((x + y) % 2) * 0.5 + 0.25)) / 5
                if light > 0 and step > 0:
                    sheet.putpixel((ore * GLOW + x, y), tint[:3] + (int(64 * step),))
    sheet.save(os.path.join(PACK, "ore_glow.png"))


def boulders():
    """Iron in the boulders of the other rocks. The ore is part of the stone: seams that run right
    through it, in the light and shade of the boulder itself, a little sunk in and with glints."""
    tones = hexed("35161a", "5e2a24", "96472e", "c97443", "eba66e", "ffe2b4")
    path = os.path.join(PACK, "rocks.png")
    sheet = Image.open(path).convert("RGBA")
    stones = Image.open(os.path.join(PACK, "stones.png")).convert("RGBA")
    for column in range(6):
        rock = stones.crop((column * 32, 0, column * 32 + 32, 32))
        old = rock.copy()
        solid = {(x, y) for x in range(32) for y in range(32) if rock.getpixel((x, y))[3] > 200}
        inner = {p for p in solid if all((p[0] + a, p[1] + b) in solid for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)))}
        light = {p: sum(old.getpixel(p)[:3]) / 3 for p in inner}
        low, high = min(light.values()), max(light.values())
        x0, x1 = min(p[0] for p in solid), max(p[0] for p in solid)
        y0, y1 = min(p[1] for p in solid), max(p[1] for p in solid)
        lean = (0.55, -0.5, 0.4)[column % 3]                  # the layers of the stone, all one way
        tall = (y1 - y0)
        seams = [(0.30, 1.5), (0.60, 2.3), (0.88, 1.2)] if tall > 14 else [(0.42, 1.4), (0.78, 1.3)]

        def seam(x, y):
            """How deep in a seam this is, in px, or below 0."""
            best = -9.0
            for n, (at, half) in enumerate(seams):
                along = (x - (x0 + x1) / 2)
                middle = y0 + tall * at + along * lean + 1.5 * math.sin(along * 0.45 + n * 2 + column)
                wide = half * (0.72 + 0.6 * rnd(int(along + 40) // 3, n, column))
                best = max(best, wide - abs(y - middle))
            return best
        ore = {p for p in inner if seam(*p) > 0}
        for x, y in inner:
            if (x, y) in ore:
                tone = 1.1 + 3.2 * (light[x, y] - low) / max(1, high - low)
                if (x, y - 1) not in ore:
                    tone -= 1.0                               # in the shade of the stone above it
                elif (x, y + 1) not in ore:
                    tone += 0.5
                if rnd(x // 2, y, column + 9) > 0.8:
                    tone += 1.0
                elif rnd(x, y // 2, column + 5) < 0.16:
                    tone -= 0.8
                rock.putpixel((x, y), tuple(pick(tones, max(0, min(5, tone)))[:3]) + (255,))
            elif (x, y - 1) in ore:                           # the edge of the stone below catches the light
                rock.putpixel((x, y), tuple(mix(old.getpixel((x, y))[:3], (255, 250, 240), 0.3)[:3]) + (255,))
            elif (x, y + 1) in ore:
                rock.putpixel((x, y), tuple(mix(old.getpixel((x, y))[:3], INK, 0.35)[:3]) + (255,))
        sheet.paste(rock, (column * 32, 32))
    sheet.save(path)


if __name__ == "__main__":
    rocks()
    veins()
    glow()
    boulders()
    print("cave rock, ore, boulders")
