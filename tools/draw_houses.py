"""Walls, doors and floors in every wood, walls and rocks in every stone, brick walls, and the birch tree.
Shapes come from draw_walls.py and the oak pictures, colours from data/materials.json, so a
new material is one line there and one name here. Adds rows below the oak ones:
  pack/walls.png      one row per material: oak, birch, pine, palm, mangrove, charred, then stones, then bricks
  pack/furniture.png  one row per wood (its doors are not used any more: draw_depth.py makes doors.png)
  pack/floor.png      four rows per wood
and makes pack/stones.png: rocks in every stone, then peaks in every stone, six pictures each.
Run it after draw_walls.py and before build_icons.py:   python tools/draw_houses.py"""
import json
import os

from PIL import Image

import draw_walls as walls

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
PACK = os.path.join(ROOT, "assets", "art", "pack")
WOODS = ["birch", "pine", "palm", "mangrove", "charred"]
STONES = ["granite", "limestone", "sandstone", "slate", "basalt", "marble"]
BRICKS = {"brick": "fired_red", "white_clay": "fired_white", "blue_clay": "fired_blue"}
OAK = list(walls.WOOD)
OAK_FACE = walls.face
with open(os.path.join(ROOT, "data", "materials.json"), encoding="utf-8") as f:
    FAMILIES = {m["id"]: m["materials"] for m in json.load(f)["families"]}


def rgb(text):
    return tuple(int(text[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


def light(c):
    return c[0] * 0.3 + c[1] * 0.59 + c[2] * 0.11


def between(colours, at):
    at = max(0.0, min(len(colours) - 1.001, at))
    a, b, t = colours[int(at)], colours[int(at) + 1], at % 1
    return tuple(round(a[i] * (1 - t) + b[i] * t) for i in range(3)) + (255,)


def ramp(family, name):
    """Eight steps, as many as the oak has, from the five of the material."""
    five = [rgb(c) for c in FAMILIES[family][name]]
    return [between(five, i * 4 / 7) for i in range(8)]


def in_wood(picture, colours):
    """An oak picture in another wood: every brown goes to the same step of the new colours."""
    steps = [light(c) for c in OAK]
    out = picture.copy()
    for x in range(out.width):
        for y in range(out.height):
            c = picture.getpixel((x, y))
            if c[3] < 200 or c[0] - c[2] < 20 or c[0] - c[1] > 90 or c[0] > 225:  # not wood: ink, metal, see-through
                continue
            value = light(c)
            at = next((i + (value - steps[i]) / (steps[i + 1] - steps[i]) for i in range(7) if value < steps[i + 1]), 7)
            out.putpixel((x, y), between(colours, at))
    return out


# rough stones of a wall: their middles in a tile that repeats across, and how light each is
STONES_IN_WALL = [(1.5, 1.4, 0), (6.8, 1.8, 1), (12.2, 1.2, 0), (4.0, 6.6, 1), (9.6, 6.0, 0), (14.8, 6.8, -1), (0.6, 11.4, 1), (6.0, 11.8, -1),
                  (11.6, 11.0, 1)]


def masonry(x, y):
    """Rough stones fitted together, each one rounded: lit at the upper left, dark at the lower right."""
    if y in (walls.FACE, walls.FOOT):
        return 0
    tile, down = (x - 4) % 16, y - walls.FACE - 1
    around = lambda d: (d + 8) % 16 - 8
    stones = STONES_IN_WALL + [(a + 7, b + 15, tone) for a, b, tone in STONES_IN_WALL]
    near = sorted((max(abs(around(tile - a)) / 3.0, abs(down - b) / 2.6) * 0.65 + (abs(around(tile - a)) / 3.0 + abs(down - b) / 2.6) * 0.35,
                   around(tile - a), down - b, tone) for a, b, tone in stones)[:2]
    gap = near[1][0] - near[0][0]
    if gap < 0.3:
        return 1 if near[0][1] + near[0][2] < 1 or down > 21 else 0
    _, dx, dy, tone = near[0]
    level = 5 + tone * 0.6 - 0.45 * dx - 0.75 * dy
    if walls.chance(tile, down, 4) < 0.1:
        level -= 1
    if down < 2:
        level -= 2 - down
    return max(2, min(7, round(level)))


def brickwork(x, y):
    """Bricks in courses of three px, every one a little different, with a lit upper edge."""
    if y in (walls.FACE, walls.FOOT):
        return 0
    row, part = divmod(y - walls.FACE - 1, 3)
    along = (x - 4 + row % 2 * 4) % 16
    at, brick = along % 8, along // 8
    if part == 2:
        return 1
    if at == 7:
        return 1
    level = 4 + (walls.chance(brick, row, 6) - 0.35) * 2.6
    level += 1.3 if part == 0 else -0.5
    level += 0.8 if at == 0 else -1 if at == 6 else 0
    if walls.chance(along, y, 2) < 0.1:
        level -= 1
    if row == 0:
        level -= 1
    return max(2, min(7, round(level)))


def tall(name, width, height, row):
    """The sheet with room for more rows; only its oak row is kept."""
    old = Image.open(os.path.join(PACK, name)).convert("RGBA").crop((0, 0, width, row))
    new = Image.new("RGBA", (width, height))
    new.paste(old, (0, 0))
    return new


def birch_tree():
    """The second forest tree becomes a birch: lighter leaves, pale bark. Once: then no brown is left."""
    path = os.path.join(PACK, "trees.png")
    sheet = Image.open(path).convert("RGBA")
    tree = sheet.crop((64, 0, 128, 64))
    bark = [rgb(c) for c in FAMILIES["wood"]["birch"]]
    brown = [(x, y) for x in range(64) for y in range(64)
             if tree.getpixel((x, y))[3] > 200 and tree.getpixel((x, y))[0] > tree.getpixel((x, y))[1] + 12]
    if sum(tree.getpixel(at)[0] > tree.getpixel(at)[1] + 26 for at in brown) < 20:  # already a birch
        return
    for x in range(64):
        for y in range(64):
            r, g, b, a = tree.getpixel((x, y))
            if (x, y) in brown:
                c = between(bark, light((r, g, b)) / 40)
                if (x * 3 + y * 7) % 11 == 0:
                    c = bark[0]                      # the dark marks of a birch
                sheet.putpixel((64 + x, y), c)
            elif a > 200 and g > r and light((r, g, b)) > 45 and g - b > 25 and y < 48:
                sheet.putpixel((64 + x, y), (min(255, int(r * 0.7 + g * 0.3)), min(255, int(g * 0.97)), int(b * 0.9), a))
    sheet.save(path)


def in_stone(picture, colours):
    """A rock in another stone. Moss and shadow stay."""
    solid = [c for c in picture.get_flattened_data() if c[3] > 200 and not mossy(c)]
    low, high = min(map(light, solid)), max(map(light, solid))
    out = picture.copy()
    for x in range(out.width):
        for y in range(out.height):
            c = picture.getpixel((x, y))
            if c[3] > 200 and not mossy(c):
                out.putpixel((x, y), between(colours, (light(c) - low) / (high - low) * 4))
    return out


def mossy(c):
    return c[1] > c[0] + 6 and c[1] > c[2] + 6


def rocks():
    """pack/stones.png, and grey rock instead of brown around the surface ore, like its item."""
    path = os.path.join(PACK, "rocks.png")
    sheet = Image.open(path).convert("RGBA")
    out = Image.new("RGBA", (192, 32 * 2 * len(STONES)))
    for i, name in enumerate(STONES):
        colours = [rgb(c) for c in FAMILIES["stone"][name]]
        colours[0] = tuple(int(v * 0.6) for v in colours[0][:3]) + (255,)
        for col in range(6):
            for part, row in enumerate((0, 2)):
                rock = sheet.crop((col * 32, row * 32, col * 32 + 32, row * 32 + 32))
                out.paste(in_stone(rock, colours), (col * 32, (i + part * len(STONES)) * 32))
    out.save(os.path.join(PACK, "stones.png"))
    grey = [rgb(c) for c in ("22222c", "3e4250", "5e6474", "828a9c", "a4acbc")]
    for x in range(192):
        for y in range(32, 64):
            c = sheet.getpixel((x, y))
            if c[3] > 200 and c[0] > c[2] + 14:
                sheet.putpixel((x, y), between(grey, (light(c) - 28) / 21))
    sheet.save(path)


if __name__ == "__main__":
    masks = range(16)
    size, high = walls.CELL, walls.HIGH
    sheet = tall("walls.png", 16 * size, (1 + len(WOODS) + len(STONES) + len(BRICKS)) * high, high)
    doors = tall("furniture.png", 144, (1 + len(WOODS)) * size, size)
    floors = tall("floor.png", 64, (1 + len(WOODS)) * 64, 64)
    icons = os.path.join(ROOT, "tools", "icons")
    front, floor = doors.crop((0, 0, 4 * size, size)), floors.crop((0, 0, 64, 64))
    door_icon, floor_icon = (Image.open(os.path.join(icons, n + ".png")).convert("RGBA") for n in ("door", "floor"))
    for row, name in enumerate(WOODS + STONES + list(BRICKS), 1):
        wood = name in WOODS
        colours = ramp("wood", name) if wood else ramp("fired", BRICKS[name]) if name in BRICKS else ramp("stone", name)
        walls.WOOD[:] = colours
        walls.face = OAK_FACE if wood else brickwork if name in BRICKS else masonry
        walls.KIND = "wood" if wood else "brick" if name in BRICKS else "stone"
        for mask in masks:
            sheet.paste(walls.wall(mask), (mask * size, row * high))
        walls.wall(walls.E | walls.W).crop((4, 5, 20, 21)).save(os.path.join(icons, name + "_wall.png"))
        if wood:
            doors.paste(in_wood(front, colours), (0, row * size))
            floors.paste(in_wood(floor, colours), (0, row * 64))
            in_wood(door_icon, colours).save(os.path.join(icons, name + "_door.png"))
            in_wood(floor_icon, colours).save(os.path.join(icons, name + "_floor.png"))
    sheet.save(os.path.join(PACK, "walls.png"))
    doors.save(os.path.join(PACK, "furniture.png"))
    floors.save(os.path.join(PACK, "floor.png"))
    in_wood(door_icon, OAK).save(os.path.join(icons, "door.png"))
    birch_tree()
    rocks()
    print("%d woods and %d stones" % (len(WOODS), len(STONES)))
