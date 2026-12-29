"""Draws the ways down into the caves (landmarks.gd): assets/art/ways.png, 96 px cells in one row:
mine head, sinkhole in grass, sinkhole in the desert, hollow tree, crevasse, well.
Also cave_stairs.png (24 px, the way down inside a hill), daylight.png (what falls through a
hole into the cave) and hanging.png (roots and icicles over the mouth of a hillside cave).
All original. Light comes from the north-west, as everywhere.

Usage (from the project folder):   python tools/draw_ways.py      Requires Pillow.
Run draw_cliffs.py first: the rock takes its colours from cliff_colours.png.
"""
import math
import os
import random

from PIL import Image

from draw_climbs import DARK, DEEP, FACE, HERE, INK, LIGHT, ROPE, ROPE_DARK, SHADOW, SHINE, WOOD, box, dot, rgb, stake, strand

ART = os.path.join(HERE, "..", "assets", "art")
C = 96
FLOOR = [rgb(c) for c in ("171222", "211a30", "2f2640", "433856", "5c5070", "7b6f8c")]   # the caves, dark to lit
VOID = rgb("100c16")
BARK = [rgb(c) for c in ("2e1a18", "452c20", "5b3a28", "754c32", "93643f", "b58152")]
MOSS = [rgb(c) for c in ("2a4a2c", "41692f", "5f8c3a", "86ac48", "b0cc62")]
STONE = [rgb(c) for c in ("2a2a34", "464652", "62626e", "80808a", "a0a0a6", "c6c4c4")]
IRON = [rgb(c) for c in ("23242e", "3e4250", "646a7a", "9298a6", "c4c8d0")]


def new(size=C):
    return Image.new("RGBA", (size, size))


def tones_of(row):
    sheet = Image.open(os.path.join(ART, "cliff_colours.png")).convert("RGBA")
    return [sheet.getpixel((x, row)) for x in range(12)]


def outline(img, colour=INK):
    out = img.copy()
    for x in range(img.width):
        for y in range(img.height):
            if not img.getpixel((x, y))[3] and any(0 <= a < img.width and 0 <= b < img.height and img.getpixel((a, b))[3]
                    for a, b in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1))):
                out.putpixel((x, y), colour)
    return out


def on_ground(img, spots):
    """The shadow under what stands there: ellipses, to the lower right."""
    under = Image.new("RGBA", img.size)
    for cx, cy, rx, ry in spots:
        for x in range(img.width):
            for y in range(img.height):
                if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1:
                    under.putpixel((x, y), SHADOW)
    under.alpha_composite(img)
    return under


# --- Holes in the ground -----------------------------------------------------------------

def hole(tones, top_of, low_of, x0, x1, deep, seed, lit, grass):
    """You look in from the south: the far wall shows, the near one is hidden by its own edge."""
    rng = random.Random(seed)
    img = new()
    tops = {x: top_of(x) for x in range(x0, x1 + 1)}
    lows = {x: low_of(x) for x in range(x0, x1 + 1)}
    inside = lambda x, y: x in tops and tops[x] <= y <= lows[x]
    # trodden, cracked earth round the edge
    for x in range(x0 - 4, x1 + 5):
        for y in range(C):
            if inside(x, y):
                continue
            near = min((abs(i) + abs(j) for i in range(-4, 5) for j in range(-4, 5) if inside(x + i, y + j)), default=9)
            if near <= 2 or (near == 3 and (x * 7 + y * 5 + seed) % 3) or (near == 4 and (x * 5 + y * 3 + seed) % 4 == 0):
                img.putpixel((x, y), tones[5 if near == 1 else 4 if near == 2 else 3])
    middle = (x0 + x1) / 2
    for x in range(x0, x1 + 1):
        side = (x - middle) / ((x1 - x0) / 2)
        wall = min(lows[x] - tops[x], round(deep * (1 - 0.35 * abs(side) ** 3)))
        for y in range(tops[x], lows[x] + 1):
            down = y - tops[x]
            if down < wall:       # rock in broken layers, darker further down
                layer = (down + (x // 5 * 3 + seed) % 4) // 5
                joint = (down + (x // 5 * 3 + seed) % 4) % 5 == 4 or (x + layer * 3) % 7 == 0
                tone = 4.4 - 4.4 * down / deep + (0.7 if side > 0.45 else -0.9 if side < -0.55 else 0)
                tone -= 1.1 if joint else 0
                tone = int(max(-1, tone))
                img.putpixel((x, y), VOID if tone < 0 else tones[tone])
            else:                 # the floor of the cave, bright where daylight falls
                cx, cy, rx, ry = lit
                far = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2
                tone = 5 if far < 0.35 else 4 if far < 0.7 else 3 if far < 1.1 else 2 if far < 1.7 else 1
                if (x * 3 + y * 5 + (x * y) % 7) % 11 == 0:
                    tone = max(0, tone - 1)
                if down - wall < 2:
                    tone = max(0, tone - 2)
                img.putpixel((x, y), FLOOR[tone])
        img.putpixel((x, tops[x]), tones[0])
        for up in (1, 2):         # the near edge catches the light
            if lows[x] + up < C:
                img.putpixel((x, lows[x] + up), tones[5 if up == 1 else 2])
    for _ in range(5):            # stones that fell in
        x = rng.randint(int(lit[0] - lit[2]), int(lit[0] + lit[2]))
        y = rng.randint(int(lit[1] - lit[3] / 2), int(lit[1] + lit[3]))
        if inside(x, y + 3) and inside(x + 3, y + 3) and inside(x - 1, y - 1):
            box(img, x, y, x + 3, y + 2, tones[3])
            box(img, x, y, x + 2, y, tones[5])
            box(img, x + 3, y + 1, x + 3, y + 2, tones[1])
            box(img, x, y + 3, x + 3, y + 3, FLOOR[0])
    if grass:                     # turf hangs over the far edge
        for x in range(x0 + 1, x1):
            long = 1 + (x * 5 + seed) % 4 + (2 if (x * 3 + seed) % 11 == 0 else 0)
            for y in range(tops[x] - 2, tops[x] + long):
                dot(img, x, y, tones[6 if y < tops[x] - 1 else 7 if y < tops[x] + long - 1 else 8])
    return img


def way_in(img, x, top, bottom):
    strand(img, [(x + 1, y) for y in range(top + 5, bottom)])
    stake(img, x, top)
    box(img, x - 1, top - 1, x + 4, top - 1, INK)
    for y in range(top, top + 7):
        dot(img, x - 1, y, INK)
        dot(img, x + 4, y, INK)


def sinkhole(row, grass):
    wave = lambda x, s: 1.6 * math.sin(x * 0.31 + s) + 1.1 * math.sin(x * 0.73 + s * 2)
    half = lambda x: math.sqrt(max(0.0, 1 - ((x - 47.5) / 36.5) ** 2)) ** 0.8
    img = hole(tones_of(row), lambda x: round(63 - 24 * half(x) + wave(x, row)), lambda x: round(65 + 21 * half(x) + wave(x, row + 2)),
               12, 83, 24, 3 + row, (52, 75, 19, 8), grass)
    way_in(img, 40, 33, 72)
    return img


def crevasse():
    tones = tones_of(3)
    jag = [0, 2, 4, 2, 3, 0, -2, 0, 1, -2, -3, -1, 0]
    def middle(x):
        i = (x - 6) / 84 * (len(jag) - 1)
        a = int(i)
        return 76 + jag[a] + (jag[min(a + 1, len(jag) - 1)] - jag[a]) * (i - a) - (x - 48) * 0.12
    wide = lambda x: min(1.0, (x - 5) / 26, (91 - x) / 30)
    img = hole(tones, lambda x: round(middle(x) - 13 * wide(x)), lambda x: round(middle(x) + 7 * wide(x)), 6, 90, 22, 8, (50, 90, 1, 1), False)
    for x in range(8, 89):        # blue ice in the far wall
        top = round(middle(x) - 13 * wide(x))
        low = round(middle(x) + 7 * wide(x))
        for y in range(top + 1, low + 1):
            down = (y - top) / 21
            shade = ("9fd4ee", "6fb0dc", "4787c0", "2f619c", "214676", "182f54")[min(5, int(down * 6 + ((x // 4 + y // 5) % 3 == 0)))]
            img.putpixel((x, y), rgb(shade))
        if (x * 7) % 9 == 0 and low - top > 9:
            for y in range(top + 1, top + 7):
                dot(img, x, y, rgb("d4eefa"))
    way_in(img, 55, 55, 78)
    # snow drifts against it
    for x in range(10, 88, 1):
        top = round(middle(x) - 13 * wide(x))
        if math.sin(x * 0.4) + math.sin(x * 0.17) > 0.5 and not 53 <= x <= 60:
            dot(img, x, top, tones[6])
            dot(img, x, top + 1, tones[5])
    return img


# --- Things that stand ----------------------------------------------------------------------

def hollow_tree():
    img = new()
    rng = random.Random(5)
    def left(y):
        return 29 - 2 * math.sin((y - 14) * 0.07) - (max(0, y - 62) / 26) ** 2.2 * 17
    def right(y):
        return 66 + 1.6 * math.sin((y - 10) * 0.09) + (max(0, y - 62) / 26) ** 2.2 * 17
    crown = lambda x: 15 + [6, 2, 5, 0, 3, 8, 4, 9, 3, 7][int(x) // 4 % 10] * 0.9 + abs(x - 44) * 0.16
    foot = lambda x: 86 + 2.4 * math.sin(x * 0.52) - (3 if abs(x - 47) > 32 else 0)
    for x in range(8, 90):
        for y in range(8, 92):
            if not (left(y) <= x <= right(y) and crown(x) <= y <= foot(x)):
                continue
            across = (x - left(y)) / (right(y) - left(y))
            tone = 4.6 - 4.4 * abs(across - 0.26) ** 1.1
            groove = math.sin(across * 34 + 0.9 * math.sin(y * 0.13)) + 0.5 * math.sin(across * 61 + y * 0.05)
            tone += -1.3 if groove < -0.9 else 0.6 if groove > 0.95 else 0
            if (x * 13 + y * 7) % 23 == 0:
                tone -= 1
            img.putpixel((x, y), BARK[int(max(0, min(5, tone)))])
    # broken top: you see a little into it
    for x in range(33, 63):
        for y in range(int(crown(x)) - 1, int(crown(x)) + 1):
            dot(img, x, y, BARK[5])
    # the hollow, with the thickness of the wood on its right side
    arch = lambda x: 45 + ((x - 47) / 11) ** 2 * 13
    for x in range(36, 59):
        for y in range(int(arch(x)), int(foot(x)) + 1):
            img.putpixel((x, y), VOID if y < 78 else FLOOR[0] if y < 83 else FLOOR[1])
        dot(img, x, int(arch(x)) - 1, BARK[5])
        dot(img, x, int(arch(x)) - 2, BARK[1])
    for y in range(50, 87):
        for i in range(4):
            if y >= arch(58 - i) + i:
                dot(img, 58 - i, y, BARK[4 - i])
        if y >= arch(36):
            dot(img, 36, y, BARK[0])
            dot(img, 35, y, BARK[5])
    for y, tone in ((57, 2), (63, 3), (69, 4), (75, 4), (81, 5)):   # roots grown into rungs
        for x in range(38, 56):
            bend = round(1.3 * math.sin(x * 0.5 + y))
            dot(img, x, y + bend, BARK[tone])
            dot(img, x, y + bend + 1, BARK[max(0, tone - 2)])
    for x in (39, 53):
        for y in range(53, 87):
            dot(img, x + round(math.sin(y * 0.3)), y, BARK[3 if y > 66 else 2])
    # branch stubs
    for sx, sy, way in ((28, 33, -1), (66, 27, 1)):
        for i in range(9):
            for t in range(-2 + i // 4, 3 - i // 5):
                dot(img, sx + way * i, sy - i // 2 + t, BARK[4 if t < 0 else 3 if t < 1 else 1])
    img = outline(img)
    def leaves(cx, cy, r):
        for x in range(cx - r - 1, cx + r + 2):
            for y in range(cy - r, cy + r + 1):
                d = math.hypot(x - cx, (y - cy) * 1.25) + 1.2 * math.sin(x * 1.9 + y * 1.3)
                if d <= r:
                    lit = (cx - x) * 0.5 + (cy - y) + 0.8 * math.sin(x * 2.1 + y * 2.9)
                    dot(img, x, y, MOSS[4 if lit > r * 0.8 else 3 if lit > r * 0.25 else 2 if lit > -r * 0.4 else 1])
                elif d <= r + 1:
                    dot(img, x, y, MOSS[0])
    leaves(17, 27, 7); leaves(23, 21, 6); leaves(77, 21, 7); leaves(70, 15, 5); leaves(50, 13, 5); leaves(36, 14, 6)
    for x in range(10, 88):       # moss on the roots
        y = 0
        while y < C - 1 and img.getpixel((x, y))[3] == 0:
            y += 1
        if y > 60 and math.sin(x * 0.7) > -0.3:
            for i in range(2 + rng.randint(0, 2)):
                dot(img, x, y + i, MOSS[4 - min(3, i)])
    for x, y in ((29, 50), (31, 56), (62, 41)):   # shelf mushrooms
        box(img, x - 2, y, x + 3, y, rgb("f0d9a8"))
        box(img, x - 2, y + 1, x + 3, y + 1, rgb("d08c4c"))
        box(img, x - 1, y + 2, x + 2, y + 2, rgb("6d3f2a"))
    return on_ground(img, [(52, 85, 40, 7)])


def beam_down(img, x, y0, y1, wide=4):
    box(img, x, y0, x + wide - 1, y1, WOOD)
    box(img, x, y0, x, y1, LIGHT)
    box(img, x + wide - 1, y0, x + wide - 1, y1, DARK)
    for y in range(y0 + 5, y1, 9):
        box(img, x + 1, y, x + 1, y + 3, FACE)
    box(img, x, y0, x + wide - 1, y0, SHINE)


def beam_across(img, x0, x1, y, tall=4):
    box(img, x0, y, x1, y + tall - 1, WOOD)
    box(img, x0, y, x1, y, SHINE)
    box(img, x0, y + 1, x1, y + 1, LIGHT)
    box(img, x0, y + tall - 1, x1, y + tall - 1, DARK)
    for x in range(x0 + 4, x1 - 3, 9):
        box(img, x, y + 2, x + 3, y + 2, FACE)


def slant(img, x0, y0, x1, y1):
    steps = max(abs(x1 - x0), abs(y1 - y0))
    for i in range(steps + 1):
        x, y = round(x0 + (x1 - x0) * i / steps), round(y0 + (y1 - y0) * i / steps)
        box(img, x, y, x + 2, y, WOOD)
        dot(img, x, y, LIGHT)
        dot(img, x + 2, y, DARK)


def mine_head():
    img = new()
    # rails run out of the shaft to the right
    for x in range(64, 95, 5):
        box(img, x, 70, x + 2, 83, DARK)
        box(img, x, 70, x + 1, 82, FACE)
    for y in (72, 80):
        box(img, 62, y, 95, y, IRON[4])
        box(img, 62, y + 1, 95, y + 1, IRON[2])
        box(img, 62, y + 2, 95, y + 2, IRON[0])
    # the shaft: planked walls going down into the dark
    box(img, 28, 60, 63, 84, VOID)
    for x in range(28, 64):
        for y in range(60, 74):
            down = (y - 60) // 4
            img.putpixel((x, y), (LIGHT, FACE, DARK, DEEP)[down] if x % 6 else INK)
    for y in (64, 69, 74, 79):
        box(img, 32, y, 40, y, (SHINE, LIGHT, WOOD, FACE)[(y - 64) // 5])
        box(img, 32, y + 1, 40, y + 1, DARK)
    for x in (31, 40):
        box(img, x, 58, x + 1, 82, WOOD)
        box(img, x, 58, x, 74, LIGHT)
    beam_across(img, 24, 67, 57)
    beam_down(img, 24, 60, 84)
    beam_down(img, 64, 60, 84)
    # the lift hangs in it
    box(img, 45, 66, 60, 68, LIGHT)
    box(img, 45, 66, 60, 66, SHINE)
    box(img, 45, 69, 60, 70, DARK)
    for i in range(8):
        dot(img, 52 - i, 58 + i, ROPE)
        dot(img, 53 + i, 58 + i, ROPE)
    # headframe
    slant(img, 30, 24, 17, 84)
    slant(img, 61, 24, 74, 66)
    beam_down(img, 28, 20, 59)
    beam_down(img, 61, 20, 59)
    beam_across(img, 25, 67, 38, 4)
    beam_across(img, 22, 70, 20, 5)
    beam_across(img, 24, 67, 83, 6)
    box(img, 24, 88, 67, 89, DEEP)
    img = outline(img)
    for x in range(35, 60):       # the wheel
        for y in range(3, 27):
            d = math.hypot(x - 47, y - 15)
            spoke = abs(x - 47) < 1 or abs(y - 15) < 1
            if 8.6 <= d < 11.6 or d < 2.6 or (d < 9 and spoke):
                img.putpixel((x, y), INK if d >= 10.7 or (d < 9 and d > 8.6) else IRON[3 if x + y < 60 else 2] if d >= 8.6 else IRON[4] if d < 1.6 else IRON[1])
    for y in range(24, 58):
        dot(img, 52, y, ROPE)
        dot(img, 53, y, ROPE_DARK)
    # a cart with ore
    box(img, 73, 63, 91, 76, INK)
    box(img, 74, 66, 90, 74, IRON[2])
    box(img, 74, 66, 90, 66, IRON[4])
    box(img, 74, 67, 75, 74, IRON[3])
    box(img, 88, 67, 90, 74, IRON[1])
    box(img, 74, 72, 90, 72, IRON[1])
    for x, y, tone in ((75, 63, "e07a3c"), (79, 61, "8d8794"), (83, 62, "f0a060"), (86, 63, "8d8794"), (81, 64, "e07a3c")):
        box(img, x - 1, y - 1, x + 4, y + 2, INK)
        box(img, x, y, x + 3, y + 2, rgb(tone))
        box(img, x, y, x + 2, y, rgb("f8d0a0" if tone != "8d8794" else "c4bfca"))
    box(img, 74, 66, 90, 67, IRON[4])
    for x in (77, 86):
        box(img, x - 2, 75, x + 2, 79, INK)
        box(img, x - 1, 76, x + 1, 78, IRON[2])
        dot(img, x - 1, 76, IRON[4])
    # what came out of it
    for x, y, s in ((8, 82, 6), (14, 86, 4), (5, 88, 4), (71, 87, 4)):
        box(img, x - 1, y - s // 2 - 1, x + s, y + 1, INK)
        box(img, x, y - s // 2, x + s - 1, y, STONE[3])
        box(img, x, y - s // 2, x + s - 2, y - s // 2, STONE[5])
        box(img, x + s - 1, y - s // 2 + 1, x + s - 1, y, STONE[1])
    return on_ground(img, [(50, 87, 32, 4), (84, 80, 11, 3), (12, 88, 9, 3)])


def well():
    img = new()
    cx, ry = 47.5, 6.5
    for x in range(31, 65):       # the ring of stones
        bend = math.sqrt(max(0, 1 - ((x - cx) / 17) ** 2)) * ry
        for y in range(round(68 - bend), round(82 + bend) + 1):
            side = (x - cx) / 17
            row = (y - round(68 + bend)) // 5
            joint = (y - round(68 + bend)) % 5 == 4 or (x + row * 4) % 8 == 0
            tone = 3.6 - 2 * max(0, side) - 0.7 * max(0, -side - 0.6) * 2 - (1.6 if joint else 0) - max(0, row) * 0.3
            if y <= 68 + bend:
                tone = 5 if side < 0.3 else 4
                if (x + y) % 7 == 0:
                    tone -= 1
            img.putpixel((x, y), STONE[int(max(0, min(5, tone)))])
    for x in range(35, 61):
        bend = math.sqrt(max(0, 1 - ((x - cx) / 13) ** 2)) * 4.2
        for y in range(round(68 - bend), round(68 + bend) + 1):
            down = y - round(68 - bend)
            img.putpixel((x, y), STONE[2] if down < 2 else STONE[1] if down < 4 else VOID)
    for x in (31, 61):
        beam_down(img, x, 40, 74)
    beam_across(img, 32, 63, 48, 3)
    for y in range(50, 62):
        dot(img, 47, y, ROPE if y % 3 else ROPE_DARK)
    box(img, 44, 61, 51, 67, WOOD)
    box(img, 44, 61, 44, 67, LIGHT)
    box(img, 51, 61, 51, 67, DARK)
    box(img, 44, 61, 51, 61, SHINE)
    box(img, 44, 64, 51, 64, IRON[2])
    box(img, 65, 47, 67, 48, IRON[3])   # the crank
    box(img, 67, 48, 67, 53, IRON[2])
    for x in range(25, 71):       # the roof: you look down on its near side
        for y in range(27, 45):
            slope = (y - 27) / 17
            if 30 - slope * 5 <= x <= 65 + slope * 5:
                row = (y - 27) // 5
                joint = (y - 27) % 5 == 4 or (x + row * 5) % 9 == 0
                img.putpixel((x, y), FACE if joint else (SHINE, LIGHT, LIGHT, WOOD)[min(3, row)] if x < 58 else (LIGHT, WOOD, WOOD, FACE)[min(3, row)])
    box(img, 30, 25, 65, 27, WOOD)
    box(img, 30, 25, 65, 25, SHINE)
    box(img, 25, 45, 70, 46, DARK)
    img = outline(img)
    for x in range(26, 70):       # moss on the shingles and at the foot
        if math.sin(x * 0.45) > 0.55:
            box(img, x, 42 - x % 3, x, 44, MOSS[2 + x % 2])
    for x in range(31, 65):
        if math.sin(x * 0.8 + 1) > 0.2:
            y = 82 + round(math.sqrt(max(0, 1 - ((x - cx) / 17) ** 2)) * ry)
            box(img, x, y - 1 - x % 2, x, y + 1, MOSS[1 + x % 3])
    return on_ground(img, [(51, 84, 20, 6)])


# --- Small ones --------------------------------------------------------------------------------

def cave_stairs():
    """Steps cut into the floor of a cave in a hill, down to the right."""
    img = new(24)
    box(img, 3, 6, 20, 21, INK)
    for i in range(5):
        x = 4 + i * 3
        box(img, x, 7 + i, x + 3, 20, FLOOR[max(0, 4 - i)])
        box(img, x, 7 + i, x, 20, FLOOR[max(0, 5 - i)])
        box(img, x + 3, 8 + i, x + 3, 20, FLOOR[max(0, 2 - i)])
    box(img, 4, 7, 19, 8, FLOOR[2])
    for x in range(2, 22):        # stones round it
        dot(img, x, 5, FLOOR[5 if x % 4 else 3])
        dot(img, x, 21, FLOOR[4 if x % 5 else 2])
    for y in range(5, 22):
        dot(img, 2, y, FLOOR[5 if y % 4 else 3])
        dot(img, 21, y, FLOOR[3 if y % 4 else 1])
    return img


def daylight():
    """Falls from above, wider and fainter further down, onto a bright patch. Drawn as light."""
    wide, tall = 80, 112
    img = Image.new("RGBA", (wide, tall))
    for x in range(wide):
        for y in range(tall):
            t = y / 96
            half = 15 + 13 * t
            off = abs(x - 39.5) / half
            beam = max(0.0, 1 - off ** 3) * (0.22 + 0.30 * min(1, t)) * min(1.0, y / 26) if y < 96 else 0
            ray = 1 + 0.35 * math.sin((x - 39.5) / half * 9 + 1)
            d = ((x - 39.5) / 31) ** 2 + ((y - 94) / 13) ** 2
            pool = 0.62 if d < 0.4 else 0.46 if d < 0.7 else 0.3 if d < 1 else 0
            if y > 94:
                beam = 0
            a = max(beam * ray, pool)
            a = round(a * 12) / 12 if a > 0.04 else 0    # steps, as in the rest of the pixel art
            if a:
                img.putpixel((x, y), (255, 240, 200, int(255 * min(1, a))))
    return img


def hanging():
    """32 px cells, laid over mouths.png: roots, icicles, a river that runs in."""
    img = Image.new("RGBA", (96, 32))
    for x in range(8, 24):
        for y in range(17, 32):
            t = (y - 17) / 14
            sparkle = (x * 5 + y * 3) % 17 == 0 and y > 22
            tone = rgb("62a8e6") if sparkle else rgb("3d86d0") if (x + y * 3) % 13 == 0 else rgb("2a64a8")
            img.putpixel((64 + x, y), tone[:3] + (int(255 * min(1, round(t * 6 + 0.4) / 6)),))
    for x, long in ((8, 9), (10, 5), (13, 7), (17, 4), (20, 8), (22, 12)):
        for i in range(long):
            bend = round(math.sin(i * 0.6 + x))
            dot(img, x + bend, 6 + i, BARK[4 if i < 3 else 3])
            dot(img, x + bend + 1, 6 + i, BARK[1])
        dot(img, x, 5, MOSS[3]); dot(img, x + 1, 5, MOSS[2]); dot(img, x - 1, 6, MOSS[2])
    for x, long in ((9, 8), (12, 5), (15, 7), (18, 4), (21, 9)):
        for i in range(long):
            box(img, 32 + x, 6 + i, 32 + x + (1 if i < long - 3 else 0), 6 + i, rgb("eaf8ff" if i < 2 else "a8dcf4" if i < long - 2 else "6fb0dc"))
            if i < long - 3:
                dot(img, 32 + x + 1, 6 + i, rgb("6fb0dc"))
    return img


def main():
    pictures = [mine_head(), sinkhole(0, True), sinkhole(2, False), hollow_tree(), crevasse(), well()]
    sheet = Image.new("RGBA", (C * len(pictures), C))
    for i, img in enumerate(pictures):
        sheet.paste(img, (i * C, 0))
    sheet.save(os.path.join(ART, "ways.png"))
    cave_stairs().save(os.path.join(ART, "cave_stairs.png"))
    daylight().save(os.path.join(ART, "daylight.png"))
    hanging().save(os.path.join(ART, "hanging.png"))
    print("ways.png", sheet.size)


if __name__ == "__main__":
    main()
