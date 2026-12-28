"""Builds the underground from the free Pixel Crawler pack by Anokolisa (see CREDITS.md).

Usage (from the project folder):   python tools/import_pixel_crawler.py path/to/the/pack.zip
(or the unpacked folder). Requires Pillow. Safe to re-run. Run it after draw_caves.py and
before build_icons.py. The pack itself is not part of the repo.

It writes, in assets/art/:
  pack/cave_rock.png  24 px cells, cave rock for every set of neighbours (see rock_cell)
  pack/veins.png      24 px cells, one row per ore: in a rock face, on solid rock
  pack/ore_glow.png   80 px cells, one per ore: the faintly lit rock around it
  pack/rocks.png      row 1: ore rocks on the surface
  pack/cave.png       columns 15 and 16: mine support, crystal
  pack/decor.png      row 8: small things on the cave floor
  pack/icons.png      column 83: crystal
  ground.png          row 9: cave floor
"""
import io
import os
import random
import sys
import zipfile

from PIL import Image

ART = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "art")
WALLS, FLOORS = "Tilesets/Wall_Tiles.png", "Tilesets/Floors_Tiles.png"
ROCKS, THINGS = "Props/Static/Rocks.png", "Props/Static/Resources.png"
CELL = 24
N, E, S, W, NE, SE, SW, NW = (1 << i for i in range(8))  # same order as ROCK_AROUND in chunk_renderer.gd


def rgb(text):
    return tuple(int(text[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


# the pack's grey rock, darkest to lightest, and the colours the game uses for it
PACK_ROCK = [rgb(c) for c in ("202424", "282e2e", "2f3739", "384345", "445355", "4d6164", "526568")]
ROCK = [rgb(c) for c in ("191a24", "2a2c39", "3a3e4d", "4d5362", "656d7b", "7b8591", "98a3aa")]
SOLID, DIM, INK = rgb("12121a"), rgb("1b1c27"), rgb("0e0d15")
PACK_DIRT = [rgb(c) for c in ("986538", "9b693c", "9f6c3f")]
DIRT = [rgb(c) for c in ("6d5449", "765c4f", "7d6254")]
# ore: outline, shade, face, light, shine. The same colours as the ore's icon
ORES = [("4a160e", "8c3420", "cc5a34", "f08a54", "ffc79a"),    # copper
        ("07070d", "1c2030", "333b52", "5f6d8c", "b9c9e6"),    # coal
        ("24384a", "56788c", "8fb4c4", "c4e0e8", "ffffff"),    # iron
        ("5a3408", "b0740f", "eeb422", "ffdc52", "fff8c0"),    # gold
        ("34342c", "6e6e64", "a0a08c", "c8c8b0", "eeeedc"),    # tin
        ("363844", "787c8c", "b4b8c8", "e0e4ee", "ffffff"),    # silver
        # gems, cut stones instead of nuggets
        ("443a5c", "8878ac", "c0b0e4", "e4dcfc", "ffffff"),    # quartz
        ("542404", "a85408", "e88c1c", "fcbc48", "ffe8a0"),    # amber
        ("400818", "941830", "dc3048", "f47078", "ffc4bc"),    # ruby
        ("0c1848", "2040a0", "3c70e0", "78a8fc", "d0e8ff"),    # sapphire
        ("08301f", "147048", "28ac68", "68dc94", "ccffdc")]    # emerald
GEMS_FROM = 6


def read_pack(source):
    names = (WALLS, FLOORS, ROCKS, THINGS)
    if os.path.isdir(source):
        files = {os.path.relpath(os.path.join(folder, name), source).replace("\\", "/"): os.path.join(folder, name)
                 for folder, _, found in os.walk(source) for name in found}
        return {n: Image.open(next(p for f, p in files.items() if f.endswith(n))).convert("RGBA") for n in names}
    with zipfile.ZipFile(source) as archive:
        return {n: Image.open(io.BytesIO(archive.read(next(f for f in archive.namelist() if f.endswith(n))))).convert("RGBA")
                for n in names}


def recolour(img, old, new):
    swap = dict(zip(old, new))
    out = img.copy()
    out.putdata([swap.get(c, c) for c in img.get_flattened_data()])
    return out


def new(size, height=None):
    return Image.new("RGBA", (size, height or size), (0, 0, 0, 0))


# --- Rock -----------------------------------------------------------------------

RIM_Y = -2      # the rim is raised above its tile, so rock looks tall
FACE_TOP = 2
# (offset along a side, radius, how light): rounded stones that repeat every tile
LUMPS = [[(1, 4, 5), (6, 5, 6), (12, 4, 5)], [(2, 5, 6), (8, 4, 5), (13, 5, 6)]]


def stones(mask, odd):
    """The rounded stones on the rim: [(x, y, radius, colour)], in pixels from the tile's corner."""
    out = []
    row = LUMPS[odd]
    around = LUMPS[1 - odd]
    if not mask & N or not mask & S:
        out += [(x, RIM_Y, r, c) for x, r, c in row]
        out += [(x + 16, RIM_Y, r, c) for x, r, c in around if mask & E]
        out += [(x - 16, RIM_Y, r, c) for x, r, c in around if mask & W]
    for side, x, corners in ((W, 3, (NW, SW)), (E, 12, (NE, SE))):
        if not mask & side or (mask & S and not mask & corners[1]):
            bottom = 16 if mask & S else 0  # below the rim comes the face
            out += [(x + (at % 2), y, r - 1, c) for at, r, c in LUMPS[0]
                    for y in (at + RIM_Y - 16, at + RIM_Y, at + RIM_Y + 16) if RIM_Y <= y <= bottom + 2]
            out.append((x, RIM_Y, 5, 6))
        elif mask & N and not mask & corners[0]:
            out.append((x, RIM_Y, 5, 6))
            out.append((0 if side == W else 15, RIM_Y, 4, 5))
    return sorted(out, key=lambda s: (s[1], s[0]))


def rock_cell(mask, odd, face):
    """One tile of rock. Mask: which of the 8 tiles around it are rock too (N, E, S, W, then
    NE, SE, SW, NW). Solid rock is nearly black, a rim of rounded stones runs along open
    space, and the side towards the viewer shows a tall face."""
    img = new(CELL)
    px = {}
    left, right = (0 if mask & W else 2), (15 if mask & E else 13)
    top = 0 if mask & N else RIM_Y
    for y in range(top, 16):
        for x in range(left, right + 1):
            px[x, y] = SOLID
    # stones deeper in, barely visible, so the edge fades into the dark
    shy = []
    if not mask & N:
        shy += [(3, 6), (10, 7), (15, 6), (0, 6)]
    if not mask & W:
        shy += [(10, 3), (9, 9), (10, 15)]
    if not mask & E:
        shy += [(5, 2), (6, 10), (5, 15)]
    if mask & S:
        for cx, cy in shy:
            for y in range(cy - 3, cy + 4):
                for x in range(cx - 3, cx + 4):
                    if (x, y) in px and (x - cx) ** 2 + (y - cy) ** 2 <= 7:
                        px[x, y] = DIM if x - cx + y - cy > -2 else ROCK[1]
    else:
        for y in range(FACE_TOP - 4, 16):
            for x in range(16):
                c = face.getpixel((x + 16 * odd, y - FACE_TOP + 4))
                inset = 0 if y < 11 else (y - 9) // 3  # the foot curves in at open sides
                if x < (0 if mask & W else 1 + inset) or x > (15 if mask & E else 14 - inset):
                    c = (0, 0, 0, 0)
                elif c[3] and ((x == 1 + inset and not mask & W) or (x == 14 - inset and not mask & E)):
                    c = INK
                if c[3]:
                    px[x, y] = c
                else:
                    px.pop((x, y), None)
    for x in range(16):  # the rim throws a shadow on the face
        if not mask & S:
            for y in range(FACE_TOP, FACE_TOP + 3):
                if (x, y) in px and px[x, y] in ROCK:
                    px[x, y] = ROCK[max(0, ROCK.index(px[x, y]) - (2 if y < FACE_TOP + 2 else 1))]
    lumps = stones(mask, odd)
    solid = {}
    for cx, cy, r, light in lumps:
        for y in range(cy - r, cy + r + 1):
            for x in range(cx - r, cx + r + 1):
                far = (x - cx) ** 2 + (y - cy) ** 2
                if far > r * r - r * 0.4:
                    continue
                slope = (x - cx) + (y - cy) * 1.4
                shade = light if slope < r * 0.55 else light - 1 if slope < r * 1.05 else light - 3
                if far > (r - 1) ** 2 and slope > 0:
                    shade = 1
                solid[x, y] = ROCK[min(6, max(1, shade))]
    px.update(solid)
    for (x, y) in list(solid):  # a dark line where the rim meets open ground
        for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            if (x + a, y + b) not in px:
                px[x + a, y + b] = INK
    for (x, y), c in px.items():
        inside = (x >= 0 or not mask & W) and (x <= 15 or not mask & E) and y <= 15
        if mask & N and y < 0 and mask & S:
            inside = False
        if inside and -4 <= x < 20 and -8 <= y < 16:
            img.putpixel((x + 4, y + 8), c)
    return img


def possible(mask):
    """A corner only matters when both tiles beside it are rock."""
    return all(not mask & corner or mask & a and mask & b
               for corner, a, b in ((NE, N, E), (SE, S, E), (SW, S, W), (NW, N, W)))


def build_rock(pack):
    walls = recolour(pack[WALLS], PACK_ROCK, ROCK)
    # the bottom of a cliff, two tiles wide, with uneven feet
    face = new(32, 18)
    face.paste(walls.crop((96 + 32, 192 + 11, 96 + 64, 192 + 29)), (0, 0))
    sheet = new(CELL * 32, CELL * 16)
    for mask in filter(possible, range(256)):
        for odd in (0, 1):
            sheet.paste(rock_cell(mask, odd, face), ((mask % 16 + 16 * odd) * CELL, mask // 16 * CELL))
    sheet.save(os.path.join(ART, "pack", "cave_rock.png"))
    return sheet


# --- Ore --------------------------------------------------------------------------

NUGGETS = [["..oooo..", ".osslfo.", "oslffmdo", "omffmddo", ".odddoo.", "..ooo..."],
           [".ooo..", "oslfo.", "olfmdo", "ofmddo", ".oooo."],
           [".oo.", "osfo", "omdo", ".oo."]]
CUT = [["...oo...", "..osso..", ".oslfmo.", ".oslfmo.", ".olffdo.", ".olfmdo.", "..omdo..", "...oo..."],
       ["..oo.", ".oslo", "oslmo", "olfdo", "ofmdo", ".oddo", "..oo."],
       [".oo.", "oslo", "ofdo", "omdo", ".oo."]]
FACE_SPOTS = [(0, 5, 12), (1, 13, 9), (2, 13, 17), (2, 5, 19)]
SOLID_SPOTS = [(0, 5, 9), (1, 13, 14), (2, 14, 9), (2, 6, 18)]


def nugget(kind, ore):
    # one letter per colour: o outline, d and m shade and face, f and l light, s shine
    outline, dark, mid, light, shine = (rgb(c) for c in ORES[ore])
    colours = {"o": outline, "d": dark, "m": mid, "f": mid, "l": light, "s": shine}
    rows = (CUT if ore >= GEMS_FROM else NUGGETS)[kind]
    img = new(max(map(len, rows)), len(rows))
    for y, row in enumerate(rows):
        for x, key in enumerate(row):
            if key != ".":
                img.putpixel((x, y), colours[key])
    return img


def build_veins():
    sheet = new(CELL * 2, CELL * len(ORES))
    for ore in range(len(ORES)):
        for col, spots in enumerate((FACE_SPOTS, SOLID_SPOTS)):
            for kind, x, y in spots:
                sheet.alpha_composite(nugget(kind, ore), (col * CELL + x, ore * CELL + y))
    sheet.save(os.path.join(ART, "pack", "veins.png"))


GLOW = 80        # 5 tiles, with the ore in the middle one
GLOW_REACH = 39  # pixels until the light is gone
BAYER = ((0, 8, 2, 10), (12, 4, 14, 6), (3, 11, 1, 9), (15, 7, 13, 5))


def build_glow():
    """The rock around an ore, faintly lit: packed stones that sink into the dark step by
    step. chunk_renderer.gd lays the 25 tiles of it over the rock around the ore."""
    rng = random.Random(7)
    stones = [(x * 7 + rng.randint(-2, 2) + (y % 2) * 3, y * 6 + rng.randint(-1, 1)) for y in range(-1, 15) for x in range(-1, 13)]
    sheet = new(GLOW * len(ORES), GLOW)
    for y in range(GLOW):
        for x in range(GLOW):
            near = sorted(((x - a) ** 2 + ((y - b) * 1.15) ** 2, a, b) for a, b in stones)[:2]
            gap = near[1][0] ** 0.5 - near[0][0] ** 0.5
            slope = (x - near[0][1]) + (y - near[0][2])
            shade = 0 if gap < 1.1 else 3 if slope < -3 else 2 if slope < 2 else 1
            light = 1 - (((x - 39.5) ** 2 + (y - 39.5) ** 2) ** 0.5) / GLOW_REACH
            if light <= 0:
                continue
            step = int(light ** 1.2 * 7 + (BAYER[y % 4][x % 4] + 0.5) / 16) / 7   # few steps, blended by dots
            if step <= 0:
                continue
            for ore in range(len(ORES)):
                tint = rgb(ORES[ore][2])
                warm = 0.16 * step
                c = [int(v * (1 - warm) + t * warm) for v, t in zip(ROCK[shade][:3], tint[:3])]
                sheet.putpixel((ore * GLOW + x, y), tuple(c) + (int(235 * step),))
    sheet.save(os.path.join(ART, "pack", "ore_glow.png"))


def build_surface_ore(pack):
    """Brown boulders with iron in them, standing where the lava-like rocks were."""
    path = os.path.join(ART, "pack", "rocks.png")
    sheet = Image.open(path).convert("RGBA")
    big = pack[ROCKS].crop((32, 16, 64, 48))
    small = pack[ROCKS].crop((80, 16, 96, 32))
    for col in range(6):
        cell = new(32)
        for y in range(22, 32):  # soft shadow
            for x in range(1, 31):
                if ((x - 15) / 14.5) ** 2 + ((y - 27) / 4.5) ** 2 <= 1:
                    cell.putpixel((x, y), (20, 16, 30, 70))
        cell.alpha_composite(big, (0, 1))
        cell.alpha_composite(small, (17, 15) if col % 2 else (0, 16))
        spots = [(0, 8, 9), (1, 14, 17), (2, 17, 11)] if col % 2 else [(1, 11, 7), (0, 14, 13), (2, 9, 19)]
        for kind, x, y in spots:
            cell.alpha_composite(nugget(kind, 2), (x, y))
        sheet.paste(cell, (col * 32, 32))
    sheet.save(path)


# --- Floor and what lies on it ----------------------------------------------------

def build_floor(pack):
    dirt = recolour(pack[FLOORS].crop((176, 160, 224, 176)), PACK_DIRT, DIRT)
    path = os.path.join(ART, "ground.png")
    old = Image.open(path).convert("RGBA")
    sheet = new(old.width, 9 * 16)
    sheet.paste(old.crop((0, 0, old.width, 8 * 16)), (0, 0))
    plain = []
    for v in range(8):
        rng = random.Random(40 + v)
        tile = dirt.crop((v % 3 * 16, 0, v % 3 * 16 + 16, 16))
        for _ in range(2 + v % 3):  # grit
            x, y = rng.randrange(1, 14), rng.randrange(1, 14)
            tile.putpixel((x, y), rgb("9a7d69"))
            tile.putpixel((x + 1, y), rgb("8b6f5e"))
            tile.putpixel((x + 1, y + 1), rgb("59443d"))
        plain.append(tile)
    for mask in [first + m for first in (0, 24, 40) for m in range(1, 16)]:  # the same edges as the mountain ground
        for y in range(16):
            for x in range(16):
                a = old.getpixel((mask * 16 + x, 112 + y))[3]
                if a:
                    sheet.putpixel((mask * 16 + x, 128 + y), plain[0].getpixel((x, y))[:3] + (a,))
    for v, tile in enumerate(plain):
        sheet.paste(tile, ((16 + v) * 16, 128))
    sheet.save(path)


def build_decor(pack):
    path = os.path.join(ART, "pack", "decor.png")
    old = Image.open(path).convert("RGBA")
    sheet = new(old.width, 9 * 16)
    sheet.paste(old.crop((0, 0, old.width, 128)), (0, 0))
    rocks = pack[ROCKS]
    grey = lambda col, row: rocks.crop((96 + col * 16, row * 16, 112 + col * 16, row * 16 + 16))
    cells = [grey(2, 3), grey(3, 4), grey(1, 4), grey(2, 5), grey(4, 5), grey(3, 3),
             rocks.crop((192, 288, 208, 304)), new(16)]
    for at, key in (((4, 9), "o"), ((5, 9), "a"), ((6, 9), "b"), ((7, 8), "b"), ((8, 8), "a"), ((9, 8), "b"), ((10, 7), "a"),
                    ((10, 9), "a"), ((3, 8), "a"), ((3, 10), "b"), ((11, 7), "a"), ((11, 9), "b")):  # a bone
        cells[7].putpixel(at, {"a": rgb("d8cfb8"), "b": rgb("a89c86"), "o": rgb("d8cfb8")}[key])
    for col, img in enumerate(cells):
        sheet.paste(img, (col * 16, 128))
    sheet.save(path)


SUPPORT = [
    "kkkkkkkkkkkkkkkkkkkkkkkk",
    "knlllnllllnlllllnlllllnk",
    "kmnnnmnnnnmnnnnnmnnnnnmk",
    "kddddddddddddddddddddddk",
    "kkkkkkkdknlmdkdkkkkkkkkk",
    "....kmdkknlmdkkdmk......",
    ".....kmdknlmdkdmk.......",
    "......kmdnlmddmk........",
    ".......kknlmdkk.........",
    "........knlmdk..........",
    "........knlmdk..........",
    "........knmmdk..........",
    "........knlmdk..........",
    "........knlmdk..........",
    "........knlmdk..........",
    "........knlmdk..........",
    "........kmlmdk..........",
    "........knlmdk..........",
    "........knlmdk..........",
    "........knlmdk..........",
    ".......okkkkkko.........",
    "......omsssmmmmo........",
    ".......oooooooo.........",
    "........................"]
WOOD = {"k": "2a1710", "d": "4a2917", "m": "6b3d20", "n": "8a5530", "l": "ab7446", "o": "1c1c26", "s": "7b8591"}


def build_things(pack):
    path = os.path.join(ART, "pack", "cave.png")
    sheet = Image.open(path).convert("RGBA")
    support = new(CELL)
    for y, row in enumerate(SUPPORT):
        for x, key in enumerate(row):
            if key != ".":
                support.putpixel((x, y), rgb(WOOD[key]))
    rocks = pack[ROCKS]
    tall, lean, wide, tiny = (rocks.crop(box) for box in
                              ((144, 272, 160, 304), (160, 272, 176, 304), (176, 272, 192, 304), (192, 272, 208, 304)))
    crystal = new(CELL, 32)
    for part, x, y in ((tall, 3, -1), (lean, 11, -3), (wide, -1, 0), (tiny, 13, 0), (rocks.crop((128, 64, 144, 80)), 6, 17)):
        crystal.alpha_composite(part.crop((max(0, -x), max(0, -y), 16, part.height)), (max(0, x), max(0, y)))
    for col, img in ((15, support), (16, crystal.crop((0, 8, 24, 32)))):
        sheet.paste(img, (col * CELL, 0))
    sheet.save(path)
    icon = new(16)
    for part, x in ((tiny, -4), (tiny, 5), (wide, 0)):
        icon.alpha_composite(part.crop((max(0, -x), 16, min(16, 16 - x), 32)), (max(0, x), 0))
    path = os.path.join(ART, "pack", "icons.png")
    icons = Image.open(path).convert("RGBA")
    icons.paste(icon, (83 * 16, 0))
    icons.save(path)


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    pack = read_pack(sys.argv[1])
    build_rock(pack)
    build_veins()
    build_glow()
    build_surface_ore(pack)
    build_floor(pack)
    build_decor(pack)
    build_things(pack)
    print("underground written to", os.path.abspath(ART))


if __name__ == "__main__":
    main()
