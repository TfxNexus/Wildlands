"""Redraws the things that looked flat, so each has a top, a front, a dark side and a shadow
(docs/ART_GUIDE.md). All original.

Usage (from the project folder):   python tools/draw_depth.py      Requires Pillow.
Run it after draw_houses.py, draw_stations.py and clear_ground.py, and before build_icons.py.

  doors.png           the doors, one row per wood; draw_pieces.py adds stone and brick. 24 x 34 px cells
  pack/rocks.png      row 1: iron ore in the same boulders as the other rocks
  pack/stations.png   bed, chests, anvil (columns 0 to 5 and 10)
  pack/props.png      mushrooms without their own grass
  pack/cave.png       an outline round the crystal
  raft.png            column 0: the logs have a side and lie in the water
"""
import os
import random

from PIL import Image

import draw_houses as houses
import draw_stations as stations
import draw_walls as walls
import generate_art as base

ART = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "art")
PACK = os.path.join(ART, "pack")
ICONS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "icons")
CORE = (13, 10, 31, 84)
IRON = [stations.rgb(c) for c in ("1b1c27", "3a3e4d", "656d7b", "a4afb8", "e4ecf0")]
BRASS = [stations.rgb(c) for c in ("8a5a1c", "f2c23a", "fff0a0")]
SILL = [stations.rgb(c) for c in ("4c4448", "8a7f80", "b8aca8")]


def rgb(text):
    return stations.rgb(text)


def box(img, x0, y0, x1, y1, colour):
    for x in range(x0, x1 + 1):
        for y in range(y0, y1 + 1):
            if 0 <= x < img.width and 0 <= y < img.height:
                img.putpixel((x, y), colour)


def with_shadow(img, dx=2):
    """Its own outline, see-through, to the lower right."""
    under = Image.new("RGBA", img.size)
    for x in range(img.width):
        for y in range(img.height):
            if img.getpixel((x, y))[3] > 200:
                for i in range(1, dx + 1):
                    if x + i < img.width and y + min(i, 1) < img.height:
                        under.putpixel((x + i, min(img.height - 1, y + min(i, 1))), CORE)
    under.alpha_composite(img)
    return under


# --- Doors ------------------------------------------------------------------------------

def leaf(img, x0, y0, x1, y1, w):
    """Upright boards held by two iron bands."""
    for x in range(x0, x1 + 1):
        part = (x - x0) % 4
        for y in range(y0, y1 + 1):
            tone = w[2] if part == 3 else w[7] if part == 0 else w[6]
            if part == 1 and (y * 5 + x) % 11 < 2:
                tone = w[5]
            img.putpixel((x, y), tone)
    for y in (y0 + 3, y1 - 4):
        box(img, x0, y, x1, y, IRON[3])
        box(img, x0, y + 1, x1, y + 1, IRON[1])
        for x in range(x0 + 1, x1 + 1, 4):
            img.putpixel((x, y), IRON[4])


def frame(w):
    """Heavy posts and a beam that stands out over the wall."""
    img = Image.new("RGBA", (24, walls.HIGH))
    ink = w[0] if sum(w[0][:3]) < 200 else w[1]
    for x in (4, 17):                      # posts
        box(img, x, 5, x + 2, 33, w[4])
        box(img, x, 5, x, 33, w[6])
        box(img, x + 2, 5, x + 2, 33, w[2])
        box(img, x, 33, x + 2, 33, ink)
    box(img, 3, 0, 20, 5, ink)             # beam: its top, a lit edge, its front
    box(img, 4, 1, 19, 1, w[7])
    box(img, 4, 2, 19, 2, w[6])
    box(img, 4, 3, 19, 4, w[4])
    for x in (6, 17):
        img.putpixel((x, 3), IRON[3])
        img.putpixel((x, 4), IRON[1])
    return img


def door_shut(w):
    img = frame(w)
    leaf(img, 7, 6, 16, 32, w)
    box(img, 7, 6, 16, 6, w[0])            # in the shade of the beam
    for x in range(7, 17):
        c = img.getpixel((x, 7))
        img.putpixel((x, 7), tuple(int(v * 0.72) for v in c[:3]) + (255,))
    box(img, 7, 6, 7, 32, w[1])            # set back behind the posts
    box(img, 13, 20, 14, 22, w[1])         # ring
    img.putpixel((13, 20), BRASS[2])
    img.putpixel((14, 20), BRASS[1])
    img.putpixel((13, 21), BRASS[1])
    img.putpixel((14, 21), BRASS[0])
    box(img, 7, 32, 16, 32, SILL[2])       # stone step
    box(img, 7, 33, 16, 33, SILL[0])
    return img


def door_open(w):
    img = frame(w)
    for y in range(6, 32):                 # dark inside, the floor shows near the step
        much = 255 if y < 22 else max(70, 255 - (y - 21) * 20)
        box(img, 7, y, 16, y, (24, 16, 24, much))
    leaf(img, 7, 7, 9, 31, w)              # the leaf, swung in: you see it from the side
    box(img, 9, 7, 9, 31, w[1])
    box(img, 7, 6, 16, 6, w[0])
    box(img, 7, 32, 16, 32, SILL[2])
    box(img, 7, 33, 16, 33, SILL[0])
    return img


def door_low(w, is_open, board):
    """What is left of a door while you are in the room behind it."""
    img = Image.new("RGBA", (24, 24))
    for x in (4, 17):
        box(img, x - 1, 7, x + 3, 23, w[0])
        box(img, x, 8, x + 2, 13, w[7])
        box(img, x, 14, x + 2, 22, w[4])
        box(img, x, 14, x, 22, w[6])
        box(img, x + 2, 13, x + 2, 22, w[2])
    if not is_open:
        box(img, 7, 10, 16, 11, board[0])
        leaf(img, 7, 12, 16, 21, board)
        box(img, 7, 11, 16, 12, board[7])
    box(img, 7, 22, 16, 22, SILL[2])
    box(img, 7, 23, 16, 23, SILL[0])
    return img


def side_frame(w):
    """In a wall that runs up and down the screen: the wall ends at two posts."""
    img = Image.new("RGBA", (24, walls.HIGH))
    ink = w[0] if sum(w[0][:3]) < 200 else w[1]
    box(img, 7, 24, 16, 33, ink)           # its foot, seen when no wall goes on from here
    for y in range(24, 33):
        for i in range(8):
            img.putpixel((8 + i, y), w[(6, 5, 5, 4, 4, 4, 3, 2)[i] - (1 if y % 5 == 0 else 0)])
    for y0, y1 in ((0, 5), (17, 23)):
        box(img, 7, y0, 16, y1, ink)
        box(img, 8, y0 if y0 == 0 else y0 + 1, 15, min(y1, y0 + 4), w[6])
        box(img, 8, y0 if y0 == 0 else y0 + 1, 8, min(y1, y0 + 4), w[7])
        for x in (10, 13):
            img.putpixel((x, y0 + 2), IRON[1])
    box(img, 8, 22, 15, 23, w[6])          # goes on into the wall below
    box(img, 8, 5, 15, 5, w[3])
    return img


def door_side_shut(w):
    img = side_frame(w)
    box(img, 9, 6, 14, 16, w[0])
    for y in range(6, 17):                 # its narrow top and the boards below it
        box(img, 10, y, 11, y, w[7])
        box(img, 12, y, 13, y, w[4])
    for y in (8, 14):
        box(img, 10, y, 13, y, IRON[3])
        box(img, 10, y + 1, 13, y + 1, IRON[1])
    img.putpixel((14, 11), BRASS[1])
    img.putpixel((14, 12), BRASS[0])
    img.putpixel((9, 11), BRASS[1])
    return img


def door_side_open(w):
    img = side_frame(w)
    box(img, 9, 6, 14, 16, (24, 16, 24, 70))
    box(img, 14, 1, 23, 27, w[0])          # the leaf stands out to the east: you see its front
    leaf(img, 15, 3, 22, 26, w)
    box(img, 15, 2, 22, 2, w[7])
    img.putpixel((21, 14), BRASS[1])
    img.putpixel((21, 15), BRASS[0])
    return img


def doors():
    sheet = Image.new("RGBA", (96, walls.HIGH * (1 + len(houses.WOODS))))
    for row, name in enumerate(["oak"] + houses.WOODS):
        w = [tuple(c[:3]) + (255,) for c in (walls.WOOD if name == "oak" else houses.ramp("wood", name))]
        for column, make in enumerate((door_shut, door_open, door_side_shut, door_side_open)):
            sheet.paste(make(w), (column * 24, row * walls.HIGH))
        small = door_shut(w)               # the icon: without some rows, never made smaller
        small = stations.without(small, [0, 1, 2, 3, 20, 21, 22, 23], [2, 4, 8, 12, 13, 15, 16, 17, 18, 19, 23, 24, 25, 26, 27, 30, 31, 33])
        small.save(os.path.join(ICONS, ("" if name == "oak" else name + "_") + "door.png"))
    sheet.save(os.path.join(ART, "doors.png"))


# --- Ore --------------------------------------------------------------------------------

NUGGETS = [   # h shine, l light, m middle, d dark, k its seat in the rock
    ["hl.", "lmd", ".dk"], ["hlm", "lmd", "kdk"], [".hl", "hlm", "ldk", "kk."], ["hl", "ld", "kk"], ["h", "d"], ["ld"]]


def ore():
    """Iron in the boulders of the other rocks: many pieces of different size, all over it."""
    colours = {"h": rgb("fff4dc"), "l": rgb("f0b888"), "m": rgb("cc7a4a"), "d": rgb("8c4630"), "k": rgb("2b2024")}
    path = os.path.join(PACK, "rocks.png")
    sheet = Image.open(path).convert("RGBA")
    stones = Image.open(os.path.join(PACK, "stones.png")).convert("RGBA")
    for column in range(6):
        rng = random.Random(40 + column)
        rock = stones.crop((column * 32, 0, column * 32 + 32, 32))
        solid = {(x, y) for x in range(32) for y in range(32) if rock.getpixel((x, y))[3] > 200}
        inside = [p for p in solid if all((p[0] + a, p[1] + b) in solid for a in (-1, 0, 1, 2) for b in (-1, 0, 1, 2))]
        rng.shuffle(inside)
        taken = []
        for size, wanted, apart in ((2, 2, 8), (1, 3, 6), (0, 3, 5), (3, 5, 4), (4, 5, 3), (5, 4, 3)):
            placed = 0
            for x, y in inside:
                if placed == wanted:
                    break
                if any(abs(x - a) + abs(y - b) < apart for a, b in taken):
                    continue
                shape = NUGGETS[size]
                spots = [(x + i, y + j, key) for j, line in enumerate(shape) for i, key in enumerate(line) if key != "."]
                if any((a, b) not in solid for a, b, _ in spots):
                    continue
                shade = sum(rock.getpixel((x, y))[:3]) / 3 < 125      # on the dark side of the rock
                for a, b, key in spots:
                    c = colours[{"h": "l", "l": "m", "m": "d"}.get(key, key) if shade else key]
                    rock.putpixel((a, b), c)
                taken.append((x + 1, y + 1))
                placed += 1
        sheet.paste(rock, (column * 32, 32))
    sheet.save(path)


# --- Camp -------------------------------------------------------------------------------

LID = [       # seen a little from above: T the round top of the lid in light, then its front
    "...kkkkkkkkkk...",
    ".kknTTTTTTTTnkk.",
    "kLnTTTTTTTTTTnLk",
    "kLnXXXXXXXXXXnLk",
    "kLnWWwWWWWwWWnLk",
    "kmnwwwwwwwwwwnmk",
    "kmLLLLLLLLLLLLmk",
    "kkkkkkkGGkkkkkkk"]
FRONT = [
    "kLndddDGgDdddnLk",
    "kLnWWWWggWWWWnLk",
    "kmnwwwwwwwwwwnmk",
    "kmnDDDDDDDDDDnmk",
    "kmnwwwwwwwwwwnmk",
    "kmnddddddddddnmk",
    "kkkkkkkkkkkkkkkk"]
RAISED = [    # the lid stands open: you look at its inside
    ".kkkkkkkkkkkkkk.",
    "kLnwwwwwwwwwwnLk",
    "kLnddddddddddnLk",
    "kmnddddddddddnmk",
    "kmnDDDDDDDDDDnmk",
    "kmLLLLLLLLLLLLmk",
    "kkkkkkkkkkkkkkkk",
    "kLkkkkkkkkkkkkLk",
    "kmkDDDDDDDDDDkmk"]


def chest(colours, light, is_open=False):
    keys = {**colours, "T": light[1], "X": light[0]}
    rows = RAISED + FRONT[1:] if is_open else LID + FRONT
    if is_open:
        rows = [r.replace("g", "W" if "W" in r else "w") for r in rows]
    return with_shadow(stations.standing(stations.art(rows, keys), 1))


ANVIL = [
    "....kkkkkkkkkkkkkk",
    ".kkkhhhhhhhhhhhhk.",
    "khhllllllllllllmk.",
    "kmmkkkkkkkkkkkkkk.",
    ".kmmmmmmmmmmmmddk.",
    "..kkddmmmmmmddkk..",
    "....kkmmmmddkk....",
    "......kmmddk......",
    ".....klmmmddk.....",
    "...kkllmmmmddkk...",
    "...kkkkkkkkkkkk..."]
BLOCK = [     # a piece of trunk with its sawn top
    "..kkkkkkkkkkkkkk..",
    ".kLLLLLLLLLLLLLLk.",
    "kLWLLLLLLLLLLLLWWk",
    "kwWWWWWWWWWWWWWwek",
    "kwWweWwwWwewWwweek",
    "kbbbbbbbbbbbbbbbbk",
    "kwWweWwwWwewWwweek",
    "kewweewwwweewweeek",
    ".kkkkkkkkkkkkkkkk."]


def anvil():
    colours = {**stations.ANVIL_COLOURS, "h": "e4ecf0"}
    img = Image.new("RGBA", (18, 18))
    img.alpha_composite(stations.art(BLOCK, colours), (0, 9))
    top = [row.ljust(18, ".")[:18] for row in ANVIL]
    img.alpha_composite(stations.art(top, colours), (0, 0))
    return img


BED = """
kkk..........kkk
kLkkkkkkkkkkkkLk
kLHHHHHHHHHHHHLk
kLwwwwwwwwwwwwwk
kwWWeWWWWeWWWWwk
kwwwewwwwewwwwek
kkkkkkkkkkkkkkkk
.kpppppppppppsk.
.kpPPPPPPPPPPsk.
.kpPPPPPPPPPpsk.
.kpPPpppPPPppsk.
.ksppppppppsssk.
.kSSSSSSSSSSSSk.
.kAAAAAAAAAAAak.
.kABBBBBBBBBBbk.
.kBBBBBBBBBBBbk.
.kbbbbbbbbbbbck.
.kABBBABBBBBBbk.
.kABBABBBBBBBbk.
.kABBBBBBBbBBbk.
.kABBBBBBbBBBbk.
.kABBBBBBBBBBbk.
.kbbbbbbbbbbbck.
kkkkkkkkkkkkkkkk
kLHHHHHHHHHHHHLk
kwWWeWWWWeWWWWwk
kwwwewwwwewwwwek
keeeeeeeeeeeeeek
kkkkkkkkkkkkkkkk
""".split()
BED_COLOURS = {"k": "2e1a18", "L": "c8966c", "H": "deb588", "W": "ab7757", "w": "94614a", "e": "5d3731",
               "P": "f4ecd6", "p": "dccfb4", "s": "ac9c86", "S": "6a5c5a", "A": "6a9ac4", "B": "3f72a4", "b": "2c5484", "a": "4a80b2", "c": "1e3c63"}


def camp():
    path = os.path.join(PACK, "stations.png")
    sheet = Image.open(path).convert("RGBA")
    built, treasure, cave = ("c8966c", "deb588"), ("e0805a", "f4a878"), ("9488a0", "b4a8bc")
    bed = stations.art(BED, BED_COLOURS)
    cells = {0: with_shadow(stations.standing(bed)), 1: chest(stations.BUILT, built), 2: chest(stations.TREASURE, treasure),
             3: chest(stations.TREASURE, treasure, True), 4: chest(stations.CAVE, cave), 5: chest(stations.CAVE, cave, True),
             10: with_shadow(stations.standing(anvil()))}
    for column, cell in cells.items():
        sheet.paste(cell, (column * 48, 0))
    sheet.save(path)
    shut = stations.art(LID + FRONT, {**stations.BUILT, "T": built[1], "X": built[0]})
    stations.icon(shut).save(os.path.join(ICONS, "storage.png"))
    stations.icon(stations.without(anvil(), (5, 12), (14, 16))).save(os.path.join(ICONS, "anvil.png"))
    stations.icon(stations.without(bed, (), (3, 4, 8, 9, 12, 14, 15, 17, 18, 20, 21, 25, 26))).save(os.path.join(ICONS, "bed.png"))


# --- The rest ---------------------------------------------------------------------------

def raft():
    """The logs get a wet, dark side, a line of foam and a shadow in the water."""
    path = os.path.join(ART, "raft.png")
    sheet = Image.open(path).convert("RGBA")
    side = [rgb("6b4020"), rgb("3a2412")]
    for row in range(3):
        hull = base.raft_hull(row)
        wood = {(x, y) for x in range(32) for y in range(32) if hull.getpixel((x, y))[3] == 255}
        img = Image.new("RGBA", (32, 32))
        for x, y in wood:                                      # shadow, deep in the water
            for k in (3, 4, 5):
                if y + k < 32 and x + 1 < 32:
                    img.putpixel((x + 1, y + k), (16, 34, 66, 100))
        for x in range(32):
            low = max((y for y in range(32) if (x, y) in wood), default=None)
            if low is None:
                continue
            for k, colour in ((1, side[0]), (2, side[1]), (3, (200, 236, 248, 200 if x % 5 else 90))):
                if low + k < 32:
                    img.putpixel((x, low + k), colour)
        for x, y in wood:
            img.putpixel((x, y), hull.getpixel((x, y)))
        sheet.paste(img, (0, row * 32))
    sheet.save(path)


def props():
    path = os.path.join(PACK, "props.png")
    sheet = Image.open(path).convert("RGBA")
    for x in range(32):
        for y in range(9, 16):
            r, g, b, a = sheet.getpixel((x, y))
            if a and g > r + 6 and g > b:
                sheet.putpixel((x, y), (0, 0, 0, 0))
    sheet.save(path)


def crystal():
    path = os.path.join(PACK, "cave.png")
    sheet = Image.open(path).convert("RGBA")
    ink = (18, 24, 62, 255)
    old = sheet.crop((384, 0, 408, 24))
    if ink not in old.get_flattened_data():
        img = Image.new("RGBA", (24, 24))
        img.alpha_composite(stations.without(old, (), (13, 17)), (0, 1))   # room for the line
        new = img.copy()
        for x in range(24):
            for y in range(24):
                if not img.getpixel((x, y))[3] and any(0 <= x + a < 24 and 0 <= y + b < 24 and img.getpixel((x + a, y + b))[3] == 255
                                                       for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    new.putpixel((x, y), ink)
        sheet.paste(new, (384, 0))
        sheet.save(path)


if __name__ == "__main__":
    doors()
    ore()
    camp()
    raft()
    props()
    crystal()
    print("doors, ore, camp, raft, mushrooms, crystal")
