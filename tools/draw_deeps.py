"""Draws the Deeps, the level below the caves. All original.

Usage (from the project folder):   python tools/draw_deeps.py      Requires Pillow.
Run it after draw_rock.py and draw_soils.py, before build_icons.py. It writes, in assets/art/:
  pack/deep_rock.png  the same rock as cave_rock.png, in the violet of the Deeps
  ground.png          row 17: the floor of the Deeps
  deeps.png           48 px cells, the tile is the 16 px square at (16, 30): a natural shaft, a mine
                      shaft, three groups of glowcaps
and the icons of the mine shaft and the glowcap in tools/icons/.
"""
import math
import os

from PIL import Image

import draw_rock
from draw_holes import hexed, mix, pick, rnd
from generate_art import OUT, T, terrain_rows

ICONS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "icons")
ROCK = hexed("16101f", "241a33", "35284a", "4b3a64", "675482", "8a77a4", "b6a8c8")
FLOOR = hexed("2a2242", "3a2f5a", "4a3d6e", "5b4d82", "71629a", "8c7eb2")
WOOD = hexed("2e1a18", "5d3731", "82503f", "a8704e", "c8966c", "deb588")
ROPE = hexed("5a4028", "a08250", "d8c08a")
GLOW = hexed("0e3440", "14606c", "1f9a98", "4fd6bc", "a6f7d8", "f0fff4")
STEM = hexed("3a3a5c", "6f7596", "a9b4c6", "dfe8ea")
INK = (18, 11, 24)
CELL = 48
FIRST = 16           # rows of ground.png above ours


def put(img, x, y, c, a=255):
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((int(x), int(y)), tuple(c[:3]) + (a,))


def box(img, x0, y0, x1, y1, c):
    for x in range(x0, x1 + 1):
        for y in range(y0, y1 + 1):
            put(img, x, y, c)


def rock():
    old = draw_rock.ROCK
    draw_rock.ROCK = ROCK
    size = draw_rock.CELL
    sheet = Image.new("RGBA", (size * 64, size * 32))
    for mask in filter(draw_rock.possible, range(256)):
        for ox in range(4):
            for oy in range(2):
                sheet.paste(draw_rock.rock_cell(mask, ox, oy), ((mask % 16 + 16 * ox) * size, (mask // 16 + 16 * oy) * size))
    draw_rock.ROCK = old
    sheet.save(os.path.join(OUT, "pack", "deep_rock.png"))


def floor_tile(v):
    """Smooth old rock with worn plates; it joins up with itself."""
    img = Image.new("RGBA", (T, T))
    spots = [(rnd(i, v, 1) * T, rnd(i, v, 2) * T, rnd(i, v, 3)) for i in range(4)]
    ring = lambda d: (d + T / 2) % T - T / 2
    for x in range(T):
        for y in range(T):
            near = sorted((math.hypot(ring(x - a), ring(y - b) * 1.25), r, ring(x - a), ring(y - b)) for a, b, r in spots)
            gap = near[1][0] - near[0][0]
            tone = 2.5 + (near[0][1] - 0.5) * 0.5 - 0.05 * (near[0][2] + near[0][3]) + (rnd(x, y, v) - 0.5) * 0.5
            if gap < 0.9:
                tone -= 0.9
            elif gap < 1.9 and near[0][2] + near[0][3] < 0:
                tone += 0.6
            put(img, x, y, pick(FLOOR, max(0, min(5, tone))))
    return img


def ground():
    path = os.path.join(OUT, "ground.png")
    old = Image.open(path).convert("RGBA").crop((0, 0, 56 * T, FIRST * T))
    ours = terrain_rows([[floor_tile(v) for v in range(8)]], FIRST)
    done = Image.new("RGBA", (old.width, old.height + ours.height))
    done.paste(old, (0, 0))
    done.paste(ours, (0, old.height))
    done.save(path)


def ladder(img, x0, x1, y0, y1, dark=0.0):
    for y in range(y0, y1 + 1):
        t = dark * (y - y0) / max(1, y1 - y0)
        for x in (x0, x1):
            put(img, x, y, mix(WOOD[4], INK, t))
            put(img, x + 1, y, mix(WOOD[2], INK, t))
        if (y - y0) % 4 == 2:
            for x in range(x0 + 2, x1):
                put(img, x, y, mix(WOOD[5], INK, t))
                put(img, x, y + 1, mix(WOOD[1], INK, t))


def shaft():
    """A hole in the floor of a cave. You see its far wall, and a teal glow from far below."""
    img = Image.new("RGBA", (CELL, CELL))
    cx, cy, rx, ry = 24, 36.5, 14.5, 9.5
    stone = draw_rock.ROCK
    edge = lambda x, y, k=0.0: math.hypot((x + 0.5 - cx) / (rx + k), (y + 0.5 - cy) / (ry + k)) + 0.05 * math.sin(math.atan2(y - cy, x - cx) * 7 + 1) + 0.03 * math.sin(math.atan2(y - cy, x - cx) * 12)
    for x in range(CELL):
        for y in range(CELL):
            hole, rim = edge(x, y), edge(x, y, 3.2)
            if hole < 1:
                deep = 0
                while edge(x, y - deep - 1) < 1 and deep < 30:
                    deep += 1                                # px below the far edge
                if deep < 11:                                # the far wall
                    tone = 3.7 - deep * 0.30 + (rnd(x // 3, (deep + x // 3) // 4, 5) - 0.5) * 1.2
                    if (deep + (x // 5) * 2) % 5 == 4 or (x + deep // 5 * 3) % 6 == 0:
                        tone -= 1.1
                    c = pick(stone, max(0, tone))
                    c = mix(c, GLOW[1], min(0.6, deep * 0.05))
                else:                                        # and far down
                    c = mix(INK, GLOW[2], max(0, 0.55 - math.hypot((x - cx) / 9, (y - 42) / 5) * 0.42))
                put(img, x, y, c)
            elif rim < 1:                                    # worn stones around it
                turn = math.atan2(y - cy, x - cx)
                part = (turn + math.pi) * 2.3
                tone = 4.6 - 0.9 * ((x - cx) / rx + (y - cy) / ry) + (rnd(int(part), 9) - 0.5) * 1.2
                if part % 1 < 0.13:
                    tone = 1.0
                put(img, x, y, pick(stone, max(0.5, min(6, tone))))
    for x in range(CELL):                                     # a dark line round it all
        for y in range(CELL):
            if img.getpixel((x, y))[3] == 0 and any(edge(x + a, y + b, 3.2) < 1 for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                put(img, x, y, INK, 190)
    ladder(img, 20, 27, 26, 43, 0.85)
    box(img, 18, 25, 30, 26, WOOD[3]); box(img, 18, 25, 30, 25, WOOD[5]); box(img, 18, 27, 30, 27, INK)
    for x in (20, 27):
        box(img, x, 24, x + 1, 27, ROPE[2]); put(img, x + 1, 27, ROPE[0]); put(img, x + 1, 25, ROPE[1])
    return img


def mine_shaft():
    """What you build: a timbered hole with a winch over it."""
    img = Image.new("RGBA", (CELL, CELL))
    for y in range(28, 47):                                   # shadow to the east
        for x in range(36, 40):
            put(img, x, y, (13, 10, 31), 84 if x < 39 else 40)
    box(img, 11, 28, 36, 46, INK)
    box(img, 12, 29, 35, 45, WOOD[2])
    box(img, 12, 29, 35, 29, WOOD[5]); box(img, 12, 30, 35, 30, WOOD[4]); box(img, 12, 29, 12, 45, WOOD[4])
    box(img, 12, 42, 35, 42, WOOD[5]); box(img, 12, 43, 35, 44, WOOD[3]); box(img, 12, 45, 35, 45, WOOD[1])
    box(img, 35, 30, 35, 45, WOOD[1])
    box(img, 15, 32, 32, 41, INK)
    for y in range(32, 39):                                   # planks of the far wall
        for x in range(16, 32):
            put(img, x, y, mix(WOOD[1 if (y - 32) % 3 == 2 else 2], INK, 0.25 + (y - 32) * 0.1))
    ladder(img, 21, 26, 31, 40, 0.8)
    for x, y in ((13, 31), (34, 31), (13, 44), (34, 44)):     # nails
        put(img, x, y, (170, 180, 195)); put(img, x, y + 1, INK)
    for x in (12, 32):                                        # two posts and the winch
        box(img, x - 1, 12, x + 4, 33, INK)
        box(img, x, 13, x + 3, 32, WOOD[3]); box(img, x, 13, x, 32, WOOD[5]); box(img, x + 3, 13, x + 3, 32, WOOD[1])
        box(img, x, 13, x + 3, 13, WOOD[5])
        for y in (18, 24, 29):
            put(img, x + 1 + y % 2, y, WOOD[2])
    box(img, 9, 15, 38, 20, INK)
    box(img, 10, 16, 37, 19, WOOD[3]); box(img, 10, 16, 37, 16, WOOD[5]); box(img, 10, 19, 37, 19, WOOD[1])
    box(img, 19, 14, 28, 21, INK)                             # rope round it
    for x in range(20, 28):
        box(img, x, 15, x, 20, ROPE[2] if x % 2 else ROPE[1]); put(img, x, 20, ROPE[0])
    box(img, 23, 22, 24, 32, ROPE[1]); box(img, 23, 22, 23, 32, ROPE[2])
    box(img, 38, 17, 40, 18, (120, 130, 148)); box(img, 40, 18, 41, 23, INK); box(img, 40, 18, 40, 22, (170, 180, 195))   # crank
    return img


def cap(img, x0, foot, tall, wide, lean=0):
    """One glowing mushroom: `foot` is the lowest row."""
    top = foot - tall
    for y in range(top + 2, foot + 1):
        x = x0 + round(lean * (foot - y) / tall)
        half = 1 if wide < 9 else 2
        for i in range(-half, half + 1):
            put(img, x + i, y, INK if abs(i) == half and wide >= 9 else STEM[3] if i < 0 else STEM[2] if i == 0 else STEM[1])
        if y < top + 5:
            put(img, x, y, GLOW[3])
    x1 = x0 + lean
    high = max(3, round(wide * 0.55))
    shape = {}
    for y in range(high + 1):
        half = wide / 2 * math.sqrt(max(0, 1 - ((high - y) / (high + 0.6)) ** 2))
        for x in range(math.ceil(-half), math.floor(half) + 1):
            tone = 3.4 - 1.5 * x / (wide / 2) - 0.25 * y + (1.0 if y < 2 and x <= 0 else 0)
            shape[x1 + x, top - high + y + 2] = pick(GLOW, max(1, min(5, tone)))
    low = top + 2
    for x in range(x1 - wide // 2 + 1, x1 + wide // 2):       # the light comes from under it
        shape[x, low + 1] = GLOW[4] if (x - x1) % 2 else GLOW[2]
    for (x, y) in shape:
        for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            if (x + a, y + b) not in shape and (b != 1 or y >= low):
                put(img, x + a, y + b, GLOW[0])
    for (x, y), c in shape.items():
        put(img, x, y, c)
    for n in range(max(1, wide // 5)):                        # pale spots
        x = x1 - wide // 4 + n * 4
        put(img, x, low - high + 2 + n % 2, GLOW[5]); put(img, x + 1, low - high + 2 + n % 2, GLOW[4])


def glowcaps(kind):
    img = Image.new("RGBA", (CELL, CELL))
    for x0, foot, tall, wide, lean in (
            [(19, 41, 11, 9, -2), (29, 43, 8, 7, 2), (25, 45, 17, 15, 1), (18, 46, 4, 5, 0)],
            [(29, 41, 14, 11, 2), (20, 44, 12, 13, -1), (27, 46, 5, 6, 0), (33, 45, 4, 5, 0)],
            [(24, 42, 20, 13, 0), (17, 44, 8, 8, -1), (31, 45, 9, 9, 1), (24, 46, 4, 5, 0)])[kind]:
        cap(img, x0, foot, tall, wide, lean)
    return img


if __name__ == "__main__":
    rock()
    ground()
    cells = [shaft(), mine_shaft()] + [glowcaps(k) for k in range(3)]
    sheet = Image.new("RGBA", (CELL * len(cells), CELL))
    for i, cell in enumerate(cells):
        sheet.paste(cell, (i * CELL, 0))
    sheet.save(os.path.join(OUT, "deeps.png"))
    small = Image.new("RGBA", (16, 16))                       # icons
    box(small, 1, 8, 14, 14, WOOD[2]); box(small, 1, 8, 14, 8, WOOD[5]); box(small, 1, 14, 14, 14, WOOD[1]); box(small, 1, 9, 1, 13, WOOD[4])
    box(small, 3, 10, 12, 12, INK); box(small, 6, 9, 6, 12, WOOD[5]); box(small, 9, 9, 9, 12, WOOD[4]); box(small, 7, 11, 8, 11, WOOD[4])
    for x in (2, 12):
        box(small, x, 1, x + 1, 8, WOOD[3]); box(small, x, 1, x, 8, WOOD[5])
    box(small, 1, 3, 14, 4, WOOD[4]); box(small, 1, 4, 14, 4, WOOD[2]); box(small, 6, 2, 9, 5, ROPE[2]); box(small, 7, 2, 7, 5, ROPE[1]); box(small, 9, 2, 9, 5, ROPE[1])
    small.save(os.path.join(ICONS, "mine_shaft.png"))
    small = Image.new("RGBA", (16, 16))
    cap(small, 8, 14, 7, 11, 0)
    small.save(os.path.join(ICONS, "glowcap.png"))
    print("the Deeps")
