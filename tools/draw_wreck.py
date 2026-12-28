"""The shipwreck: column 1 of assets/art/pack/structures.png (original art).
    python tools/draw_wreck.py       run it after import_art_17.py

A small trader driven onto the beach. You look down on the deck and along the near side;
the bow (left) is buried, the middle is torn open, the stern stands up with its cabin."""
import math
import os
import random

from PIL import Image

PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "art", "pack", "structures.png")
C = 96


def rgb(t):
    return tuple(int(t[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


WOOD = [rgb(c) for c in ("21130f", "3a2015", "54301c", "734426", "935e34", "b57f4a", "d6a86c")]
GREY = [rgb(c) for c in ("241c22", "3b3036", "554649", "6f5f5c", "8d7b70", "ac9a88", "cbbca4")]   # weathered deck
MOSS = [rgb(c) for c in ("1f3a2c", "2f5a3a", "4a7f46", "7aa858")]
SAIL = [rgb(c) for c in ("7d6f68", "a89a8a", "d2c6ae", "efe6d0")]
SAND = [rgb(c) for c in ("b48a58", "cfa56c", "e2c088", "f0d6a4")]
IRON = [rgb(c) for c in ("2b2e40", "565a6e", "9aa0b4")]
INK, VOID = rgb("1d1626"), rgb("120c14")
rng = random.Random(41)
ship = Image.new("RGBA", (C, C))
px = ship.load()


def put(x, y, c):
    if 0 <= x < C and 0 <= y < C:
        px[int(x), int(y)] = c


def u(x):
    return (x - 5) / 85.0


def near(x):        # the near rail
    return 60 - 7 * (1 - u(x)) ** 3 + 5 * math.sin(math.pi * u(x)) - 7 * max(0, u(x) - 0.55) * 1.6


def far(x):         # the far rail
    return near(x) - 15 * max(0.0, math.sin(math.pi * min(1, 0.06 + u(x) * 0.80))) ** 0.55


def bottom(x):
    lift = max(0.0, 0.22 - u(x)) / 0.22
    return 90 - 22 * lift ** 1.8


def in_hole(x, y):  # the torn side, jagged along the planks
    row = int((y - near(x)) // 4)
    jag = (3, -2, 2, -4, 1, -1, 3, 0)[row % 8]
    return 37 + jag * 0.8 + row * 0.7 < x < 58 - (2, -3, 1, 3, -2, 2, -1, 0)[row % 8] - row * 0.5 and y > near(x) + 2


def plank_shade(x, y, along, row, lit):
    """Brightness of one pixel of a plank: lit top edge, dark seam, joints, grain."""
    seed = random.Random(row * 977 + 3)
    joints = [seed.randrange(2, 30) + k * 27 for k in range(4)]
    tone = lit + seed.choice((-1, 0, 0, 0, 1)) * 0.6
    if any(along == j for j in joints):
        return tone - 2
    if any(along == j + 2 or along == j - 2 for j in joints) and y == 1:
        return tone - 2          # nails
    tone += (0.9, 0.2, -0.1, -1.7)[min(3, y)]
    if random.Random(row * 31 + along // 5).random() < 0.18 and y == 2:
        tone -= 0.8              # grain
    return tone


def pick(ramp, tone):
    return ramp[max(0, min(len(ramp) - 1, int(round(tone))))]


# --- deck, seen from above
for x in range(8, 88):
    for y in range(int(far(x)), int(near(x)) + 1):
        d = y - far(x)
        row = int(d // 4)
        px[x, y] = pick(GREY, plank_shade(x, int(d % 4), x, row + 40, 3.6 - (0.8 if d < 3 else 0)))
# the deck is torn open above the hole
for x in range(34, 62):
    for y in range(int(far(x)) + 4, int(near(x)) + 2):
        edge = 3 * math.sin(x * 1.7) + 2 * math.sin(x * 0.6)
        if y > far(x) + 6 + edge and 37 + (y % 4) < x < 59 - (y * 3 % 5):
            px[x, y] = VOID
# far bulwark
for x in range(8, 88):
    top = far(x)
    for k in range(-4, 1):
        put(x, int(top) + k, pick(WOOD, (4.6, 3.4, 2.4, 2.2, 1.2)[k + 4]))
    if x % 9 == 3:
        for k in range(-3, 1):
            put(x, int(top) + k, WOOD[1])
# --- near side
for x in range(5, 91):
    a, b = near(x), bottom(x)
    for y in range(int(a), int(b) + 1):
        d = y - a
        row = int(d // 4)
        depth = d / max(1.0, b - a)
        lit = 4.1 - 2.0 * depth - (0.9 if x > 82 else 0) - (0.7 if x < 11 else 0)
        c = pick(WOOD, plank_shade(x, int(d % 4), x, row, lit))
        if in_hole(x, y):
            c = VOID
        px[x, y] = c
    for k in range(-2, 2):       # the rail
        if not 40 < x < 55:
            put(x, int(a) + k, pick(WOOD, (6, 5, 4, 1)[k + 2]))
# inside the hole: the far planks, faint, and the ribs
for x in range(34, 62):
    for y in range(int(near(x)) - 8, 90):
        if px[x, y] == VOID:
            if y > 66 and (y + x // 7) % 5 == 0:
                px[x, y] = WOOD[0]
for i, rib in enumerate((39, 45, 51, 57)):
    lean = (-0.10, -0.04, 0.05, 0.10)[i]
    head = (57, 63, 55, 60)[i]
    for y in range(head, 90):
        x = rib + lean * (y - 70) + 1.6 * math.sin((y - head) / 34.0 * math.pi)
        for k in range(3):
            xx = int(x) + k
            if 0 <= xx < C and px[xx, y] in (VOID, WOOD[0]):
                px[xx, y] = (WOOD[5], WOOD[4], WOOD[2])[k] if y < 78 else (WOOD[4], WOOD[3], WOOD[1])[k]
    for k in range(3):
        put(int(rib + lean * (head - 70)) + k, head, WOOD[6])
# splintered plank ends around the hole
for y in range(62, 88):
    for x in range(30, 64):
        if px[x, y] == VOID and x > 0:
            if px[x - 1, y] in WOOD[2:] and not px[x - 1, y] in (WOOD[5],) and x < 45:
                px[x - 1, y] = WOOD[5] if (y - int(near(x))) % 4 < 2 else WOOD[1]
            elif px[x + 1, y] in WOOD[2:5] and x > 51:
                px[x + 1, y] = WOOD[1]
# --- stern cabin
for x in range(66, 91):
    roof = near(x) - 21 + (x - 66) * -0.12
    for y in range(int(roof) - 9, int(near(x)) - 1):
        d = y - roof
        if d < 0:                # its roof, seen from above
            if x > 67 - d * 0.3:
                px[x, y] = pick(GREY, plank_shade(x, int((d + 40) % 4), x + 7, int((d + 40) // 4), 4.0))
        else:
            tone = 4.0 - d / 14.0 - (1.0 if x > 86 else 0)
            px[x, y] = pick(WOOD, plank_shade(y, (x - 66) % 4, y, x // 4 + 80, tone))
    for k, t in enumerate((6, 5, 2)):
        put(x, int(roof) - 1 + k, WOOD[t])
    put(x, int(near(x)) - 3, WOOD[5]); put(x, int(near(x)) - 2, WOOD[2])
for wx in (71, 80):              # windows, one with a last pane of glass
    y0 = int(near(wx)) - 16
    for x in range(wx, wx + 6):
        for y in range(y0, y0 + 8):
            rim = x in (wx, wx + 5) or y in (y0, y0 + 7)
            px[x, y] = WOOD[6] if rim and (y == y0 or x == wx) else WOOD[1] if rim else VOID
    for y in range(y0 + 1, y0 + 7):
        px[wx + 2, y] = WOOD[2]
for x, y in ((74, 1), (75, 1), (74, 2)):
    px[x, int(near(71)) - 16 + y] = rgb("7fb0c8")
for x in range(67, 91, 5):       # railing on the roof
    roof = int(near(x) - 30 - (x - 66) * 0.12)
    if x == 77:
        continue                 # a post is missing
    for k in range(-5, 1):
        put(x, roof + k, WOOD[5]); put(x + 1, roof + k, WOOD[2])
for x in range(67, 91):
    roof = near(x) - 35 - (x - 66) * 0.12
    if not 74 < x < 79:
        put(x, int(roof), WOOD[6]); put(x, int(roof) + 1, WOOD[3])
# --- the snapped mast, leaning, with a torn sail on its yard
def beam(x0, y0, x1, y1, wide, ramp):
    n = int(max(abs(x1 - x0), abs(y1 - y0)))
    for i in range(n + 1):
        x, y = x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n
        for k in range(wide):
            tone = ramp[min(len(ramp) - 1, k * len(ramp) // wide)]
            if abs(y1 - y0) >= abs(x1 - x0):
                put(x + k, y, tone)
            else:
                put(x, y + k, tone)


for y in range(18, 42):          # the sail first, behind the mast
    left = 13 + (y - 18) * 0.10 + 1.5 * math.sin(y * 0.5)
    right = 45 - (y - 18) * 0.25 + 2 * math.sin(y * 0.9)
    for x in range(int(left), int(right)):
        ragged = 36 + 5 * math.sin(x * 0.55) + 3 * math.sin(x * 1.9)
        tear = (x - 23) ** 2 / 9.0 + (y - 29) ** 2 / 22.0 < 1 or (x - 37) ** 2 / 4.0 + (y - 25) ** 2 / 9.0 < 1
        if y > ragged or tear:
            continue
        fold = math.sin(x * 0.62 + y * 0.10)
        tone = 2 + (1 if fold > 0.45 else -1 if fold < -0.55 else 0) - (1 if y > ragged - 2 else 0)
        put(x, y, SAIL[max(0, min(3, tone))])
for x in range(13, 40):
    if px[x, 28][3] and x % 7 not in (0, 1):
        px[x, 28] = rgb("a8483c")   # a faded stripe
        px[x, 29] = rgb("8a3a34")
beam(29, 8, 25, 54, 4, [WOOD[5], WOOD[4], WOOD[3], WOOD[1]])
for x, y in ((29, 6), (30, 5), (32, 6), (29, 7), (30, 6), (30, 7), (32, 7), (31, 7)):
    put(x, y, WOOD[6])           # splinters where the top broke off
beam(10, 20, 47, 14, 2, [WOOD[5], WOOD[2]])
for y in (24, 38, 48):           # iron bands
    x = int(29 - (y - 8) * 4 / 46.0)
    for k in range(4):
        put(x + k, y, IRON[(2, 1, 1, 0)[k]])
def rope(x0, y0, x1, y1, sag):
    for i in range(61):
        t = i / 60.0
        x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t + sag * math.sin(math.pi * t)
        if 0 <= x < C and 0 <= y < C and (px[int(x), int(y)][3] == 0 or i % 3):
            put(x, y, rgb("8a6a44") if i % 4 else rgb("c8a470"))


rope(31, 11, 67, 23, 9)
rope(28, 14, 8, 50, 4)
# --- weed, barnacles
for _ in range(34):
    x, y = rng.randrange(7, 89), rng.randrange(74, 90)
    if px[x, y] in WOOD:
        long = rng.randrange(2, 5)
        for k in range(long):
            if y + k < C and px[x, y + k] in WOOD:
                px[x, y + k] = MOSS[max(0, 3 - k)] if rng.random() < 0.8 else MOSS[1]
for _ in range(16):
    x, y = rng.randrange(62, 88), rng.randrange(78, 88)
    if px[x, y] in WOOD:
        px[x, y] = rgb("d8d4c4")
        if px[x + 1, y] in WOOD:
            px[x + 1, y] = rgb("8f8f92")
# a frayed net over the rail
for i in range(12):
    for k in range(9 - abs(i - 6) // 2):
        if (i + k) % 3 == 0 or (i - k) % 3 == 0:
            put(12 + i, int(near(14)) + 1 + k, rgb("c8b48a") if k < 5 else rgb("8f7c5c"))

# --- the stern: its outline leans back at the top and curves in to the keel, and you see a
# strip of its back, turned away from the light
def stern(y):
    if y < 50:
        return 93.0 - max(0, y - 14) * 0.12            # the cabin leans back
    return 88.7 - 13.0 * ((y - 50) / 40.0) ** 2.3      # the hull curves in


BACK = 8
for y in range(12, 91):
    edge = stern(y)
    corner = edge - BACK * (1.0 if y < 50 else 1.0 - 0.55 * (y - 50) / 40.0)
    near_edge = [px[x, y] for x in range(int(corner) - 2, int(corner) + 1)]
    if y < 24 and not any(c[3] for c in near_edge):
        continue
    for x in range(int(corner), C):
        if x > edge:
            if x < 95:
                px[x, y] = (0, 0, 0, 0)
            continue
        if y < 24:
            continue                                    # the open railing on the roof
        if x <= corner + 1:
            px[x, y] = WOOD[6 if y < 50 else 5] if x < corner + 0.5 else WOOD[4]     # the corner post
            continue
        plank = int(y + (x - corner) * 0.5)             # planks run round the corner
        tone = (2.4, 1.9, 1.7, 0.6)[plank % 4] - (y - 24) / 90.0 - (0.5 if x > edge - 1.5 else 0)
        px[x, y] = pick(WOOD, tone)
for y, t in ((49, 5), (50, 4), (51, 1), (36, 4), (37, 1)):       # carved bands across the back
    for x in range(int(stern(y)) - BACK + 2, int(stern(y)) + 1):
        px[x, y + (x - int(stern(y)) + BACK) // 3] = WOOD[t]
for y in range(40, 46):                                 # its window, seen from the side
    for x in range(int(stern(y)) - 4, int(stern(y)) - 1):
        px[x, y] = VOID if y > 40 else WOOD[5]
for y in range(58, 92):                                 # the rudder, hanging from two iron pins
    x0 = int(stern(y)) + 1
    wide = 2 + (y - 58) // 9
    for x in range(x0, min(C - 1, x0 + wide)):
        px[x, y] = WOOD[(4, 3, 2, 2, 1, 1)[min(5, x - x0)]]
    if y in (63, 64, 76, 77):
        for x in range(x0 - 3, min(C - 1, x0 + 2)):
            px[x, y] = IRON[2 if y in (63, 76) else 0]
for dy, row in enumerate((".ii.", "ijji", "iyYi", "iYyi", "ijji", ".ii.")):      # the stern lantern
    for dx, ch in enumerate(row):
        if ch != ".":
            put(89 + dx, 8 + dy, {"i": IRON[0], "j": IRON[2], "y": rgb("d8b45c"), "Y": rgb("f4dc94")}[ch])
put(90, 14, IRON[1]); put(90, 15, IRON[1])

# --- outline, then sand, cargo and shadow
out = Image.new("RGBA", (C, C))
o = out.load()
for x in range(C):               # shadow on the ground
    for y in range(80, C):
        if ((x - 49) / 47.0) ** 2 + ((y - 89) / 5.5) ** 2 <= 1:
            o[x, y] = (20, 16, 30, 70)
for x in range(C):
    for y in range(C):
        if px[x, y][3] == 0 and any(0 <= x + a < C and 0 <= y + b < C and px[x + a, y + b][3]
                                    for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
            o[x, y] = INK
out.alpha_composite(ship)
o = out.load()
for x in range(2, 94):           # sand blown against the hull
    bank = 88 - 5 * math.exp(-((x - 12) / 9.0) ** 2) - 3.5 * math.exp(-((x - 49) / 9.0) ** 2) - 3 * math.exp(-((x - 82) / 8.0) ** 2) \
        + math.sin(x * 0.7) * 0.8
    low = 92 + 1.6 * math.sin(x * 0.33) - (2 if x < 5 or x > 90 else 0)
    for y in range(int(bank), min(C, int(low))):
        d = y - bank
        o[x, y] = SAND[3] if d < 1 else SAND[2] if d < 3 else SAND[1] if (x * 7 + y * 3) % 11 else SAND[0]


def stamp(rows, at, keys):
    for y, row in enumerate(rows):
        for x, k in enumerate(row):
            if k in keys and 0 <= at[0] + x < C and 0 <= at[1] + y < C:
                o[at[0] + x, at[1] + y] = keys[k]


KEYS = {"#": INK, "a": WOOD[1], "b": WOOD[2], "c": WOOD[3], "d": WOOD[4], "e": WOOD[5], "f": WOOD[6],
        "i": IRON[1], "j": IRON[2], "s": SAND[2], "S": SAND[3]}
stamp(["...#######..", "..#edededc#.", ".#ffeededcb#", ".#jjjjjiiii#", ".#eedddcccb#", ".#feddddccb#", ".#eedddcccb#",
       ".#jjjjjiiii#", "..#edddccb#.", "..SSssSsSs.."], (60, 83), KEYS)
stamp(["############", "#ffffffffeb#", "#fcbbbbbbdb#", "#fbecccccbb#", "#fbcecccdbb#", "#fbccecedbb#", "#fbcccdebbb#", "#ebbbbbbbba#",
       "#bbbbbbbbaa#", ".SsssSSsss.."], (17, 84), KEYS)
stamp(["..........##", "......####e#", "..####eeedd#", "##eeeeddcc##", "#eddccc###..", "######......"], (36, 88), KEYS)
sheet = Image.open(PATH).convert("RGBA")
sheet.paste(out, (C, 0))
sheet.save(PATH)
