"""Things that hang on walls (2.6): torch, banners, shelves and trophies. All original.

Usage (from the project folder):   python tools/draw_hangings.py      Requires Pillow.
Run it after draw_torch.py and draw_joinery.py, and before build_icons.py.

assets/art/hangings.png, cells of 24 x 34 px that lie exactly over a wall (its face is x 4-19, y 7-33):
  row 0     the torch in its bracket, four steps of the flame
  row 1     banners in six colours
  row 2-7   a shelf in each wood, with books, jars, plants or treasure on it
  row 8     trophies, in the order of TROPHIES
"""
import os

from PIL import Image

import draw_pieces as pieces
from draw_joinery import BOOKS, FLAME, LEAF, WOODS, icon
from draw_walls import INK, rgb

HIGH = 34
SOFT = (18, 14, 26, 96)       # its shadow on the wall
IRON, BRASS = pieces.IRON, pieces.BRASS
DYES = [[rgb(c) for c in tones] for tones in (
    ("4e1420", "7e2030", "b03440", "d85a58"), ("162c54", "24487e", "3a70b0", "6ca2d8"), ("173a2a", "28603a", "46904c", "7cba66"),
    ("6e4410", "a8741c", "dca834", "f8d86c"), ("34204e", "553480", "7e54b0", "ac86d6"), ("23222e", "3c3b4a", "5c5c6e", "8c8ea0"))]
GOLD, CREAM = rgb("f8d86c"), rgb("f4ead2")
# the left half of each sign; the right half mirrors it
SIGNS = [("#.#.", "##.#", "####", ".###", "####"), ("...#", "...#", "..##", ".###", ".###", "..##"), ("...#", "..##", ".###", "..##", ".###", "####", "...#"),
         ("#..#", ".#.#", "..##", "####", "..##", ".#.#", "#..#"), ("...#", "..##", ".###", "####", ".###", "..##", "...#"), ("#...", "##..", ".##.", "..##", "..##", "##.#", "##..")]


def finish(out, shadow=True):
    out.outline()
    if shadow:
        img, base = out.img, out.img.copy()
        for x in range(24):
            for y in range(HIGH):
                if base.getpixel((x, y))[3] == 0 and x > 0 and y > 0 and base.getpixel((x - 1, y - 1))[3] > 200:
                    img.putpixel((x, y), SOFT)
    return out.img


def torch(step):
    out = pieces.Cell(high=HIGH)
    flame = Image.open(os.path.join(pieces.ART, "pack", "torch.png")).convert("RGBA").crop((step * 24, 0, step * 24 + 24, 24))
    out.box(10, 26, 13, 29, IRON[1]); out.box(10, 26, 13, 26, IRON[3]); out.box(10, 26, 10, 29, IRON[2])   # the plate
    out.dot(11, 28, IRON[0]); out.dot(12, 28, IRON[0])
    out.box(9, 23, 14, 24, IRON[2]); out.box(9, 23, 14, 23, IRON[3]); out.dot(14, 24, IRON[0])             # the ring
    out.outline()
    out.img.alpha_composite(flame, (0, 2))
    out.box(9, 23, 14, 23, IRON[3]); out.box(9, 24, 14, 24, IRON[1])
    return finish(out)


def banner(number):
    dye, out = DYES[number], pieces.Cell(high=HIGH)
    for x in range(6, 18):
        for y in range(11, 30):
            if y > 25 + (abs(x - 11.5) - 0.5) * 0.8:                 # two tails
                continue
            fold = (2, 3, 2, 2, 1, 2, 2, 3, 2, 1, 2, 1)[x - 6]
            out.dot(x, y, dye[0 if y == 11 else fold])
    for y in range(12, 30):                                          # a hem of gold thread
        for x in (6, 17):
            if out.solid(x, y):
                out.dot(x, y, BRASS[1 if x == 6 else 0])
    for row, line in enumerate(SIGNS[number]):
        for i, mark in enumerate(line):
            if mark == "#":
                y = 14 + row
                out.dot(8 + i, y, CREAM if number in (3,) else GOLD); out.dot(15 - i, y, BRASS[1] if number != 3 else CREAM)
    wood = pieces.use("oak")
    out.box(5, 9, 18, 10, wood[4]); out.box(5, 9, 18, 9, wood[6])
    for x in (4, 18):
        out.box(x, 9, x + 1, 10, BRASS[1]); out.dot(x, 9, BRASS[2])
    return finish(out)


def jar(out, x, y, glass, tall=4):
    out.box(x, y - tall + 1, x + 2, y, glass[1]); out.box(x, y - tall + 1, x, y, glass[2]); out.box(x + 2, y - tall + 2, x + 2, y, glass[0])
    out.box(x, y - tall, x + 2, y - tall, rgb("b08c50"))


def shelf(name, filling):
    c, things, out = pieces.use(name), pieces.Cell(high=HIGH), pieces.Cell(high=HIGH)
    y = 20
    if filling == 0:
        for i, (x, wide, tall) in enumerate(((5, 2, 7), (7, 1, 6), (8, 2, 8), (10, 2, 6), (14, 1, 7), (15, 2, 6), (17, 2, 8))):
            tones = BOOKS[(i * 2 + 1) % len(BOOKS)]
            things.box(x, y - tall + 1, x + wide - 1, y, tones[1]); things.box(x, y - tall + 1, x, y, tones[2])
            things.box(x, y - tall + 3, x + wide - 1, y - tall + 3, BRASS[1])
        things.box(12, y - 1, 13, y, CREAM); things.dot(12, y - 2, CREAM); things.dot(12, y - 3, FLAME[2])
    elif filling == 1:
        for x, glass, tall in ((5, BOOKS[1], 5), (10, BOOKS[0], 4), (15, BOOKS[2], 6)):
            jar(things, x, y, glass, tall)
    elif filling == 2:
        for x in (6, 14):
            things.box(x, y - 2, x + 3, y, rgb("a85a38")); things.box(x, y - 2, x + 3, y - 2, rgb("d88858")); things.box(x + 3, y - 1, x + 3, y, rgb("7a3a28"))
            for i, (a, b, t) in enumerate(((0, -3, 2), (1, -3, 1), (2, -3, 2), (3, -3, 1), (-1, -4, 3), (0, -5, 4), (1, -4, 2), (2, -5, 3), (3, -4, 2), (4, -4, 1), (1, -6, 4), (2, -6, 3), (1, -5, 3), (-1, -5, 4), (4, -5, 2))):
                things.dot(x + a, y + b, LEAF[t])
        things.dot(6, y - 6, BOOKS[0][2]); things.dot(16, y - 7, GOLD)
    else:
        things.box(5, y - 3, 8, y, BRASS[1]); things.box(5, y - 3, 8, y - 3, BRASS[2]); things.box(8, y - 2, 8, y, BRASS[0]); things.box(6, y - 1, 7, y, BRASS[0])  # a cup
        for x, h in ((11, 5), (12, 7), (13, 4)):                     # a crystal
            things.box(x, y - h + 1, x, y, BOOKS[1][{11: 2, 12: 1, 13: 0}[x]])
        things.box(16, y - 3, 18, y - 1, CREAM); things.box(16, y - 1, 18, y, rgb("c8b898")); things.dot(16, y - 2, INK); things.dot(18, y - 2, INK)   # a skull
    things.outline()
    out.img.alpha_composite(things.img)
    for x in (6, 16):                                                # brackets
        out.box(x, 23, x + 1, 26, c[3]); out.box(x, 23, x, 26, c[5])
    out.box(4, 21, 19, 22, c[4]); out.box(4, 21, 19, 21, c[7]); out.box(4, 23, 19, 23, c[2])
    return finish(out)


TROPHIES = ["rabbit", "goat", "boar", "wolf", "shark", "great_boar", "slime_king", "kraken",
            "yeti", "dune_worm", "bog_toad", "stone_giant", "tide_crab", "spider_queen"]
FURS = {
    "rabbit": ("3a2620", "5c4034", "80604a", "a48464", "c8aa86", "ecd8b8"),
    "goat": ("4a4450", "857c84", "b0a8a8", "d2ccc4", "ece8dc", "fffdf4"),
    "boar": ("2e1614", "4e2620", "74382a", "985034", "ba7048", "dc9a70"),
    "wolf": ("1e2434", "36405a", "55637e", "7c8ca4", "a8b6c6", "dde6ee"),
    "shark": ("1c3440", "2c5260", "47787f", "72a2a2", "a8c8c0", "e4f0e8"),
    "great_boar": ("1e0e16", "3a1a24", "562a34", "744048", "965c60", "ba8480"),
    "slime_king": ("35164e", "57248a", "7c3cb4", "a45cd2", "c88cec", "ecc4ff"),
    "kraken": ("2a1030", "521e46", "7a2e54", "a24860", "c86c6e", "eca294"),
    "yeti": ("28344c", "46587e", "7a90b4", "a8bcd6", "dde7f2", "ffffff"),
    "dune_worm": ("341418", "6a2c28", "8e4436", "b06844", "d08c58", "fadcae"),
    "bog_toad": ("14221a", "2a4a2a", "40682e", "628a38", "8eac4c", "d6c874"),
    "stone_giant": ("1a1a26", "34384a", "4e5468", "6c7486", "98a2b0", "c8d0d6"),
    "tide_crab": ("10283c", "1a4a68", "2a6e8c", "4496aa", "78bec4", "d4c4a8"),
    "spider_queen": ("120e20", "241c3c", "3c2e58", "58447a", "7c64a0", "a890c8")}
MORE = {"K": rgb("120c14"), "W": rgb("fffdf4"), "I": rgb("d8c8a0"), "O": rgb("ff7040"), "Y": rgb("ffd040"), "P": rgb("e08a80"), "H": rgb("8a6c3c"),
        "J": rgb("c8a868"), "R": rgb("8a2430"), "G": BRASS[1], "g": BRASS[2], "D": rgb("4a1018"), "C": rgb("78e2ff"), "M": rgb("8eb060"), "m": rgb("46703a"), "F": rgb("ec9cc0"), "S": rgb("cc9670"), "s": rgb("8e5a50"), "N": rgb("f8706c")}
# the left half, 7 px, with the middle of the face on the right
HEADS = {
    "rabbit": ("..33...", "..3P3..", "..3P3..", "..3P3..", "..2P3..", "...3343", "..33344", "..3KW44", "..33444", "..23455", "...255P", "....255", ".....WW"),
    "goat": (".HJJ...", "HJ.JJ..", "HJ..JH4", "H..3444", ".3.3444", "3334444", ".PP4444", "..3KY44", "...3444", "...3445", "....455", "....45P", ".....55", ".....33"),
    "boar": (".....11", ".22..11", "23P2.12", "2332222", ".233333", "..33334", "..3KW34", ".W23344", ".WI3445", ".IW2555", "..I25PP", "...255K", "....255"),
    "wolf": (".2.....", ".32....", ".3P2...", ".3PP322", ".333333", "..33343", "..3KY34", ".443344", "4544445", ".555455", "..4555K", "...555K", "....445"),
    "shark": ("....223", "..22333", ".233333", ".2K3333", "2333334", "23WRWRW", "2WRDDDD", "2RDDDDD", "2WDDDDD", "2RDDDDD", "3WRDDDD", ".3WRWRW", "..44444"),
    "great_boar": (".....RR", ".22.RRR", "23P2.RR", "2333223", ".233333", ".233334", "..3KO34", "W.23344", "WI23445", "WI22555", ".WII5PP", "..I255K", "....255"),
    "slime_king": (".g..g..", ".G..G.g", ".GG.GGG", ".GgGGgR", "..GGGGG", "..34555", ".344444", ".34KK44", "3344KW4", "2333444", "23333KK", "2233333", ".222222"),
    "kraken": (".3..233", ".33.344", "..33444", "...3444", "...2344", "...2344", "...2334", "..33333", ".344233", "..KYY33", "..YKY23", "..33334", ".3.3343", "34.343K", "3..3.3H", "33.3..3", ".3.33.."),
    "yeti": ("I......", "II..444", ".II4444", "..44444", ".444445", ".443333", ".431111", "4431CK1", "4431111", "444311W", ".44WRRR", ".444WRR", "..44444", "...4.44"),
    "dune_worm": ("...4444", "..44444", ".444444", ".44IRIR", "44IRRRR", "44RRDDD", "4IRDDDD", "44RDDDD", "4IRDDDD", "34RRDDD", "33IRRRR", ".33IRIR", "..33333", "...2222"),
    "bog_toad": ("....MMF", "..MMMFF", ".MMMMMF", ".444...", "44YY444", "4YKY333", "34YY333", "3333333", "3P33333", "3DDDDDD", "3355555", ".355555", "..35555"),
    "stone_giant": ("..4..MM", ".44.MMM", ".4mMMM4", ".334444", "3344444", "3333333", "33OY333", "33OO333", "3322334", ".3O2223", ".33O222", "..33OOO", "...3333"),
    "tide_crab": ("......S", ".....Ss", "R...SsS", "RR..sSS", ".R.SsSS", "..SSsss", "..SSSSS", ".WKSWKS", "..3..3.", "4433333", "4.43333", "44.4444", "...5555"),
    "spider_queen": ("G..G...", "GG.G..G", ".GGG.GG", ".GGGGGR", "..33344", ".333444", ".3N3344", "33N3N34", "3333NN3", ".333333", "..23333", "...2W22", "....W..", "....W..")}


def trophy(name):
    out, wood = pieces.Cell(high=HIGH), pieces.use("oak")
    for y in range(9, 28):                                           # a board like a shield
        half = 8 if 10 <= y < 21 else 7 if y in (9, 21, 22) else 6 if y < 24 else 5 if y == 24 else 4 if y == 25 else 3 if y == 26 else 1
        for x in range(12 - half, 12 + half):
            edge = x in (12 - half, 11 + half) or y == 9
            out.dot(x, y, wood[6 if edge and x < 12 else 5 if y == 9 else 2 if edge else 3 if (y + x // 5) % 5 else 1])
    head, fur = pieces.Cell(high=HIGH), [rgb(c) for c in FURS[name]]
    lines = HEADS[name]
    y0 = 18 - len(lines) // 2 - (1 if name != "slime_king" else 0)
    for row, line in enumerate(lines):
        for i, mark in enumerate(line):
            if mark == ".":
                continue
            for x, dim in ((5 + i, 0), (18 - i, 1)):                 # the light comes from the left
                head.dot(x, y0 + row, fur[max(0, int(mark) - dim)] if mark.isdigit() else MORE[mark])
    head.outline()
    base = out.outline().img.copy()
    for x in range(1, 24):                                           # it stands out from the board
        for y in range(1, HIGH):
            if base.getpixel((x, y))[3] and head.img.getpixel((x - 1, y - 1))[3]:
                p = base.getpixel((x, y)); base.putpixel((x, y), (p[0] // 2, p[1] // 2, p[2] // 2, 255))
    base.alpha_composite(head.img)
    out.img = base
    return finish(out)


def main():
    rows = [[torch(i) for i in range(4)], [banner(i) for i in range(6)]] + [[shelf(name, i) for i in range(4)] for name in WOODS]
    rows.append([trophy(name) for name in TROPHIES])
    sheet = Image.new("RGBA", (len(TROPHIES) * 24, len(rows) * HIGH))
    for y, row in enumerate(rows):
        for x, cell in enumerate(row):
            sheet.paste(cell, (x * 24, y * HIGH))
    sheet.save(os.path.join(pieces.ART, "hangings.png"))
    save = lambda cell, name: icon(cell).save(os.path.join(pieces.ICONS, name + ".png"))
    save(rows[1][0], "banner")
    for name, row in zip(WOODS, rows[2:]):
        save(row[0], ("" if name == "oak" else name + "_") + "shelf")
    for name, cell in zip(TROPHIES, rows[-1]):
        icon(cell, list(range(9, 23)) + [25, 27]).save(os.path.join(pieces.ICONS, name + "_trophy.png"))
    print("hangings.png", sheet.size)


if __name__ == "__main__":
    main()
