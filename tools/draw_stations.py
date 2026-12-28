"""Makes the things you place in a camp as one set: bed, chests, furnace, anvil, campfire, floor.

Usage (from the project folder):   python tools/draw_stations.py path/to/the/pack.zip
(or the unpacked folder). Requires Pillow. Run it after draw_forge.py and before build_icons.py.

Bed and flames come from the free Pixel Crawler pack by Anokolisa (see CREDITS.md), in our colours;
they are made narrower by taking out columns, never by shrinking. The rest is original.
Furnace and campfire are 16 px wide: what you place must not look bigger than its own tile.

It writes:
  assets/art/pack/stations.png  48 px cells: bed, built chest, treasure chest (shut, open),
                                cave chest (shut, open), furnace x4, anvil, campfire x4
  assets/art/pack/floor.png     64 x 64: the planks repeat every four tiles
  tools/icons/                  bed, storage, furnace, anvil, campfire, floor
"""
import io
import os
import random
import sys
import zipfile

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
PACK = os.path.join(HERE, "..", "assets", "art", "pack")
CELL = 48
FILES = {"interior": "Interior/Interior_Props_01.png", "fire": "Bonfire/Fire_01-Sheet.png"}


def rgb(text):
    return tuple(int(text[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


INK = "2e1a18"
WOOD = {"1c120f": INK, "2d1f1a": "452c20", "42312b": "5d3731", "5a453e": "82503f", "735b52": "ab7757"}  # the door's browns
CLOTH = {"041722": "14263f", "0a2b3d": "1e3c63", "12435e": "2f5f8f", "64594b": "8a7a66", "91887c": "b8a88e", "c8bfb2": "ece0c6"}
STONE = ["2a2c39", "4d5362", "656d7b", "8b95a0", "a9b3bb"]
FLAME = {"54041f": "7a1c14", "7c090c": "c2321a", "91180e": "d8481a", "b21818": "ee6a1e", "cf391e": "f58a22",
         "de5325": "fbab2c", "f47732": "ffc93e", "fc9f3a": "ffe070", "ff913d": "fff09a"}


def read_pack(source):
    if os.path.isdir(source):
        found = [os.path.join(folder, name).replace("\\", "/") for folder, _, names in os.walk(source) for name in names]
        return {k: Image.open(next(f for f in found if f.endswith(n))).convert("RGBA") for k, n in FILES.items()}
    with zipfile.ZipFile(source) as archive:
        return {k: Image.open(io.BytesIO(archive.read(next(f for f in archive.namelist() if f.endswith(n))))).convert("RGBA")
                for k, n in FILES.items()}


def recolour(img, *maps, ink=INK):
    swap = {rgb("000000"): rgb(ink)}
    for colours in maps:
        swap.update({rgb(a): rgb(b) for a, b in colours.items()})
    out = img.copy()
    out.putdata([swap.get(c, c) for c in img.get_flattened_data()])
    return out


def without(img, columns=(), rows=()):
    """Takes whole columns and rows out, so what is left keeps its pixels."""
    xs = [x for x in range(img.width) if x not in set(columns)]
    ys = [y for y in range(img.height) if y not in set(rows)]
    out = Image.new("RGBA", (len(xs), len(ys)))
    for i, x in enumerate(xs):
        for j, y in enumerate(ys):
            out.putpixel((i, j), img.getpixel((x, y)))
    return out


def biggest_piece(img):
    """Without the loose bits around it."""
    left = {(x, y) for x in range(img.width) for y in range(img.height) if img.getpixel((x, y))[3]}
    best = set()
    while left:
        piece, edge = set(), [left.pop()]
        while edge:
            x, y = edge.pop()
            piece.add((x, y))
            for at in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if at in left:
                    left.remove(at)
                    edge.append(at)
        best = max(best, piece, key=len)
    out = Image.new("RGBA", img.size)
    for at in best:
        out.putpixel(at, img.getpixel(at))
    return out


def art(rows, colours):
    out = Image.new("RGBA", (max(map(len, rows)), len(rows)))
    for y, row in enumerate(rows):
        for x, key in enumerate(row):
            if key != ".":
                out.putpixel((x, y), rgb(colours[key]))
    return out


def standing(img, lift=0):
    """In a cell, in the middle, on the ground."""
    out = Image.new("RGBA", (CELL, CELL))
    out.alpha_composite(img, ((CELL - img.width) // 2, CELL - img.height - lift))
    return out


# --- Chests -----------------------------------------------------------------------
SHUT = [
    "..kkkkkkkkkkkk..",
    ".kLmWWWWWWWWLmk.",
    "kLmWwwwwwWwwwLmk",
    "kLmddddddddddLmk",
    "kLmWWwwWWWWwwLmk",
    "kLmwwwwwwwwwwLmk",
    "kLLLLLLLLLLLLLLk",
    "kmnnnnnGGnnnnnmk",
    "kkkkkkkGgkkkkkkk",
    "kLmwwwwGgwwwwLmk",
    "kLmwWwwkkwwWwLmk",
    "kLmddddddddddLmk",
    "kLmwwwwwwwwwwLmk",
    "knmddddddddddnmk",
    ".kkkkkkkkkkkkkk."]
OPEN = [
    ".kkkkkkkkkkkkkk.",
    "kLmddddddddddLmk",
    "kLmDDDDDDDDDDLmk",
    "kLmddddddddddLmk",
    "knmDDDDDDDDDDnmk",
    "kkkkkkkkkkkkkkkk",
    "kmkkkkkkkkkkkkmk",
    "kmkDDDDDDDDDDkmk",
    "kLLLLLLLLLLLLLLk",
    "kmnnnnnnnnnnnnmk",
    "kLmwWwwwwwwWwLmk",
    "kLmddddddddddLmk",
    "kLmwwwwwwwwwwLmk",
    "knmddddddddddnmk",
    ".kkkkkkkkkkkkkk."]


def chest_colours(wood, metal, lock):
    return dict(zip("kDdwWnmLgG", [INK, *wood, *metal, *lock]))


BUILT = chest_colours(("452c20", "5d3731", "94614a", "ab7757"), ("4d5362", "7b8591", "b4bec6"), ("b0740f", "ffdc52"))
TREASURE = chest_colours(("4a1c1c", "6e2824", "9c3a2e", "c05a3c"), ("9a6212", "e0a024", "ffdc52"), ("7b8591", "ffffff"))
CAVE = chest_colours(("2a2430", "3c3444", "5c5060", "766a78"), ("2f5058", "4e8a8c", "8cc8c0"), ("b0740f", "ffdc52"))

# --- Anvil ------------------------------------------------------------------------
ANVIL = [
    "....kkkkkkkkkkkkk.",
    ".kkkwwwwwwwwwwwwk.",
    "kwwwlllllllllllmk.",
    ".kmmmmmmmmmmmmmdk.",
    "..kkddddddddddkk..",
    "....kkmmmmmdkk....",
    "......kmmmdk......",
    ".....kllmmmdk.....",
    "....kllmmmmmdk....",
    "..kkkkkkkkkkkkkk..",
    ".kLWWWWLWWWWWLWwk.",
    ".kWwwWwwwwWwwwwek.",
    ".kbbbbbbbbbbbbbbk.",
    ".kwewwewwwewwewek.",
    ".kwewwewwwewwewek.",
    ".kbbbbbbbbbbbbbbk.",
    "..kkkkkkkkkkkkkk.."]
ANVIL_COLOURS = {"k": "1f1a26", "w": "94614a", "W": "ab7757", "L": "c8966c", "e": "6c4036", "b": "4d5362",
                 "l": "a4afb8", "m": "656d7b", "d": "3a3e4d"}


def anvil():
    top = art(ANVIL[:9], {**ANVIL_COLOURS, "w": "e4ecf0"})
    out = Image.new("RGBA", (18, len(ANVIL)))
    out.alpha_composite(art(ANVIL[9:], ANVIL_COLOURS), (0, 9))
    out.alpha_composite(top)
    return out


# --- Furnace and campfire -----------------------------------------------------------
def stone(img, cx, cy, rx, ry):
    """A round stone, lit from the top left, with a dark edge."""
    for x in range(img.width):
        for y in range(img.height):
            dx, dy = (x - cx) / rx, (y - cy) / ry
            far = dx * dx + dy * dy
            if far > 1.0:
                continue
            light = -dx * 0.5 - dy * 0.85
            level = 0 if far > 0.72 and light < 0.1 else 4 if light > 0.72 else 3 if light > 0.25 else 2 if light > -0.35 else 1
            img.putpixel((x, y), rgb(STONE[level]))


def outlined(img, ink="1b1c27"):
    """Darkens the outermost pixels, so the size stays the same."""
    out = img.copy()
    for x in range(img.width):
        for y in range(img.height):
            if img.getpixel((x, y))[3] and any(not (0 <= x + a < img.width and 0 <= y + b < img.height) or not img.getpixel((x + a, y + b))[3]
                                               for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                out.putpixel((x, y), rgb(ink))
    return out


# the mouth of the furnace: k dark, e glowing edge, then flames from red to white
MOUTH = [[
    "...eeee...", "..ekkkke..", ".ekkrkkke.", ".ekrorkke.", ".ekrookke.", ".eroyorke.", ".eroyyore.", ".eoywwyoe."], [
    "...eeee...", "..ekkkke..", ".ekkkkkke.", ".ekkkrkke.", ".ekrkrrke.", ".ekrorore.", ".eroyyore.", ".eoywyyoe."], [
    "...eeee...", "..ekkkke..", ".ekkkrkke.", ".ekkrrkke.", ".ekrorkke.", ".ekroorke.", ".eroyyrke.", ".eoywwyoe."], [
    "...eeee...", "..ekkkke..", ".ekkkkkke.", ".ekrkkkke.", ".ekrrkrke.", ".erorroke.", ".eroyyore.", ".eoyywyoe."]]
GLOW = {"k": "1b1016", "e": "a8431c", "r": "c2321a", "o": "f58a22", "y": "ffc93e", "w": "fff09a"}


def furnace(frame):
    out = Image.new("RGBA", (16, 27))
    for at in ((5, 5, 3.4, 3.4), (10.5, 5, 3.6, 3.4), (4, 10, 3.6, 3.6), (11.5, 10, 3.7, 3.6), (7.7, 9, 3.4, 3.4),
               (3, 15, 3.4, 3.8), (12.5, 15, 3.4, 3.8), (7.7, 14, 4, 3.6), (3, 20, 3.4, 3.6), (12.6, 20, 3.4, 3.6),
               (2.8, 24, 3.2, 3), (12.7, 24, 3.2, 3), (7.7, 22, 5, 5)):
        stone(out, *at)
    out = outlined(out)
    for x in range(5, 11):  # the chimney, open on top
        out.putpixel((x, 2), rgb("1b1c27"))
        out.putpixel((x, 3), rgb("7a1c14" if (x + frame) % 3 else "c2321a"))
        out.putpixel((x, 4), rgb("3a1418"))
    out.alpha_composite(art(MOUTH[frame], GLOW), (3, 19))
    return out


def campfire(flame):
    """A ring of stones round two logs. The flame stands in it."""
    out = Image.new("RGBA", (16, 27))
    for at in ((4.5, 19.5, 2.6, 2.2), (8, 19, 2.6, 2), (11.3, 19.5, 2.6, 2.2)):
        stone(out, *at)
    for x in range(3, 13):  # ash
        for y in range(20, 24):
            out.putpixel((x, y), rgb("2a1c1c"))
    for i in range(9):  # crossed logs
        for y, colour in ((0, "ab7757"), (1, "6c4036")):
            out.putpixel((3 + i, 23 - i // 3 + y - 1), rgb(colour))
            out.putpixel((12 - i, 23 - i // 3 + y - 1), rgb(colour))
    ring = Image.new("RGBA", out.size)
    out.alpha_composite(flame, (8 - flame.width // 2, 23 - flame.height))
    for at in ((2.3, 21.8, 2.4, 2.3), (13, 21.8, 2.4, 2.3), (4.6, 24.2, 2.7, 2.3), (8, 24.8, 2.4, 2), (11.3, 24.2, 2.7, 2.3)):
        front = Image.new("RGBA", out.size)
        stone(front, *at)
        out.alpha_composite(front)
        ring.alpha_composite(front)
    for x in range(16):  # a dark edge where the ring meets the ground
        for y in range(20, 27):
            if ring.getpixel((x, y))[3] and (y == 26 or not ring.getpixel((x, y + 1))[3] or x in (0, 15) or not ring.getpixel((x - 1, y))[3] and x < 4
                                             or x > 11 and not ring.getpixel((x + 1, y))[3]):
                out.putpixel((x, y), rgb("1b1c27"))
    return out


# --- Floor ------------------------------------------------------------------------
def floor():
    """Planks 8 px wide lying west to east, each with its own shade, joints, nails and grain."""
    rng = random.Random(11)
    boards = [("8a5a45", "7d503d", "5f3b30"), ("845541", "784c3a", "5f3b30"), ("90604a", "835542", "5f3b30")]
    out = Image.new("RGBA", (64, 64))
    for row in range(8):
        joints = sorted({(row * 23 + 5) % 64, (row * 23 + 37) % 64})
        for part in range(2):
            start, end = joints[part], joints[1 - part] + (64 if part else 0)
            light, dark, gap = (rgb(c) for c in boards[(row * 2 + part * 5 + row // 3) % 3])
            for x in range(start, end):
                for y in range(8):
                    out.putpixel((x % 64, row * 8 + y), gap if y == 7 or x == start else dark if y == 6 else light)
            for _ in range(4):  # grain
                x, y, length = rng.randrange(start + 4, end - 10), rng.choice((1, 3, 4)), rng.randint(3, 8)
                for i in range(length):
                    out.putpixel(((x + i) % 64, row * 8 + y), dark)
            for x in (start + 2, end - 2):  # nails
                for y in (2, 5):
                    out.putpixel((x % 64, row * 8 + y), gap)
    return out


# --- Icons ------------------------------------------------------------------------
def icon(img):
    out = Image.new("RGBA", (16, 16))
    out.alpha_composite(img, ((16 - img.width) // 2, (16 - img.height + 1) // 2))
    return out


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    pack = read_pack(sys.argv[1])
    big = recolour(pack["interior"].crop((1, 293, 31, 347)), WOOD, CLOTH)
    bed = without(big, range(9, 21), [4, 5, 6, 12, 13, 14, 15, *range(27, 34), 45, 46, 47, 48])
    furnaces = [furnace(i) for i in range(4)]
    fires = []
    for i in range(4):
        flame = recolour(pack["fire"].crop((i * 32, 0, i * 32 + 32, 48)), FLAME)
        body = biggest_piece(flame).getbbox()
        flame = flame.crop((body[0], 7, body[2], body[3]))  # sparks above it, but none beside it
        middle = flame.width // 2
        cut = [middle - 5, middle - 2, middle + 2, middle + 5, middle - 6, middle + 6][:max(0, flame.width - 12)]
        fires.append(campfire(without(flame, cut, range(14, 14 + max(0, flame.height - 22)))))
    cells = [standing(bed), standing(art(SHUT, BUILT), 1), standing(art(SHUT, TREASURE), 1), standing(art(OPEN, TREASURE), 1),
             standing(art(SHUT, CAVE), 1), standing(art(OPEN, CAVE), 1), *map(standing, furnaces), standing(anvil()), *map(standing, fires)]
    sheet = Image.new("RGBA", (CELL * len(cells), CELL))
    for i, cell in enumerate(cells):
        sheet.paste(cell, (i * CELL, 0))
    sheet.save(os.path.join(PACK, "stations.png"))
    floor().save(os.path.join(PACK, "floor.png"))
    print("bed", bed.size, "furnace", furnaces[0].size, "fire", fires[0].getbbox())
    small = without(bed, (8, 9), [2, 6, 7, 10, 11, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 25, 27, 29, 31, 32][:bed.height - 16])
    icons = {"bed": icon(small), "anvil": icon(anvil().crop((1, 0, 17, 16))), "campfire": icon(fires[1].crop((0, 8, 16, 27)).crop((0, 3, 16, 19))), "storage": icon(art(SHUT, BUILT)), "furnace": icon(without(furnaces[0], (), (5, 6, 7, 8, 9, 10, 11, 14, 15, 16, 17))), "floor": floor().crop((0, 0, 16, 16))}
    for name, img in icons.items():
        img.save(os.path.join(HERE, "icons", name + ".png"))


if __name__ == "__main__":
    main()
