"""Makes assets/art/digging.png: three dig stages and the hole with its ladder, 16x16 each.
Run from the project folder: python3 tools/draw_dig.py"""
import random

from PIL import Image, ImageDraw

RIM, SOIL, DARK, DARKER = (150, 106, 62), (116, 78, 46), (84, 54, 34), (54, 34, 24)
BLACK, WOOD, WOOD_LIGHT = (18, 12, 16), (138, 90, 44), (196, 140, 72)


def stage(inner, size):
    """A patch of turned earth with a pit that gets wider and darker."""
    rng = random.Random(size)
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse((1, 2, 14, 13), fill=SOIL)
    for _ in range(14):  # clods
        d.point((rng.randint(2, 13), rng.randint(3, 12)), fill=rng.choice([RIM, DARK]))
    half = size // 2
    d.ellipse((8 - half - 1, 8 - half, 7 + half + 1, 7 + half), fill=RIM)
    d.ellipse((8 - half, 8 - half + 1, 7 + half, 7 + half), fill=inner)
    return img


def hole():
    img = stage(BLACK, 12)
    d = ImageDraw.Draw(img)
    for x in (5, 10):  # ladder rails
        d.line((x, 1, x, 11), fill=WOOD_LIGHT if x == 5 else WOOD)
    for y in (3, 6, 9):
        d.line((6, y, 9, y), fill=WOOD)
    return img


sheet = Image.new("RGBA", (64, 16), (0, 0, 0, 0))
for i, img in enumerate([stage(SOIL, 6), stage(DARK, 8), stage(DARKER, 10), hole()]):
    sheet.paste(img, (i * 16, 0))
sheet.save("assets/art/digging.png")
