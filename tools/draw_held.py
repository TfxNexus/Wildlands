"""Every item as it looks in a character's hand: assets/art/character/held.png (original
art, from the icons), shields.png (worn shields, from the same icons: front, side, back)
and bow.png (the bow while you draw it). Run it last, after build_icons.py.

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
GRIPS = {"axe": (5, 11), "pickaxe": (5, 11), "hammer": (5, 10), "sword": (3, 12), "blade": (3, 12), "shovel": (5, 11),
         "hoe": (5, 11), "rod": (3, 12), "arrow": (7, 8), "torch": (7, 12)}
BOW = [".##.....", "#ej#....", "#Wee#...", ".W#ee#..", ".W.#de#.", ".W.#de#.", ".W..#de#", ".W..#de#", ".W..#jh#", ".W..#zZ#"]
BOW_COLOURS = {"#": "1d1626", "e": "d8a66a", "d": "ae7845", "j": "ffd95c", "h": "c87a1c", "W": "b8ab9c", "z": "c23a3a", "Z": "7c1f2c"}


def small(icon, longest=SMALL, wide=None):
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
    share = longest / float(max(core.size))
    size = [max(1, round(v * share)) for v in core.size]
    size[0] = wide or size[0]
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


SHIELDS = {"wood_shield": ((122, 84, 50), (84, 54, 34), (52, 32, 22)),     # the back: rim, boards, straps
           "iron_shield": ((122, 130, 152), (82, 88, 110), (74, 46, 26)),
           "crab_shield": ((78, 190, 196), (38, 104, 136), (26, 60, 92))}
SHIELD_CELL = 14


def shields(icons):
    """One row per shield, in the order of "shield" in data/characters.json."""
    sheet = Image.new("RGBA", (3 * SHIELD_CELL, len(SHIELDS) * SHIELD_CELL))
    for row, (name, (light, dark, strap)) in enumerate(SHIELDS.items()):
        front, side = small(icons[name], 11), small(icons[name], 12, 6)
        back = front.copy()
        for x in range(back.width):
            for y in range(back.height):
                if front.getpixel((x, y))[3] and front.getpixel((x, y)) != INK:
                    rim = any(front.getpixel((x + a, y + b)) == INK for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)))
                    straps = y in (4, 5, 8) and 3 < x < back.width - 3
                    seam = name == "wood_shield" and x % 4 == 0
                    back.putpixel((x, y), (light if rim else strap if straps or seam else dark) + (255,))
        for col, picture in enumerate((front, side, back)):
            sheet.paste(picture, (col * SHIELD_CELL + 7 - picture.width // 2, row * SHIELD_CELL + 7 - picture.height // 2))
    return sheet


def drawn_bow():
    """The bow while you aim to the right: 32 px cells, the string further back in each. The
    grip is in the middle of the cell. The game turns it a quarter for up and down."""
    code = lambda c: tuple(int(c[k:k + 2], 16) for k in (0, 2, 4)) + (255,)
    sheet = Image.new("RGBA", (3 * CELL, CELL))
    for step, back in enumerate((0, 2, 5)):
        cell = Image.new("RGBA", (CELL, CELL))
        half = (9, 9, 8)[step]
        wood = {}
        for y in range(-half, half + 1):
            t = abs(y) / float(half)
            x = 16 - round((5 + (step == 2)) * t ** 1.7)
            for k in (0, 1):
                wood[(x - k, 15 + y)] = code("d8a66a" if k == 0 else "ae7845") if abs(y) > 2 else code("c23a3a" if k == 0 else "7c1f2c")
            if abs(y) == 3 or abs(y) == half:
                wood[(x, 15 + y)] = code("ffd95c")
        for (x, y) in wood:
            for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                if (x + a, y + b) not in wood:
                    cell.putpixel((x + a, y + b), INK)
        tip = 16 - (5 + (step == 2)) - 1
        pull = 16 - 5 - back
        for y in range(-half, half + 1):          # the string, from both tips to the fingers
            x = round(pull + (tip - pull) * abs(y) / float(half))
            cell.putpixel((x, 15 + y), code("efe6d0"))
        for p, c in wood.items():
            cell.putpixel(p, c)
        for x in range(pull, 23):                 # the arrow
            cell.putpixel((x, 15), code("b8803f") if x < 20 else code("ced8e4"))
            if cell.getpixel((x, 16))[3] == 0:
                cell.putpixel((x, 16), INK)
        for x, y in ((20, 14), (20, 16), (21, 14), (21, 16)):
            cell.putpixel((x, y), code("9aa6bc"))
        for y in (14, 16):
            cell.putpixel((pull + 1, y), code("fbf6ea"))
            cell.putpixel((pull + 2, y), code("d8d0c4"))
        sheet.paste(cell, (step * CELL, 0))
    return sheet


def main():
    with open(os.path.join(ROOT, "data", "icons.json")) as file:
        names = json.load(file)
    grid = Image.open(os.path.join(ROOT, "assets", "art", "pack", "icon_grid.png")).convert("RGBA")
    sheet = Image.new("RGBA", (ACROSS * CELL, grid.height // ICON * CELL))
    icons = {}
    with open(os.path.join(ROOT, "data", "items.json"), encoding="utf8") as file:
        rows = {i["id"]: i["art"] - 1 for i in json.load(file)["items"] if i.get("art") and i["weapon"] != "sword"}
    turned = Image.open(os.path.join(ROOT, "assets", "art", "character", "weapons.png")).convert("RGBA")   # draw_weapons.py
    for i, name in enumerate(names):
        x, y = i % ACROSS, i // ACROSS
        icon = grid.crop((x * ICON, y * ICON, (x + 1) * ICON, (y + 1) * ICON))
        icons[name] = icon
        cell = Image.new("RGBA", (CELL, CELL))
        kind = name.split("_")[-1]
        if name == "bow":
            for row, line in enumerate(BOW + BOW[::-1]):
                for col, ch in enumerate(line):
                    if ch != ".":
                        code = BOW_COLOURS[ch]
                        cell.putpixel((10 + col, 6 + row), tuple(int(code[k:k + 2], 16) for k in (0, 2, 4)) + (255,))
        elif name in rows:       # up and a little forward, 14 of its 16 turns
            at = (14 * 48 + 8, rows[name] * 48 + 9)
            cell = turned.crop((at[0], at[1], at[0] + CELL, at[1] + CELL))
        elif kind in GRIPS:
            grip = GRIPS[kind]
            cell.paste(icon, (16 - grip[0], 15 - grip[1]))
        else:
            thing = small(icon)
            cell.paste(thing, (18 - thing.width // 2, 17 - thing.height))
        sheet.paste(cell, (x * CELL, y * CELL))
    sheet.save(os.path.join(ROOT, "assets", "art", "character", "held.png"))
    shields(icons).save(os.path.join(ROOT, "assets", "art", "character", "shields.png"))
    drawn_bow().save(os.path.join(ROOT, "assets", "art", "character", "bow.png"))


if __name__ == "__main__":
    main()
