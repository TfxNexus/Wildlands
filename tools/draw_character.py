"""Builds the playable character from the free Pixel Crawler pack by Anokolisa (see CREDITS.md),
with our own faces, hair, helmets and clothes on top.

    python tools/draw_character.py path/to/the/pack.zip      (or the unpacked folder)

Writes in assets/art/character/ (cells are POSES wide, rows are down, side, up):
  body.png    48 px cells. Not a picture: each pixel says WHICH PART of the character it is.
              red = area code (see AREAS), green = the same with a skirt on, blue = place on the chest
  tools.png   64 px cells, the swinging poses only: 6 materials x 3 rows for axe, pickaxe, sword
  heads.png   21 x 26 cells: faces, hair and helmets, 3 columns (down, side, up); two rows
              for each style: in front of the body, behind it
  chests.png  8 x 9 cells: collars, buttons, belts. One row per style, 3 columns
and data/character_poses.json: where the head and the right hand are in every pose.
character_art.gd puts them together with the colours in data/characters.json.
"""
import io
import json
import os
import sys
import zipfile
from collections import deque

from PIL import Image

from character_parts import CHESTS, HEADS, SHIELD

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "assets", "art", "character")
FOLDER = "Characters/Body_A/Animations/"
DIRS = ("Down", "Side", "Up")
CELL, LEFT, TOP = 48, 8, 8           # where a cell starts in the pack's 64 px frame
HEAD_X, HEAD_Y = 22, 14              # where a heads.png cell starts in it
# our name, the pack's file, the frames used
POSES = [("idle", "Idle_Base/Idle", (0, 1, 2, 3)), ("walk", "Walk_Base/Walk", range(6)),
         ("run", "Run_Base/Run", range(6)), ("chop", "Slice_Base/Slice", (0, 5, 6, 7)),
         ("mine", "Crush_Base/Crush", (0, 3, 6, 7)), ("punch", "Pierce_Base/Pierce", (0, 3, 5, 6)),
         ("pick", "Collect_Base/Collect", (1, 3, 5)), ("eat", "Collect_Base/Collect", (6, 7)),
         ("hurt", "Hit_Base/Hit", (1,)), ("fish", "Fishing_Base/Fishing", (0, 5)),
         ("fall", "Death_Base/Death", (1, 3, 5, 7))]
WITH_TOOL = ("chop", "mine", "punch")
AREAS = ("line", "skin", "shirt", "legs", "boots", "belt", "skirt")   # code = area * 4 + shade + 1
FRONT = 128                          # added to the code of an arm in front of the face
# poses with an arm in front of the face (elsewhere a difference there is only a blink)
ARM_OVER_FACE = {("mine", "Side", 0), ("mine", "Up", 0), ("mine", "Up", 2), ("mine", "Up", 3),
                 ("eat", "Down", 0), ("eat", "Down", 1), ("eat", "Side", 0), ("eat", "Side", 1),
                 ("fish", "Side", 0), ("fish", "Up", 0)}


def rgb(text):
    return tuple(int(text[i:i + 2], 16) for i in (0, 2, 4))


SKIN = {rgb("a26543"): 0, rgb("763d2b"): 0, rgb("d9a066"): 1, rgb("fac895"): 2}
METAL = {rgb("404545"): 0, rgb("928f88"): 1, rgb("a7acae"): 1, rgb("ccc9c2"): 2, rgb("e7e7e7"): 2,
         rgb("fffcfc"): 3, rgb("fffffe"): 3}
WOOD = {rgb("483425"): 0, rgb("6c492f"): 1}
BLACK = (0, 0, 0)
INK = rgb("1d1626")
HANDLE = (rgb("5a3820"), rgb("8a5a2c"))
# dark, middle, light, shine
MATERIALS = [[rgb(c) for c in row] for row in (
    ("6b4220", "8a5a2c", "b8803f", "dca964"),    # wood
    ("5a5e72", "7b8096", "a2a8bc", "d0d5e2"),    # stone
    ("8c3420", "cc5a34", "f08a54", "ffc79a"),    # copper
    ("4a768c", "73a8bc", "b4dce6", "ecffff"),    # iron
    ("b0740f", "eeb422", "ffdc52", "fff8c0"),    # gold
    ("4a2a78", "7a48b8", "b48cf0", "f0e0ff"))]   # the king's blade
AROUND4 = ((1, 0), (-1, 0), (0, 1), (0, -1))
AROUND8 = AROUND4 + ((1, 1), (-1, -1), (1, -1), (-1, 1))


def read_pack(source):
    if os.path.isdir(source):
        found = {}
        for folder, _, names in os.walk(source):
            for name in names:
                path = os.path.join(folder, name)
                found[path.replace("\\", "/")] = path
        opener = lambda key: open(found[key], "rb").read()
    else:
        archive = zipfile.ZipFile(source)
        found = {name.replace("\\", "/"): name for name in archive.namelist()}
        opener = lambda key: archive.read(found[key])

    def sheet(file, way):
        way = "Top" if "Pierce" in file and way == "Up" else way
        end = FOLDER + "%s_%s-Sheet.png" % (file, way)
        return Image.open(io.BytesIO(opener(next(k for k in found if k.endswith(end))))).convert("RGBA")
    return sheet


def pixels(img):
    return {(x, y): img.getpixel((x, y))[:3] for y in range(64) for x in range(64) if img.getpixel((x, y))[3]}


def find_head(px, head):
    best = (-999, 0, 0)
    for dy in range(-4, 24):
        for dx in range(-14, 22):
            score = sum(1 if px.get((x + dx, y + dy)) == c else -1 for (x, y), c in head.items())
            best = max(best, (score, dx, dy))
    return best[1], best[2]


def spread(start, allowed, steps):
    """How many steps each allowed pixel is from the start."""
    far = {p: 0 for p in start}
    queue = deque(start)
    while queue:
        x, y = queue.popleft()
        for i, j in steps:
            n = (x + i, y + j)
            if n in allowed and n not in far:
                far[n] = far[(x, y)] + 1
                queue.append(n)
    return far


def split(px, head, at, key):
    """-> {pixel: (area, shade)}, {pixel: (part, shade)} of the tool, neck, hip"""
    dx, dy = at
    face = {(x + dx, y + dy) for x, y in head}
    over = key in ARM_OVER_FACE
    skin, tool = {}, {}
    same = {(x + dx, y + dy) for (x, y), c in head.items() if px.get((x + dx, y + dy)) == c}
    for p, c in px.items():
        if p in face and (p in same or not over):
            if c in METAL and p not in same and key[0] in WITH_TOOL:
                tool[p] = ("metal", METAL[c])
            continue
        if c in SKIN:
            skin[p] = SKIN[c]
        elif c in METAL and key[0] != "fall":
            tool[p] = ("metal", METAL[c])
        elif c in WOOD:
            tool[p] = ("wood", WOOD[c])
    if key == ("punch", "Side", 0):            # the sword lies across the waist: fill it in
        for x in range(64):
            ys = [y for xx, y in skin if xx == x]
            for y in range(min(ys, default=0), max(ys, default=0)):
                if 34 <= y <= 41 and (x, y) not in skin:
                    skin[(x, y)] = 0 if y > 38 else 1
    # what the tool hides of the body: fill small gaps between body pixels
    for (x, y) in [p for p in px if p not in skin and (p in tool or key[0] in WITH_TOOL) and p not in face]:
        if any((x, y - i) in skin for i in range(1, 4)) and any((x, y + i) in skin for i in range(1, 4)) \
                and (x, y) in tool:
            skin[(x, y)] = 1
    floor = max(y for x, y in skin)
    neck = (32 + dx, 32 + dy)
    hip = max(floor - 8, min(neck[1] + 7, floor - 5))
    if key[0] == "fall" and key[2] == 3:      # lying down: the legs are behind
        legs = {p for p in skin if p[0] < neck[0] - 9}
        shoes = {p for p in skin if p[0] < neck[0] - 15}
    else:
        legs = set(spread([p for p in skin if p[1] >= floor - 1], {p for p in skin if p[1] >= hip}, AROUND4))
        lifted = {p for p in skin if p not in legs and p[1] >= hip + 1 and abs(p[0] - neck[0]) < (6 if key[1] != "Side" else 4)}
        if key[0] in ("walk", "run", "idle", "hurt"):
            legs |= lifted
        shoes = {p for p in legs if p[1] >= floor - 2}
        for p in legs - shoes:                 # the raised foot in a step
            below = [q for q in legs if q[0] in (p[0], p[0] - 1, p[0] + 1) and q[1] > p[1]]
            if not below or max(q[1] for q in below) <= p[1] + 1:
                shoes.add(p)
    rest = {p for p in skin if p not in legs}
    far = spread([p for p in rest if abs(p[0] - neck[0]) <= 4 and p[1] <= neck[1] + 1], rest, AROUND8)
    hands, centres = set(), []
    for _ in range(2):
        tips = [(far.get(p, 6), p) for p in rest if far.get(p, 6) >= 6
                and not (p[1] >= hip - 3 and abs(p[0] - neck[0]) <= 3)
                and all(abs(p[0] - c[0]) + abs(p[1] - c[1]) > 6 for c in centres)
                and not (key[0] in WITH_TOOL and key[1] == "Side" and key[2] and p[0] < neck[0])]
        if not tips:
            break
        reach = max(tips)[0]
        ends = [p for f, p in tips if f == reach]
        tip = min(ends, key=lambda p: sum(abs(p[0] - q[0]) + abs(p[1] - q[1]) for q in ends))
        near = {p for p in rest if abs(p[0] - tip[0]) <= 2 and abs(p[1] - tip[1]) <= 2 and far.get(p, 6) >= reach - 2}
        hands |= near
        centres.append(tip)
    out = {}
    for p, shade in skin.items():
        if p in shoes:
            out[p] = ("boots", shade)
        elif p in legs:
            out[p] = ("legs", shade)
        elif p in hands:
            out[p] = ("skin", shade)
        elif p[1] in (hip - 1,) and abs(p[0] - neck[0]) <= 4 and key[0] != "fall":
            out[p] = ("belt", shade)
        else:
            out[p] = ("shirt", shade)
    for p, c in px.items():
        if c == BLACK and p not in face and p not in out:
            if any((p[0] + i, p[1] + j) in skin for i, j in AROUND4):
                out[p] = ("line", 0)
    if over:
        for p in face - same:
            if px.get(p) == BLACK and any((p[0] + i, p[1] + j) in skin for i, j in AROUND4):
                out[p] = ("line", 0)
    body = set(out)
    for p, c in px.items():                     # the tool's own outline
        if c == BLACK and p not in body and p not in face and any((p[0] + i, p[1] + j) in tool for i, j in AROUND8):
            tool[p] = ("line", 0)
    if key[0] not in WITH_TOOL:
        tool = {}
    return out, tool, neck, hip, centres


def skirt_of(out, hip):
    """A skirt over the top of the legs, as wide as the stride."""
    legs = [p for p, v in out.items() if v[0] in ("legs", "boots") or (v[0] == "line" and p[1] >= hip)]
    skirt = {}
    for row in range(5):
        y = hip + row
        xs = [x for x, yy in legs if yy == y]
        if not xs:
            break
        grow = (0, 0, 1, 1, 1)[row]
        a, b = min(xs) - grow, max(xs) + grow
        for x in range(a, b + 1):
            held = out.get((x, y), ("", 0))[0]
            if held in ("skin", "shirt"):
                continue
            edge = x in (a, b) or row == 4
            skirt[(x, y)] = ("line", 0) if edge else ("skirt", 0 if x > b - 3 or (x - a) % 4 == 3 else (2 if row == 3 else 1))
    return skirt


def text_cells(names, art, w, h, keys, rows):
    sheet = Image.new("RGBA", (w * 3, h * rows * len(names)))
    for i, name in enumerate(names):
        for layer in range(rows):
            for col in range(3):
                pic = art[name][layer][col] if rows > 1 else art[name][col]
                for y, line in enumerate(pic):
                    for x, ch in enumerate(line):
                        if ch in keys:
                            sheet.putpixel((col * w + x, (i * rows + layer) * h + y), keys[ch])
    return sheet


def main(source):
    sheet = read_pack(source)
    heads = {}
    for way in DIRS:
        first = pixels(sheet("Idle_Base/Idle", way).crop((0, 0, 64, 64)))
        heads[way] = {p: c for p, c in first.items() if p[1] <= 31}
    count = sum(len(f) for _, _, f in POSES)
    body = Image.new("RGBA", (count * CELL, 3 * CELL))
    tool_count = sum(len(f) for n, _, f in POSES if n in WITH_TOOL)
    tools = Image.new("RGBA", (tool_count * 64, 3 * 64 * len(MATERIALS)))
    places = {"poses": {}, "head": {w.lower(): [] for w in DIRS}, "hand": {w.lower(): [] for w in DIRS}}
    column = tool_column = 0
    for name, file, frames in POSES:
        places["poses"][name] = [column, len(frames)]
        for i, frame in enumerate(frames):
            for row, way in enumerate(DIRS):
                look = "Side" if name == "fall" else way
                px = pixels(sheet(file, look).crop((frame * 64, 0, frame * 64 + 64, 64)))
                at = find_head(px, heads[look])
                out, tool, neck, hip, hands = split(px, heads[look], at, (name, look, i))
                skirt = skirt_of(out, hip) if name != "fall" else {}
                face = {(x + at[0], y + at[1]) for x, y in heads[look]}
                for p in set(out) | set(skirt):
                    x, y = column * CELL + p[0] - LEFT, row * CELL + p[1] - TOP
                    if not (0 <= p[0] - LEFT < CELL and 0 <= p[1] - TOP < CELL):
                        continue
                    codes = []
                    for area, shade in (out.get(p, (None, 0)), skirt.get(p, out.get(p, (None, 0)))):
                        code = 0 if area is None else AREAS.index(area) * 4 + shade + 1
                        codes.append(code + FRONT if code and p in face else code)
                    chest = 0
                    cx, cy = p[0] - neck[0] + 4, p[1] - neck[1]
                    if out.get(p, ("",))[0] in ("shirt", "belt") and 0 <= cx < 8 and 0 <= cy < 9:
                        chest = 1 + cy * 8 + cx
                    body.putpixel((x, y), (codes[0], codes[1], chest, 255))
                for m, ramp in enumerate(MATERIALS):
                    for p, (part, shade) in tool.items():
                        colour = INK if part == "line" else (HANDLE[shade] if part == "wood" else ramp[shade])
                        tools.putpixel((tool_column * 64 + p[0], (m * 3 + row) * 64 + p[1]), colour + (255,))
                places["head"][way.lower()].append(list(at))
                right = (max if look != "Down" else min)(hands) if hands else (neck[0], hip)
                places["hand"][way.lower()].append([right[0] - 32, right[1] - 32])
            column += 1
            if name in WITH_TOOL:
                tool_column += 1
    os.makedirs(OUT, exist_ok=True)
    body.save(os.path.join(OUT, "body.png"))
    tools.save(os.path.join(OUT, "tools.png"))
    grey = {"#": (0, 0, 0, 255), "d": (64, 64, 64, 255), "b": (128, 128, 128, 255), "l": (192, 192, 192, 255),
            "r": (255, 0, 0, 255), "e": (0, 0, 255, 255), "E": (0, 0, 128, 255), "w": (255, 255, 255, 255),
            "t": (0, 255, 0, 255), "T": (0, 128, 0, 255), "p": (255, 0, 255, 255), "m": (128, 0, 0, 255)}
    places["heads"] = list(HEADS)
    places["chests"] = list(CHESTS)
    text_cells(list(HEADS), HEADS, 21, 26, grey, 2).save(os.path.join(OUT, "heads.png"))
    text_cells(list(CHESTS), CHESTS, 8, 9, grey, 1).save(os.path.join(OUT, "chests.png"))
    text_cells(["shield"], {"shield": SHIELD}, 11, 13, grey, 1).save(os.path.join(OUT, "shield.png"))
    with open(os.path.join(ROOT, "data", "character_poses.json"), "w", newline="\n") as file:
        text = json.dumps(places, separators=(", ", ": "))
        file.write(text.replace('"head": {', '\n"head": {').replace('"hand": {', '\n"hand": {')
                   .replace('"heads":', '\n"heads":').replace("]], ", "]],\n") + "\n")


if __name__ == "__main__":
    main(sys.argv[1])
