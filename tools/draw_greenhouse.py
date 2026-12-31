"""Draws what helps a field (2.9): scarecrows, sprinklers, and glass for a greenhouse. All original;
what stands is sculpted with sculpt_big.py.

Usage (from the project folder):   python tools/draw_greenhouse.py      Requires Pillow and numpy.
Run it after draw_pieces.py, draw_roofs.py and draw_surface_places.py, and before build_icons.py. It writes:
  assets/art/field_things.png   48 px cells, the tile at the bottom in the middle. Rows:
                                scarecrow (3 looks), sprinkler, large sprinkler (4 pictures of the
                                turning head, then one with an empty tank)
  one more row, of glass, in assets/art/pack/walls.png, low_walls.png and roofs.png
  tools/icons/                  glass, glass_wall, glass_roof, scarecrow, sprinkler, large_sprinkler
"""
import os
from concurrent.futures import ProcessPoolExecutor

from PIL import Image

import draw_houses as houses
import draw_pieces as pieces
import draw_roofs as roofs
import draw_walls as walls
from draw_places import BRONZE, CREAM, IRON, RED, ROCK, SOOT, STRAW, WOOD
from sculpt_big import Sculpture, grain, planks, ramp

C = 48
ART = os.path.join("assets", "art")
ICONS = os.path.join("tools", "icons")
COPPER = ramp("3c1c1a 74382a a85a3a d08050 eeac78 fcdcb0")
WATER = ramp("1c4a6c 2c7a9c 48a4bc 78c8cc ace4dc e4fbf2")
BLUE = ramp("1c2440 30406c 48649c 6c8cc0 98b8dc d0e4f4")
GREEN = ramp("1e2c1e 34502c 4e743c 74984e a0bc6c d0dca0")
PLUM = ramp("2c1a34 4c2e58 704878 98689c c094bc e4c8dc")
# painted wood, then panes: dark to light
FRAME = [walls.rgb(c) for c in ("38463e", "5a6c5e", "7c907e", "9cae9a", "bccab4", "d6decb", "eaeedd", "fbfcf0")]
PANE = [walls.rgb(c) for c in ("2c5a64", "3c7478", "52908e", "6cacA4", "8cc6b8", "aedccc", "d0eee0", "f4fffa")]
P = 8
CLEAR = 112          # how solid a pane in a roof is


# --- What stands on a field ----------------------------------------------------------------------

def scarecrow(s, look):
    shirt, hat, band, patch = ((RED, STRAW, BLUE, STRAW), (BLUE, WOOD, RED, CREAM), (GREEN, STRAW, PLUM, RED))[look]
    lean = (0, 1.2, -1.0)[look]
    s.tube([(0, -4, 0), (0, -4, 28)], 1.5, 1.4, WOOD)
    s.tube([(-14, -4, 21 + lean), (14, -4, 22 - lean)], 1.2, 1.2, WOOD)
    s.drum((0, -4, 9), 6.6, 4.8, 15, shirt, planks(3.4, 0, 2, 0.12)); s.drum((0, -4, 13), 6.3, 6.1, 1.4, WOOD)   # shirt and rope belt
    s.tube([(-4, -4, 21.6), (-12, -4, 21 + lean)], 3.3, 2.9, shirt); s.tube([(4, -4, 21.6), (12, -4, 22 - lean)], 3.3, 2.9, shirt)
    s.box((2.4, 1.4, 18), (3.6, 1.4, 3.6), patch); s.box((-2.4, 2.2, 11), (2.8, 1.2, 2.4), patch)
    for i in range(9):                                              # straw out of the hem
        s.tube([(-5.6 + i * 1.4, -1 - abs(i - 4) * 0.6, 9.4), (-6.4 + i * 1.6, -0.4 - abs(i - 4) * 0.6, 5.6 + i % 2)], 0.7, 0.4, STRAW)
    for x, z in ((-14, 21 + lean), (14, 22 - lean)):
        for d in (-1.8, 0, 1.8):
            s.tube([(x, -4, z), (x * 1.2, -4 + d, z - 3 + abs(d) * 0.6)], 0.8, 0.45, STRAW)
    s.ball((0, -2.6, 29.6), (5.6, 5.0, 5.8), CREAM, look=grain(0.08))
    s.drum((0, -4, 24.4), 3.4, 3.0, 1.6, band)                       # a neckerchief
    s.dot((-2.6, 1.6, 29.6), {(0, 0): SOOT[0], (0, 1): SOOT[0], (4, 0): SOOT[0], (4, 1): SOOT[0], (2, 1): RED[3], (0, 3): SOOT[1], (1, 4): SOOT[0], (2, 4): SOOT[0], (3, 4): SOOT[0], (4, 3): SOOT[1], (-1, 2): RED[4], (5, 2): RED[4]})
    s.drum((0, -7, 33.8), 8.6, 8.0, 1.6, hat, grain(0.16)); s.drum((0, -7, 35), 4.7, 2.6, 6, hat, grain(0.16)); s.drum((0, -7, 35.2), 4.95, 4.6, 1.8, band)


def head(s, z, reach, arms, turn, metal, gem):
    """The part that turns: pipes with a nozzle at each end."""
    import math
    for i in range(arms):
        a = turn + i * math.tau / arms
        x, y = math.cos(a) * reach, math.sin(a) * reach
        s.tube([(0, -4, z), (x * 0.7, -4 + y * 0.7, z), (x, -4 + y, z + 1.6)], 0.8, 0.7, metal)
        s.ball((x, -4 + y, z + 1.8), 1.05, gem)
    s.ball((0, -4, z + 0.6), 1.7, gem)


def sprinkler(s, frame, large):
    import math
    turn = frame % 4 / 4 * math.tau / (4 if large else 2) + 0.3
    if large:
        for a in (0.5, 2.6, 4.7):
            s.tube([(math.cos(a) * 3, -4 + math.sin(a) * 3, 9), (math.cos(a) * 7, -4 + math.sin(a) * 5.4, 0)], 1.2, 1.4, WOOD)
        s.drum((0, -4, 7), 5.8, 5.8, 9, IRON, None, soft=1.4)
        for z in (8.2, 14):
            s.drum((0, -4, z), 6.3, 6.3, 1.2, BRONZE)
        s.box((0, 1.6, 9.8), (2.4, 1.6, 4), WATER if frame < 4 else SOOT, glow=0.4 if frame < 4 else 0)
        s.tube([(0, -4, 16), (0, -4, 21)], 1.5, 1.3, BRONZE)
        head(s, 21, 8, 4, turn, BRONZE, COPPER)
    else:
        s.drum((0, -4, 0), 6.0, 5.6, 1.8, ROCK, grain(0.1))
        s.drum((0, -4, 1.6), 4.9, 4.4, 9, COPPER, None, soft=1.4); s.drum((0, -4, 8.4), 5.0, 5.0, 1.1, BRONZE)
        s.box((0, 0.4, 3), (2, 1.4, 3), WATER if frame < 4 else SOOT, glow=0.4 if frame < 4 else 0)
        s.tube([(0, -4, 10), (0, -4, 15)], 1.2, 1.1, BRONZE)
        head(s, 15, 7, 2, turn, COPPER, BRONZE)


def picture(job):
    row, column = job
    s = Sculpture(C, C, (24, 45))
    if row == 0:
        scarecrow(s, column)
    else:
        sprinkler(s, column, row == 2)
    return s.print()


# --- Glass -----------------------------------------------------------------------------------------

def face(x, y):
    """Painted frames with two panes side by side, on a boarded foot."""
    if y in (walls.FACE, walls.FOOT):
        return 0
    tile, down = (x - 4) % 16, y - walls.FACE - 1
    if down > 18:                                   # boards at the foot
        return (6, 4, 3, 4, 3, 1)[min(5, down - 19)] - (1 if tile % 8 == 7 else 0)
    bar = tile % 8
    if down < 2 or bar == 0 or down in (9, 10):
        return 7 if down == 0 else 5 if down < 2 or bar == 0 and down not in (9, 10) else 6 if down == 9 else 3
    if bar == 7:
        return 3
    row = (down - 2) if down < 9 else down - 11
    tone = 4.2 - row * 0.28 - (1.8 if row == 0 or bar == 1 else 0)
    if (bar + row) % 9 in (6, 7) or (bar + row, down < 9) == (4, False):
        tone += 2.4                                 # the sky in it
    if down > 14 and walls.chance(tile, down, 6) < 0.35:
        tone -= 1.4                                 # green behind it
    return P + int(max(0, min(7, round(tone))))


def post(i, y):
    down = y - walls.FACE - 1
    return 3 if down in (10, 18) else (7, 6, 4, 2)[i]


def top(across, along, width):
    t = across / (width - 1)
    return 2 if along % 16 == 15 else 7 if t < 0.3 else 6 if t < 0.7 else 3


def panes(u, v):
    """A roof: (colour, how solid). Bars every 8 px, a cross bar every 16."""
    x, row = u % 8, v % 16
    if x == 0 or row == 0:
        return FRAME[7 if row == 0 else 6], 255
    if x == 7 or row == 15:
        return FRAME[3], 235
    if u % 32 // 8 != v % 32 // 16 * 2 + 1 and (x + row) in (7, 8, 10):   # the sky in some of them
        return PANE[7], 175
    tone = 4.4 + (walls.chance(u // 8, v // 16, 4) - 0.5) * 1.4 - (0.8 if row == 14 or x == 1 else 0)
    return houses.between(PANE, tone), CLEAR


def glass_row(sheet, high):
    """The sheet with room for one more material below."""
    want = (len(pieces.SETS) + 1) * high
    return pieces.grown(sheet.crop((0, 0, sheet.width, want - high)), want), want - high


def draw_glass():
    walls.WOOD[:] = FRAME + PANE
    walls.face, walls.KIND = face, "glass"
    walls.POSTS["glass"], walls.TOPS["glass"] = post, top
    walls.SHORT["glass"] = lambda down, high: down if down < 4 else down + 25 - high
    path = os.path.join(ART, "pack", "walls.png")
    sheet, y = glass_row(Image.open(path).convert("RGBA"), walls.HIGH)
    for mask in range(16):
        sheet.paste(walls.wall(mask), (mask * walls.CELL, y))
    sheet.save(path)
    walls.wall(walls.E | walls.W).crop((4, 5, 20, 21)).save(os.path.join(ICONS, "glass_wall.png"))
    path = os.path.join(ART, "low_walls.png")
    sheet, y = glass_row(Image.open(path).convert("RGBA"), walls.CELL)
    for column in range(4):
        sheet.paste(walls.low_wall((column & 1) * walls.E | (column >> 1) * walls.W), (column * walls.CELL, y))
    sheet.save(path)
    path = os.path.join(ART, "roofs.png")
    size = roofs.SIZE
    sheet, y0 = glass_row(Image.open(path).convert("RGBA"), size)
    for way in range(4):
        for x in range(size):
            for y in range(size):
                u, v = {roofs.SOUTH: (x, size - 1 - y), roofs.NORTH: (x, y * 2), roofs.WEST: (y, x), roofs.EAST: (y, size - 1 - x)}[way]
                colour, solid = panes(u, v)
                dim = (1.0, 0.97, 1.04, 0.86)[way]
                sheet.putpixel((way * size + x, y0 + y), tuple(min(255, int(c * dim)) for c in colour[:3]) + (solid,))
    for i, colour in enumerate((FRAME[7], FRAME[4], FRAME[7], FRAME[5], FRAME[3], FRAME[0], FRAME[0], FRAME[0])):
        sheet.paste(colour, (4 * size + i * 4, y0, 4 * size + i * 4 + 4, y0 + size))
    sheet.save(path)
    icon = Image.new("RGBA", (16, 16))                              # a gable of glass
    for y in range(2, 14):
        half = 2.5 + (y - 2) * 0.46
        for x in range(16):
            if abs(x - 7.5) <= half:
                colour = panes(x - 4 + 8, 13 - y + 2)[0]
                side = abs(x - 7.5) > half - 1
                icon.putpixel((x, y), FRAME[7 if x < 8 else 4] if side or y == 2 else FRAME[5] if y in (8, 13) else colour)
    icon.save(os.path.join(ICONS, "glass_roof.png"))
    icon = Image.new("RGBA", (16, 16))                              # two panes, one leaning on the other
    for x0, y0 in ((5, 1), (1, 4)):
        for x in range(10):
            for y in range(11):
                edge = 7 if x == 0 or y == 0 else 2 if x == 9 or y == 10 else None
                tone = 7 if (x + y) in (6, 7, 9) else 5 - (y > 5) - (x > 6)
                icon.putpixel((x0 + x, y0 + y), PANE[edge if edge is not None else tone])
        if x0 == 5:                                                 # its shade
            for i in range(11):
                for at in ((11, 4 + i), (1 + i, 3)):
                    if icon.getpixel(at)[3]:
                        icon.putpixel(at, PANE[1])
    icon.save(os.path.join(ICONS, "glass.png"))


def icon_of(img):
    img = img.crop(img.getbbox())
    size = max(img.size)
    big = Image.new("RGBA", (size, size))
    big.paste(img, ((size - img.width) // 2, size - img.height))
    small = big.resize((16, 16), Image.BOX)
    small.putdata([(r, g, b, 255) if a > 110 else (0, 0, 0, 0) for r, g, b, a in small.get_flattened_data()])
    return small


def main():
    jobs = [(0, c) for c in range(3)] + [(r, c) for r in (1, 2) for c in range(5)]
    sheet = Image.new("RGBA", (5 * C, 3 * C))
    with ProcessPoolExecutor(6) as pool:
        for (row, column), img in zip(jobs, pool.map(picture, jobs)):
            sheet.paste(img, (column * C, row * C))
            if column == 0:
                icon_of(img if row else img.crop((13, 4, 35, 26))).save(os.path.join(ICONS, ("scarecrow", "sprinkler", "large_sprinkler")[row] + ".png"))
    sheet.save(os.path.join(ART, "field_things.png"))
    draw_glass()
    print("scarecrows, sprinklers and glass")


if __name__ == "__main__":
    main()
