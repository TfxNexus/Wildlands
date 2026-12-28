"""The recolour tool: one grey master icon, many materials.

A master is a 16x16 PNG in tools/masters/. Its pure grey pixels (red = green = blue) are the
material; every other colour stays as it is. Five greys are used, dark to light: 40, 90, 140,
190, 240. A master named shape_material.png is for that material alone. The materials and the shapes each family has are in data/materials.json.

build_icons.py calls icons() for you, so a new material costs one line of colours there.
To see everything as one picture:   python tools/recolour.py preview.png"""
import json
import os
import sys

from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
MASTERS = os.path.join(ROOT, "tools", "masters")
GREYS = [40, 90, 140, 190, 240]
NAMES = {("iron", "ore"): "ore"}          # items that are older than this tool


def paint(master, shades):
    """The master with its greys replaced by a material's five shades ("rrggbb", dark to light)."""
    colours = [tuple(int(s[i:i + 2], 16) for i in (0, 2, 4)) for s in shades]
    out = master.copy()
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = master.getpixel((x, y))
            if a and r == g == b:
                out.putpixel((x, y), colours[min(range(5), key=lambda i: abs(GREYS[i] - r))] + (a,))
    return out


def icons():
    """Every icon the materials give: name -> picture. Names are material_shape."""
    with open(os.path.join(ROOT, "data", "materials.json"), encoding="utf-8") as f:
        data = json.load(f)
    made = {}
    for family in data["families"]:
        for shape in family["shapes"] + (["ore"] if family["id"] == "metal" else []):
            for material, shades in family["materials"].items():
                own = os.path.join(MASTERS, "%s_%s.png" % (shape, material))
                master = Image.open(own if os.path.exists(own) else os.path.join(MASTERS, shape + ".png")).convert("RGBA")
                if shape != "ore" or material in data["ores"]:
                    made[NAMES.get((material, shape), material + "_" + shape)] = paint(master, shades)
    return made


if __name__ == "__main__":
    pictures = icons()
    across, zoom = 16, 4
    sheet = Image.new("RGBA", (across * 18 * zoom, -(-len(pictures) // across) * 18 * zoom), (74, 60, 74, 255))
    for i, picture in enumerate(pictures.values()):
        big = picture.resize((16 * zoom, 16 * zoom), Image.NEAREST)
        sheet.alpha_composite(big, ((i % across * 18 + 1) * zoom, (i // across * 18 + 1) * zoom))
    sheet.save(sys.argv[1] if len(sys.argv) > 1 else "preview.png")
    print("%d icons" % len(pictures))
