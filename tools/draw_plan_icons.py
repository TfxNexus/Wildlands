"""The signs of the building plans on the hammer's bar (2.6): white lines on blue paper, plan_*.png
in tools/icons. All original. Run it before build_icons.py.

Usage (from the project folder):   python tools/draw_plan_icons.py      Requires Pillow."""
import os

from PIL import Image

ICONS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "icons")
TONES = {"X": "ffffff", "o": "9fcaf2", "y": "ffd95c", "b": "5f9ad8"}
PAPER, LIGHT, DARK, INK = "2c5a9c", "5a92d4", "1c3a6c", "14203c"
# 12 x 11 each
SIGNS = {
    "hut": ("............", ".....XX.....", "....XooX....", "...XooooX...", "..XooooooX..", ".XXXXXXXXXX.", "..Xo.yy.oX..", "..Xo.yy.oX..", "..Xo.yy.oX..", "..XXXyyXXX..", "............"),
    "cottage": ("............", "............", "X...........", "X...........", "XooX.....XX.", "XooXXXXXXXXX", "XXXXbbbbbbbX", "XXXXXXXXXXXX", "X..........X", "X..........X", "............"),
    "kitchen": (".....y..y...", "....y..y....", ".....y..y...", "............", "XXXXXXXXXXXX", "..XooooobX..", "X.XooooobX.X", "XXXooooobXXX", "..XooooobX..", "...XXXXXX...", "............"),
    "storehouse": ("............", "..XXXXXXXX..", ".XooooooooX.", "XooooooooooX", "XXXXXyyXXXXX", "XobbXyyXbboX", "XobbbXXbbboX", "XobbbbbbbboX", "XobbbbbbbboX", "XXXXXXXXXXXX", "............"),
    "workshop": ("............", "............", "XXXXXXXXXX..", ".XooooooooXX", "..XXooooXX..", "....XooX....", "....XooX....", "...XooooX...", "..XXXXXXXX..", "..XooooooX..", "..XXXXXXXX.."),
    "library": ("............", ".XXXX..XXXX.", "XooooXXooooX", "XobboXXobboX", "XooooXXooooX", "XobboXXobboX", "XooooXXooooX", "XobboXXobboX", "XooooXXooooX", "XXXXXXXXXXXX", ".....XX....."),
    "longhouse": ("............", "............", "............", "..XXXXXXXX..", ".XooooooooX.", "XXXXXXXXXXXX", "XobXobyybobX", "XoobooyyoooX", "XoobooyyoooX", "XXXXXXyyXXXX", "............"),
    "inn": ("............", "..X.XX.X....", ".XXXXXXXX...", ".XyyyyyyXXX.", ".XyyyyyyX..X", ".XooXooXX..X", ".XooXooXX..X", ".XooXooXXXX.", ".XooXooXX...", ".XXXXXXXX...", "............"),
    "hall": ("............", ".....XX.....", "X....XX....X", "XX..XooX..XX", "XoX.XooX.XoX", "XooXooooXooX", "XooooooooooX", "XyooyooyooyX", "XXXXXXXXXXXX", "XXXXXXXXXXXX", "............"),
    "stall": ("............", ".XXXXXXXXXX.", ".XoXXooXXoX.", "XooXXooXXooX", "XooXXooXXooX", ".XX.XX.XX.X.", ".X........X.", ".XyyyyyyyyX.", ".XXXXXXXXXX.", ".XobobobobX.", ".XXXXXXXXXX."),
    "pen": ("............", ".X...XX...X.", "XoX.XooX.XoX", "XoX.XooX.XoX", "XXXXXXXXXXXX", "XoX.XooX.XoX", "XoX.XooX.XoX", "XXXXXXXXXXXX", "XoX.XooX.XoX", "XXX.XXXX.XXX", "............"),
    "garden": ("....XXXX....", "..XXooooXX..", ".XooyoooooX.", "XooooooyoooX", "XoyooooooooX", ".XoooyoooyX.", "..XXXooXXX..", "....XooX....", ".....XX.....", "...XXXXXX...", "............"),
    # the old ones, found in ruins
    "temple": ("............", ".....XX.....", "...XXooXX...", ".XXooooooXX.", "XXXXXXXXXXXX", ".oX.oX.oX.X.", ".oX.oX.oX.X.", ".oX.oX.oX.X.", ".oX.oX.oX.X.", "XXXXXXXXXXXX", "XXXXXXXXXXXX"),
    "tower": (".....XX.....", "....XooX....", "...XooooX...", "..XXXXXXXX..", "...XoyyoX...", "...XoyyoX...", "...XooooX...", "...XobboX...", "...XooooX...", "..XooyyooX..", "..XXXyyXXX.."),
    "courtyard": ("............", "XXXXXXXXXXXX", "XoooXooXoooX", "XoooXooXoooX", "XXXXXyyXXXXX", "X..........X", "X..b....b..X", "X....bb....X", "X..........X", "XXXXXyyXXXXX", "............"),
    "lodge": (".....XX.....", "....XooX.y..", "...XooooX.y.", "..XooooooXX.", ".XooooooooX.", "XXXXXXXXXXXX", ".XyyoooooyX.", ".XyyoXXooyX.", ".XoooXXoooX.", ".XXXXXXXXXX.", "............"),
    "herb_house": ("......X.....", "...XX.X.XX..", "..XooXXooX..", "..XoooXooX..", "...XXoXXX...", ".....XX.....", "..XXXXXXXX..", "..XbbbbbbX..", "...XooooX...", "...XooooX...", "...XXXXXX..."),
    "keep": ("X.X......X.X", "XXX......XXX", "XoXX.XX.XXoX", "XoXXXXXXXXoX", "XoXooooooXoX", "XoXoyooyoXoX", "XoXooooooXoX", "XoXooyyooXoX", "XoXooyyooXoX", "XXXXXyyXXXXX", "............"),
}
COPY = ("X.X.X.X.....", "............", "X.XXXX.X....", "..XooX......", "X.XXXXXXXXXX", "..XXX......X", "X.X.X..XX..X", "....X.XooX.X", "....X.XyoX.X", "....X......X", "....XXXXXXXX")


def rgb(text):
    return tuple(int(text[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


def main():
    for name, sign in {**SIGNS, "copy": COPY}.items():
        assert len(sign) == 11 and all(len(row) == 12 for row in sign), name
        img = Image.new("RGBA", (16, 16), rgb(PAPER))
        for i in range(16):
            for spot in ((i, 0), (0, i)):
                img.putpixel(spot, rgb(LIGHT))
        for i in range(16):
            for spot in ((i, 15), (15, i)):
                img.putpixel(spot, rgb(DARK))
        for x, y in ((0, 0), (15, 0), (0, 15), (15, 15)):
            img.putpixel((x, y), (0, 0, 0, 0))
        for y, row in enumerate(sign):
            for x, mark in enumerate(row):
                if mark != ".":
                    img.putpixel((x + 2, y + 3 - (name in ("garden", "stall", "workshop", "copy"))), rgb(TONES[mark]))
        img.save(os.path.join(ICONS, "plan_%s.png" % name))
    print(len(SIGNS) + 1, "plan signs")


if __name__ == "__main__":
    main()
