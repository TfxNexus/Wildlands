"""Makes assets/art/digging.png: three dig stages and the hole with its ladder, 16x16 each,
one row per kind of ground (the "terrain" in data/tiles.json, 1 to 9), so the soil fits where you dig.
Run from the project folder: python tools/draw_dig.py"""
import math
import random

from PIL import Image

# per ground: loose earth in the light, loose earth, its shadow, wall of the pit, deep soil
SOIL = [("dcc282", "c4a666", "9c7f4a", "7f6238", "513c26"),   # sand
        ("8d91a2", "747889", "565a6b", "464958", "2b2c38"),   # stone
        ("cf9850", "b57d3c", "8c5c2c", "704722", "452b1a"),   # desert
        ("7d5a38", "65462c", "493220", "3c281c", "241814"),   # forest
        ("a07446", "835a35", "614026", "4d321f", "2e1e17"),   # grass
        ("b9b4b4", "8d7f78", "66584f", "4f423c", "2f2725"),   # snow
        ("6c6440", "554d32", "3d3825", "312c1e", "1c1a14"),   # swamp
        ("9c9080", "7d7264", "5b5248", "49413a", "2b2624"),   # mountain
        ("8f6f60", "765a4d", "553e37", "44312d", "281c1e")]   # cave
LADDER, LADDER_LIGHT, LADDER_DARK, BLACK = "94614a", "c8966c", "744836", "120d14"


def rgb(text):
    return tuple(int(text[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


def picture(terrain, stage):
    """Stage 0 is broken ground, 1 a shallow pit, 2 a deep one, 3 the hole."""
    rng = random.Random(terrain * 7 + stage)
    light, soil, shade, wall, deep = (rgb(c) for c in SOIL[terrain])
    bumps = [rng.uniform(-0.09, 0.09) for _ in range(10)]
    img = Image.new("RGBA", (16, 16))

    def far(x, y):  # 1.0 is the edge of the loose earth, uneven all round
        dx, dy = (x - 7.5) / 7.9, (y - 8.0) / 7.3
        turn = (math.atan2(dy, dx) / math.tau % 1.0) * 10
        i = int(turn)
        return math.hypot(dx, dy) + bumps[i % 10] * (1 - turn + i) + bumps[(i + 1) % 10] * (turn - i)

    inside = (0.0, 0.62, 0.74, 0.8)[stage]
    height = (0, 2, 4, 4)[stage]  # how much of the far wall you see
    pit = {(x, y) for x in range(16) for y in range(16) if far(x, y) < inside}
    for x in range(16):
        for y in range(16):
            if far(x, y) >= 0.97 or (far(x, y) > 0.86 and rng.random() < 0.25):
                continue
            if (x, y) not in pit:
                lump = rng.random()
                colour = light if lump < 0.2 else shade if lump > 0.88 or (far(x, y + 1) >= 0.97) else soil
                if (x, y - 1) in pit:
                    colour = light  # the near lip catches the light
                elif (x, y + 1) in pit:
                    colour = shade
                img.putpixel((x, y), colour)
                continue
            down = next(n for n in range(17) if (x, y - n - 1) not in pit)  # rows below the far edge
            if down < height:
                colour = wall if down < height - 1 else deep
                if down == 1 and rng.random() < 0.25:
                    colour = shade  # a stone in the wall
            elif stage == 3:
                colour = rgb(BLACK)
            else:
                colour = (wall if stage == 1 else deep) if rng.random() > 0.18 else (shade if stage == 1 else wall)
            img.putpixel((x, y), colour)
    if stage == 0:  # spade cuts and clods
        for x, y, long in ((4, 5, 4), (8, 8, 4), (4, 11, 5)):
            for i in range(long):
                img.putpixel((x + i, y), wall)
                img.putpixel((x + i, y + 1), light)
    if stage == 3:  # the ladder leans on the far wall and goes down into the dark
        for y in range(0, 12):
            fade = LADDER_LIGHT if y < 4 else LADDER if y < 8 else LADDER_DARK
            img.putpixel((5, y), rgb(fade))
            img.putpixel((10, y), rgb(LADDER if y < 5 else LADDER_DARK))
        for y in (2, 5, 8, 11):
            for x in range(6, 10):
                img.putpixel((x, y), rgb(LADDER if y < 6 else LADDER_DARK if y < 10 else "3a2424"))
    return img


sheet = Image.new("RGBA", (64, 16 * len(SOIL)))
for row in range(len(SOIL)):
    for column in range(4):
        sheet.paste(picture(row, column), (column * 16, row * 16))
sheet.save("assets/art/digging.png")
