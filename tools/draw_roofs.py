"""Roofs for every wood, stone and brick (2.6): assets/art/roofs.png and the icons. All original.

Usage (from the project folder):   python tools/draw_roofs.py      Requires Pillow.
Run it after draw_houses.py and before build_icons.py.

One row of 32 px per material, in the order of walls.png. roofs.gd bends these over a house:
  0 to 3   the slope towards you, to the north, west and east: 32 x 32 px that repeat. The lower
           edge of the roof is at the bottom, top, left and right.
  4        eight colours, 4 px each: ridge light and dark, edge light, middle and dark, outline.
Wood is laid in shingles, stone in slates, brick in round clay tiles.
"""
import os

from PIL import Image

import draw_houses as houses
import draw_sets as sets
from draw_pieces import ICONS, SETS, colours_of, is_wood
from draw_walls import chance

SIZE = 32
ART = os.path.join(houses.ROOT, "assets", "art")
INK = (34, 20, 24, 255)
SOUTH, NORTH, WEST, EAST = range(4)
LIGHT = {SOUTH: 0.0, NORTH: 0.5, WEST: 0.9, EAST: -1.3}


def shingles(u, v, seed, tall=6, wide=5.34):
    """`u` along the lower edge, `v` px up from it."""
    row, part = divmod(v, tall)
    row %= SIZE * 3 // tall
    shift = chance(row, seed) * 9
    at = (u + shift) % SIZE
    n = int(at / wide)
    x = at - n * wide
    end = min(wide, SIZE - n * wide)
    if part == 0 and chance(n, row, seed + 3) < 0.3:
        part = -1                                       # a short one: you see the shade under it
    if x < 1:
        return 0.6 if part > 0 else 0.2
    tone = 3.5 + (chance(n, row, seed + 1) - 0.5) * 1.9
    if part <= 0:
        return tone + 1.5 if part == 0 else 0.4         # the lower edge catches the light
    if part >= tall - 1:
        return 0.7                                      # the shadow of the row above
    if part == tall - 2:
        tone -= 1.0
    if x < 2:
        tone += 0.7
    elif x > end - 1.2:
        tone -= 0.8
    if chance(int(at), row * 7 + part // 2, seed + 2) < 0.2:
        tone -= 0.8                                     # grain
    return tone


def slates(u, v, seed):
    row, part = divmod(v, 8)
    row %= 4
    at = (u + row % 2 * 4) % SIZE
    n, x = divmod(at, 8)
    if part == 7 or x == 0 or (part == 0 and x in (1, 7)):
        return 0.6
    tone = 3.6 + (chance(n, row, seed + 1) - 0.5) * 2.0
    if part == 0:
        return tone + 1.4
    tone += 0.8 if x == 1 else -0.8 if x == 7 else 0
    if part == 6:
        tone -= 1.0
    if chance(at, v % 32, seed + 5) < 0.12:
        tone -= 1.0
    elif chance(at, v % 32, seed + 6) < 0.06:
        tone += 1.0
    return tone


def tiles(u, v, seed):
    """Half round, each row lying over the one below."""
    column, x = divmod(u % SIZE, 4)
    row, part = divmod(v + (0 if x in (1, 2) else 1), 8)
    row %= 4
    if part == 0:
        return (0.6, 6.2, 5.6, 0.6)[x] if x in (1, 2) else 0.5
    tone = (3.6, 5.2, 4.2, 1.4)[x] + (chance(column, row, seed) - 0.5) * 1.4
    if part >= 7:
        return 0.7
    return tone - (1.1 if part == 6 else 0) + (0.4 if part == 1 else 0)


def roof_colours(name):
    return sets.ROOFS[name][1] if name in sets.ROOFS else colours_of(name)


def picture(way, name, seed):
    img = Image.new("RGBA", (SIZE, SIZE))
    c = roof_colours(name)
    kind = shingles if is_wood(name) else tiles if name in houses.BRICKS or name == "timber" else slates
    kind = sets.ROOFS.get(name, (None,))[0] or kind
    for x in range(SIZE):
        for y in range(SIZE):
            u, v = {SOUTH: (x, SIZE - 1 - y), NORTH: (x, y * 2), WEST: (y, x), EAST: (y, SIZE - 1 - x)}[way]
            tone = kind(u, v, seed) + LIGHT[way] - 0.5
            img.putpixel((x, y), houses.between(c, max(0, min(7, tone))))
    return img


def icon(name, seed):
    """A small roof seen from the front."""
    face, side = picture(SOUTH, name, seed), picture(EAST, name, seed)
    c = roof_colours(name)
    out = Image.new("RGBA", (16, 16))
    for y in range(2, 14):
        half = 3.5 + (y - 2) * 0.42
        for x in range(16):
            if abs(x - 7.5) <= half:
                out.putpixel((x, y), side.getpixel((8 + x, y + 9)) if x - 7.5 > half - 2.4 else face.getpixel((x + 3, y + 18)))
        if y == 2:
            for x in range(4, 12):
                out.putpixel((x, y), c[7])
            for x in range(4, 12):
                out.putpixel((x, y + 1), c[2])
    for x in range(16):
        if out.getpixel((x, 13))[3]:
            out.putpixel((x, 13), c[6])
            out.putpixel((x, 14), c[2])
    return out


def main():
    sheet = Image.new("RGBA", (SIZE * 5, SIZE * len(SETS)))
    for row, name in enumerate(SETS):
        for way in range(4):
            sheet.paste(picture(way, name, row * 13), (way * SIZE, row * SIZE))
        c = roof_colours(name)
        for i, colour in enumerate((c[7], c[3], c[6], c[4], c[1], INK, INK, INK)):
            sheet.paste(colour, (4 * SIZE + i * 4, row * SIZE, 4 * SIZE + i * 4 + 4, row * SIZE + SIZE))
        icon(name, row * 13).save(os.path.join(ICONS, ("" if name == "oak" else name + "_") + "roof.png"))
    sheet.save(os.path.join(ART, "roofs.png"))
    print("roofs", sheet.size)


if __name__ == "__main__":
    main()
