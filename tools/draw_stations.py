"""Makes the things you place in a camp as one set: bed, chests, furnace, anvil, campfire, floor.

Usage (from the project folder):   python tools/draw_stations.py path/to/the/pack.zip
(or the unpacked folder). Requires Pillow. Run it after draw_forge.py and before build_icons.py.

Bed, furnace and fire come from the free Pixel Crawler pack by Anokolisa (see CREDITS.md), in our
colours; the bed is made narrower by taking out its middle, never by shrinking it. Chests, anvil
and floor are original.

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
FILES = {"interior": "Interior/Interior_Props_01.png", "furnace": "Furnace/Stone_01-Sheet.png",
         "fire": "Bonfire/Fire_01-Sheet.png", "stones": "Bonfire/Bonfire_02-Sheet.png"}


def rgb(text):
    return tuple(int(text[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


INK = "2e1a18"
WOOD = {"1c120f": INK, "2d1f1a": "452c20", "42312b": "5d3731", "5a453e": "82503f", "735b52": "ab7757"}  # the door's browns
CLOTH = {"041722": "14263f", "0a2b3d": "1e3c63", "12435e": "2f5f8f", "64594b": "8a7a66", "91887c": "b8a88e", "c8bfb2": "ece0c6"}
ROCK = {"1e2525": "2a2c39", "414b4b": "4d5362", "596563": "656d7b", "707877": "8b95a0",
        "1c1f1f": "2a2c39", "343939": "4d5362", "4e5655": "656d7b", "606e6c": "8b95a0", "88673f": "82503f", "9c794d": "ab7757", "281613": INK}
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


def halved(img, outline=True):
    """Half size for an icon: the strongest colour of every four pixels, with a clean outline."""
    out = Image.new("RGBA", (16, 16))
    for x in range(16):
        for y in range(16):
            four = [img.getpixel((x * 2 + i, y * 2 + j)) for i in (0, 1) for j in (0, 1)
                    if x * 2 + i < img.width and y * 2 + j < img.height]
            solid = [c for c in four if c[3]]
            if len(solid) >= 2:
                out.putpixel((x, y), max(solid, key=lambda c: (solid.count(c), sum(c[:3]))))
    edge = [] if not outline else [(x, y) for x in range(16) for y in range(16) if out.getpixel((x, y))[3] and any(
        not (0 <= x + a < 16 and 0 <= y + b < 16) or not out.getpixel((x + a, y + b))[3] for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)))]
    for at in edge:
        out.putpixel(at, rgb("1b1c27"))
    return out


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    pack = read_pack(sys.argv[1])
    big = recolour(pack["interior"].crop((1, 293, 31, 347)), WOOD, CLOTH)
    bed = without(big, range(9, 21), [4, 5, 6, 12, 13, 14, 15, *range(27, 34), 45, 46, 47, 48])
    furnaces = [recolour(pack["furnace"].crop((x, y, x + 32, y + 48)), ROCK, FLAME, ink="1b1c27") for y in (0, 48) for x in (0, 32)]
    furnaces = [without(f.crop((0, f.getbbox()[1], 32, f.getbbox()[3])), (6, 7, 23, 24)) for f in furnaces]
    fires = []
    for i in range(4):
        fire = Image.new("RGBA", (32, 48))
        ring = recolour(pack["stones"].crop((i * 32, 0, i * 32 + 32, 32)), ROCK, FLAME, ink="1b1c27")
        fire.alpha_composite(biggest_piece(ring), (0, 18))
        fire.alpha_composite(recolour(pack["fire"].crop((i * 32, 0, i * 32 + 32, 48)), FLAME), (0, 2))
        fires.append(fire)
    cells = [standing(bed), standing(art(SHUT, BUILT), 1), standing(art(SHUT, TREASURE), 1), standing(art(OPEN, TREASURE), 1),
             standing(art(SHUT, CAVE), 1), standing(art(OPEN, CAVE), 1), *map(standing, furnaces), standing(anvil()), *map(standing, fires)]
    sheet = Image.new("RGBA", (CELL * len(cells), CELL))
    for i, cell in enumerate(cells):
        sheet.paste(cell, (i * CELL, 0))
    sheet.save(os.path.join(PACK, "stations.png"))
    floor().save(os.path.join(PACK, "floor.png"))
    print("bed", bed.size, "furnace", furnaces[0].size, "fire", fires[0].getbbox())
    small = without(bed, (8, 9), [2, 6, 7, 10, 11, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 25, 27, 29, 31, 32][:bed.height - 16])
    icons = {"bed": icon(small), "anvil": icon(anvil().crop((1, 0, 17, 16))), "campfire": halved(fires[0].crop((0, 16, 32, 48)), False), "storage": icon(art(SHUT, BUILT)), "furnace": halved(furnaces[0]), "floor": floor().crop((0, 0, 16, 16))}
    for name, img in icons.items():
        img.save(os.path.join(HERE, "icons", name + ".png"))


if __name__ == "__main__":
    main()
