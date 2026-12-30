"""Draws the chasms of the caves (chasms.gd): assets/art/chasm.png. All original.

Usage (from the project folder):   python tools/draw_chasms.py      Requires Pillow.

16 px cells. Columns: which of N, E, S, W are chasm too, for each of the 4 tiles of the pattern
across. Rows: NE, SE, SW, NW, for each of the 2 tiles of the pattern down, and all that three
times: the first tile below the northern rim, the second, and any further down.
You look into it from above and from the south, so you see its northern wall, which fades into
the dark. Grey: the game tints it like the rock around it.
"""
import math
import os
from multiprocessing import Pool

from PIL import Image

from draw_holes import hexed, mix, pick, rnd
from draw_rock import E, N, NE, NW, S, SE, SW, W, points, possible, nearest, soft

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "art", "chasm.png")
STONE = hexed("23222e", "3a3a49", "565665", "757583", "9696a1", "bcbcc2", "e0e0e0")
DARK = (9, 8, 16)
MIST = (33, 34, 58)
T = 16
WALL = 27            # px of the northern wall that you can see
STONES = points(9, 3, 71, high=30)


def wall_tone(wx, down):
    gap, dx, dy, r = nearest(wx, down, STONES, 0.9, 1.3, 0)
    tone = 4.7 + (r - 0.5) * 1.5 - 0.22 * dx - 0.16 * dy
    if gap < 1.0:
        tone = 1.0
    elif gap < 2.0 and dx < 0:
        tone += 0.8
    if (down + int(3 * soft(wx, 5, 73, 8))) % 11 == 10:        # ledges in it
        tone += 1.0
    return tone + (rnd(wx % 64, down, 74) - 0.5) * 0.6


def cell(mask, ox, oy, depth):
    img = Image.new("RGBA", (T, T))
    far_of = {}
    for x in range(-1, T + 1):
        for y in range(-1, T + 1):
            wx, wy = ox * T + x, oy * T + y
            rim_n = 2.0 + 2.6 * soft(wx, 3, 61, 4)
            far = [99.0] * 4
            if not mask & N:
                far[0] = y - rim_n
            if not mask & E:
                far[1] = 14.6 - x - 2.4 * soft(5, wy, 62, 4)
            if not mask & S:
                far[2] = 14.4 - y - 2.2 * soft(wx, 9, 63, 4)
            if not mask & W:
                far[3] = x - 0.6 - 2.4 * soft(9, wy, 64, 4)
            for a, b in ((0, 1), (0, 3), (2, 1), (2, 3)):      # round corners
                if far[a] < 5 and far[b] < 5:
                    far[a] = far[b] = 5 - math.hypot(5 - far[a], 5 - far[b])
            d = min(far)
            for bit, a, b, cx, cy in ((NW, N, W, -0.5, -0.5), (NE, N, E, 15.5, -0.5), (SW, S, W, -0.5, 15.5), (SE, S, E, 15.5, 15.5)):
                if mask & a and mask & b and not mask & bit:   # ground that sticks in at a corner
                    d = min(d, math.hypot(x - cx, y - cy) - 2.8)
            far_of[x, y] = (d, far, rim_n)
    for x in range(T):
        for y in range(T):
            d, far, rim_n = far_of[x, y]
            wx = ox * T + x
            if d < 0:                                          # the lip: lit to the north west, worn elsewhere
                if d > -1.3:
                    tone = 5.6 if far[2] < 0 or far[1] < 0 else 4.2
                    img.putpixel((x, y), pick(STONE, tone + rnd(wx, y, 65) - 0.5)[:3] + (255,))
                elif d > -2.2:
                    img.putpixel((x, y), (14, 11, 24, 90))
                continue
            down = {0: y - rim_n, 1: y + T - 3.3, 2: 99}[depth]
            if depth == 0 and not mask & S:                    # a crack one tile high: dark all the same
                down *= 2.4
            deep = mix(DARK, MIST, 0.55 * soft(wx, oy * T + y, 66, 8) if depth == 2 else 0.2 * soft(wx, oy * T + y, 66, 8))
            c = deep
            if down < WALL:
                dark = max(0, min(1, down / WALL)) ** 0.8
                c = mix(pick(STONE, max(0, min(6, wall_tone(wx, down) - (2.0 if down < 1.6 else 0)))), DARK, dark)
            else:
                c = deep
            if far[3] < 4 and far[3] <= far[0]:                # the western wall, turned to the light a little
                c = mix(pick(STONE, 3.6 - far[3] * 0.7), c, min(1, 0.25 + far[3] / 4.5))
            elif far[1] < 3 and far[1] <= far[0]:
                c = mix(pick(STONE, 2.0 - far[1] * 0.6), c, min(1, 0.35 + far[1] / 3))
            if d < 1:
                c = DARK if far[0] >= 1 else mix(DARK, STONE[1], 0.5)
            img.putpixel((x, y), tuple(int(v) for v in c[:3]) + (255,))
    return img


def part(depth):
    sheet = Image.new("RGBA", (T * 64, T * 32))
    for mask in filter(possible, range(256)):
        if depth and not mask & N:
            continue
        for ox in range(4):
            for oy in range(2):
                sheet.paste(cell(mask, ox, oy, depth), ((mask % 16 + 16 * ox) * T, (mask // 16 + 16 * oy) * T))
    return sheet


if __name__ == "__main__":
    with Pool(3) as pool:
        parts = pool.map(part, range(3))
    sheet = Image.new("RGBA", (T * 64, T * 96))
    for i, one in enumerate(parts):
        sheet.paste(one, (0, i * T * 32))
    sheet.save(OUT)
    print("chasm")
