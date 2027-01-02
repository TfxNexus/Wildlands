"""Builds the playable character from the free Pixel Crawler pack by Anokolisa (see CREDITS.md),
with our own faces, hair, helmets and clothes on top.

    python tools/draw_character.py path/to/the/pack.zip      (or the unpacked folder)
    python tools/draw_character.py                           only heads and chests (character_parts.py)

Writes in assets/art/character/ (cells are POSES wide, rows are down, side, up):
  body.png    48 px cells. Not a picture: each pixel says WHICH PART of the character it is.
              red = area code (see AREAS), green = the same with a skirt on, blue = place on the chest
  tools.png   64 px cells, the swinging poses only: 11 materials x 3 rows for axe, pickaxe, sword
  shovel.png  64 px cells, the digging pose only: 4 steps x 3 rows, without the pixels under the hands
  heads.png   21 x 26 cells: faces, hair and helmets, 3 columns (down, side, up); two rows
              for each style: in front of the body, behind it
  chests.png  8 x 9 cells: collars, buttons, belts. One row per style, 3 columns
and data/character_poses.json: where the head, the hand with the item and the shield are in every pose.
The shields and what you hold come from draw_held.py.
character_art.gd puts them together with the colours in data/characters.json.
"""
import io
import json
import os
import sys
import zipfile
from collections import deque

from PIL import Image

from character_parts import CHESTS, HEADS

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
         ("pick", "Collect_Base/Collect", (1, 3, 5)), ("cheer", "Collect_Base/Collect", (7,)),
         ("hurt", "Hit_Base/Hit", (1,)), ("fish", "Fishing_Base/Fishing", (0, 5)),
         # from here on the arms are ours (ARMS): the pack's "carry" bodies have theirs up, out of the way
         ("hold", "Carry_Idle/Carry_Idle", range(4)), ("holdwalk", "Carry_Walk/Carry_Walk", range(6)),
         ("holdrun", "Carry_Run/Carry_Run", range(6)),
         ("guard", "Carry_Idle/Carry_Idle", range(4)), ("guardwalk", "Carry_Walk/Carry_Walk", range(6)),
         ("aim", "Carry_Idle/Carry_Idle", (0, 0, 0)), ("aimwalk", "Carry_Walk/Carry_Walk", tuple(range(6)) * 3),
         ("eat", "Carry_Idle/Carry_Idle", (0, 0, 0)),
         ("dig", "Carry_Idle/Carry_Idle", (0, 0, 0, 0)), ("fill", "Carry_Idle/Carry_Idle", (0, 0, 0)),
         # the pack's own arms: something big on top of the head
         ("carry", "Carry_Idle/Carry_Idle", range(4)), ("carrywalk", "Carry_Walk/Carry_Walk", range(6)),
         ("carryrun", "Carry_Run/Carry_Run", range(6)),
         ("fall", "Death_Base/Death", (1, 3, 5, 7))]
WITH_TOOL = ("chop", "mine", "punch")
AREAS = ("line", "skin", "shirt", "legs", "boots", "belt", "skirt")   # code = area * 4 + shade + 1
FRONT = 128                          # added to the code of an arm in front of the face
# poses with an arm in front of the face (elsewhere a difference there is only a blink)
ARM_OVER_FACE = {("mine", "Side", 0), ("mine", "Up", 0), ("mine", "Up", 2), ("mine", "Up", 3),
                 ("cheer", "Down", 0), ("cheer", "Side", 0),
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
    ("4a2a78", "7a48b8", "b48cf0", "f0e0ff"),    # the king's blade
    ("70401e", "a0642f", "c98d52", "ecc592"),    # bronze
    ("3a4a6c", "5a7098", "88a0c4", "c8daf0"),    # steel
    ("8a88a8", "b6b6d0", "dcdcee", "ffffff"),    # silver
    ("125250", "24897e", "58c8b0", "c4fae2"),    # adamant
    ("451d70", "7434a8", "ab62d8", "ecb8fc"))]   # nightsteel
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


def split(px, head, at, key, over=False):
    """-> {pixel: (area, shade)}, {pixel: (part, shade)} of the tool, neck, hip"""
    dx, dy = at
    face = {(x + dx, y + dy) for x, y in head}
    over = over or key in ARM_OVER_FACE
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


OURS = ("hold", "holdwalk", "holdrun", "guard", "guardwalk", "aim", "aimwalk", "eat", "dig", "fill")
# how far the knees bend and the back leans forward (side view) in each step
BEND = {"dig": ((0, -1), (2, 2), (3, 2), (1, 0)), "fill": ((3, 1), (4, 2), (1, 0))}
# the shovel from its grip to the tip of its blade, from the neck, in each step
SHOVEL = {"Down": (((4, -2), (-4, 13)), ((3, 1), (-3, 17)), ((2, 3), (-2, 18)), ((6, 2), (-9, 10))),
          "Side": (((-5, 0), (8, 12)), ((0, 0), (11, 15)), ((1, 2), (11, 16)), ((-5, 8), (13, 5))),
          "Up": (((6, 9), (9, -9)), ((6, 6), (10, -13)), ((5, 5), (10, -14)), ((5, 9), (13, -7)))}
SHOVEL_GRIP = [rgb("7c1f2c"), rgb("c23a3a")]
SHOVEL_WOOD, SHOVEL_IRON = [rgb(c) for c in ("5e3820", "ae7845", "d8a66a")], [rgb(c) for c in ("68728e", "9aa6bc", "ced8e4")]
SOIL = [rgb(c) for c in ("614026", "835a35", "a07446")]
GRIP, LOW = 0.12, 0.5                # where the hands are along it
SWING = {"holdwalk": (-5, -3, 0, 2, 0, -3), "guardwalk": (-6, -5, -4, -4, -4, -5), "holdrun": (-6, -3, 1, 3, 1, -3)}
BOB = (0, 0, -1, 0, 0, -1)


def arms_of(name, way, i):
    """Our own arms, from the neck: [(points from shoulder to hand, shade, in front of the
    body)], then where the item is held, then the shield: (middle, view, behind the body)."""
    bob = BOB[i % 6] if name.endswith(("walk", "run")) else 0
    if name.startswith("hold"):
        if way == "Down":
            return ([((-4, 2), (-6, 5), (-6, 8 + bob)), 1, True], [((3, 2), (5, 5), (5, 8 - bob)), 1, True]), (-6, 8 + bob), ((7, 7 - bob), 0, False)
        if way == "Up":
            return ([((-4, 2), (-6, 5), (-6, 8 - bob)), 1, True], [((3, 2), (5, 5), (5, 8 + bob)), 1, True]), (5, 8 + bob), ((-8, 7 - bob), 2, True)
        x = SWING.get(name, (-5,) * 6)[i]
        return ([((1, 2), (4, 5), (6, 7 + bob)), 0, False], [((-2, 2), (x // 2 - 2, 5), (x, 8 - abs(x) // 5)), 1, True]), (6, 7 + bob), ((x + 1, 7), 0, False)
    if name.startswith("guard"):
        if way == "Down":      # the elbow sticks out behind the raised shield
            return ([((-4, 2), (-6, 5), (-6, 8 + bob)), 1, True], [((3, 2), (8, 5), (8, 6), (4, 5)), 1, True]), (-6, 8 + bob), ((1, 5), 0, False)
        if way == "Up":
            return ([((-4, 2), (-8, 4), (-8, 2)), 1, True], [((3, 2), (5, 5), (5, 8 + bob)), 1, True]), (5, 8 + bob), ((-7, 1), 2, True)
        x = SWING.get(name, (-6,) * 6)[i]
        return ([((-1, 2), (-4, 5), (x, 7)), 0, False], [((-1, 2), (2, 5), (7, 4)), 1, True]), (x, 7), ((10, 4), 1, True)
    if name.startswith("aim"):  # three steps: the string further back in each
        step = i if name == "aim" else i // 6
        if way == "Down":
            return ([((3, 2), (5, 6), (0, 11)), 1, True], [((-4, 2), (-7, 4), (-1, (6, 4, 2)[step])), 1, True]), (0, 11), None
        if way == "Up":
            return ([((-4, 2), (-8, -1), (-6, -7)), 1, False], [((3, 2), (7, 0), (6, -4 + step)), 1, False]), (0, -17), None
        return ([((1, 2), (5, 4), (9, 5)), 0, False], [((-2, 2), (-6, 4), ((4, 2, -1)[step], 5)), 1, True]), (9, 5), None
    if name == "dig":           # both hands on the shovel
        (ax, ay), (bx, by) = SHOVEL[way][i]
        grip, low = [(round(ax + (bx - ax) * t), round(ay + (by - ay) * t) + 1) for t in (GRIP, LOW)]
        if way == "Side":
            return ([((1, 2), ((low[0] + 3) // 2, low[1]), low), 0, False], [((-2, 2), ((grip[0] - 5) // 2, 5), grip), 1, True]), low, None
        if way == "Up":
            return ([((-4, 2), (0, 5), low), 1, False], [((3, 2), (7, 5), grip), 1, True]), low, None
        return ([((-4, 2), (-6, 5), low), 1, True], [((3, 2), (6, 3), grip), 1, True]), low, None
    if name == "fill":          # down to the water with the waterskin
        if way == "Down":
            return ([((-4, 2), (-5, 6), (-3, (10, 11, 7)[i])), 1, True], [((3, 2), (5, 5), (4, 8)), 1, True]), (-3, (10, 11, 7)[i]), None
        if way == "Up":
            return ([((-4, 2), (-6, 5), (-5, 7)), 1, True], [((3, 2), (6, 3), (6, (1, 0, 4)[i])), 1, False]), (6, (1, 0, 4)[i]), None
        at = ((9, 9), (10, 10), (7, 6))[i]
        return ([((1, 2), (5, 5), at), 0, True], [((-2, 2), (-3, 5), (-1, 8)), 1, True]), at, None
    # eat: the hand comes up to the mouth, or beside it to tip a bottle
    down, side = ((-5, 7), (-3, 3), (-9, -1))[i], ((7, 6), (7, 2), (12, -1))[i]
    if way == "Down":
        return ([((-4, 2), (-7, 6), down), 1, True], [((3, 2), (5, 5), (5, 8)), 1, True]), down, ((7, 7), 0, False)
    if way == "Up":
        return ([((-4, 2), (-6, 5), (-6, 8)), 1, True], [((3, 2), (6, 4), (4, 1)), 1, False]), (4, 1), ((-8, 7), 2, True)
    return ([((1, 2), (4, 6), side), 0, True], [((-2, 2), (-4, 5), (-5, 8)), 1, True]), side, ((-4, 7), 0, False)


def bent(px, down, lean):
    """The knees bend: everything above them moves down and forward."""
    knee = max(y for x, y in px) - 4
    out = {p: c for p, c in px.items() if p[1] > knee}
    out.update({(x + lean, y + down): c for (x, y), c in px.items() if y <= knee})
    return out


def shovel_of(way, step, neck, floor, hands):
    """The shovel's pixels in a step of digging. The blade goes into the ground in the middle two."""
    (ax, ay), (bx, by) = [(neck[0] + x, neck[1] + y) for x, y in SHOVEL[way][step]]
    long = ((bx - ax) ** 2 + (by - ay) ** 2) ** 0.5
    ux, uy = (bx - ax) / long, (by - ay) / long
    core = {}
    for x in range(64):
        for y in range(64):
            along, across = (x - ax) * ux + (y - ay) * uy, (x - ax) * -uy + (y - ay) * ux
            left = long - along
            if -1 <= along <= 0.8 and abs(across) <= 2.4:
                core[(x, y)] = SHOVEL_GRIP[0 if across > 0.5 else 1]
            elif 0 < along and left > 7 and abs(across) <= 0.75:
                core[(x, y)] = SHOVEL_WOOD[2 if across * (1 if ux >= 0 else -1) < 0.1 else 1]
            elif 0 <= left <= 7 and abs(across) <= min(3.1, 0.6 + left * 0.9):
                step_edge = left > 6                               # where the foot pushes
                core[(x, y)] = SHOVEL_IRON[2 if step_edge or abs(across) < 0.6 else 0 if across < -1.2 else 1]
            if step == 3 and 0.5 <= left <= 6 and (across if way != "Side" else across + 1.5) ** 2 / 9 + (left - 3.2) ** 2 / 7 < 0.9:
                core[(x, y)] = SOIL[(x * 5 + y * 3) % 7 % 3]       # a load of earth
    if step in (1, 2):                                             # stuck in the ground
        if way == "Up":
            core = {p: c for p, c in core.items() if (p[0] - ax) * ux + (p[1] - ay) * uy < long - 1 - step}
        else:
            core = {p: c for p, c in core.items() if p[1] <= floor + (1 if way == "Down" else 0) + 1 - step}
    out = dict(core)
    for x, y in core:
        for i, j in AROUND4:
            if (x + i, y + j) not in core:
                out[(x + i, y + j)] = INK
    fists = {(x + i, y + j) for x, y in hands for i in (-1, 0, 1) for j in (-2, -1, 0)}
    return {p: c for p, c in out.items() if p not in fists}


def without_arms(px, face):
    """A "carry" body with the raised arms taken off, and its shoulders closed."""
    top = max(y for x, y in face)
    out = {p: c for p, c in px.items() if p in face or p[1] > top}
    for (x, y), c in list(out.items()):
        if c != BLACK and (x, y) not in face:
            for i, j in AROUND4:
                if (x + i, y + j) not in out and y + j > top - 1:
                    out[(x + i, y + j)] = BLACK
    return out


def add_arm(out, skirt, face, neck, arm):
    """Draws an arm two pixels wide with a hand and an outline. Returns its pixels."""
    points, shade, front = arm
    points = [(neck[0] + x, neck[1] + y) for x, y in points]
    sleeve, fist = set(), set()
    for (x0, y0), (x1, y1) in zip(points, points[1:]):
        n = max(abs(x1 - x0), abs(y1 - y0), 1)
        for k in range(n + 1):
            x, y = round(x0 + (x1 - x0) * k / n), round(y0 + (y1 - y0) * k / n)
            sleeve |= {(x + i, y + j) for i in (-1, 0) for j in (-1, 0)}
    hx, hy = points[-1]
    fist = {(hx + i, hy + j) for i in (-1, 0, 1) for j in (-2, -1, 0)} - {(hx + 1, hy)}
    arm_pixels = sleeve | fist
    new = {}
    for p in arm_pixels:
        new[p] = ("skin", min(2, shade + (1 if shade and p == (hx - 1, hy - 2) else 0))) if p in fist else \
            ("shirt", shade if (p[0] + 1, p[1]) in arm_pixels or not shade else shade)
    for (x, y) in arm_pixels:
        for i, j in AROUND4:
            p = (x + i, y + j)
            joint = abs(p[0] - points[0][0]) + abs(p[1] - points[0][1]) <= 3 and p in out
            if p not in arm_pixels and not joint:
                new[p] = ("line", 0)
    done = set()
    for p, v in new.items():
        if not front and (p in out or p in skirt or p in face):
            continue
        if front and v[0] == "line" and out.get(p, ("",))[0] == "skin":
            continue                           # don't cut into the other hand
        out[p] = v
        skirt.pop(p, None)
        done.add(p)
    return done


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
    shovel = Image.new("RGBA", (4 * 64, 3 * 64))
    places = {"poses": {}, "head": {w.lower(): [] for w in DIRS}, "hand": {w.lower(): [] for w in DIRS},
              "shield": {w.lower(): [] for w in DIRS}}
    column = tool_column = 0
    for name, file, frames in POSES:
        places["poses"][name] = [column, len(frames)]
        for i, frame in enumerate(frames):
            for row, way in enumerate(DIRS):
                look = "Side" if name == "fall" else way
                px = pixels(sheet(file, look).crop((frame * 64, 0, frame * 64 + 64, 64)))
                if name in BEND:
                    px = bent(px, BEND[name][i][0], BEND[name][i][1] if way == "Side" else 0)
                at = find_head(px, heads[look])
                face = {(x + at[0], y + at[1]) for x, y in heads[look]}
                if name in OURS:
                    px = without_arms(px, face)
                carry = name.startswith("carry")
                key = (name if name not in OURS and not carry else "walk" if name.endswith("walk") else "run" if name.endswith("run") else "idle", look, i)
                out, tool, neck, hip, hands = split(px, heads[look], at, key, carry)
                skirt = skirt_of(out, hip) if name != "fall" else {}
                armed, held, shield = set(), None, None
                if name in OURS:
                    out = {p: ("shirt", v[1]) if v[0] == "skin" else v for p, v in out.items()}
                    arms, held, shield = arms_of(name, way, i)
                    for arm in arms:
                        armed |= add_arm(out, skirt, face, neck, arm)
                    if name == "dig":
                        fists = [(neck[0] + arm[0][-1][0], neck[1] + arm[0][-1][1]) for arm in arms if arm[2]]
                        for p, colour in shovel_of(way, i, neck, max(y for x, y in px), fists).items():
                            if 0 <= p[0] < 64 and 0 <= p[1] < 64:
                                shovel.putpixel((i * 64 + p[0], row * 64 + p[1]), colour + (255,))
                elif carry:                    # the middle of the thing, resting on the head and hands
                    held = (0, min(y for x, y in face) - neck[1] - 5)
                elif name != "fall":           # on the arm, never lower than the feet
                    x, y = {"Down": (6, 7), "Side": (-3, 7), "Up": (-7, 7)}[way]
                    shield = ((x, min(y, 9 - at[1])), 2 if way == "Up" else 0, way == "Up")
                for p in set(out) | set(skirt):
                    x, y = column * CELL + p[0] - LEFT, row * CELL + p[1] - TOP
                    if not (0 <= p[0] - LEFT < CELL and 0 <= p[1] - TOP < CELL):
                        continue
                    codes = []
                    for area, shade in (out.get(p, (None, 0)), skirt.get(p, out.get(p, (None, 0)))):
                        code = 0 if area is None else AREAS.index(area) * 4 + shade + 1
                        codes.append(code + FRONT if code and (p in face or (carry and p[1] < neck[1])) else code)
                    chest = 0
                    cx, cy = p[0] - neck[0] + 4, p[1] - neck[1]
                    if p not in armed and out.get(p, ("",))[0] in ("shirt", "belt") and 0 <= cx < 8 and 0 <= cy < 9:
                        chest = 1 + cy * 8 + cx
                    body.putpixel((x, y), (codes[0], codes[1], chest, 255))
                for m, ramp in enumerate(MATERIALS):
                    for p, (part, shade) in tool.items():
                        colour = INK if part == "line" else (HANDLE[shade] if part == "wood" else ramp[shade])
                        tools.putpixel((tool_column * 64 + p[0], (m * 3 + row) * 64 + p[1]), colour + (255,))
                places["head"][way.lower()].append(list(at))
                right = (max if look != "Down" else min)(hands) if hands else (neck[0], hip)
                if held:
                    right = (neck[0] + held[0], neck[1] + held[1])
                places["hand"][way.lower()].append([right[0] - 32, right[1] - 32])
                if shield:                     # middle x, y, view, behind the body
                    (x, y), view, behind = shield
                    places["shield"][way.lower()].append([neck[0] - 32 + x, neck[1] - 32 + y, view, int(behind)])
                else:                          # both hands are busy: it is put away
                    places["shield"][way.lower()].append([])
            column += 1
            if name in WITH_TOOL:
                tool_column += 1
    first = places["poses"]["eat"][0]          # at the chest, at the mouth, tipping a bottle
    places["poses"].update({"eat": [first, 2], "drink": [first, 3], "heal": [first, 1]})
    os.makedirs(OUT, exist_ok=True)
    body.save(os.path.join(OUT, "body.png"))
    shovel.save(os.path.join(OUT, "shovel.png"))
    tools.save(os.path.join(OUT, "tools.png"))
    save_parts(places)


def more_tools():
    """The rows of new MATERIALS in tools.png, from the last one that is there."""
    path = os.path.join(OUT, "tools.png")
    old = Image.open(path).convert("RGBA")
    there = old.height // 192
    if there >= len(MATERIALS):
        return
    sheet = Image.new("RGBA", (old.width, 192 * len(MATERIALS)))
    sheet.paste(old, (0, 0))
    last = old.crop((0, 192 * (there - 1), old.width, old.height))
    for m in range(there, len(MATERIALS)):
        new = dict(zip(MATERIALS[there - 1], MATERIALS[m]))
        row = last.copy()
        row.putdata([new.get(c[:3], c[:3]) + (c[3],) for c in last.get_flattened_data()])
        sheet.paste(row, (0, 192 * m))
    sheet.save(path)


def save_parts(places):
    """The hand-drawn heads and chests, and their names."""
    grey = {"#": (0, 0, 0, 255), "d": (64, 64, 64, 255), "b": (128, 128, 128, 255), "l": (192, 192, 192, 255),
            "r": (255, 0, 0, 255), "e": (0, 0, 255, 255), "E": (0, 0, 128, 255), "w": (255, 255, 255, 255),
            "t": (0, 255, 0, 255), "T": (0, 128, 0, 255), "p": (255, 0, 255, 255), "m": (128, 0, 0, 255)}
    places["heads"] = list(HEADS)
    places["chests"] = list(CHESTS)
    text_cells(list(HEADS), HEADS, 21, 26, grey, 2).save(os.path.join(OUT, "heads.png"))
    text_cells(list(CHESTS), CHESTS, 8, 9, grey, 1).save(os.path.join(OUT, "chests.png"))
    with open(os.path.join(ROOT, "data", "character_poses.json"), "w", newline="\n") as file:
        text = json.dumps(places, separators=(", ", ": "))
        file.write(text.replace('"head": {', '\n"head": {').replace('"hand": {', '\n"hand": {')
                   .replace('"shield": {', '\n"shield": {').replace('"heads":', '\n"heads":').replace("]], ", "]],\n") + "\n")


if __name__ == "__main__":
    if len(sys.argv) > 1:
        main(sys.argv[1])
    else:                                      # the parts typed in character_parts.py and new metals; needs no pack
        more_tools()
        with open(os.path.join(ROOT, "data", "character_poses.json")) as poses:
            save_parts(json.load(poses))
