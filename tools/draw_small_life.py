"""Draws the small life of the land and the boat of the fishers (original art).

    python tools/draw_small_life.py

assets/art/small_life.png: cells of 24 px, a row for each kind of data/small_life.json, all facing
right. Birds: standing, pecking, then flying with the wings up, level, down, level. Butterflies:
wings open, half, shut, half. Frogs: sitting, croaking, jumping, landing.
assets/art/fishing_boat.png: two rows of 64 x 32 px, what is behind the fisher and what is in front;
columns: at rest, then three strokes of the oar. The water line is 6 px above the lower edge."""
import math
import os

from PIL import Image

ART = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "art")
CELL = 24

# o outline, b back, d wing dark, w wing, h head, t throat and breast, l belly, k beak, e eye, f feet
BIRD = {
    "stand": ["", "", "......ooo", ".....ohhho", ".....hhhehk", "....obhhttkk", "..oobbbttto", ".owwwwbbttto", "odwdwwwbltlo", "ddddwwblllo", "dd.odoblllo", "o....ooooo", "......f.f", ".....ff.ff"],
    "peck": ["", "", "", "", "...ooo", ".oobbboo", "owwwwbbboo", "dwdwwwbbhho", "dddwwwbthhho", "dd.odbltthehk", "o...ollltttkk", ".....oooooo", "......f.f", ".....ff.ff"],
    "up": ["...ow", "...oww", "...owww", "....owwwo", "....odwwwoooo", ".oo..odwwbhhho", ".oddbbbdbbhhehk", "..odbbbbbbhttkk", "...oollllltto", ".....ooooooo"],
    "level": ["", "", "", ".oowwwo", ".oowwwwwoooo", ".oo.odwwwbhhho", ".oddbbbddbhhehk", "..odbbbbbbhttkk", "...oollllltto", ".....ooooooo"],
    "down": ["", "", "", "", ".........ooo", ".oo..ooobbhhho", ".oddbbbbwbhhehk", "..odbbwwwbhttkk", "...oodwwwltto", "....odwwlooo", "....odwwo", "....oddo", ".....oo"],
}
GULL = {
    "stand": ["", ".......ooo", "......ohhho", "......hhehk", "......ohhhkk", ".....obhhto", "...oobbttto", ".owwwwbbttto", "owwwwwwbtlto", "ddwwwwwbllo", "ddd.oobllo", ".....oooo", "......f.f", ".....ff.ff"],
    "peck": ["", "", "", "", "....oooo", "..oobbbboo", ".owwwwbbbbho", "owwwwwbbbhhho", "ddwwwwbtthhehk", "ddd.ooblltthkk", ".....ooooooo", "......f.f", "......f.f", ".....ff.ff"],
    "up": [".dd", ".owd", "..owwd", "..owwww", "...owwwwo", "....owwwwoooo", ".oo..owwwbhhho", ".ohbbbwwbbhhehk", "..ohbbbbbbhttkk", "...oolllllttoo", ".....oooooo"],
    "level": ["", "", "", "", "dddwwoo", "..owwwwwwoooo", ".oo.owwwwbhhho", ".ohbbbwwbbhhehk", "..ohbbbbbbhttkk", "...oolllllttoo", ".....oooooo"],
    "down": ["", "", "", "", "", "..........ooo", ".oo..ooobbhhho", ".ohbbbbwwbhhehk", "..ohbbwwwbhttkk", "...oowwwwlttoo", "....owwwooo", "...owwwo", "..dwwo", ".ddo"],
}
FLY = ["up", "level", "down", "level"]
BIRDS = {   # name: colours in the order o b d w h t l k e f
    "robin": "3a2622 8a6248 5a3e34 74503e 8a6248 e0783c f2e2cc 6a5a50 1c1418 9a6a50",
    "bluebird": "1e2c48 4a80bc 2c4e84 3a68a4 5a94cc e49a60 f6ecdc 3a3a48 141826 6a6070",
    "sparrow": "3a2c28 a8825c 5c4436 84624a b89070 dcc8a8 f0e6d2 7a6a58 1c1418 a07c60",
    "bunting": "3c4254 b8c0cc 4a5064 8c96a8 f4f6fa f8fafc ffffff c89858 1c1c2a 6a6470",
    "crow": "14131e 34344a 201f2e 2a2a3c 3a3a52 34344a 40405a 4e4e5c c8c8d4 3a3844",
}
GULLS = {"gull": "4c586c b4c2d0 4a5468 9caebf f6f8fa f8fafc ffffff eca83c 1c1c2a e09a4c"}
FLUTTER = {
    "open": [".oo...oo", "owwo.owwo", "owvwowvwo", "owwvkvwwo", ".owwkwwo", "..ovkvo", ".owvkvwo", ".owwowwo", "..oo.oo"],
    "half": ["", "..oo.oo", ".owwowwo", ".owvkvwo", ".owwkwwo", "..ovkvo", "..owowo", "...o.o"],
    "shut": ["", "....oo", "...owwo", "...owvo", "...owvk", "...owwk", "....owk", ".....o"],
}
BUTTERFLIES = {   # o w v k
    "yellow butterfly": "a8701c f8d850 fff2a8 3a2a28", "blue butterfly": "2c4c94 6ca4e8 c0e0fc 28243c",
    "white butterfly": "8c98ac f4f8fc c8d4e4 3a3a48", "orange butterfly": "5c2820 ec8438 fcd890 2c1c20",
}
# o outline, g skin, d dark skin, s spot, l belly, e eye, w eye white, t throat
FROG = {
    "sit": ["", "", "", "......oo", ".....owwo", "...oogweoo", "..osggggggo", ".oggsgggggo", ".ogggglllllo", "oggdogglllo", "ogddoogdolo", ".ooooooooo"],
    "croak": ["", "", "", "......oo", ".....owwo", "...oogweoo", "..osggggggo", ".oggsggggtto", ".oggggltttttt", "oggdoggltttt", "ogddoogdotto", ".ooooooooo"],
    "jump": ["", "", "..........oo", ".........owwo", ".......oogweoo", ".....oogsgggggo", "...oogsggglllo", ".oogggggllloo", "odgoooooolgo", "ddo.....odo", "o", ""],
    "land": ["", "", "", "", "......oo", ".....owwo", "..ooogweooo", ".osgsggggggo", "oggggglllllo", "ogddggglllgdo", ".ooooooooooo"],
}
FROGS = {"green frog": "1e3a22 5e9e3e 3a6c30 8cc454 e4ecb0 1a1a1c f4e47c d8e8a0", "brown frog": "3a2618 96703e 684a2c b89254 ecdcb4 1a1a1c f4d878 e4cc9c"}
ROWS = list(BIRDS) + list(GULLS) + list(BUTTERFLIES) + list(FROGS)


def rgb(text):
    return tuple(int(text[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


def stamp(sheet, rows, colours, letters, column, row, foot=None):
    wide = max(len(r) for r in rows)
    top = CELL - 4 - len(rows) if foot is None else foot - len(rows)
    pens = dict(zip(letters, map(rgb, colours.split())))
    for y, line in enumerate(rows):
        for x, c in enumerate(line):
            if c in pens:
                sheet.putpixel((column * CELL + (CELL - wide) // 2 + x, row * CELL + top + y), pens[c])


def small_life():
    sheet = Image.new("RGBA", (6 * CELL, len(ROWS) * CELL))
    for kinds, shape in ((BIRDS, BIRD), (GULLS, GULL)):
        for name, colours in kinds.items():
            for column, pose in enumerate(["stand", "peck"] + FLY):
                stamp(sheet, shape[pose], colours, "obdwhtlkef", column, ROWS.index(name), 20 if column < 2 else 18)
    for name, colours in BUTTERFLIES.items():
        for column, pose in enumerate(["open", "half", "shut", "half"]):
            stamp(sheet, FLUTTER[pose], colours, "owvk", column, ROWS.index(name), 16)
    for name, colours in FROGS.items():
        for column, pose in enumerate(FROG):
            stamp(sheet, FROG[pose], colours, "ogdslewt", column, ROWS.index(name), 20)
    sheet.save(os.path.join(ART, "small_life.png"))


# --- The boat -------------------------------------------------------------------------------------
WOOD = [rgb(c) for c in "2e1a16 55301f 7a4a2c 9c663a bc864e dcac70 f4d09a".split()]
TRIM = [rgb(c) for c in "1c2c3e 2c5068 3e7488 62a0ac 9cccca".split()]
WET, WET2 = (24, 66, 104, 150), (150, 206, 226, 200)
W, H, LINE = 64, 32, 26


def rim(x):
    """The upper edge of the near and the far side, and how far down the hull goes, at x."""
    u = (x - 31.5) / 27.0
    if abs(u) > 1:
        return None
    rise = 5.0 * abs(u) ** 2.6 + (1.5 * max(0, u) ** 3)
    apart = 5.6 * math.sqrt(max(0.0, 1 - abs(u) ** 2.4))
    return 17.5 - rise + apart * 0.5, 17.5 - rise - apart * 0.5, LINE - 5.0 * abs(u) ** 5


def boat():
    sheet = Image.new("RGBA", (W * 4, H * 2))
    behind, front = Image.new("RGBA", (W, H)), Image.new("RGBA", (W, H))
    for x in range(W):
        edge = rim(x)
        if edge is None:
            continue
        near, far, low = (int(round(v)) for v in edge)
        u = (x - 31.5) / 27.0
        for y in range(far, near + 1):                 # inside: far wall, then the floor in shade
            deep = y - far
            behind.putpixel((x, y), WOOD[2] if deep <= 1 else WOOD[1] if (x + deep) % 9 else WOOD[0])
        for y, c in ((far - 1, WOOD[5]), (far, WOOD[3])):
            behind.putpixel((x, y), c)
        behind.putpixel((x, far - 2), WOOD[0])
        for y in range(near, low + 1):                 # the near side: planks that follow the rim
            k = (y - near) / max(1.0, low - near)
            plank = int(k * 3.2)
            tone = [4, 3, 2, 2][min(plank, 3)] - (1 if u < -0.72 or u > 0.8 else 0)
            seam = plank != int((y + 1 - near) / max(1.0, low - near) * 3.2)
            colour = WOOD[max(0, tone - 1 if seam else tone)]
            if (x * 7 + plank * 13) % 23 == 0:
                colour = WOOD[max(0, tone - 1)]
            if plank == 0 and y - near >= 1:
                colour = TRIM[2] if y - near == 1 else TRIM[1]
            front.putpixel((x, y), colour)
        front.putpixel((x, near - 1), WOOD[6] if x % 11 else WOOD[5])
        front.putpixel((x, near), WOOD[4])
        front.putpixel((x, low), WOOD[0])
        if low >= LINE - 1:
            front.putpixel((x, low + 1), WET)
            if (x // 3) % 3:
                front.putpixel((x, low + 1), WET2)
            front.putpixel((x, low + 2), WET)
    for x in range(W):                                 # stem and stern
        edge = rim(x)
        if edge and (rim(x - 1) is None or rim(x + 1) is None):
            for y in range(int(edge[1]) - 1, int(edge[2]) + 1):
                front.putpixel((x, y), WOOD[6 if y < edge[1] else 3 if y < edge[1] + 5 else 1])
    for bench in (17, 44):
        for x in range(bench, bench + 4):
            near, far, _ = (int(round(v)) for v in rim(x))
            for y in range(far + 1, near):
                behind.putpixel((x, y), WOOD[5 if x == bench else 4 if x < bench + 3 else 1])
    for y in range(9, 18):                             # a basket with the catch, a lantern on a pole
        for x in range(9, 17):
            if y < 12 and (x in (9, 16) or y == 9):
                continue
            behind.putpixel((x, y), (rgb("d8b070") if (x + y) % 2 else rgb("a87c48")) if y > 11 else rgb("8cc4d4") if (x + y) % 3 else rgb("e4f4f4"))
    for y in range(1, 13):
        behind.putpixel((54, y), WOOD[3]); behind.putpixel((55, y), WOOD[1])
    for x, y, c in [(x, y, "f8d070") for x in (57, 58) for y in (4, 5, 6)] + [(x, 3, "2e2a36") for x in (55, 56, 57, 58)] + [(x, 7, "2e2a36") for x in (57, 58)] + [(56, y, "4c4654") for y in (4, 5, 6)] + [(59, y, "4c4654") for y in (4, 5, 6)]:
        behind.putpixel((x, y), rgb(c))
    for column in range(4):
        sheet.paste(behind, (column * W, 0))
        part = front.copy()
        a, b = [((22, 15), (42, 18)), ((30, 13), (18, 27)), ((30, 13), (27, 29)), ((30, 13), (39, 24))][column]
        steps = 40
        for i in range(steps + 1):                     # the oar
            k = i / steps
            x, y = a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k
            blade = k > 0.78
            for j in range(3 if blade else 2):
                px, py = int(round(x)) + (j if blade and column else 0), int(round(y)) + (j if not (blade and column) else 0)
                if 0 <= px < W and 0 <= py < H:
                    c = WOOD[6 if j == 0 else 4] if blade else WOOD[5 if j == 0 else 2]
                    part.putpixel((px, py), c if not (column and py > LINE) else tuple(int(v * 0.6 + w * 0.4) for v, w in zip(c[:3], (60, 130, 170))) + (190,))
        sheet.paste(part, (column * W, H))
    sheet.save(os.path.join(ART, "fishing_boat.png"))


if __name__ == "__main__":
    small_life()
    boat()
