"""Draws every creature: assets/art/creatures/<id>.png (original art).

    python tools/draw_creatures.py            all of them
    python tools/draw_creatures.py wolf       only these

Each creature is a small 3D figure of eggs and tubes. The figure is posed, looked at from
the front, the side and the back, and printed one pixel at a time with a few shades and a dark
outline. That way its four directions always match (the game mirrors the side for left).

Sheet: 3 rows (down, side, up) of square cells. Columns, the same for every creature:
0-1 idle, 2-7 walk, 8-9 wind-up, 10 strike, 11 hurt, 12-14 die. See Creature in creature.gd.
The feet stand at three quarters of the cell's height."""
import math
import os
import sys

import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "art", "creatures")
SLOPE = math.radians(35)              # how far the camera looks down
WIDER, SHORTER = 1.28, 0.72
LIGHT = np.array([-0.42, -0.74, 0.52])
STEPS = (-0.30, 0.18, 0.58, 0.86)     # where one shade ends and the next begins
COLUMNS = [("idle", 0.0), ("idle", 0.5)] + [("walk", i / 6.0) for i in range(6)] + \
          [("windup", 0.5), ("windup", 1.0), ("strike", 1.0), ("hurt", 1.0), ("die", 0.35), ("die", 0.75), ("die", 1.0)]

# outline, then dark to light
RAMPS = {
    "boar": "26161c 47261f 65302c 82452f 9c5a38 b87348", "mane": "191624 262539 33384f 444c66 58637d 6f7b92",
    "hoof": "191320 241b27 33262f 45333a 584349 6b5557", "snout": "3a1d22 6e3a35 965446 b87058 d08d70 e4ad8c",
    "wolf": "1f2233 39405a 535d7b 717d9a 939fb8 bcc7d8", "pale": "3a4258 7683a0 9fabc2 c3cddc dfe6ee f6f8fa",
    "wolfdark": "191b2a 272c40 394159 4c5671 626d89 7b87a1",
    "hare": "2b1a1b 52332c 76503f 957057 b18f70 cfb290", "cream": "4a3730 957a66 baa088 d6c2a6 eadcc4 f8f0e0",
    "earpink": "4a2428 8e4a4c b0686a c88886 dba6a0 ecc6be",
    "deer": "2e1a16 6a3c26 8a5030 a8683c c48650 e0ac74", "deerdark": "24161a 4a2c24 643c2c 7c4c34 966244 b07c58", "deerspot": "8a5a3a c49a6c dcb888 eed4aa f8e8c8 fff8e4",
    "mule": "241e26 4c4248 665a5e 807276 9c8e8c bcb0a8", "mulelight": "4a4244 8c8080 a89c96 c4b8ae dcd2c6 f0eadf",
    "sack": "3a2a20 7c6040 9c7c54 bc9a6a d4b888 ecd8ae", "blanket": "3a1420 7a2434 9c3440 bc4c4c d8745c f0a47c", "blanketblue": "1a2440 2c4470 3c5c90 5078ac 7098c4 a0c0dc",
    "goat": "38313a 80757a a89d98 cbc2b6 e4ddd0 f7f3ea", "horn": "2a2019 54402c 7a6040 9c8158 bca578 d8c79e",
    "hen": "34181a 6e3424 94482a b86434 d88a4c f4bc7c", "hentail": "1c1622 2c2834 3c3a4a 505264 6e7484 98a0ac", "henlight": "44241c 94562e b87840 d49c58 ecc080 fce4b0",
    "henwhite": "3c3844 9c98a4 bcb8bc dcd8d4 f2eee6 ffffff", "henwhitetail": "3c3844 8c8896 aca8b0 ccc8c8 e6e2da faf6f0",
    "henblack": "14121e 262636 36384c 4c5066 6c7288 989eb0", "henblacktail": "14121e 20283a 2c3e4c 3c5a60 5a7e7c 88aca0",
    "comb": "4a0c18 8c1c26 bc2c30 e04840 f4786a ffb8a8", "beak": "5a3414 a86820 d08c2c f0b444 fcd47c fff0c0", "chick": "6a4414 bc8420 e0ac30 f8d050 fce884 fff8c4",
    "goatbrown": "2a1a1a 5c3c2e 7c543c 9c7050 bc9270 dcb898",
    "slime": "26154a 45278c 5f3ab4 7e54d2 a07cea cbb2fa", "slimebelly": "26154a 6440b4 8560d2 a684e8 c4a8f6 e0d0ff",
    "spitter": "431c18 8a3e24 b45a2e d67c40 eca25c fac98c", "spitterbelly": "431c18 b05c34 d0783e e89a56 f6ba7a fddcac",
    "king": "2c1545 5a2590 7c38b0 a054c8 c47edc eab4f4", "kingbelly": "2c1545 7a3aac 9c56c4 ba78d8 d6a0ea f2ccfa",
    "gold": "4a2614 8a4e1a c07a20 e8a82e fcd45a fff2a8", "ruby": "3a0c1c 7c1a30 b02c42 d84c56 f07c78 ffc0b0",
    "scorpion": "2a1018 541c22 7c2e28 a4462e c86838 e89a54", "scorpionlight": "3a1a18 84442a a8623a c88450 e0a86c f4cc98",
    "sting": "1c1018 30182a 4a2438 6a3448 8c4c58 b0706c",
    "snake": "14281c 24482a 366a32 52903c 7ab44c b0d870", "snakebelly": "2c3420 7c7c44 a09c58 c0ba74 dcd696 f0ecc0",
    "snakeback": "181c14 2c3016 484a1e 666428 868238 a8a250",
    "crab": "40121c 7c2424 a83a2a d05a34 ec8448 fcb878", "crablight": "4a2420 a8603c c8804c e4a468 f4c890 fde6c0",
    "bat": "18122a 2e2148 463264 624a82 846aa2 aa92c2", "wing": "18122a 38204a 542e5e 744272 96608a b884a4",
    "spider": "140f1e 26203a 3a3252 52486e 70668c 948cac", "spiderleg": "140f1e 282038 40344e 5a4a64 78667e 988698",
    "mark": "3a0c1c 7c1a30 b02c42 d84c56 f07c78 ffc0b0",
    "greatboar": "1c1218 37202a 54303a 73424a 93595a b4786e", "greatmane": "17131f 2c1c2c 4c2230 742e34 a0443a c86a48",
    "ivory": "3e3028 86705a ae987a cebc9c e8dcc0 faf4e2", "scar": "3a1d22 8a4848 a85c58 c47870 dc988a ecb8a6",
    "shark": "1c2a3c 30465c 46627a 5f7f96 7f9eb0 a8c2cc", "turtleshell": "1c2a1c 2e4a2a 44683a 5f884a 82a75e aac67e",
    "shellrim": "2a2a1c 545030 787044 9c945c beb67a dcd6a0", "turtleskin": "1c3230 2f5a4c 46785e 649872 8cb68c b8d4ac",
    "jelly": "5a2a5c 944a86 b868a0 d68cb8 ecb4d0 fbdcea", "jellyarm": "5a2a5c 8a4884 a864a0 c484b8 dca8d0 f0cce4",
    "fishy": "16303e 27505e 3a7078 549090 7cb2aa b0d6c8", "tongue": "3a0c1c 8a2030 b43444 d85058 f07c78 ffb0a0",
}
RAMPS = {k: [tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) for c in v.split()] for k, v in RAMPS.items()}
WHITE, BLACK = (246, 246, 250), (22, 16, 30)


def turn(pitch=0.0, roll=0.0, yaw=0.0):
    """A rotation: nose up (pitch), onto its right side (roll), to its left (yaw). Radians."""
    cp, sp, cr, sr, cy, sy = math.cos(pitch), math.sin(pitch), math.cos(roll), math.sin(roll), math.cos(yaw), math.sin(yaw)
    p = np.array([[cp, 0, -sp], [0, 1, 0], [sp, 0, cp]])
    r = np.array([[1, 0, 0], [0, cr, -sr], [0, sr, cr]])
    y = np.array([[cy, -sy, 0], [sy, cy, 0], [0, 0, 1]])
    return y @ p @ r


class Figure:
    """Places are (forward, to its left, up) in pixels from the ground under its middle."""
    def __init__(self, way="side"):
        self.way = way
        self.stout = False
        self.eggs, self.marks = [], []
        self.spin, self.at = np.eye(3), np.zeros(3)

    def place(self, spin=None, at=(0, 0, 0), about=(0, 0, 0)):
        """Everything added from now on is turned by `spin` round `about`, then moved."""
        self.spin = np.eye(3) if spin is None else spin
        self.at = np.array(at, float) + np.array(about, float) - self.spin @ np.array(about, float)

    def egg(self, p, size, ramp, part="body", spin=None, tone=0.0, grain=0.0):
        size = (size,) * 3 if np.isscalar(size) else size
        axes = self.spin @ (np.eye(3) if spin is None else spin) @ np.diag(np.array(size, float))
        self.eggs.append((self.spin @ np.array(p, float) + self.at, axes, ramp, part, tone, grain))

    def tube(self, points, r0, r1, ramp, part="body", tone=0.0, grain=0.0, flat=1.0):
        points = [np.array(p, float) for p in points]
        total = sum(np.linalg.norm(b - a) for a, b in zip(points, points[1:])) or 1.0
        gone = 0.0
        for a, b in zip(points, points[1:]):
            long = np.linalg.norm(b - a)
            n = max(1, int(long / 0.45))
            for k in range(n + 1):
                r = r0 + (r1 - r0) * (gone + long * k / n) / total
                self.egg(a + (b - a) * k / n, (r, r * flat, r), ramp, part, tone=tone, grain=grain)
            gone += long

    def mark(self, p, pixels, deep=1.6):
        """Loose pixels, such as an eye: {(x, y): colour}, shown if nothing is in front."""
        self.marks.append((self.spin @ np.array(p, float) + self.at, pixels, deep))

    def eye(self, p, big=False, shut=False, glow=None):
        if shut:
            self.mark(p, {(0, 0): BLACK, (-1, 0): BLACK})
        elif glow:
            self.mark(p, {(0, 0): glow, (0, 1): glow} if big else {(0, 0): glow})
        else:
            self.mark(p, {(0, -1): WHITE, (0, 0): BLACK, (0, 1): BLACK} if big else {(0, -1): WHITE, (0, 0): BLACK})


def look(way, stout=False):
    c, s = math.cos(SLOPE), math.sin(SLOPE)
    wider, shorter = (WIDER, SHORTER) if stout else (1.0, 1.0)
    # from the front and the back a long animal is drawn wider and shorter, so its legs show
    ground = {"side": [[1, 0, 0], [0, -1, 0]], "down": [[0, wider, 0], [shorter, 0, 0]], "up": [[0, -wider, 0], [-shorter, 0, 0]]}[way]
    x, near = np.array(ground[0], float), np.array(ground[1], float)
    high = np.array([0, 0, 1.0])
    return np.array([x, -high * c + near * s, near * c + high * s])


def printed(figure, way, cell, water=False):
    """The figure as a picture from one side."""
    view = look(way, figure.stout)
    foot = np.array([cell / 2.0, cell * 0.75, 0.0])
    ys, xs = np.mgrid[0:cell, 0:cell] + 0.5
    depth = np.full((cell, cell), -1e9)
    tone = np.zeros((cell, cell), int)
    which = np.full((cell, cell), -1)
    height = np.zeros((cell, cell))
    light = LIGHT / np.linalg.norm(LIGHT)
    parts, ramps = {}, {}
    for number, (p, axes, ramp, part, bias, grain) in enumerate(figure.eggs):
        mid, a = view @ p + foot, view @ axes
        q = np.linalg.inv(a @ a.T + np.eye(3) * 1e-6)
        dx, dy = xs - mid[0], ys - mid[1]
        b = q[0, 2] * dx + q[1, 2] * dy
        k = q[0, 0] * dx * dx + 2 * q[0, 1] * dx * dy + q[1, 1] * dy * dy - 1
        root = b * b - q[2, 2] * k
        hit = root >= 0
        dz = (-b + np.sqrt(np.where(hit, root, 0))) / q[2, 2]
        z = mid[2] + dz
        nearer = hit & (z > depth)
        if not nearer.any():
            continue
        n = np.stack([q[0, 0] * dx + q[0, 1] * dy + q[0, 2] * dz, q[0, 1] * dx + q[1, 1] * dy + q[1, 2] * dz,
                      q[0, 2] * dx + q[1, 2] * dy + q[2, 2] * dz])
        n /= np.linalg.norm(n, axis=0) + 1e-9
        shine = n[0] * light[0] + n[1] * light[1] + n[2] * light[2] + bias
        if grain:                      # tufts that stay on the skin while it moves
            local = np.linalg.inv(a) @ np.stack([dx.ravel(), dy.ravel(), dz.ravel()])
            spot = np.floor(local * np.linalg.norm(axes, axis=0)[:, None] / np.array([[2.2], [1.6], [1.4]]))
            shine += grain * (np.sin(spot[0] * 12.9 + spot[1] * 78.2 + spot[2] * 37.7).reshape(cell, cell))
        shade = 1 + sum((shine > s).astype(int) for s in STEPS)
        back = np.linalg.inv(view) @ np.stack([(xs - foot[0]).ravel(), (ys - foot[1]).ravel(), z.ravel()])
        depth[nearer], tone[nearer] = z[nearer], shade[nearer]
        which[nearer] = number
        height[nearer] = back[2].reshape(cell, cell)[nearer]
    ramp_of = lambda y, x: RAMPS[figure.eggs[which[y, x]][2]]
    part_of = lambda y, x: figure.eggs[which[y, x]][3]
    out = np.zeros((cell, cell, 4), np.uint8)
    around = ((0, 1), (0, -1), (1, 0), (-1, 0))
    for y in range(cell):
        for x in range(cell):
            if which[y, x] < 0:
                beside = [(y + j, x + i) for i, j in around if 0 <= y + j < cell and 0 <= x + i < cell and which[y + j, x + i] >= 0]
                if beside and not water:
                    out[y, x] = ramp_of(*max(beside, key=lambda c: depth[c]))[0] + (255,)
                continue
            edge = False
            for i, j in around:        # a line where one part passes in front of another
                v, u = y + j, x + i
                if 0 <= v < cell and 0 <= u < cell and which[v, u] >= 0 and part_of(v, u) != part_of(y, x) and depth[v, u] > depth[y, x] + 1.1:
                    edge = True
            shade = tone[y, x]
            colour = ramp_of(y, x)[0 if edge and shade <= 3 else 1 if edge else shade]
            alpha = 255
            if water and height[y, x] < 0:     # under the surface: greener, fainter
                colour = tuple(int(c * 0.55 + w * 0.45) for c, w in zip(colour, (30, 86, 128)))
                alpha = 170 if height[y, x] > -4 else 125
            out[y, x] = tuple(colour) + (alpha,)
    for p, pixels, deep in figure.marks:
        at = view @ p + foot
        x, y = int(math.floor(at[0])), int(math.floor(at[1]))
        if not (0 <= x < cell and 0 <= y < cell) or depth[y, x] > at[2] + deep or which[y, x] < 0:
            continue
        for (i, j), colour in pixels.items():
            if 0 <= x + i < cell and 0 <= y + j < cell and which[y + j, x + i] >= 0:
                out[y + j, x + i] = colour + (255,)
    return Image.fromarray(out, "RGBA")


def wave(t, shift=0.0):
    return math.sin((t + shift) * math.tau)


def fall(f, state, t, height, width):
    """Dying: tips over onto its side. Returns True while it does."""
    if state == "die":
        if width:
            f.place(turn(roll=t * math.pi * 0.47), (0, 0, 0), (0, -width * 0.6, 0))
        else:                      # beetles and spiders end up on their backs
            f.place(turn(roll=t * math.pi * 0.92), (0, 0, 1.5 * t), (0, 0, 4))
    elif state == "hurt":
        f.place(turn(pitch=0.16), (-2.0, 0, 0.5))
    return state == "die"


# --- Animals on four legs -----------------------------------------------------------------
def four_legs(f, state, t, d):
    """d: chest and rump (forward, up, size), legs, neck, head and so on. See WOLF."""
    f.stout = True
    dead = fall(f, state, t, d["leg"], d["wide"])
    bob, lean, lunge = 0.0, 0.0, 0.0
    if state == "walk":
        bob = abs(wave(t)) * d.get("bob", 0.8)
    elif state == "idle":
        bob = -0.5 if t else 0.0
    elif state == "windup":
        lean, lunge = d.get("lean", -0.12) * t, -2.4 * t
    elif state == "strike":
        lean, lunge = d.get("dive", 0.05), 3.5
    base = f.spin, f.at.copy()
    leg = d["leg"]
    for i, (where, side, shift) in enumerate((("front", 1, 0.0), ("front", -1, 0.5), ("back", 1, 0.5), ("back", -1, 0.0))):
        top = d["chest"] if where == "front" else d["rump"]
        swing = lift = 0.0
        if state == "walk":
            swing = wave(t, shift) * d["stride"]
            lift = max(0.0, wave(t, shift + 0.25)) * 1.8
        elif state in ("windup", "strike"):
            swing = (1.6 if where == "front" else -1.0) * (1.0 if state == "windup" else 1.6)
            if state == "strike" and where == "front":
                lift = 1.6
        elif dead:
            swing = (1.8 if where == "front" else -1.8) * t
        x = top[0] + lunge * (0.4 if state == "windup" else 0.8)
        foot = (x + swing, side * d["wide"], lift + d["paw"] * 0.8)
        knee = (x + swing * 0.4 + (0.6 if where == "front" else -1.2), side * d["wide"], leg * 0.55 + lift * 0.6)
        hip = (x, side * d["wide"] * 0.85, leg + 1.0)
        name = where + str(side)
        far = 0.0
        f.tube([hip, knee], d["thigh"], d["shin"], d["coat"], name, tone=far)
        f.tube([knee, foot], d["shin"], d["shin"] * 0.9, d.get("sock", d["coat"]), name, tone=far - 0.1)
        f.egg((foot[0] + 0.5, foot[1], d["paw"] * 0.8 + lift), (d["paw"] * 1.2, d["paw"], d["paw"] * 0.8), d.get("toe", "hoof"), name)
    f.spin = base[0] @ turn(pitch=-lean if state == "strike" else -lean)
    f.at = base[1] + base[0] @ np.array([lunge, 0, bob])
    chest, rump = d["chest"], d["rump"]
    grain = d.get("grain", 0.12)
    f.egg((chest[0], 0, chest[1]), chest[2], d["coat"], grain=grain)
    f.egg((rump[0], 0, rump[1]), rump[2], d["coat"], grain=grain)
    mid = [(chest[i] + rump[i]) / 2.0 for i in (0, 1)]
    f.egg((mid[0], 0, mid[1]), (abs(chest[0] - rump[0]) * 0.75, min(chest[2][1], rump[2][1]) * 0.98, min(chest[2][2], rump[2][2]) * 0.96), d["coat"], grain=grain)
    if "belly" in d:
        f.egg((mid[0] + 1, 0, mid[1] - 1.4), (abs(chest[0] - rump[0]) * 0.8, min(chest[2][1], rump[2][1]) * 0.8, min(chest[2][2], rump[2][2]) * 0.8), d["belly"])
    # head: it dips or lifts by itself
    nod = {"idle": -0.4 if t else 0.0, "walk": wave(t, 0.1) * 0.5}.get(state, 0.0)
    hf, hh = d["head"]
    if state in ("windup", "strike"):
        extra = d["aim"][0 if state == "windup" else 1]
        k = t if state == "windup" else 1.0
        hf, hh = hf + extra[0] * k, hh + extra[1] * k
    hh += nod
    f.tube([(chest[0] + 1, 0, chest[1] + 1), (hf - 1, 0, hh - 0.5)], d["neck"][0], d["neck"][1], d.get("ruff", d["coat"]), "neck", grain=grain)
    return hf, hh, dead


def wolf(f, state, t):
    d = {"coat": "wolf", "sock": "wolf", "toe": "wolfdark", "ruff": "wolf", "leg": 8.0, "wide": 2.5, "stride": 3.2, "thigh": 2.0, "shin": 1.25, "paw": 1.4,
         "chest": (4.5, 11.0, (4.6, 3.9, 4.6)), "rump": (-5.0, 10.8, (4.2, 3.4, 3.9)), "neck": (3.6, 3.0), "head": (10.5, 17.0),
         "aim": ((-1.5, -3.5), (3.0, -2.5)), "lean": 0.14, "dive": -0.05, "grain": 0.10}
    x, h, dead = four_legs(f, state, t, d)
    wag = wave(t) * 1.5 if state == "walk" else (0.8 if state == "idle" and t else 0.0)
    droop = 4.0 if state in ("hurt", "die") else (-2.0 if state in ("windup", "strike") else 0.0)
    f.tube([(-8.5, 0, 12.0), (-12.0, wag * 0.6, 11.0 - droop * 0.4), (-15.0, wag, 9.5 - droop)], 1.7, 2.5, "wolf", "tail", grain=0.15)
    f.egg((-16.6, wag * 1.1, 8.8 - droop), (1.9, 1.7, 1.6), "pale", "tail")
    f.egg((3.6, 0, 14.5), (4.0, 2.6, 2.0), "wolfdark", grain=0.15)                # dark saddle
    f.egg((-3.0, 0, 13.6), (4.0, 2.2, 1.4), "wolfdark", grain=0.25)
    f.egg((7.6, 0, 11.4), (2.4, 2.9, 3.6), "pale", "neck")                       # chest fur
    f.egg((x, 0, h), (3.7, 3.7, 3.4), "wolf", "head", tone=0.12)
    for s in (1, -1):
        f.egg((x + 0.8, s * 2.6, h - 1.4), (2.4, 1.9, 1.9), "pale", "head")       # cheeks
        f.tube([(x - 0.9, s * 2.2, h + 2.4), (x - 1.5, s * 2.7, h + 6.0)], 1.7, 0.5, "wolfdark", "ear" + str(s))
        f.egg((x - 0.2, s * 2.25, h + 3.4), (0.7, 0.8, 1.5), "earpink", "ear" + str(s))
    gape = {"windup": 1.0 * t, "strike": 1.6}.get(state, 0.0)
    f.tube([(x + 2.5, 0, h - 0.8), (x + 6.4, 0, h - 1.2 + gape * 0.5)], 1.9, 1.3, "wolf", "snout", tone=0.2)
    f.tube([(x + 2.5, 0, h - 1.9 - gape), (x + 5.4, 0, h - 2.3 - gape * 1.4)], 1.5, 0.9, "pale", "jaw")
    f.egg((x + 7.4, 0, h - 0.6 + gape * 0.5), (0.9, 1.0, 0.9), "hoof", "nose")
    for s in (1, -1):
        if gape:
            f.mark((x + 5.6, s * 1.0, h - 2.2), {(0, 0): WHITE}, 3)
        f.eye((x + 2.7, s * 2.4, h + 0.9), shut=dead, glow=None if dead else (252, 212, 90))


def boar(f, state, t, great=False):
    coat, mane = ("greatboar", "greatmane") if great else ("boar", "mane")
    d = {"coat": coat, "sock": "hoof" if great else coat, "leg": 5.6, "wide": 3.2, "stride": 2.6, "thigh": 2.5, "shin": 1.5, "paw": 1.5,
         "chest": (3.8, 10.4, (6.0, 5.6, 6.4)), "rump": (-5.2, 9.4, (5.0, 4.7, 5.2)), "neck": (5.2, 4.2), "head": (9.6, 9.6),
         "aim": ((-1.5, -2.5), (2.6, 0.5)), "lean": 0.10, "dive": -0.06, "grain": 0.20}
    x, h, dead = four_legs(f, state, t, d)
    for k in range(9):                                                            # bristles along the back
        b = -7.5 + k * 1.9
        up = 14.4 + 2.6 * math.sin((k + 1.5) / 9.5 * math.pi)
        f.tube([(b, 0, up - 1.6), (b - 1.4, 0, up + (1.8 if k % 2 else 1.0) + (1.0 if great else 0.0))], 1.7, 0.5, mane, "mane")
    f.egg((x, 0, h), (4.6, 4.2, 4.2), coat, "head", grain=0.12)
    f.tube([(x + 2.6, 0, h - 1.0), (x + 6.0, 0, h - 2.0)], 2.9, 2.1, coat, "snout")
    f.egg((x + 7.4, 0, h - 2.1), (0.9, 2.0, 1.8), "snout", "nose")
    for s in (1, -1):
        f.mark((x + 8.3, s * 0.9, h - 2.0), {(0, 0): RAMPS["snout"][1]}, 2)
        f.tube([(x - 1.0, s * 3.2, h + 2.8), (x - 2.2, s * 4.6, h + 6.0)], 1.7, 0.5, coat, "ear" + str(s), tone=0.12)
        long = 1.5 if great else 1.0
        f.tube([(x + 5.0, s * 2.3, h - 2.9), (x + 6.2 + long, s * (3.4 + long * 0.4), h - 2.2), (x + 6.4 + long, s * (3.6 + long * 0.5), h + 0.6 * long)], 0.95, 0.55, "ivory", "tusk" + str(s))
        f.eye((x + 2.9, s * 3.1, h + 1.7), shut=dead, glow=(255, 112, 80) if great and not dead else None)
    swish = wave(t) if state == "walk" else 0.0
    f.tube([(-9.8, 0, 11.0), (-11.8, swish, 9.6), (-12.2, swish * 1.6, 7.4)], 0.8, 0.8, mane, "tail")
    if great:
        for a, b, c in ((-1.0, 5.3, 12.0), (1.0, 5.6, 11.0), (-6.0, 4.6, 10.6)):  # old scars
            for s in (1, -1):
                f.tube([(a, s * b * 0.98, c), (a + 1.6, s * b, c - 3.0)], 0.7, 0.5, "scar", "scar")


def goat(f, state, t, coat="goat"):
    d = {"coat": coat, "sock": "horn", "leg": 7.6, "wide": 2.6, "stride": 2.8, "thigh": 2.0, "shin": 1.2, "paw": 1.3,
         "chest": (4.0, 11.4, (4.6, 4.2, 4.9)), "rump": (-4.6, 11.0, (4.5, 4.0, 4.6)), "neck": (3.4, 2.6), "head": (9.6, 17.6),
         "aim": ((-1.8, -3.0), (2.2, -5.4)), "lean": -0.10, "dive": 0.05, "grain": 0.24}
    x, h, dead = four_legs(f, state, t, d)
    f.egg((x, 0, h), (3.0, 2.9, 3.1), coat, "head")
    f.tube([(x + 1.8, 0, h - 0.8), (x + 5.0, 0, h - 2.2)], 2.2, 1.6, coat, "snout")
    f.egg((x + 6.2, 0, h - 2.2), (0.8, 1.3, 1.1), "snout", "nose")
    f.tube([(x + 3.8, 0, h - 3.6), (x + 3.2, 0, h - 6.4)], 1.1, 0.5, "cream", "beard")
    for s in (1, -1):
        f.tube([(x + 0.2, s * 1.4, h + 2.6), (x - 1.6, s * 2.2, h + 6.2), (x - 4.8, s * 3.0, h + 6.6), (x - 6.4, s * 3.6, h + 3.8)], 1.5, 0.7, "horn", "horn" + str(s), grain=0.35)
        f.tube([(x - 1.0, s * 2.4, h + 0.9), (x - 1.8, s * 5.0, h + 0.1)], 1.1, 0.6, coat, "ear" + str(s), tone=-0.2)
        f.eye((x + 2.0, s * 2.3, h + 0.7), shut=dead)
    f.tube([(-8.8, 0, 13.4), (-10.6, 0, 14.8)], 1.3, 0.8, coat, "tail")


def deer(f, state, t, stag=False):
    """Slim, with long legs and a long neck; a stag is larger and has antlers."""
    d = {"coat": "deer", "sock": "deerdark", "leg": 10.0, "wide": 2.2, "stride": 4.2, "thigh": 1.8, "shin": 0.95, "paw": 1.1, "bob": 1.4,
         "chest": (4.6, 13.0, (4.0, 3.1, 4.1)), "rump": (-5.0, 13.0, (4.1, 3.2, 4.0)), "neck": (2.7, 1.9), "head": (9.6, 21.4),
         "aim": ((-1.0, -2.0), (2.0, -5.0)), "lean": -0.08, "dive": 0.04, "grain": 0.05, "belly": "deerspot"}
    if stag:
        d.update({"leg": 11.0, "wide": 2.6, "thigh": 2.1, "shin": 1.1, "paw": 1.25, "chest": (5.0, 14.6, (4.9, 3.9, 5.0)), "rump": (-5.6, 14.3, (4.6, 3.7, 4.5)),
                  "neck": (3.7, 2.4), "ruff": "deerdark", "head": (10.8, 24.0)})
    grazing = state == "idle" and t > 0
    x, h, dead = four_legs(f, state, t, d)
    if not stag:                                  # pale spots along the back
        for i, (a, b, c) in enumerate(((3.4, 1.8, 16.2), (0.4, 2.0, 15.8), (-2.6, 2.0, 16.0), (-5.4, 2.0, 16.0), (1.9, 2.9, 14.2), (-1.1, 2.9, 13.9), (-4.2, 3.0, 14.4))):
            for s in (1, -1):
                f.egg((a, s * b, c), 0.8, "deerspot")
    f.tube([(-8.6, 0, 15.4), (-10.6, 0, 14.0)], 1.5, 0.9, "deerdark", "tail")
    f.egg((-9.6, 0, 13.2), (1.4, 1.5, 2.0), "deerspot", "tail")
    big = 1.15 if stag else 1.0
    f.egg((x, 0, h), (2.9 * big, 2.5 * big, 2.6 * big), "deer", "head", tone=0.08)
    f.tube([(x + 1.6, 0, h - 0.6), (x + 5.0 * big, 0, h - 1.7)], 1.9 * big, 1.25 * big, "deer", "snout", tone=0.05)
    f.egg((x + 3.4 * big, 0, h - 2.4), (1.9, 1.1, 0.8), "deerspot", "snout")
    f.egg((x + 5.9 * big, 0, h - 1.5), (0.8, 1.0, 0.8), "hoof", "nose")
    back = 1.6 if state in ("hurt", "die") else 0.0
    for s in (1, -1):
        twitch = 0.9 if grazing and s == 1 else 0.0
        f.tube([(x - 1.0, s * 2.0, h + 1.6), (x - 2.2 - back, s * (5.0 + twitch), h + 3.2 - twitch)], 1.3, 0.7, "deer", "ear" + str(s))
        f.egg((x - 1.0, s * 3.8, h + 2.4), (0.5, 1.2, 0.7), "earpink", "ear" + str(s))
        f.eye((x + 1.9, s * 2.0 * big, h + 0.5), shut=dead)
        if stag:
            beam = [(x - 0.6, s * 1.4, h + 2.6), (x - 2.6, s * 4.4, h + 6.6), (x - 1.6, s * 6.4, h + 10.6), (x + 1.0, s * 6.2, h + 13.6)]
            f.tube(beam, 1.05, 0.6, "horn", "horn" + str(s))
            for a, b in ((beam[1], (x + 1.6, s * 4.8, h + 9.0)), (beam[2], (x - 4.2, s * 7.8, h + 13.0)), (beam[0], (x + 2.6, s * 2.6, h + 5.4))):
                f.tube([a, b], 0.8, 0.5, "horn", "horn" + str(s))


def mule(f, state, t):
    """Carries the wares of travelling traders."""
    d = {"coat": "mule", "sock": "mule", "leg": 7.6, "wide": 2.8, "stride": 2.8, "thigh": 2.2, "shin": 1.4, "paw": 1.5, "bob": 0.6,
         "chest": (5.0, 11.8, (4.8, 4.2, 4.8)), "rump": (-5.4, 11.8, (4.8, 4.2, 4.7)), "neck": (3.5, 2.7), "head": (11.0, 18.0),
         "aim": ((0, 0), (0, 0)), "grain": 0.08, "belly": "mulelight"}
    x, h, dead = four_legs(f, state, t, d)
    f.tube([(x + 1.0, 0, h - 0.4), (x + 5.0, 0, h - 2.4)], 2.4, 2.0, "mule", "snout")
    f.egg((x + 5.8, 0, h - 2.6), (1.8, 2.0, 1.7), "mulelight", "snout")
    f.egg((x, 0, h), (3.0, 2.7, 3.0), "mule", "head")
    for k in range(5):                                                            # a short mane
        f.egg((x - 1.6 - k * 1.3, 0, h + 3.0 - k * 1.5), (1.2, 0.8, 1.5), "hoof", "mane")
    for s in (1, -1):
        f.tube([(x - 0.8, s * 1.5, h + 2.2), (x - 1.6, s * 2.6, h + 7.4)], 1.35, 0.7, "mule", "ear" + str(s))
        f.egg((x - 0.4, s * 2.2, h + 4.8), (0.5, 0.6, 1.8), "earpink", "ear" + str(s))
        f.eye((x + 1.9, s * 2.2, h + 0.6), shut=dead)
    swish = wave(t) if state == "walk" else (0.8 if state == "idle" and t else 0.0)
    f.tube([(-10.0, 0, 13.0), (-11.8, swish, 10.0), (-12.0, swish * 1.6, 6.4)], 0.8, 1.2, "hoof", "tail")
    f.egg((-0.6, 0, 14.0), (5.2, 4.5, 3.2), "blanket", "blanket")                 # what it carries
    for s in (1, -1):
        f.egg((-0.8, s * 5.0, 11.8), (3.9, 2.0, 3.5), "sack", "sack" + str(s), grain=0.12)
        f.tube([(-0.8, s * 5.6, 15.0), (-0.8, s * 6.9, 11.8), (-0.8, s * 6.2, 9.0)], 0.6, 0.6, "hoof", "strap" + str(s))
    f.tube([(-0.6, -4.2, 18.4), (-0.6, 4.2, 18.4)], 2.2, 2.2, "blanketblue", "roll")
    f.egg((-0.6, 0, 18.5), (2.45, 0.8, 2.45), "sack", "band")


def rabbit(f, state, t):
    f.stout = True
    dead = fall(f, state, t, 3, 3)
    hop = 0.0
    reach = 0.0
    pitch = 0.0
    if state == "walk":
        hop = max(0.0, math.sin(t * math.tau)) * 5.0
        reach = math.sin(t * math.tau)
        pitch = 0.25 * math.cos(t * math.tau) if hop else 0.0
    elif state in ("windup", "strike"):
        pitch = -0.1
    base = f.spin, f.at.copy()
    f.spin, f.at = base[0] @ turn(pitch=pitch), base[1] + base[0] @ np.array([0, 0, hop])
    low = -0.5 if state == "idle" and t else 0.0
    f.egg((-2.2, 0, 4.9 + low), (4.3, 3.6, 4.2), "hare", grain=0.18)
    f.egg((1.8, 0, 5.2 + low), (3.3, 2.8, 3.3), "hare", grain=0.18)
    f.egg((3.2, 0, 4.2 + low), (2.1, 2.1, 2.4), "cream", "body")
    f.egg((-6.4, 0, 5.6), 1.8, "cream", "tail")
    for s in (1, -1):
        f.egg((-2.6 - reach * 0.8, s * 2.7, 3.7), (2.8, 1.5, 2.9), "hare", "thigh" + str(s))
        f.tube([(-3.2 - reach * 2.0, s * 2.8, 1.2), (0.2 - reach * 2.8, s * 2.9, 1.0)], 1.0, 1.1, "hare", "foot" + str(s), tone=0.1)
        f.tube([(3.2, s * 1.4, 3.4), (3.8 + max(0, reach) * 2.0, s * 1.4, 1.0)], 1.1, 0.95, "hare", "paw" + str(s))
    x, h = 5.4, 9.4 + low
    f.egg((x, 0, h), (3.3, 2.9, 2.9), "hare", "head")
    f.egg((x + 2.2, 0, h - 1.0), (1.6, 1.7, 1.4), "cream", "head")
    back = 1.5 if state == "walk" and hop else (2.5 if state in ("hurt", "die") else 0.0)
    for s in (1, -1):
        twitch = 1.0 if state == "idle" and t and s == 1 else 0.0
        f.tube([(x - 1.2, s * 1.2, h + 2.2), (x - 2.0 - back, s * (1.8 + twitch), h + 7.6 - back)], 1.2, 1.1, "hare", "ear" + str(s))
        f.egg((x - 0.9 - back * 0.4, s * (1.65 + twitch * 0.5), h + 5.4 - back * 0.5), (0.5, 0.6, 2.0), "earpink", "ear" + str(s))
        f.eye((x + 1.6, s * 2.4, h + 0.6), shut=dead)
    f.mark((x + 3.6, 0, h - 0.4), {(0, 0): RAMPS["earpink"][2]}, 2)


def hen(f, state, t, coat="hen", tail="hentail", breast="henlight"):
    """Round, with a high tail. Wind-up and strike are a peck at the ground."""
    f.stout = True
    dead = fall(f, state, t, 3, 3)
    step = t if state == "walk" else 0.0
    bob = abs(wave(step)) * 0.7 if state == "walk" else (-0.3 if state == "idle" and t else 0.0)
    down = {"windup": 0.45 * t, "strike": 1.0}.get(state, 0.0)
    for s, shift in ((1, 0.0), (-1, 0.5)):
        swing = wave(step, shift) * 2.4 if state == "walk" else 0.0
        lift = max(0.0, wave(step, shift + 0.25)) * 1.6 if state == "walk" else 0.0
        f.tube([(0.2, s * 1.7, 4.6), (swing, s * 1.7, 0.7 + lift)], 0.7, 0.6, "beak", "leg" + str(s))
        f.tube([(swing - 0.6, s * 1.7, 0.5 + lift), (swing + 1.9, s * 1.9, 0.4 + lift)], 0.6, 0.5, "beak", "leg" + str(s))
    base = f.spin, f.at.copy()
    f.spin = base[0] @ turn(pitch=-0.42 * down)
    f.at = base[1] + base[0] @ np.array([0, 0, bob - 0.4 * down + 1.2 * down])
    f.egg((-0.6, 0, 7.4), (5.0, 3.9, 3.9), coat, grain=0.16)
    f.egg((2.4, 0, 7.6), (3.2, 3.2, 3.5), breast, "body", grain=0.12)
    for k, (a, b, c) in enumerate(((-5.4, 0.0, 12.6), (-6.6, 0.9, 11.2), (-6.6, -0.9, 11.2), (-6.8, 0.0, 9.6))):
        f.tube([(-3.6, b * 0.5, 8.6), (a, b, c)], 1.7, 0.8, tail, "tail", tone=0.1 * k)
    for s in (1, -1):
        f.egg((-0.9, s * 3.5, 7.8), (3.5, 1.0, 2.4), coat, "wing" + str(s), tone=0.12, grain=0.3)
        f.egg((-3.2, s * 3.4, 7.6), (1.8, 0.8, 1.4), tail, "wing" + str(s))
    f.spin, f.at = base[0], base[1] + base[0] @ np.array([0, 0, bob])
    x, h = 4.6 + 2.6 * down, 12.6 - 9.4 * down
    if state == "walk":
        x += wave(step * 2) * 0.6
    f.tube([(2.6 + down, 0, 8.6 - 1.4 * down), (x - 0.3, 0, h - 0.6)], 2.4, 1.7, breast, "neck", grain=0.14)
    f.egg((x, 0, h), (2.0, 1.9, 1.9), breast, "neck")
    f.tube([(x + 1.6, 0, h - 0.2), (x + 3.2, 0, h - 0.8)], 0.8, 0.4, "beak", "beak")
    for a, c, size in ((1.0, 2.1, 0.8), (-0.1, 2.6, 0.95), (-1.2, 2.1, 0.8)):
        f.egg((x + a, 0, h + c), (size, 0.6, size), "comb", "comb")
    f.egg((x + 1.5, 0, h - 1.9), (0.7, 0.7, 0.9), "comb", "wattle")
    for s in (1, -1):
        f.eye((x + 0.7, s * 1.7, h + 0.4), shut=dead)


def chick(f, state, t):
    f.stout = True
    dead = fall(f, state, t, 2, 2)
    down = {"windup": 0.45 * t, "strike": 1.0}.get(state, 0.0)
    bob = abs(wave(t)) * 0.8 if state == "walk" else (-0.3 if state == "idle" and t else 0.0)
    for s, shift in ((1, 0.0), (-1, 0.5)):
        swing = wave(t, shift) * 1.4 if state == "walk" else 0.0
        f.tube([(0, s * 1.1, 2.2), (swing, s * 1.2, 0.4), (swing + 0.9, s * 1.2, 0.3)], 0.5, 0.45, "beak", "leg" + str(s))
    f.egg((-0.4, 0, 3.7 + bob), (2.9, 2.5, 2.4), "chick", grain=0.12)
    for s in (1, -1):
        f.egg((-0.8, s * 2.3, 3.8 + bob), (1.6, 0.6, 1.2), "chick", "wing" + str(s), tone=-0.15)
    x, h = 1.9 + down, 6.9 + bob - 3.6 * down
    f.egg((x, 0, h), (2.1, 2.1, 2.0), "chick", "head")
    f.tube([(x + 1.7, 0, h - 0.3), (x + 2.7, 0, h - 0.5)], 0.6, 0.35, "beak", "beak")
    for s in (1, -1):
        f.eye((x + 0.9, s * 1.8, h + 0.4), shut=dead)


# --- Slimes ---------------------------------------------------------------------------------
def slime(f, state, t, coat="slime", big=1.0, king=False):
    wide, tall, up, lean = 1.0, 1.0, 0.0, 0.0
    if state == "idle":
        wide, tall = (1.04, 0.94) if t else (1.0, 1.0)
    elif state == "walk":
        i = int(round(t * 6))
        wide, tall, up = [(1.14, 0.78, 0), (0.88, 1.18, 1), (0.90, 1.12, 5), (0.94, 1.06, 6), (0.92, 1.12, 3), (1.18, 0.72, 0)][i]
    elif state == "windup":
        wide, tall, lean = 1.0 + 0.2 * t, 1.0 - 0.32 * t, -1.5 * t
    elif state == "strike":
        wide, tall, up, lean = 0.96, 1.12, 2.5, 3.0
    elif state == "hurt":
        wide, tall, lean = 0.9, 1.05, -2.0
    elif state == "die":
        wide, tall = 1.0 + 0.45 * t, 1.0 - 0.75 * t
    r = 7.4 * big
    if f.way == "side":
        f.place(turn(yaw=-0.62))
    up *= big ** 0.7
    long = r * wide * (1.12 if state == "strike" else 1.0)
    at = (lean * big, 0, up + r * 0.80 * tall)
    f.egg(at, (long, r * wide, r * 0.92 * tall), coat)
    f.egg((lean * big * 0.6, 0, up + r * 0.36 * tall), (long * 1.06, r * wide * 1.06, r * 0.42 * tall), coat, tone=-0.08)
    eyes = up + r * 0.98 * tall
    dead = state == "die"
    size = 4 if king else 2
    for s in (1, -1) if f.way != "up" else ():
        p = (at[0] + long * 0.78, s * r * wide * 0.46, eyes)
        if dead or state == "hurt":
            f.mark(p, {(i, 0): BLACK for i in range(-size // 2, size // 2 + 1)}, 9 * big)
        else:
            pixels = {(i - size // 2, j): BLACK for i in range(size) for j in range(size + size // 2)}
            shine = 2 if king else 1
            pixels.update({(i - size // 2, j): WHITE for i in range(shine) for j in range(shine)})
            if king:                                                        # cross eyebrows
                tilt = -s
                pixels.update({(i - 3, -3 + (tilt * (i - 3)) // 3 + j): RAMPS[coat][0] for i in range(6) for j in range(2)})
            f.mark(p, pixels, 9 * big)
    if f.way != "up" and (state in ("windup", "strike") or king or coat == "spitter"):
        grow = {"strike": 2, "windup": 1}.get(state, 1)
        half = grow * (3 if king else 1)
        mouth = {(i, j): RAMPS["mark"][1 if j else 0] for i in range(-half, half + 1) for j in range(half + 1)}
        if king and not dead:
            mouth.update({(i, 0): WHITE for i in (-half + 1, half - 1)})
        f.mark((at[0] + long * 0.90, 0, eyes - r * 0.40 * tall), mouth, 9 * big)
    f.mark((at[0] - long * 0.1, r * wide * -0.35, up + r * 1.58 * tall), {(0, 0): WHITE, (1, 0): WHITE} if king else {(0, 0): WHITE}, 4 * big)
    if king:
        top = up + r * (0.80 + 0.86) * tall
        c = r * 0.52
        for k in range(28):
            a = k / 28.0 * math.tau
            f.egg((lean * big + math.cos(a) * c, math.sin(a) * c, top), (1.4, 1.4, 1.9), "gold", "crown")
        for k in range(7):
            a = k / 7.0 * math.tau
            p = (lean * big + math.cos(a) * c, math.sin(a) * c)
            f.tube([(p[0], p[1], top + 1), (p[0] * 1.06, p[1] * 1.08, top + 6.4)], 1.5, 0.6, "gold", "spike%d" % k)
            f.egg((p[0] * 1.06, p[1] * 1.08, top + 7.4), 1.2, "ruby", "spike%d" % k)
        f.egg((lean * big + c + 1.2, 0, top), (0.9, 1.7, 1.7), "ruby", "gem")
        f.egg((lean * big, 0, top - 1.0), (c * 0.95, c * 0.95, 2.2), "ruby", "cap", tone=-0.7)


# --- Many legs ------------------------------------------------------------------------------
def legs(f, state, t, count, spread, high, start, ramp, r, reach=1.0, dead=False, front=0.0):
    for s in (1, -1):
        for i in range(count):
            a = start[0] + (start[1] - start[0]) * i / max(1, count - 1)
            step = wave(t, (i + (s > 0)) * 0.5) if state == "walk" else 0.0
            lift = max(0.0, wave(t, (i + (s > 0)) * 0.5 + 0.25)) * 1.6 if state == "walk" else 0.0
            out = spread * (0.55 if dead else 1.0)
            raised = front if i == 0 else 0.0
            tip = (math.cos(a) * out * reach + step * 1.8 + raised * 2.5, s * math.sin(a) * out, 0.6 + lift + raised * 7.0 - (5.5 if dead else 0.0))
            knee = (math.cos(a) * out * 0.55 + step, s * math.sin(a) * out * 0.62, (0.5 if dead else high) + lift * 0.6 + raised * 4.0)
            hip = (math.cos(a) * 2.2, s * 2.2, high * 0.65)
            f.tube([hip, knee, tip], r, r * 0.7, ramp, "leg%d%d" % (i, s))


def spider(f, state, t):
    dead = fall(f, state, t, 3, 0)
    front = {"windup": t, "strike": 0.35}.get(state, 0.0)
    go = {"windup": -1.5 * t, "strike": 3.5}.get(state, 0.0)
    f.at = f.at + f.spin @ np.array([go, 0, 0])
    legs(f, state, t, 4, 11.0, 6.2, (0.62, 2.5), "spiderleg", 0.85, dead=dead, front=front)
    dip = 0.4 if state == "idle" and t else 0.0
    f.egg((-4.4, 0, 6.2 - dip), (5.4, 4.7, 4.5), "spider", "back", grain=0.16)
    f.egg((-5.0, 0, 10.0 - dip), (2.4, 1.2, 0.9), "mark", "back")
    f.egg((-2.4, 0, 9.8 - dip), (0.9, 1.9, 0.9), "mark", "back")
    f.egg((2.0, 0, 5.2), (3.4, 3.1, 2.9), "spider", "head")
    for s in (1, -1):
        f.mark((4.9, s * 1.1, 6.0), {(0, 0): (255, 112, 120)}, 2)
        f.mark((4.3, s * 2.3, 6.9), {(0, 0): (216, 76, 86)}, 2)
        f.tube([(4.6, s * 1.2, 4.0), (6.0 + go * 0.2, s * 1.0, 2.0)], 0.9, 0.5, "ivory" if state in ("windup", "strike") else "spiderleg", "fang" + str(s))


def crab(f, state, t):
    dead = fall(f, state, t, 3, 0)
    if f.way == "side" and not dead:
        f.place(turn(yaw=-0.65))
    legs(f, state, t, 3, 9.0, 4.6, (1.15, 2.2), "crab", 0.95, dead=dead)
    dip = 0.5 if state == "idle" and t else 0.0
    f.egg((0, 0, 5.2 - dip), (4.8, 6.4, 3.7), "crab", grain=0.14)
    f.egg((1.2, 0, 3.9 - dip), (4.0, 5.4, 2.3), "crablight")
    raise_ = {"windup": t * 5.5, "strike": -1.0, "idle": dip * 1.5}.get(state, 0.0)
    out = {"windup": -1.5 * t, "strike": 4.5}.get(state, 0.0)
    for s in (1, -1):
        w = 7.6 - (2.6 if state == "strike" else 0.0)
        f.tube([(2.4, s * 5.4, 5.4), (4.4 + out * 0.5, s * (w + 1.2), 6.0 + raise_ * 0.6)], 1.3, 1.2, "crab", "arm" + str(s))
        cx, cy, ch = 6.4 + out, s * w, 7.0 + raise_
        f.egg((cx, cy, ch), (2.7, 2.3, 2.5), "crab", "claw" + str(s))
        gap = 1.5 if state in ("windup", "idle", "walk") else 0.7
        f.tube([(cx + 1.4, cy + s * 0.9, ch + 0.6), (cx + 4.0, cy + s * gap * 0.6 , ch + 1.6)], 1.3, 0.6, "crablight", "pinch" + str(s))
        f.tube([(cx + 1.4, cy - s * 1.0, ch - 0.4), (cx + 3.8, cy - s * gap, ch + 0.2)], 1.1, 0.6, "crablight", "thumb" + str(s))
        f.tube([(3.2, s * 1.9, 7.4 - dip), (3.9, s * 2.1, 10.2 - dip)], 0.7, 0.8, "crab", "stalk" + str(s))
        f.egg((4.0, s * 2.1, 10.8 - dip), 1.15, "hoof", "stalk" + str(s))
        if not dead:
            f.mark((4.9, s * 2.1, 11.2 - dip), {(0, 0): WHITE}, 3)


def scorpion(f, state, t):
    dead = fall(f, state, t, 3, 0)
    go = {"windup": -1.5 * t, "strike": 2.5}.get(state, 0.0)
    f.at = f.at + f.spin @ np.array([go, 0, 0])
    legs(f, state, t, 4, 8.4, 4.4, (0.9, 2.3), "scorpionlight", 0.8, dead=dead)
    for k, (x, r) in enumerate(((3.6, 3.2), (0.8, 3.7), (-2.0, 3.6), (-4.6, 3.0), (-6.8, 2.3))):
        f.egg((x, 0, 3.7), (2.2, r, 2.4), "scorpion", "plate%d" % k, tone=0.06 * (k % 2))
    sway = wave(t) * 1.0 if state == "walk" else (0.6 if state == "idle" and t else 0.0)
    if state == "windup":
        path = [(-8, 0, 4.5), (-12.5, 0, 8), (-13.5, 0, 13.5), (-10.5, 0, 18.0), (-6.5, 0, 19.0)]
    elif state == "strike":
        path = [(-7.5, 0, 5.0), (-9, 0, 11), (-5, 0, 15.5), (2, 0, 15), (7.6, 0, 9.5)]
    elif dead:
        path = [(-8, 0, 4), (-12, 1, 4), (-16, 3, 3.5), (-18, 6, 3)]
    else:
        path = [(-8, 0, 4.5), (-11.8, sway * 0.4, 7.5), (-12.0, sway, 12.0), (-8.6, sway, 15.2), (-4.8, sway, 14.4)]
    for k, (a, b) in enumerate(zip(path, path[1:])):
        f.tube([a, b], 1.9 - 0.12 * k, 1.75 - 0.12 * k, "scorpion", "tail%d" % k, tone=0.08 * (k % 2))
    end, before = np.array(path[-1], float), np.array(path[-2], float)
    way = (end - before) / np.linalg.norm(end - before)
    f.egg(end, 2.1, "scorpionlight", "bulb")
    f.tube([end + way * 1.0, end + way * 2.6 + np.array([0.6, 0, -1.6]), end + way * 2.8 + np.array([0.8, 0, -3.4])], 1.1, 0.5, "sting", "sting")
    for s in (1, -1):
        w = 5.4
        out = 2.0 if state == "strike" else 0.0
        f.tube([(4.0, s * 2.4, 3.6), (6.6, s * (w + 0.8), 4.2), (9.0 + out, s * w, 4.0)], 1.1, 1.0, "scorpion", "arm" + str(s))
        f.egg((10.4 + out, s * w, 4.2), (2.4, 1.8, 1.8), "scorpion", "claw" + str(s), tone=0.1)
        f.tube([(11.6 + out, s * (w + 1.0), 4.4), (14.2 + out, s * (w + 0.4), 4.4)], 0.95, 0.5, "scorpionlight", "pinch" + str(s))
        f.tube([(11.6 + out, s * (w - 1.0), 4.0), (13.8 + out, s * (w - 1.1), 4.0)], 0.85, 0.5, "scorpionlight", "thumb" + str(s))
        f.mark((5.4, s * 1.0, 5.2), {(0, 0): BLACK}, 3)


def snake(f, state, t):
    dead = state == "die"
    if state == "hurt":
        f.place(None, (-1.5, 0, 0))
    phase = t if state == "walk" else (0.08 if state == "idle" and t else 0.0)
    rise, out = 9.0, 7.0
    if state == "windup":
        rise, out = 9.0 + 4.5 * t, 7.0 - 4.5 * t
    elif state == "strike":
        rise, out = 5.0, 14.5
    elif dead:
        rise, out = 8.0 * (1 - t) + 1.9, 9.0
    elif state == "walk":
        rise = 7.5
    n = 26
    body = []
    for k in range(n + 1):
        u = k / float(n)
        squeeze = 0.8 if state == "windup" else 1.0
        x = (-13.0 + u * 16.0) * squeeze
        body.append((x, math.sin(u * 2.1 * math.tau - phase * math.tau) * 3.6 * (0.45 + 0.55 * min(1.0, 2.0 * u)) * (1.25 if state == "windup" else 1.0) * (1 - 0.6 * max(0, u - 0.8) / 0.2), 1.9))
    last = body[-1]
    neck = [last, (last[0] + (out - last[0]) * 0.35, last[1] * 0.4, 1.9 + (rise - 1.9) * 0.30), (last[0] + (out - last[0]) * 0.55, 0, 1.9 + (rise - 1.9) * 0.75), (out, 0, rise)]
    f.tube(body[:14], 0.7, 2.0, "snake")
    f.tube(body[13:], 2.0, 2.3, "snake")
    f.tube(neck, 2.3, 1.9, "snake", "neck")
    f.tube([(p[0] + 0.7, p[1], p[2] - 0.3) for p in neck[1:]], 1.8, 1.5, "snakebelly", "neck")
    for k in range(3, n, 3):
        f.egg((body[k][0], body[k][1], body[k][2] + 1.3 * min(1, 0.4 + k / 13.0)), (1.2, 1.2, 0.8), "snakeback")
    x, h = out + 1.6, rise + 0.8
    f.egg((x, 0, h), (3.5, 3.0, 2.4), "snake", "head", tone=0.08)
    f.egg((x - 0.6, 0, h + 1.5), (1.8, 1.4, 1.2), "snakeback", "head")
    if state in ("windup", "strike"):
        f.egg((x + 0.8, 0, h - 1.6), (2.2, 1.7, 0.9), "tongue", "mouth")
        for s in (1, -1):
            f.mark((x + 2.6, s * 1.1, h - 1.4), {(0, 0): WHITE, (0, 1): WHITE}, 3)
    elif not dead and (state == "idle" and t or state == "walk" and int(round(t * 6)) in (1, 2)):
        f.tube([(x + 2.8, 0, h - 0.6), (x + 5.4, 0, h - 0.9)], 0.5, 0.5, "tongue", "tongue")
    for s in (1, -1):
        f.eye((x + 1.2, s * 2.3, h + 0.9), shut=dead, big=True, glow=None if dead else (252, 226, 96))


def bat(f, state, t):
    if state == "die":
        up, flap = 11.0 * (1 - t) + 2.5, -0.9 + 0.5 * t
    else:
        up = 12.5
        flap = {"idle": 0.75 if not t else -0.55, "walk": math.cos(t * math.tau) * 0.95, "windup": 1.15 * t, "strike": -0.7, "hurt": 0.3}[state]
        up += -flap * 1.4
    go = {"windup": -2.5 * t, "strike": 4.5, "hurt": -2.0}.get(state, 0.0)
    if state == "strike":
        up -= 3.0
    f.place(turn(pitch=-0.35 if state == "strike" else 0.0, yaw=-0.75 if f.way == "side" else 0.0), (go, 0, up))
    f.egg((0, 0, 0), (3.0, 2.7, 3.4), "bat", grain=0.22)
    f.egg((1.9, 0, 2.6), (2.7, 2.7, 2.5), "bat", "head", grain=0.1)
    f.egg((4.3, 0, 1.9), (0.9, 1.0, 0.8), "wing", "nose")
    dead = state == "die"
    for s in (1, -1):
        f.tube([(1.4, s * 1.7, 4.2), (1.0, s * 2.7, 7.8)], 1.3, 0.4, "bat", "ear" + str(s))
        f.eye((4.0, s * 1.2, 3.3), shut=dead, glow=None if dead else (255, 112, 120))
        if state in ("windup", "strike"):
            f.mark((4.6, s * 0.7, 0.8), {(0, 0): WHITE}, 3)
        a, b = flap, flap * 0.55 - 0.35
        elbow = (0.8, s * (2.0 + 5.2 * math.cos(a)), 1.2 + 5.2 * math.sin(a))
        tip = (-0.6, elbow[1] + s * 6.6 * math.cos(b), elbow[2] + 6.6 * math.sin(b))
        f.tube([(0.5, s * 2.0, 1.0), elbow, tip], 0.9, 0.5, "bat", "bone" + str(s))
        for k in range(1, 14):                                              # the skin hangs behind the bone
            u = k / 13.0
            p = np.array((0.5, s * 2.0, 1.0)) * (1 - 2 * u) + np.array(elbow) * 2 * u if u < 0.5 else np.array(elbow) * (2 - 2 * u) + np.array(tip) * (2 * u - 1)
            deep = (4.6 + 1.2 * math.cos(u * 3 * math.tau)) * (1 - 0.55 * u)
            f.tube([p, p + np.array((-deep * 0.8, 0, -deep * 0.55))], 0.55, 0.4, "wing", "skin" + str(s), tone=-0.05)
        f.tube([(0.4, s * 0.9, -2.8), (0.6, s * 0.9, -4.2)], 0.6, 0.5, "wing", "foot" + str(s))


# --- In the water: 0 is the surface ------------------------------------------------------------
def shark(f, state, t):
    if state == "die":
        f.place(turn(roll=t * math.pi * 0.9), (0, 0, -2.0 * t))
    rise = {"windup": -1.5 * t, "strike": 3.4}.get(state, 0.0)
    go = {"windup": -3.0 * t, "strike": 4.0, "hurt": -2.0}.get(state, 0.0)
    pitch = {"strike": 0.22, "windup": -0.08}.get(state, 0.0)
    if state != "die":
        f.place(turn(pitch=pitch), (go, 0, rise))
    phase = t if state in ("walk", "idle") else 0.1
    side = lambda x: math.sin((phase - x / 34.0) * math.tau) * (0.5 + max(0.0, (6 - x)) * 0.13)
    points = [(x, side(x), -3.2) for x in range(-14, 14)]
    f.tube(points[:14], 1.0, 4.0, "shark")
    f.tube(points[13:], 4.0, 1.9, "shark")
    f.tube([(p[0], p[1], p[2] - 1.6) for p in points[8:26]], 2.6, 2.0, "pale")
    y = side(1)
    for k in range(9):                                                      # the fin above the water
        u = k / 8.0
        f.tube([(3.4 - 4.6 * u, y, 0.2 + 8.4 * u), (-2.8 - 1.6 * u * 0.4, y, 0.2 + 7.0 * u)], 0.95, 0.8, "shark", "fin", flat=0.8)
    e = side(-15)
    f.tube([(-13.5, side(-13), -2.6), (-17.0, e * 1.1, 2.2)], 1.3, 0.7, "shark", "tail", flat=0.7)
    f.tube([(-13.5, side(-13), -3.0), (-16.2, e * 1.1, -6.4)], 1.1, 0.6, "shark", "tail", flat=0.7)
    for s in (1, -1):
        f.tube([(4.5, s * 3.0, -4.0), (0.5, s * 8.4, -5.4)], 1.4, 0.6, "shark", "flipper" + str(s))
        f.mark((10.6, s * 2.4 + side(10), -2.4), {(0, 0): BLACK}, 3)
    if state == "strike":
        f.egg((13.4, 0, -4.2), (2.0, 2.0, 1.5), "tongue", "mouth")
        for s in (-1, 0, 1):
            f.mark((14.2, s * 1.3, -3.2), {(0, 0): WHITE}, 5)


def turtle(f, state, t):
    if state == "die":
        f.place(turn(roll=t * math.pi * 0.95), (0, 0, -1.5 * t))
    elif state == "hurt":
        f.place(None, (-1.0, 0, -0.8))
    stroke = wave(t) if state in ("walk",) else (0.25 if t and state == "idle" else -0.1)
    tuck = {"hurt": 3.0, "windup": 1.5 * t}.get(state, 0.0)
    f.egg((0, 0, 0.2), (7.6, 6.6, 2.4), "shellrim", "rim")
    f.egg((0, 0, 1.2), (6.8, 5.8, 4.2), "turtleshell", "shell")
    for x, y in ((0, 0), (4.0, 0), (-4.0, 0), (2, 3.2), (2, -3.2), (-2.2, 3.2), (-2.2, -3.2)):  # plates
        top = 1.2 + 4.2 * math.sqrt(max(0.0, 1 - (x / 6.8) ** 2 - (y / 5.8) ** 2))
        f.egg((x, y, top - 0.35), (1.6, 1.3, 0.8), "turtleshell", "shell", tone=0.35)
    f.tube([(6.0, 0, 0.6), (9.8 - tuck, 0, 1.6)], 1.7, 1.8, "turtleskin", "neck")
    f.egg((10.6 - tuck, 0, 2.0), (2.3, 1.9, 1.8), "turtleskin", "head")
    for s in (1, -1):
        f.tube([(4.0, s * 5.0, 0.0), (5.0 - stroke * 4.0, s * 10.0, -0.4 - stroke)], 1.7, 1.0, "turtleskin", "front" + str(s))
        f.tube([(-5.0, s * 4.4, 0.0), (-8.0 + stroke * 1.5, s * 6.6, -0.6)], 1.4, 0.9, "turtleskin", "back" + str(s))
        f.eye((11.4 - tuck, s * 1.6, 2.7), shut=state == "die")
    f.tube([(-7.2, 0, 0), (-9.0, 0, -0.4)], 0.9, 0.5, "turtleskin", "tail")


def jellyfish(f, state, t):
    pulse = {"idle": 0.4 if t else 0.0, "walk": wave(t) * 0.6, "windup": 0.9 * t, "strike": -0.9, "hurt": -0.5, "die": -1.0 * t}[state]
    wide, tall = 5.6 - pulse, 4.4 + pulse * 0.9
    sink = -5.0 * t if state == "die" else 0.0
    f.egg((0, 0, 3.0 + sink), (wide, wide, tall), "jelly", "bell")
    f.egg((0, 0, 1.2 + sink), (wide * 1.05, wide * 1.05, 1.6), "jelly", "bell", tone=-0.2)
    f.egg((0.5, 0, 5.0 + sink), (2.0, 2.0, 1.5), "jelly", "bell", tone=0.3)
    reach = 3.0 if state == "strike" else 0.0
    for k in range(8):
        a = (k + 0.5) / 8.0 * math.tau
        x, y = math.cos(a) * wide * 0.72, math.sin(a) * wide * 0.72
        sway = math.sin(t * math.tau + k) * 1.1
        f.tube([(x, y, sink), (x * (1.1 + reach * 0.2) + sway * 0.5, y * (1.1 + reach * 0.2) + sway, -4.0 + sink), (x * (0.9 + reach * 0.35) - sway, y * (0.9 + reach * 0.35), -8.5 + reach + sink)], 0.75, 0.5, "jellyarm", "arm%d" % k)


def shoal(f, state, t):
    for k, (x, y) in enumerate(((5, 3), (0, -4), (-5, 4), (7, -3), (-6, -2), (1, 1))):
        a = t + k * 0.23
        px, py = x + wave(a) * 1.2, y + wave(a, 0.3) * 0.8
        z = -1.4 - 0.5 * (k % 2)
        f.tube([(px - 2.2, py, z), (px + 1.6, py, z)], 0.8, 1.35, "fishy", "fish%d" % k)
        f.tube([(px - 2.0, py, z), (px - 3.6, py + wave(a * 2) * 0.9, z + 0.6)], 0.5, 1.15, "fishy", "fish%d" % k, tone=0.2)


def giant(kind, times):
    """A figure drawn larger, not a picture enlarged: every pixel is still one pixel."""
    def drawn(f, state, t):
        small = Figure(f.way)
        kind(small, state, t)
        f.stout = small.stout
        f.eggs = [(p * times, a * times, r, part, tone, grain) for p, a, r, part, tone, grain in small.eggs]
        f.marks = [(p * times, big_mark(pixels) if times > 1.5 else pixels, deep * times) for p, pixels, deep in small.marks]
    return drawn


def big_mark(pixels):
    return {(x * 2 + i, y * 2 + j): c for (x, y), c in pixels.items() for i in (0, 1) for j in (0, 1)}


CREATURES = {       # id: (figure, cell, in the water)
    "slime": (lambda f, s, t: slime(f, s, t), 32, False),
    "spitter": (lambda f, s, t: slime(f, s, t, "spitter"), 32, False),
    "rabbit": (rabbit, 48, False), "boar": (boar, 56, False), "wolf": (wolf, 64, False), "goat": (goat, 72, False),
    "goat_brown": (lambda f, s, t: goat(f, s, t, "goatbrown"), 72, False), "kid": (giant(goat, 0.62), 48, False),
    "hen": (hen, 40, False), "hen_white": (lambda f, s, t: hen(f, s, t, "henwhite", "henwhitetail", "henwhite"), 40, False),
    "hen_black": (lambda f, s, t: hen(f, s, t, "henblack", "henblacktail", "henblack"), 40, False), "chick": (chick, 32, False),
    "deer": (deer, 88, False), "stag": (lambda f, s, t: deer(f, s, t, True), 120, False), "mule": (mule, 72, False),
    "scorpion": (scorpion, 48, False), "snake": (snake, 48, False), "crab": (crab, 40, False),
    "bat": (bat, 40, False), "spider": (spider, 40, False),
    "slime_king": (lambda f, s, t: slime(f, s, t, "king", 2.9, True), 96, False),
    "great_boar": (giant(lambda f, s, t: boar(f, s, t, True), 1.9), 104, False),
    "shark": (shark, 80, True), "turtle": (turtle, 48, True), "jellyfish": (jellyfish, 64, True), "shoal": (shoal, 40, True),
}


FLOATS = ("bat", "slime", "spitter", "slime_king", "jellyfish", "shoal")


def draw(name):
    figure, cell, water = CREATURES[name]
    sheet = Image.new("RGBA", (cell * len(COLUMNS), cell * 3))
    for column, (state, t) in enumerate(COLUMNS):
        for row, way in enumerate(("down", "side", "up")):
            # lying down looks the same whichever way it stood
            shown = "side" if state == "die" and name not in FLOATS else way
            f = Figure(shown)
            figure(f, state, t)
            sheet.paste(printed(f, shown, cell, water), (column * cell, row * cell))
    os.makedirs(OUT, exist_ok=True)
    sheet.save(os.path.join(OUT, name + ".png"))


if __name__ == "__main__":
    from concurrent.futures import ProcessPoolExecutor
    names = sys.argv[1:] or list(CREATURES)
    with ProcessPoolExecutor(4) as pool:
        list(pool.map(draw, names))
