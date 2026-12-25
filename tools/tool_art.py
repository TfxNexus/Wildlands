#!/usr/bin/env python3
"""16x16 tool icons. Run directly to patch them into both icon sheets."""
import os
from PIL import Image, ImageDraw

COLUMNS = {"axe": 9, "pickaxe": 10, "rod": 14, "iron_axe": 25, "iron_pickaxe": 26}
INK = (35, 27, 40, 255)

def icon(name):
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    iron = name.startswith("iron")
    dark, mid, light = ((74, 118, 140), (150, 208, 220), (236, 255, 255)) if iron else ((104, 104, 122), (164, 168, 182), (228, 230, 238))
    if name == "rod":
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
        for name, col in COLUMNS.items():
            sheet.paste(icon(name), (col * 16, 0))
        sheet.save(path)
