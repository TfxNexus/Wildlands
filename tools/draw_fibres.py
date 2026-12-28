"""Draws the cotton plant (assets/art/pack/plants.png, row 2, columns 2 and 3) and the icons of
raw cotton, wool and silk in tools/icons/ (original art).
Run it after import_assets.py and before build_icons.py:   python tools/draw_fibres.py"""
import os

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
SHEET = os.path.join(HERE, "..", "assets", "art", "pack", "plants.png")
CELL = 48
C = {"#": "1d1626", "o": "193926", "g": "2d603d", "G": "4d843b", "l": "87ab3e", "L": "b4cc58", "s": "4a3420", "S": "7a5a34",
     "1": "8c8478", "2": "b8b0a6", "3": "dcd8d0", "4": "f2f0ea", "5": "ffffff",      # cotton
     "a": "6c5a44", "b": "94806a", "c": "baa68c", "d": "d8c8b0", "e": "f0e6d4",      # wool
     "v": "7c4870", "w": "a86c98", "x": "d098bc", "y": "ecc0d8", "z": "fce8f2"}      # silk

BOLL = [".ooo...", "o554oo.", "o5544o.", "o45443o", ".o3443o", "..o332o", "...ooo."]
LEAF = [".ooooo..", "oLlllGo.", "olLllGGo", ".oGGGgo.", "..oooo.."]
PLANTS = [   # leaves from back to front (left, top, turned), then bolls: where each has its top left corner
    ([(17, 21, 0), (24, 22, 1), (13, 25, 0), (27, 26, 1), (20, 25, 0), (11, 30, 0), (29, 31, 1), (17, 30, 0), (24, 30, 1), (13, 35, 0), (27, 36, 1),
      (20, 34, 0), (16, 39, 0), (23, 39, 1)], [(20, 16), (11, 21), (28, 20), (16, 27), (25, 28), (9, 31), (31, 32), (20, 35)]),
    ([(19, 26, 0), (24, 28, 1), (14, 30, 0), (27, 32, 1), (20, 31, 0), (13, 35, 0), (28, 37, 1), (21, 36, 1), (16, 39, 0), (23, 40, 1)],
     [(21, 21), (13, 26), (28, 28), (19, 31), (12, 35), (26, 36)]),
]
ICONS = {
    "cotton": ["", "......###", "....##554#", "...#5554443##", "...#55444#554#", "..#4544#55544#", ".#55543#54443#", "#55544443#432S#", "#554443554#3sS#", "#44443#5544#sS#",
               ".#s33#s44433#S#", ".#Ss##Ss33#sS#", "..#SSSsSSsSS#", "...##sSSSs##", ".....#####"],
    "wool": ["", "", "....###.###", "..##dee#eed##", ".#deedcdeedcd#", ".#eecdeedcdee#", "#deddeecbdedcd#", "#edcdedcdeedcb#", "#dcdeecdeedcbb#", "#cdeedcdedcdcb#",
             "#bcddcdeddcbca#", ".#bcbcddcbcba#", ".#abbabbabbaa#", "..##aa#aa#aa#", "....##.##.##"],
    "silk": ["", "......####", "....##zyyx##", "...#zxzyyxxw#", "..#yzyzxyywxw#", "..#zyxzyzxwxw#", "..#yzyyxzywwv#", "...#xyzyyxwv#", ".##.##xxwwv##", "#zy##.#####xx##",
             "#yzyx###zyyxwxw#", "#zyxyw#yzyxywwv#", "#xyxwv#zxyyxwxv#", ".#wwv#.#xyxwwv#", "..###...######"],
}


def rgb(text):
    return tuple(int(text[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


def stamp(img, rows, left, top, flip=False):
    for y, row in enumerate(rows):
        for x, key in enumerate(row[::-1] if flip else row):
            if key != ".":
                img.putpixel((left + x, top + y), rgb(C[key]))


def plant(leaves, bolls):
    img = Image.new("RGBA", (CELL, CELL))
    for y in range(38, 48):                      # its shadow
        for x in range(CELL):
            if ((x - 25) / 14) ** 2 + ((y - 43) / 4.2) ** 2 < 1:
                img.putpixel((x, y), (20, 40, 20, 60))
    for x, y, flip in leaves:
        stamp(img, LEAF, x, y, flip)
    for x, y in bolls:
        stamp(img, BOLL, x, y)
    return img


if __name__ == "__main__":
    sheet = Image.open(SHEET).convert("RGBA")
    for col, parts in enumerate(PLANTS):
        sheet.paste(plant(*parts), ((2 + col) * CELL, 2 * CELL))
    sheet.save(SHEET)
    for name, rows in ICONS.items():
        icon = Image.new("RGBA", (16, 16))
        stamp(icon, rows, 0, 0)
        icon.save(os.path.join(HERE, "icons", name + ".png"))
