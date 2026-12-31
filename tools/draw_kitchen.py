"""Draws the kitchen (2.9): cooking pot, oven and drying rack. All original.

Usage (from the project folder):   python tools/draw_kitchen.py      Requires Pillow and numpy.
Run it after draw_keeping.py, before build_icons.py. It writes:
  assets/art/kitchen.png   32 px cells, the tile at the bottom in the middle. Rows:
                           pot over a fire (4 pictures), oven (4 pictures), drying rack: empty, then
                           meat, fish and fruit, each 1 to 4 pieces fresh and 1 to 4 pieces dry
  tools/icons/             these three (draw_meals.py draws the food)
"""
import math
import os

from PIL import Image

from draw_cave_plants import CREAM, ball, layer, leaf
from draw_crops import GREEN, SHADOW, STRAW, WOOD
from draw_deep_things import put
from draw_deeps import ICONS
from draw_holes import hexed, pick, rnd
from draw_keeping import DARK, HONEY, MILK, STONE, YOLK, ground, smaller
from generate_art import OUT

C, T = 32, 16
CLAY = hexed("3e1a16", "6e3426", "a05038", "c4704e", "e0966e", "f6c49c")
IRON = hexed("16161e", "2a2c38", "424654", "626878", "8c94a2", "c0c8d0")
BROWN = hexed("28100c", "4c2214", "74381e", "985430", "ba7848", "dca878")
MEAT = hexed("4a1018", "842630", "b4403c", "d8685c", "f0a08c", "fcd0bc")
FISH = hexed("20344c", "40607c", "6c90a8", "9cbccc", "ccdfe6", "f4fafa")
RED = hexed("4e0c10", "8c1c1a", "c4341e", "e85c34", "f89468", "fecca8")
ORANGE = hexed("5c2408", "a44c10", "dc7a1c", "f8a43c", "fcca74", "fff0c0")
PURPLE = hexed("1e1038", "3c2468", "5e3c96", "8460be", "b090dc", "dcc8f4")


# --- What you cook on ---------------------------------------------------------------------------

def fire(img, cx, foot, step, wide=3.4, tall=7):
    """Tongues of flame that lick up, from red outside to pale inside."""
    tones = hexed("8a1c14", "d8401c", "f47c20", "fcb834", "fee878")
    for x in range(math.floor(cx - wide), math.ceil(cx + wide) + 1):
        for y in range(foot - tall - 1, foot + 1):
            u = (x + 0.5 - cx) / wide
            high = tall * (1 - abs(u) ** 1.6) * (0.72 + 0.28 * math.sin(x * 1.9 + step * math.pi / 2))
            up = foot - y
            if abs(u) < 1 and up < high:
                heat = (1 - up / max(1, high)) * 3.2 + (1 - abs(u)) * 1.6
                put(img, x, y, tones[max(0, min(4, int(heat)))])


def pot(step):
    img = Image.new("RGBA", (C, C))
    ground(img, 17, 29.4, 9.4, 2.4)
    for x, y in ((9, 28), (12, 29), (16, 30), (20, 29), (22, 28)):
        layer(img, lambda one: ball(one, x + 0.5, y, 2.0, 1.6, STONE), STONE[0])
    fire(img, 16, 28, step, 4.6, 6)

    def legs(one):
        for t in range(24):
            for x0, x1 in ((15.5, 7.5), (16.5, 24.5)):
                x = x0 + (x1 - x0) * t / 23
                put(one, int(x), 6 + t, WOOD[4 if x1 < 16 else 3]); put(one, int(x) + 1, 6 + t, WOOD[2])
        for x in (14, 15, 16, 17):
            put(one, x, 7, STRAW[3 if x < 16 else 2]); put(one, x, 8, STRAW[2])
        put(one, 14, 5, WOOD[4]); put(one, 17, 5, WOOD[3]); put(one, 13, 4, WOOD[4]); put(one, 18, 4, WOOD[3])
    layer(img, legs, WOOD[0])
    for y in range(9, 14):
        put(img, 16, y, IRON[4 if y % 2 else 1])
    for i in range(13):                                             # the handle
        a = math.pi * i / 12
        put(img, round(15.5 - math.cos(a) * 5), round(17 - math.sin(a) * 3.6), IRON[3])

    def kettle(one):
        for y in range(16, 26):
            t = (y - 16) / 9
            wide = 5.4 + 1.3 * math.sin(min(1, t * 1.25) * math.pi) - (2.4 * max(0, t - 0.7) / 0.3)
            for x in range(8, 24):
                u = (x + 0.5 - 16) / wide
                if abs(u) <= 1:
                    tone = 3.2 - 1.5 * u - 1.0 * t + (1.2 if -0.62 < u < -0.38 and 0.15 < t < 0.7 else 0)
                    put(one, x, y, pick(IRON, max(1, min(5, tone))))
        for x in range(10, 22):
            for y in (15, 16):
                put(one, x, y, IRON[4 if y == 15 and x < 18 else 3])
    layer(img, kettle, IRON[0])
    for x in range(11, 21):                                         # soup, bubbling
        put(img, x, 15, ORANGE[2 if (x + step) % 4 else 4]); put(img, x, 16, ORANGE[3 if (x * 3 + step) % 5 else 5])
    for i, (x, y) in enumerate(((13, 11), (18, 9), (15, 6))):       # steam
        img.putpixel((x + (step + i) % 2, y - step % 3), (255, 255, 255, 120))
        img.putpixel((x + (step + i + 1) % 2, y - 1 - step % 3), (255, 255, 255, 70))
    return img


def oven(step):
    img = Image.new("RGBA", (C, C))
    ground(img, 17.5, 29.4, 10.6, 2.4)

    def base(one):
        for x in range(7, 25):
            for y in range(24, 31):
                row, part = divmod(y - 24, 3)
                seam = part == 2 or (x + row * 3) % 6 == 0
                put(one, x, y, STONE[1] if seam else STONE[max(1, min(5, round(4.2 - (x - 7) / 9 - part * 0.6 + (rnd(x // 6, row, 3) - 0.5))))])
    layer(img, base, STONE[0])

    def dome(one):
        for y in range(9, 25):
            wide = 9.2 * math.sqrt(max(0.05, 1 - ((24 - y) / 15.6) ** 2.2))
            for x in range(6, 26):
                u = (x + 0.5 - 16) / wide
                if abs(u) > 1:
                    continue
                v = (24 - y) / 15
                tone = 2.6 - 1.4 * u + 1.2 * v + (rnd(x // 2, y // 2, 9) - 0.5) * 0.7
                a = math.atan2(24 - y, x + 0.5 - 16)                # bricks around the mouth
                r = math.hypot(x + 0.5 - 16, (24 - y) * 0.95)
                if 5.4 <= r < 7.6:
                    tone += -1.6 if int(a * 3.6) % 2 and abs(a * 3.6 - round(a * 3.6)) < 0.12 else 0.9 if r > 6.6 else 0.3
                put(one, x, y, pick(CLAY, max(1, min(5, tone))))
        for y in range(4, 11):                                      # chimney
            for x in range(18, 22):
                put(one, x, y, CLAY[max(1, (5 if y == 4 else 4) - (x - 18) // 1)])
    layer(img, dome, CLAY[0])
    put(img, 19, 5, DARK[0]); put(img, 20, 5, DARK[0])
    for x in range(10, 22):
        for y in range(18, 25):
            if math.hypot(x + 0.5 - 16, (24 - y) * 0.95) < 5.4:
                put(img, x, y, DARK[0 if y < 21 else 1])
    fire(img, 16, 24, step, 3.6, 4)
    for x in range(9, 23):                                          # a shelf before the mouth, with a loaf on it
        put(img, x, 25, STONE[5 if x < 17 else 4])
    for i in range(3):
        k = (step + i * 2) % 6
        img.putpixel((19 + (k // 2) % 2, max(0, 3 - k // 2)), (210, 210, 220, 110 - k * 12))
    return img


def rack(kind, many, dry):
    img = Image.new("RGBA", (C, C))
    ground(img, 17, 29.6, 10, 2)

    def frame(one):
        for x0 in (6, 24):
            for t in range(24):
                put(one, x0, 7 + t, WOOD[4 if x0 < 9 else 3]); put(one, x0 + 1, 7 + t, WOOD[2])
        for x in range(5, 27):
            put(one, x, 9, WOOD[5 if x < 20 else 4]); put(one, x, 10, WOOD[2])
            if 8 <= x < 24:
                put(one, x, 26, WOOD[3]); put(one, x, 27, WOOD[1])
        for x0 in (6, 24):                                          # lashed with rope
            for y in (8, 9, 10, 11):
                put(one, x0, y, STRAW[4 if y % 2 else 2]); put(one, x0 + 1, y, STRAW[3 if y % 2 else 1])
    layer(img, frame, WOOD[0])
    for i in range(many):
        x = 9 + i * 4
        put(img, x + 1, 11, STRAW[3]); put(img, x + 1, 12, STRAW[2])

        def piece(one):
            if kind == 0:                                           # strips of meat
                tones = BROWN if dry else MEAT
                for y in range(13, 24 - i % 2 * 2):
                    for dx in range(3):
                        bend = 1 if dry and (y // 3 + i) % 2 else 0
                        if dry and dx == 2 and y % 4 == 0:
                            continue
                        put(one, x + dx + bend * (dx < 2), y, tones[(4, 3, 2)[dx] + (0 if (y + i) % 4 else -1)])
            elif kind == 1:                                         # split fish, tail up
                tones = hexed("3a2410", "6c4a22", "9c7438", "c4a05c", "e2c88c", "f8ecc8") if dry else FISH
                for y in range(13, 24):
                    half = (1.4 if y == 13 else 0.5 if y == 14 else 1.6 * math.sin((y - 13.5) / 10.5 * math.pi) + 0.4)
                    for dx in range(-1, 4):
                        u = (dx + 0.5 - 1.5) / max(0.6, half)
                        if abs(u) <= 1:
                            put(one, x + dx, y, tones[max(1, min(5, round(3.6 - 1.3 * u - (y % 3 == 0) * 0.8)))])
                put(one, x + 1, 22, tones[0])
            elif kind == 3:                                         # long blades of seaweed
                tones = hexed("12302c", "1f5038", "347440", "58984a", "8cbc58", "c4dc80") if dry else hexed("103430", "1c5c48", "2c8458", "50a868", "88cc80", "c4eca4")
                for blade in range(2):
                    for y in range(13, 24 - (i + blade) % 2 * 2):
                        wave = round(math.sin(y * (1.1 if dry else 0.7) + i + blade * 2) * 0.7)
                        put(one, x + blade * 2 + wave, y, tones[4 if blade == 0 else 3]); put(one, x + blade * 2 + wave + 1, y, tones[2 if y % 3 else 1])
            else:                                                   # rings and halves on a string
                for k in range(3 - i % 2):
                    tones = ((RED, ORANGE, PURPLE, HONEY)[(i + k) % 4])
                    r = 1.35 if dry else 1.9
                    ball(one, x + 1.5, 15 + k * 3.6, r, r, tones, -0.7 if dry else 0.4)
        layer(img, piece, (0x1d, 0x16, 0x26))
    return img


if __name__ == "__main__":
    sheet = Image.new("RGBA", (C * 33, C * 3))
    for step in range(4):
        sheet.paste(pot(step), (step * C, 0))
        sheet.paste(oven(step), (step * C, C))
    sheet.paste(rack(0, 0, False), (0, C * 2))
    for kind in range(4):
        for dry in range(2):
            for many in range(1, 5):
                sheet.paste(rack(kind, many, bool(dry)), ((kind * 8 + dry * 4 + many) * C, C * 2))
    sheet.save(os.path.join(OUT, "kitchen.png"))
    made = {"cooking_pot": smaller(pot(1)), "oven": smaller(oven(1)), "drying_rack": smaller(rack(0, 3, True))}
    for name, icon in made.items():
        icon.save(os.path.join(ICONS, name + ".png"))
    print("kitchen: %d icons" % len(made))
