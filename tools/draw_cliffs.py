"""Draws assets/art/cliffs.png: rock faces, ramps, edges and shadows of the hills. All original.

Usage (from the project folder):   python tools/draw_cliffs.py      Requires Pillow.

16 px tiles, 24 columns. Rows 0-5 are the kinds of land in LANDS:
  columns 0-15   the face: 4 pieces that follow each other, + 4 if its left side is open,
                 + 8 if its right side is
  columns 16-17  a ramp, left and right half
  columns 18-20  the shadow of high ground: from the north, the west, both (row 0 only)
  columns 21-22  the top step of the ramp, over the edge above it
Rows 6-11: the edge of the high ground on the grid shifted by half a tile, one column for
each mask (1 NW, 2 NE, 4 SW, 8 SE), as in ground.png. Then
  columns 16-19  a ramp to the east: upper and lower half, and the step over the edge beside them
  columns 20-23  a ramp to the north: left and right half, and the step over the edge below them
"""
import math
import os
import random

from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "art", "cliffs.png")
T = 16
STRIP = 4 * T


def rgb(text, alpha=255):
    return tuple(int(text[i:i + 2], 16) for i in (0, 2, 4)) + (alpha,)


# rock from dark to light, then the edge of the ground on top: light, dark; plants at the foot
LANDS = [
    ("grassland", ["2e1a18", "553826", "74503a", "946a48", "b3885e", "cda678"], "b9d468", "567c30", True),
    ("forest", ["241a18", "443228", "5f4838", "7a5f49", "967a5e", "b09678"], "80a84a", "385a28", True),
    ("desert", ["4a2a18", "8a5428", "a86a34", "c4853f", "d9a457", "eec880"], "fbe6a8", "b47c3a", False),
    ("snow", ["26304a", "3f5472", "587292", "7893b2", "9db6cf", "c4d4e6"], "ffffff", "9db6cf", False),
    ("swamp", ["1c1a16", "35322a", "4a463a", "605b4a", "78725c", "918a70"], "7e8c56", "3a4428", True),
    ("mountains", ["28252c", "474350", "5f5a64", "7a747a", "969090", "b4aeaa"], "c9c2b6", "5e574f", False),
]


def boulders(seed):
    """{(x, y): tone 0-5} of a wall of stones that repeats after STRIP pixels."""
    rng = random.Random(seed)
    stones = []
    for y, wide, shift in ((3, 11, 0), (10, 13, 6), (17, 11, 2)):
        x = shift
        while x < STRIP + shift - 4:
            stones.append((x + rng.uniform(-1.5, 1.5), y + rng.uniform(-1.5, 1.5)))
            x += wide + rng.choice((-2, 0, 2))
    out = {}
    for x in range(STRIP):
        for y in range(T):
            near = []
            for sx, sy in stones:
                dx = (x - sx + STRIP / 2) % STRIP - STRIP / 2
                near.append((math.hypot(dx * 0.8, (y - sy) * 1.15), dx, y - sy))
            near.sort()
            gap = near[1][0] - near[0][0]
            if gap < 0.9:
                tone = 0 if gap < 0.55 else 1
            else:
                light = -0.45 * near[0][1] - 0.9 * near[0][2]  # from the top left
                tone = 5 if light > 3.6 else 4 if light > 1.4 else 3 if light > -1.6 else 2
            out[x, y] = tone
    return out


def face(land, row):
    _, rock, lip, dark, plants = land
    rock = [rgb(c) for c in rock]
    tones = boulders(40 + row)
    rng = random.Random(row)
    strip = Image.new("RGBA", (STRIP, T))
    for (x, y), tone in tones.items():
        if y < 2:
            tone = min(tone, y)          # under the overhang
        elif y == 2:
            tone = min(tone, 3)
        elif y >= 13:
            tone = max(0, tone - (1 if y < 15 else 3))
        strip.putpixel((x, y), rock[tone])
    for x in range(STRIP):               # the ground hangs over
        for y in range(rng.choice((0, 0, 1, 1, 2))):
            strip.putpixel((x, y), rgb(dark))
        if plants and rng.random() < 0.3:
            for y in range(rng.choice((1, 2, 3))):
                strip.putpixel((x, T - 1 - y), rgb(lip if y == 2 else dark))
    tiles = []
    for ends in range(4):
        for part in range(4):
            tile = strip.crop((part * T, 0, part * T + T, T))
            for y in range(T):
                cut = {15: 2, 14: 1}.get(y, 0)
                if ends & 1:
                    for x in range(cut):
                        tile.putpixel((x, y), (0, 0, 0, 0))
                    tile.putpixel((cut, y), rock[0])
                    if 2 <= y < 13:
                        tile.putpixel((1, y), rock[4])
                if ends & 2:
                    for x in range(cut):
                        tile.putpixel((T - 1 - x, y), (0, 0, 0, 0))
                    tile.putpixel((T - 1 - cut, y), rock[0])
                    if 2 <= y < 14:
                        tile.putpixel((T - 2 - cut, y), rock[1])
                        tile.putpixel((T - 3 - cut, y), rock[2])
            tiles.append(tile)
    return tiles


def ramp(land):
    """Four worn steps between two rows of stones, and the step that covers the edge above."""
    rock = [rgb(c) for c in land[1]]
    rng = random.Random(land[0])
    wide = Image.new("RGBA", (2 * T, T))
    over = Image.new("RGBA", (2 * T, T))
    for x in range(2 * T):
        side = min(x, 2 * T - 1 - x)
        for y in range(-4, T):
            part = (y + 4) % 4
            tone = (5, 4, 4, 1)[part]
            if part in (1, 2) and rng.random() < 0.12:
                tone = 3
            if side < 4:                  # the stones along it
                block = (y + 4) % 5
                left = x < T
                tone = 0 if side == 0 or block == 4 else (5 if block == 0 else 4 if (side < 3) == left else 2)
                if side == 3:
                    tone = 1
            if y >= 0:
                wide.putpixel((x, y), rock[tone])
            elif y >= -3 or 0 < side:
                over.putpixel((x, T + y), rock[tone])
    return [wide.crop((0, 0, T, T)), wide.crop((T, 0, 2 * T, T)),
            over.crop((0, 0, T, T)), over.crop((T, 0, 2 * T, T))]


def side_ramp(land):
    """Down to the east: the steps are seen from their side."""
    rock = [rgb(c) for c in land[1]]
    rng = random.Random(land[0] + "side")
    tall = Image.new("RGBA", (T, 2 * T))
    over = Image.new("RGBA", (T, 2 * T))
    for y in range(2 * T):
        side = min(y, 2 * T - 1 - y)
        for x in range(-8, T):
            part = (x + 8) % 4
            tone = (5, 4, 3, 1)[part]
            if part in (1, 2) and rng.random() < 0.12:
                tone -= 1
            if side < 4:
                block = (x + 8) % 5
                tone = 0 if side == 0 or block == 4 else 1 if side == 3 else 5 if side == 1 and y < T else 4 if y < T or side == 2 else 3
            if x >= 0:
                tall.putpixel((x, y), rock[tone])
            else:
                over.putpixel((T + x, y), rock[tone])
    return [tall.crop((0, 0, T, T)), tall.crop((0, T, T, 2 * T)), over.crop((0, 0, T, T)), over.crop((0, T, T, 2 * T))]


def back_ramp(land):
    """Down to the north, away from you: only the tops of the steps can be seen."""
    rock = [rgb(c) for c in land[1]]
    rng = random.Random(land[0] + "back")
    wide = Image.new("RGBA", (2 * T, T))
    over = Image.new("RGBA", (2 * T, T))
    for x in range(2 * T):
        side = min(x, 2 * T - 1 - x)
        for y in range(T + 4):
            part = y % 4
            tone = (1, 5, 3, 3)[part]
            if part > 1 and rng.random() < 0.12:
                tone = 4
            if side < 4:
                block = y % 5
                tone = 0 if side == 0 or block == 4 else 1 if side == 3 else 5 if block == 0 else 4 if (side < 3) == (x < T) else 2
            if y < T:
                wide.putpixel((x, y), rock[tone])
            else:
                over.putpixel((x, y - T), rock[tone])
    return [wide.crop((0, 0, T, T)), wide.crop((T, 0, 2 * T, T)), over.crop((0, 0, T, T)), over.crop((T, 0, 2 * T, T))]


def shadow(north, west):
    tile = Image.new("RGBA", (T, T))
    depth = (120, 100, 78, 54, 32, 14)
    for x in range(T):
        for y in range(T):
            a = max(depth[y] if north and y < 6 else 0, depth[x + 1] if west and x < 5 else 0)
            if a:
                tile.putpixel((x, y), (18, 20, 44, a))
    return tile


REACH = 14
ROUND = 5


def edge(land, mask):
    """The rim of the high ground, which fills the quarters in `mask`."""
    _, rock, lip, dark, _ = land
    rock = [rgb(c) for c in rock]
    span = range(-REACH, T + REACH)

    def high(x, y):
        return bool(mask >> ((1 if x >= 8 else 0) + (2 if y >= 8 else 0)) & 1)

    disc = [(x, y) for x in range(-ROUND, ROUND + 1) for y in range(-ROUND, ROUND + 1) if x * x + y * y <= ROUND * ROUND + 2]
    core = {(x, y) for x in span for y in span if all(high(x + a, y + b) for a, b in disc)}
    body = {(x + a, y + b) for x, y in core for a, b in disc}
    outside = [(x, y) for x in span for y in span if (x, y) not in body]
    tile = Image.new("RGBA", (T, T))
    for x in range(T):
        for y in range(T):
            if (x, y) not in body:
                if high(x, y) and y >= 3 and not high(x, y + 6) and not high(x, 15):
                    tile.putpixel((x, y), rock[1])   # a rounded corner above a face
                continue
            d, ox, oy = min((math.hypot(ox - x, oy - y), ox - x, oy - y) for ox, oy in outside)
            sideways = abs(ox) / d
            wall = 4.4 * max(0.0, sideways - 0.15)
            if d < 1.3:
                colour = rock[0] if oy <= 0 or sideways > 0.5 else rgb(dark)
            elif d < 1.3 + wall:
                tone = 4 if ox < 0 else 2
                if (y + (2 if d > 3 else 0)) % 8 == 5:   # joints between the stones
                    tone = 1
                elif (y + (2 if d > 3 else 0)) % 8 == 6:
                    tone += 1
                elif d > 1.3 + wall - 1:
                    tone -= 1
                colour = rock[tone]
            elif d < 2.5 + wall:
                colour = rgb(lip)
            else:
                continue
            tile.putpixel((x, y), colour)
    return tile


def main():
    sheet = Image.new("RGBA", (24 * T, 12 * T))
    for row, land in enumerate(LANDS):
        for column, tile in enumerate(face(land, row)):
            sheet.paste(tile, (column * T, row * T))
        left, right, over_left, over_right = ramp(land)
        for column, tile in ((16, left), (17, right), (21, over_left), (22, over_right)):
            sheet.paste(tile, (column * T, row * T))
        for mask in range(1, 15):
            sheet.paste(edge(land, mask), (mask * T, (6 + row) * T))
        for column, tile in enumerate(side_ramp(land) + back_ramp(land)):
            sheet.paste(tile, ((16 + column) * T, (6 + row) * T))
    for column, (north, west) in enumerate(((1, 0), (0, 1), (1, 1))):
        sheet.paste(shadow(north, west), ((18 + column) * T, 0))
    sheet.save(OUT)
    print("cliffs.png", sheet.size)


if __name__ == "__main__":
    main()
