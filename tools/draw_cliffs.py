"""Draws assets/art/cliffs.png (rock faces, edges and shade of the hills) and slopes.png (the
natural ways up). All original.

Usage (from the project folder):   python tools/draw_cliffs.py      Requires Pillow.

cliffs.png, 16 px tiles. Rows 0-5 are the kinds of land in LANDS:
  columns 0-15   the face: 4 pieces that follow each other, + 4 if its left side is open,
                 + 8 if its right side is
  columns 16-19  a ragged strip of the same 4 pieces, laid over the tile before it where two
                 kinds of rock meet
Rows 6-11: the edge of the high ground on the grid shifted by half a tile, one column for
each mask (1 NW, 2 NE, 4 SW, 8 SE), as in ground.png. Row 12: the shade around a hill, the
same masks.
slopes.png, 16 px tiles, 3 rows for each land: columns 0-1 down to the south (above the edge,
the slope, below it), 2-4 to the east (the same from left to right, 2 rows), 5-6 to the north.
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


def blend(tiles, row):
    """The rock of the next tile creeping into this one, where two kinds of rock meet."""
    rng = random.Random(90 + row)
    out = []
    for part in range(4):
        tile = Image.new("RGBA", (T, T))
        wide = 6
        for y in range(T):
            wide = max(3, min(11, wide + rng.choice((-2, -1, 0, 1, 2))))
            for x in range(T - wide, T):
                tile.putpixel((x, y), tiles[part].getpixel((x, y)))
        out.append(tile)
    return out


# --- Slopes: a worn trail between fallen boulders, on see-through tiles so that the real
# ground shows. Each is 32 px wide and 48 long: 16 above the edge, the slope, 16 below it.

TRAIL = {"grassland": ("8a6844", "6b4f34", "b08c5e"), "forest": ("6f5540", "523d2e", "947657"),
         "desert": ("c08a48", "9c6a34", "ecc888"), "snow": ("a9bdd4", "8aa2be", "f2f8ff"),
         "swamp": ("55503a", "3f3b2c", "7a7354"), "mountains": ("a09a94", "68625e", "c4beb6")}


def boulder(img, cx, cy, r, rock, rng):
    squash = rng.uniform(0.75, 0.9)
    lump = [rng.uniform(-0.12, 0.12) for _ in range(8)]
    for x in range(int(cx - r - 2), int(cx + r + 3)):
        for y in range(int(cy - r - 2), int(cy + r + 3)):
            if not (0 <= x < img.width and 0 <= y < img.height):
                continue
            dx, dy = x - cx, (y - cy) / squash
            turn = int((math.atan2(dy, dx) / math.tau) * 8) % 8
            d = math.hypot(dx, dy) / (r * (1 + lump[turn]))
            if d > 1:
                continue
            light = (-0.6 * dx - 0.8 * dy) / r
            tone = 0 if d > 0.8 else 5 if light > 0.45 else 4 if light > 0.1 else 3 if light > -0.35 else 2
            img.putpixel((x, y), rock[tone])


def over(img, x, y, colour, alpha):
    """Lays a colour over what is there."""
    if not (0 <= x < img.width and 0 <= y < img.height):
        return
    r, g, b, a = img.getpixel((x, y))
    total = alpha + a * (255 - alpha) // 255
    mix = [(c * alpha + o * a * (255 - alpha) // 255) // max(1, total) for c, o in zip(colour, (r, g, b))]
    img.putpixel((x, y), (*mix, total))


def slope(land, way):
    """`way`: "south", "east" or "north", the direction it goes down."""
    name, rock, _, _, _ = land
    rock = [rgb(c) for c in rock]
    worn, dent, dust = (rgb(c)[:3] for c in TRAIL[name])
    rng = random.Random(name + way)
    img = Image.new("RGBA", (2 * T, 3 * T))     # drawn going down the picture, then turned
    # the light: the crest catches it, the slope itself lies darker
    for x in range(2 * T):
        for y in range(11, 42):
            # light on the crest, then darker and darker down to the foot, and out again
            shade = {11: -25, 12: -50, 13: -80, 14: -110, 15: -70}.get(y, (y - 15) * 6 if y < 32 else 102 - (y - 31) * 10)
            if shade > 0:
                over(img, x, y, (18, 20, 44), shade)
            elif shade < 0:
                over(img, x, y, (255, 250, 225), -shade)
    # the trail: ragged, wider at both ends, fading out on the flat
    left, right = 9.0, 23.0
    for y in range(3, 46):
        left = min(12, max(7, left + rng.uniform(-1, 1)))
        right = max(20, min(25, right + rng.uniform(-1, 1)))
        fade = min(1.0, (y - 2) / 9, (46 - y) / 11)
        for x in range(int(left), int(right) + 1):
            side = min(x - left, right - x)
            if rng.random() > fade * (0.55 if side < 1.5 else 1.0) + 0.05:
                continue
            over(img, x, y, dent if side < 1 else dust if rng.random() < 0.08 else worn, int(210 * fade) if 13 < y < 36 else int(165 * fade))
    # ledges that feet and rain have cut, never in one line
    for y in (18, 23, 28):
        start = rng.randint(7, 11)
        length = rng.randint(9, 14)
        bend = rng.choice((-1, 1))
        for i in range(length):
            at = y + (bend if i > length // 2 else 0)
            over(img, start + i, at, dust, 190)
            over(img, start + i, at + 1, dent, 230)
            if rng.random() < 0.5:
                over(img, start + i, at + 2, dent, 110)
    for _ in range(9):                          # loose stones
        x, y = rng.randint(6, 25), rng.randint(15, 42)
        for dx, dy, tone in ((0, 0, 4), (1, 0, 3), (0, 1, 1), (1, 1, 1)):
            over(img, x + dx, y + dy, rock[tone][:3], 255)
    turned = img
    if way == "east":
        turned = img.transpose(Image.ROTATE_90)     # down becomes right
    elif way == "north":
        turned = img.transpose(Image.FLIP_TOP_BOTTOM)
    # boulders are drawn after turning, so all are lit from the top left; big above, small below
    spots = []
    for edge_at in (2.5, 29.5):
        y = 12.0
        while y < 35:
            size = 5.6 - (y - 12) * 0.11
            size *= rng.choice((0.55, 0.8, 1.0, 1.15))
            out = rng.uniform(-1.0, 2.6) * (1 if edge_at < 16 else -1)
            spots.append((edge_at + out, y + rng.uniform(-1, 1), size))
            y += size * 1.2 + rng.choice((0.5, 1.0, 3.0))
        spots.append((edge_at + (7 if edge_at < 16 else -7), rng.uniform(33, 40), rng.uniform(1.6, 2.6)))  # one rolled down
    placed = []
    for x, y, r in spots:
        if way == "east":
            placed.append((y, 2 * T - 1 - x, r))
        elif way == "north":
            placed.append((x, 3 * T - 1 - y, r))
        else:
            placed.append((x, y, r))
    for x, y, r in sorted(placed, key=lambda s: s[1]):
        boulder(turned, x, y, r, rock, rng)
    return turned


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
            elif d < 7 + wall:
                colour = (255, 252, 230, int(62 * (1 - (d - 2.5 - wall) / 4.5)))
            else:
                continue
            tile.putpixel((x, y), colour)
    return tile


def shade(mask):
    """The dark band on the low ground around a hill, 8 px wide, the same on every side."""
    def high(x, y):
        return bool(mask >> ((1 if x >= 8 else 0) + (2 if y >= 8 else 0)) & 1)

    tile = Image.new("RGBA", (T, T))
    for x in range(T):
        for y in range(T):
            if high(x, y):
                continue
            d = min((math.hypot(ox - x, oy - y) for ox in range(-9, T + 9) for oy in range(-9, T + 9) if high(ox, oy)), default=99)
            if d < 9:
                tile.putpixel((x, y), (14, 16, 40, int(150 * (1 - (d - 1) / 8) ** 1.25) if d > 1 else 150))
    return tile


def main():
    sheet = Image.new("RGBA", (20 * T, 13 * T))
    slopes = Image.new("RGBA", (7 * T, 3 * T * len(LANDS)))
    for row, land in enumerate(LANDS):
        tiles = face(land, row)
        for column, tile in enumerate(tiles + blend(tiles, row)):
            sheet.paste(tile, (column * T, row * T))
        for mask in range(1, 15):
            sheet.paste(edge(land, mask), (mask * T, (6 + row) * T))
        for column, way in ((0, "south"), (2, "east"), (5, "north")):
            slopes.paste(slope(land, way), (column * T, 3 * T * row))
    for mask in range(1, 15):
        sheet.paste(shade(mask), (mask * T, 12 * T))
    slopes.save(OUT.replace("cliffs.png", "slopes.png"))
    sheet.save(OUT)
    print("cliffs.png", sheet.size)


if __name__ == "__main__":
    main()
