"""Draws the anvil (icon and placed piece) and the gold armour icons.
Run after draw_gear.py, from the project folder: python3 tools/draw_forge.py"""
from PIL import Image

ICONS, CAVE = "assets/art/pack/icons.png", "assets/art/pack/cave.png"
COLOURS = {"k": (29, 22, 38, 255), "d": (62, 62, 82, 255), "m": (108, 110, 134, 255),
           "l": (170, 176, 200, 255), "w": (232, 236, 248, 255)}
ANVIL = [
    "................",
    "................",
    "................",
    "..kkkkkkkkkkkk..",
    ".kwwwwwwwwwwwlk.",
    "kllmmmmmmmmmmmk.",
    ".kkkmmmmmmmmkk..",
    "....kddmmmdk....",
    ".....kdmmdk.....",
    ".....kdmmdk.....",
    "....kddmmddk....",
    "..kklllllllmkk..",
    "..kmmmmmmmmmdk..",
    "..kddddddddddk..",
    "..kkkkkkkkkkkk..",
    "................",
]
# iron colours -> gold, so the gold set matches the iron set's shapes
GOLD = {(31, 50, 68): (86, 52, 16), (74, 118, 140): (184, 118, 28), (115, 168, 188): (228, 164, 40),
        (150, 208, 220): (255, 208, 72), (236, 255, 255): (255, 246, 196), (242, 194, 58): (196, 80, 60)}


def anvil():
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    for y, row in enumerate(ANVIL):
        for x, key in enumerate(row):
            if key in COLOURS:
                img.putpixel((x, y), COLOURS[key])
    return img


def widened(path, width):
    sheet = Image.open(path).convert("RGBA")
    if sheet.width >= width:
        return sheet
    grown = Image.new("RGBA", (width, sheet.height), (0, 0, 0, 0))
    grown.paste(sheet, (0, 0))
    return grown


icons = widened(ICONS, 83 * 16)
icons.paste(anvil(), (79 * 16, 0))
for new, iron in ((80, 53), (81, 54), (82, 55)):
    piece = icons.crop((iron * 16, 0, iron * 16 + 16, 16))
    piece.putdata([GOLD.get(p[:3], p[:3]) + (p[3],) for p in piece.getdata()])
    icons.paste(piece, (new * 16, 0))
icons.save(ICONS)

cave = widened(CAVE, 13 * 24)
cell = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
cell.paste(anvil(), (4, 8))  # bottom of the cell, like the other built pieces
cave.paste(cell, (12 * 24, 0))
cave.save(CAVE)
