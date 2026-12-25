#!/usr/bin/env python3
"""16x16 tool icons. Run directly to patch them into both icon sheets."""
import os
from PIL import Image, ImageDraw

COLUMNS = {"axe": 9, "pickaxe": 10, "rod": 14, "iron_axe": 25, "iron_pickaxe": 26}
INK = (35, 27, 40, 255)
# columns added after the first 48, in this order
EXTRA = ["wood_sword", "stone_sword", "iron_sword", "hide_cap", "hide_boots",
         "iron_helmet", "iron_chestplate", "iron_boots", "gel",
         "slime_crown", "boar_bait", "king_blade", "tusk_armor"]
COLUMNS.update({name: 48 + i for i, name in enumerate(EXTRA)})


def _gear(d, name):
    """Swords, armour and slime gel."""
    hide = ((110, 74, 48), (163, 120, 80), (210, 176, 130))
    gold = ((168, 112, 40), (244, 190, 60), (255, 238, 150))
    if name == "slime_crown":
        d.polygon([(2, 12), (2, 4), (5, 8), (7, 3), (8, 3), (10, 8), (13, 4), (13, 12)], fill=gold[1])
        d.line([(2, 12), (13, 12)], fill=gold[0])
        d.rectangle([7, 9, 8, 10], fill=(92, 190, 100))
        return
    if name == "boar_bait":
        d.ellipse([3, 6, 12, 13], fill=(160, 62, 60))
        d.ellipse([5, 7, 8, 9], fill=(226, 118, 104))
        d.pieslice([6, 2, 13, 9], 180, 360, fill=(214, 72, 72))
        d.rectangle([9, 6, 10, 8], fill=(239, 230, 208))
        return
    if name == "king_blade":
        d.line([(5, 10), (12, 3)], fill=gold[1], width=2)
        d.line([(5, 9), (13, 1)], fill=gold[2])
        d.line([(7, 11), (14, 3)], fill=gold[0])
        d.line([(3, 8), (8, 13)], fill=(92, 190, 100), width=2)
        d.line([(2, 13), (4, 11)], fill=(122, 80, 48), width=2)
        return
    if name == "tusk_armor":
        d.polygon([(2, 3), (5, 2), (7, 4), (8, 4), (10, 2), (13, 3), (13, 7), (11, 7), (11, 13), (4, 13), (4, 7), (2, 7)], fill=hide[0])
        d.line([(4, 4), (6, 8)], fill=(239, 230, 208), width=2)
        d.line([(11, 4), (9, 8)], fill=(239, 230, 208), width=2)
        d.line([(4, 13), (11, 13)], fill=hide[1])
        return
    iron = ((74, 118, 140), (150, 208, 220), (236, 255, 255))
    if name.endswith("sword"):
        dark, mid, light = {"wood": ((122, 80, 48), (190, 134, 76), (226, 184, 120)),
                            "stone": ((104, 104, 122), (164, 168, 182), (228, 230, 238)),
                            "iron": iron}[name.split("_")[0]]
        d.line([(5, 10), (12, 3)], fill=mid, width=2)
        d.line([(5, 9), (13, 1)], fill=light)
        d.line([(7, 11), (14, 3)], fill=dark)
        d.line([(3, 8), (8, 13)], fill=(214, 170, 70), width=2)
        d.line([(2, 13), (4, 11)], fill=(122, 80, 48), width=2)
        return
    if name == "gel":
        d.ellipse([3, 5, 12, 13], fill=(92, 190, 100))
        d.ellipse([5, 6, 8, 9], fill=(190, 245, 180))
        return
    dark, mid, light = iron if name.startswith("iron") else hide
    if name.endswith(("cap", "helmet")):
        d.pieslice([3, 3, 12, 14], 180, 360, fill=mid)
        d.rectangle([3, 9, 12, 10], fill=dark)
        d.line([(5, 5), (7, 4)], fill=light)
        if name.endswith("helmet"):
            d.rectangle([3, 11, 4, 12], fill=dark)
            d.rectangle([11, 11, 12, 12], fill=dark)
    elif name.endswith("boots"):
        for x in (2, 9):
            d.rectangle([x + 1, 4, x + 3, 11], fill=mid)
            d.rectangle([x, 10, x + 4, 12], fill=dark)
            d.line([(x + 1, 4), (x + 3, 4)], fill=light)
    else:  # chestplate
        d.polygon([(2, 3), (5, 2), (7, 4), (8, 4), (10, 2), (13, 3), (13, 7), (11, 7), (11, 13), (4, 13), (4, 7), (2, 7)], fill=mid)
        d.line([(7, 6), (7, 12)], fill=dark)
        d.line([(3, 3), (5, 3)], fill=light)
        d.line([(4, 13), (11, 13)], fill=dark)


def icon(name):
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    iron = name.startswith("iron")
    dark, mid, light = ((74, 118, 140), (150, 208, 220), (236, 255, 255)) if iron else ((104, 104, 122), (164, 168, 182), (228, 230, 238))
    if name in EXTRA:
        _gear(d, name)
    elif name == "rod":
        d.line([(2, 13), (13, 2)], fill=(190, 134, 76))
        d.line([(3, 13), (13, 3)], fill=(122, 80, 48))
        d.line([(1, 14), (4, 11)], fill=(196, 64, 64), width=2)
        d.line([(13, 3), (13, 11)], fill=(225, 232, 240))
        d.rectangle([12, 11, 13, 12], fill=(220, 60, 70))
        d.point((12, 13), fill=(244, 240, 230))
    else:
        d.line([(2, 13), (11, 4)], fill=(190, 134, 76))
        d.line([(3, 13), (11, 5)], fill=(122, 80, 48))
        d.line([(2, 13), (4, 11)], fill=(168, 62, 58) if iron else (92, 58, 40), width=2)
        if name.endswith("pickaxe"):
            d.line([(3, 4), (6, 2), (10, 2), (13, 5), (14, 8), (14, 12)], fill=mid, width=2)
            d.line([(3, 3), (6, 1), (10, 1), (13, 4)], fill=light)
            d.line([(5, 4), (10, 4), (12, 7), (13, 11)], fill=dark)
            d.rectangle([10, 3, 12, 5], fill=dark)
        else:
            d.polygon([(11, 4), (8, 1), (5, 1), (3, 4), (3, 8), (5, 9), (6, 7), (9, 6)], fill=mid)
            d.line([(5, 1), (3, 4), (3, 8), (5, 9)], fill=light)
            d.line([(8, 1), (11, 4), (9, 6), (6, 7)], fill=dark)
            d.rectangle([11, 4, 12, 5], fill=dark)
    out = im.copy()
    for x in range(16):
        for y in range(16):
            if im.getpixel((x, y))[3] == 0 and any(
                    0 <= x + a < 16 and 0 <= y + b < 16 and im.getpixel((x + a, y + b))[3]
                    for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                out.putpixel((x, y), INK)
    return out

if __name__ == "__main__":
    art = os.path.join(os.path.dirname(__file__), "..", "assets", "art")
    for path in (os.path.join(art, "icons.png"), os.path.join(art, "pack", "icons.png")):
        sheet = Image.open(path).convert("RGBA")
        wide = (48 + len(EXTRA)) * 16
        if sheet.width < wide:
            bigger = Image.new("RGBA", (wide, 16), (0, 0, 0, 0))
            bigger.paste(sheet, (0, 0))
            sheet = bigger
        for name, col in COLUMNS.items():
            sheet.paste(icon(name), (col * 16, 0))
        sheet.save(path)
