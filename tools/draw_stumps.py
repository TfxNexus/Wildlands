"""Makes assets/art/stumps.png: what is left of a felled tree, 32x32 each.
Rows: forest, snow, palm, swamp, cactus. Columns: the same four variants as the tree sheets,
so a stump stands exactly where its tree stood. Colours follow assets/art/pack/trees.png.
Run from the project folder: python3 tools/draw_stumps.py"""
import json
import random

from PIL import Image, ImageDraw

CELL = 32
BARK = {"line": (58, 24, 26), "dark": (92, 44, 42), "mid": (124, 62, 48), "light": (164, 94, 58)}
MUD_BARK = {"line": (34, 20, 24), "dark": (62, 36, 36), "mid": (92, 52, 44), "light": (150, 84, 54)}
SKIN = {"line": (24, 62, 56), "dark": (34, 94, 72), "mid": (52, 126, 68), "light": (90, 154, 60)}
WOOD = {"face": (214, 164, 100), "ring": (178, 122, 70)}
FLESH = {"face": (190, 214, 128), "ring": (146, 184, 92)}
with open("data/materials.json", encoding="utf-8") as f:
    WOODS = json.load(f)["families"][0]["materials"]
KINDS = [["oak", "birch", "oak", "oak"], ["pine"] * 4, ["palm"] * 4, ["mangrove", "charred"] * 2, None]  # as in tiles.json
ROWS = [  # bark, cut face, patch of ground under it (None: only a shadow), how far the roots spread
    (BARK, WOOD, None, 4), (BARK, WOOD, [(166, 180, 188), (206, 222, 226)], 4),
    (BARK, WOOD, [(172, 134, 90), (196, 160, 106)], 2), (MUD_BARK, WOOD, [(86, 66, 66), (102, 82, 80)], 5),
    (SKIN, FLESH, [(172, 134, 90), (196, 160, 106)], 0)]
HALF = [5, 7, 6, 6]  # half the width of the trunk, per variant


def shades(name):
    return [tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) for c in WOODS[name]]


def stump(row, variant):
    bark, wood, patch, spread = ROWS[row]
    if KINDS[row]:  # the cut shows the wood; only a birch has other bark
        kind = shades(KINDS[row][variant])
        wood = {"face": kind[3], "ring": kind[2]}
        if KINDS[row][variant] == "birch":
            bark = {"line": kind[0], "dark": kind[1], "mid": kind[3], "light": kind[4]}
    rng = random.Random(row * 10 + variant)
    img = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    half = HALF[variant]
    wide = half + spread
    if patch:
        d.ellipse((16 - wide - 4, 19, 15 + wide + 4, 31), fill=patch[0])
        for _ in range(7):
            d.point((rng.randint(17 - wide, 14 + wide), rng.choice([20, 29, 30])), fill=patch[1])
    d.ellipse((16 - wide - 1, 23, 15 + wide + 1, 30), fill=(30, 20, 34, 70) if not patch else tuple(int(c * 0.78) for c in patch[0]))
    top, base = 21, 27
    toes = [rng.choice([0, 0, 1, -1]) for _ in range(CELL)]  # root tips end unevenly
    body = set()
    for x in range(16 - wide, 16 + wide):
        for y in range(top, base + 2):
            reach = half + spread * ((y - top) / (base - top)) ** 2.5
            if abs(x + 0.5 - 16) <= reach and y <= base + toes[x // 2] - (abs(x + 0.5 - 16) > half) :
                body.add((x, y))
    for x, y in body:
        edge = any(n not in body for n in ((x - 1, y), (x + 1, y), (x, y + 1)))
        grain = (x * 7 + variant * 3) % 5
        tone = "line" if edge else "dark" if grain in (0, 3) or x > 16 + half * 0.6 else "light" if grain == 1 else "mid"
        if row == 2 and not edge:  # palm bark is scaly
            tone = "light" if (x + 2 * (y // 2)) % 4 == 0 else "dark" if y % 2 else "mid"
        d.point((x, y), fill=bark[tone])
    d.ellipse((16 - half, top - 3, 15 + half, top + 3), fill=wood["face"], outline=bark["line"])
    d.ellipse((16 - half + 3, top - 1, 15 + half - 3, top + 1), fill=wood["face"], outline=wood["ring"])
    return img


sheet = Image.new("RGBA", (CELL * 4, CELL * 5), (0, 0, 0, 0))
for r in range(5):
    for v in range(4):
        sheet.paste(stump(r, v), (v * CELL, r * CELL))
sheet.save("assets/art/stumps.png")
