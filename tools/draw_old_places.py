"""Draws what makes old places worth a visit (original art, sculpted with sculpt_big.py):
rune_stones.png (cells of 24 x 36: a row for each land, four runes dark, then the same four awake),
sail.png (cells of 32 x 48: the sail of the raft going down, up and to the right), and the icons of
the sail and of ship fittings. Run build_icons.py and draw_held.py afterwards.

    python tools/draw_old_places.py"""
import math

from PIL import Image

from draw_mine_things import small
from sculpt_big import Sculpture, grain, ramp, spin

CELL_W, CELL_H, FOOT = 24, 36, 31
# in the order of Landmarks.RUIN_COLUMNS: grassland, forest, desert, snow, swamp, mountains
STONES = [
    ramp("22222e 4c4e5c 72758a 989bab bcbfc8 dfe0e2"),
    ramp("261a20 4e3634 74524a 987062 b8907c d6b49c"),
    ramp("3a2620 7a5636 a87c4c cba062 e4c386 f4e0ae"),
    ramp("1e2434 424c62 66738c 8c9ab0 b2bfce d8e2ea"),
    ramp("1e2420 3e4a3a 5e6c50 80906a a4b088 c8d0ac"),
    ramp("221e2a 443e4c 665e6e 888092 aaa4b2 cec8d2"),
]
MOSS = ramp("1a2a1c 2c4c28 427038 5c9446 7eb458 a6d078")
SNOW = ramp("6a7c9c 94a8c4 b8cade d6e4f0 ecf4fa ffffff")
SAND = ramp("5a3c26 94683c c0925a dab47a ecd09c f8e6bc")
RUNES = [
    ("..X..", ".XXX.", "X.X.X", "..X..", "..X..", "..X..", "..X.."),   # arrow
    ("X...X", "X...X", ".X.X.", "..X..", ".X.X.", "X...X", "X...X"),   # hourglass
    ("..X..", ".X.X.", "X...X", "X.X.X", "X...X", ".X.X.", "..X.."),   # eye
    ("X.X.X", "X.X.X", "X.X.X", ".XXX.", "..X..", "..X..", "..X.."),   # trident
]
AWAKE, CORE = (110, 226, 226), (226, 255, 246)


def mixed(a, b, t):
    return tuple(round(x + (y - x) * t) for x, y in zip(a[:3], b[:3])) + (255,)


def carve(img, rune, awake):
    """A rune cut into the front: dark with a lit lower edge, or shining with a soft glow around."""
    cut = {(9 + x, 15 + y) for y, row in enumerate(rune) for x, mark in enumerate(row) if mark == "X"}
    plain = img.copy()
    if awake:
        for y in range(img.height):
            for x in range(img.width):
                old = plain.getpixel((x, y))
                near = min(math.hypot(x - a, y - b) for a, b in cut)
                if old[3] and 0 < near < 3.5:
                    img.putpixel((x, y), mixed(old, AWAKE, 0.55 - near * 0.15))
    else:
        for x, y in cut:
            if (x + 1, y + 1) not in cut and plain.getpixel((x + 1, y + 1))[3]:
                img.putpixel((x + 1, y + 1), mixed(plain.getpixel((x + 1, y + 1)), (255, 250, 236), 0.35))
    for x, y in cut:
        old = plain.getpixel((x, y))
        inside = {(x, y - 1), (x, y + 1)} <= cut
        img.putpixel((x, y), (CORE if inside else AWAKE) + (255,) if awake else mixed(old, (24, 18, 30), 0.68))


def stone(land, form):
    s = Sculpture(CELL_W, CELL_H, (CELL_W / 2, FOOT))
    colours = STONES[land]
    lean = (-3, 2, -2, 3)[form]
    tall = (21, 23, 20, 22)[form]
    s.box((0, 0, tall / 2), (12.5, 6, tall), colours, spin(pitch=lean * 0.6), grain(0.09), soft=2.0)
    s.box(((1, -1, 1.5, -1.5)[form], -0.4, tall - 0.6), (8.5, 5, 4), colours, spin(pitch=lean * 4), grain(0.09), soft=1.6)
    for x, y, r in ((-5.4, 2.0, 2.7), (5.2, 2.4, 2.4), (-1.6, 3.6, 1.9)):
        s.ball((x, y, 0.8), (r, r, r * 0.8), colours, look=grain(0.08))
    top = {3: SNOW, 2: SAND}.get(land, MOSS)
    if land == 3:
        s.ball((0, 0, tall + 1.0), (5.6, 3.6, 1.9), top)
    elif land != 5:
        s.ball((4.2 - form * 0.6, 3.4, 1.6), (3.0, 1.6, 1.5), top, look=grain(0.12))
        if land != 2:
            s.ball((-4.6, 1.6, tall * 0.72), (2.4, 2.2, 2.6), top, look=grain(0.14))
    return s.print()


def stones():
    sheet = Image.new("RGBA", (CELL_W * 8, CELL_H * len(STONES)))
    for land in range(len(STONES)):
        for form in range(4):
            plain = stone(land, form)
            for awake in (0, 1):
                img = plain.copy()
                carve(img, RUNES[form], bool(awake))
                sheet.paste(img, ((form + awake * 4) * CELL_W, land * CELL_H))
    return sheet


CLOTH = ramp("4a3230 a08068 c8ac88 e2cca6 f2e4c6 fffaea")
STRIPE = ramp("3c1c24 7c3034 a84440 c8604e de8264 f0aa86")
WOOD = ramp("24161a 4a2e26 6e4632 926242 b48458 d4ac7c")
ROPE = ramp("3a2a20 6e5434 947446 b4945c d0b47c e8d4a4")
IRON = ramp("1a1a26 343848 4e5466 6e7688 949cac c4ccd4")
BRASS = ramp("2e1c14 6a4420 9a6c2a c4963c e2bc58 f8e08c")


def sail(way):
    """way: 0 seen from its front, 1 from behind (the mast is before it), 2 from the side."""
    s = Sculpture(32, 48, (16, 44))
    s.tube([(0, 0, 0), (0, 0, 42)], 1.4, 1.0, WOOD, grain(0.08))
    if way == 2:
        s.tube([(0.5, 0, 38), (0.5, 0, 39)], 1.6, 1.6, WOOD)
        for i in range(12):                              # a slice of cloth for each step, fullest in the middle
            z = 13 + i * 2.1
            full = 6.0 * math.sin((i + 0.5) / 12 * math.pi)
            for y in range(-3, 4):                       # the stripes run up and down, side by side
                s.box((full + 1.8, y * 2.4, z), (2.6, 2.6, 3.0), STRIPE if y % 2 else CLOTH, spin(pitch=(i - 5.5) * 7), grain(0.04), soft=0.4)
        for z in (12, 38):
            s.tube([(1.6, -8, z), (1.6, 8, z)], 1.1, 1.1, WOOD)
        s.tube([(0, 1, 38), (-11, 2, 1)], 0.45, 0.45, ROPE)
    else:
        near = 2.6 if way == 0 else -2.6
        for x in range(-2, 3):
            deep = near * (1.2 - abs(x) * 0.25)
            for i in range(6):
                s.box((x * 4.4, deep * (0.6 + 0.5 * math.sin((i + 0.5) / 6 * math.pi)), 15 + i * 4), (4.9, 1.6, 4.9),
                      STRIPE if x % 2 else CLOTH, None, grain(0.04), soft=0.5)
        s.tube([(-12, 0, 38), (12, 0, 38)], 1.2, 1.2, WOOD, grain(0.08))
        s.tube([(-11, 0, 12), (11, 0, 12)], 0.9, 0.9, WOOD, grain(0.08))
    s.ball((0, 0, 43), 1.5, BRASS)
    return s.print()


def fittings():
    """A brass ring, a pulley block and nails."""
    s = Sculpture(40, 40, (20, 34))
    s.ring((-6, 0, 22), 7.0, 2.0, BRASS, spin(roll=90))
    s.box((-6, 0, 11.5), (4, 4, 5), BRASS, None, grain(0.05))
    s.box((8, 3, 12), (12, 6, 16), WOOD, spin(pitch=-12), grain(0.08), soft=2.5)
    s.drum((8, 6.6, 12), 3.6, 3.6, 2.2, IRON, turn=spin(roll=90))
    s.ball((8, 8, 12), 1.4, BRASS)
    s.tube([(-12, 8, 1), (3, 9, 4)], 1.1, 1.1, IRON)
    s.ball((3, 9, 4), 2.1, IRON)
    s.tube([(-8, 11, 0), (9, 11, 1)], 1.0, 1.0, IRON)
    s.ball((-8, 11, 0), 2.0, IRON)
    return s.print()


if __name__ == "__main__":
    stones().save("assets/art/rune_stones.png")
    sheet = Image.new("RGBA", (96, 48))
    for way in range(3):
        sheet.paste(sail(way), (way * 32, 0))
    sheet.save("assets/art/sail.png")
    small(sail(0)).save("tools/icons/sail.png")
    small(fittings()).save("tools/icons/ship_fittings.png")
    print("rune stones, sail and fittings")
