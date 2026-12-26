"""Art for the underground (roadmap 1.4): assets/art/cave.png and the new item icons.

Run from the project folder, after generate_art.py and import_assets.py (both rewrite
icons.png):  python tools/generate_underground.py      Requires Pillow. Safe to re-run.
"""
import os
import random

from PIL import Image, ImageDraw

ART = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "art")
CELL = 24
OUTLINE = "#1d1626"
FIRST_ICON = 61  # keep in step with data/items.json
ORES = {"copper": ("#e07a3c", "#ffb070"), "coal": ("#17121f", "#55495f"),
        "iron": ("#c9b4a6", "#f4e8de"), "gold": ("#f2c230", "#fff09a")}


def cell():
    img = Image.new("RGBA", (CELL, CELL))
    return img, ImageDraw.Draw(img)


def wall(seed, ore=None):
    """A block of dark rock: a lit top face over a front face. Fills the 16px tile."""
    rng = random.Random(seed)
    img, d = cell()
    # the next wall to the south covers the front face, so runs of rock join up
    d.rectangle((4, 2, 19, 23), fill="#574b68")
    d.rectangle((4, 18, 19, 23), fill="#2c2438")
    d.line((4, 18, 19, 18), fill=OUTLINE)
    for _ in range(12):
        x, y = rng.randrange(4, 19), rng.randrange(3, 17)
        d.point((x, y), fill="#6c5f80")
        d.point((x + 1, y + 1), fill="#463c56")
    if ore:
        base, light = ORES[ore]
        for x, y in ((6, 5), (13, 7), (7, 12), (14, 13)):
            x += rng.randrange(-1, 2)
            d.rectangle((x, y, x + 3, y + 2), fill=base, outline=None)
            d.line((x, y + 3, x + 3, y + 3), fill=OUTLINE)
            d.point((x + 1, y), fill=light)
    return img


def ladder():
    img, d = cell()
    d.ellipse((4, 14, 19, 23), fill="#15101c")
    for x in (7, 15):
        d.rectangle((x, 1, x + 1, 20), fill="#a8743c", outline=None)
        d.line((x + 2, 1, x + 2, 20), fill=OUTLINE)
    for y in range(3, 20, 4):
        d.rectangle((9, y, 14, y + 1), fill="#d09a50")
        d.line((9, y + 2, 14, y + 2), fill=OUTLINE)
    return img


def furnace(frame):
    img, d = cell()
    d.rectangle((5, 6, 18, 23), fill="#7a7488", outline=OUTLINE)
    d.rectangle((8, 1, 14, 6), fill="#67617a", outline=OUTLINE)
    d.line((6, 7, 17, 7), fill="#a49eb4")
    for y in (11, 16):
        d.line((6, y, 17, y), fill="#5a5468")
    d.rectangle((8, 14, 15, 21), fill="#2a1410", outline=OUTLINE)
    d.rectangle((9, 18 - frame, 14, 20), fill="#f07020")
    d.rectangle((11, 19 - frame, 12, 20), fill="#ffd23c")
    return img


def torch(frame):
    img, d = cell()
    d.rectangle((11, 12, 12, 22), fill="#8a5a2c")
    d.line((13, 12, 13, 22), fill=OUTLINE)
    d.ellipse((8, 4 + frame, 15, 13), fill="#f07020", outline=OUTLINE)
    d.rectangle((11, 7 + frame, 12, 11), fill="#ffe066")
    return img


def build_cave_sheet():
    # columns: 0-2 rock, 3 copper, 4 coal, 5 iron, 6 gold, 7 ladder, 8-9 furnace, 10-11 torch
    frames = [wall(1), wall(2), wall(3), wall(4, "copper"), wall(5, "coal"), wall(6, "iron"),
              wall(7, "gold"), ladder(), furnace(0), furnace(1), torch(0), torch(1)]
    sheet = Image.new("RGBA", (CELL * len(frames), CELL))
    for i, img in enumerate(frames):
        sheet.paste(img, (i * CELL, 0))
    sheet.save(os.path.join(ART, "cave.png"))


def lump(name):
    img = Image.new("RGBA", (16, 16))
    d = ImageDraw.Draw(img)
    base, light = ORES[name]
    d.polygon([(2, 11), (4, 6), (8, 3), (12, 5), (14, 10), (11, 13), (5, 13)], fill="#4a4058", outline=OUTLINE)
    for x, y in ((5, 7), (9, 5), (8, 9), (11, 9)):
        d.rectangle((x, y, x + 1, y + 1), fill=base)
        d.point((x, y), fill=light)
    return img


# outline, shadow, front, top, shine
INGOTS = {
    "copper": ("#4a1f10", "#8f4020", "#c2622f", "#e8894c", "#ffc79a"),
    "iron": ("#2c2c3a", "#66697c", "#8f94a8", "#bcc1d0", "#f0f2f8"),
    "gold": ("#5a3a08", "#b07a10", "#e0a81c", "#ffd23c", "#fff3b0"),
}
INGOT_ROWS = [
    "................",
    "................",
    "................",
    "................",
    ".....########...",
    "....#sstttttt#..",
    "...#sttttttts#..",
    "..#ttttttttsf#..",
    ".#ssssssssssfd#.",
    ".#ffffffffffdd#.",
    ".#ffffffffffd#..",
    ".#dddddddddd#...",
    "..##########....",
    "................",
    "................",
    "................",
]


def ingot(name):
    """A cast bar: lit top face, front face and shaded end."""
    img = Image.new("RGBA", (16, 16))
    colours = dict(zip("#dfts", INGOTS[name]))
    for y, line in enumerate(INGOT_ROWS):
        for x, key in enumerate(line):
            if key != ".":
                colour = colours[key].lstrip("#")
                img.putpixel((x, y), tuple(int(colour[i:i + 2], 16) for i in (0, 2, 4)) + (255,))
    return img


def recolour(icon, base):
    """The iron tool's picture with its metal (the greyish pixels) in another colour."""
    out = icon.copy()
    tint = tuple(int(base[i:i + 2], 16) for i in (1, 3, 5))
    for y in range(16):
        for x in range(16):
            r, g, b, a = out.getpixel((x, y))
            light = (r + g + b) / 3.0
            if a and light > 70 and max(r, g, b) - min(r, g, b) < 70:
                k = light / 170.0
                out.putpixel((x, y), tuple(min(255, int(c * k)) for c in tint) + (a,))
    return out


def build_icons():
    path = os.path.join(ART, "pack", "icons.png")
    old = Image.open(path).convert("RGBA")
    tool = lambda col: old.crop((col * 16, 0, col * 16 + 16, 16))
    pick, axe, sword = tool(26), tool(25), tool(50)
    copper, gold = ORES["copper"][0], ORES["gold"][0]

    def from_sheet(img):  # the object art, shrunk to an icon
        return img.crop((4, 0, 20, 24)).resize((16, 16), Image.NEAREST)

    new = [lump("copper"), lump("coal"), lump("gold"), ingot("copper"), ingot("iron"), ingot("gold"),
           recolour(pick, copper), recolour(axe, copper), recolour(sword, copper),
           recolour(pick, gold), recolour(sword, gold), from_sheet(furnace(0)), from_sheet(torch(0))]
    icons = Image.new("RGBA", ((FIRST_ICON + len(new)) * 16, 16))
    icons.paste(old.crop((0, 0, FIRST_ICON * 16, 16)), (0, 0))
    for i, img in enumerate(new):
        icons.paste(img, ((FIRST_ICON + i) * 16, 0))
    icons.save(path)


if __name__ == "__main__":
    build_cave_sheet()
    build_icons()
