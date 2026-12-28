"""Every item as it looks in a character's hand: assets/art/character/held.png (original
art, from the icons). Run it last, after build_icons.py.

One 32 px cell per icon, in the order of data/icons.json. The fist closes around the middle
of the cell. Pictures lean to the right; the game mirrors them for the other hand."""
import json
import os

from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
INK = (29, 22, 38, 255)
CELL, ICON, ACROSS = 32, 16, 16
SMALL = 9            # px, the longest side of food and materials, without the outline
# where the fist holds a long thing, on its icon
GRIPS = {"axe": (5, 11), "pickaxe": (5, 11), "sword": (3, 12), "blade": (3, 12), "shovel": (5, 11),
         "rod": (3, 12), "arrow": (7, 8), "torch": (7, 12)}
BOW = [".##.....", "#ej#....", "#Wee#...", ".W#ee#..", ".W.#de#.", ".W.#de#.", ".W..#de#", ".W..#de#", ".W..#jh#", ".W..#zZ#"]
BOW_COLOURS = {"#": "1d1626", "e": "d8a66a", "d": "ae7845", "j": "ffd95c", "h": "c87a1c", "W": "b8ab9c", "z": "c23a3a", "Z": "7c1f2c"}


def small(icon):
    """The icon at hand size: outline off, shrunk with its own colours, outline on again."""
    px = icon.load()
    core = icon.copy()
    for x in range(ICON):
        for y in range(ICON):
            edge = any(not (0 <= x + a < ICON and 0 <= y + b < ICON) or px[x + a, y + b][3] < 128
                       for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)))
            if px[x, y][3] < 128 or (edge and sum(px[x, y][:3]) < 170):
                core.putpixel((x, y), (0, 0, 0, 0))
    core = core.crop(core.getbbox())
    share = SMALL / float(max(core.size))
    size = [max(1, round(v * share)) for v in core.size]
    solid = [c for _, c in core.getcolors() if c[3] > 127]
    soft = core.convert("RGBa").resize(size, Image.BOX).convert("RGBA")
    out = Image.new("RGBA", (size[0] + 2, size[1] + 2))
    for x in range(size[0]):
        for y in range(size[1]):
            c = soft.getpixel((x, y))
            if c[3] > 110:
                out.putpixel((x + 1, y + 1), min(solid, key=lambda s: sum((s[i] - c[i]) ** 2 for i in range(3))))
    done = out.copy()
    for x in range(out.width):
        for y in range(out.height):
            if out.getpixel((x, y))[3] == 0 and any(
                    0 <= x + a < out.width and 0 <= y + b < out.height and out.getpixel((x + a, y + b))[3]
                    for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                done.putpixel((x, y), INK)
    return done


def main():
    with open(os.path.join(ROOT, "data", "icons.json")) as file:
        names = json.load(file)
    grid = Image.open(os.path.join(ROOT, "assets", "art", "pack", "icon_grid.png")).convert("RGBA")
    sheet = Image.new("RGBA", (ACROSS * CELL, grid.height // ICON * CELL))
    for i, name in enumerate(names):
        x, y = i % ACROSS, i // ACROSS
        icon = grid.crop((x * ICON, y * ICON, (x + 1) * ICON, (y + 1) * ICON))
        cell = Image.new("RGBA", (CELL, CELL))
        kind = name.split("_")[-1]
        if name == "bow":
            for row, line in enumerate(BOW + BOW[::-1]):
                for col, ch in enumerate(line):
                    if ch != ".":
                        code = BOW_COLOURS[ch]
                        cell.putpixel((10 + col, 6 + row), tuple(int(code[k:k + 2], 16) for k in (0, 2, 4)) + (255,))
        elif kind in GRIPS:
            grip = GRIPS[kind]
            cell.paste(icon, (16 - grip[0], 15 - grip[1]))
        else:
            thing = small(icon)
            cell.paste(thing, (18 - thing.width // 2, 17 - thing.height))
        sheet.paste(cell, (x * CELL, y * CELL))
    sheet.save(os.path.join(ROOT, "assets", "art", "character", "held.png"))


if __name__ == "__main__":
    main()
