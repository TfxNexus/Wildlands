"""Draws the bosses of the lands (3.3, D-160), original art:

    python tools/draw_bosses.py            all of them
    python tools/draw_bosses.py yeti       only these

Figures, poses and sheets are those of draw_creatures.py, drawn larger: every pixel is still one
pixel. Also assets/art/boss_things.png, 48 px cells: icicle, boulder (falling, then three steps of
breaking up) and the sand that moves over the dune worm."""
import math
import os
import random
import sys

import numpy as np
from PIL import Image

import draw_creatures as base
import draw_cave_creatures as caves
from draw_creatures import BLACK, WHITE, Figure, crab, giant, printed, spider, turn, wave

NEW = {
    "yeti": "2c3850 64769a 93a8c6 bccce0 dde7f2 ffffff", "yetidark": "28344c 50648a 7a90b4 a2b6d0 c6d4e6 e8f0f8", "yetiskin": "1c2440 344468 4a6088 6680a8 8ca4c4 b4c8dc",
    "dune": "44201c 8a4630 b06844 d08c58 eab47c fadcae", "dunering": "341418 6a2c28 8e4436 b06248 cc8460 e6ac84", "duneplate": "2c1a1c 543430 7a5244 9c7458 be9a74 dcc09a",
    "bog": "14221a 2a4a2a 40682e 628a38 8eac4c c2d27c", "bogbelly": "4a4420 94883e baaa54 d6c874 ece09c faf6cc", "bogwart": "3a1a34 6c3054 984a6c c07084 e09c9c f6ccb8",
    "lily": "122c22 1e5436 2e7a40 4ca050 80c468 b8e28c", "lilyflower": "5a2048 a04478 d070a0 ec9cc0 fac8dc fff0f6",
    "giant": "1a1a26 34384a 4e5468 6c7486 909aa8 bcc4ca", "giantlight": "282836 525a6c 747e90 98a2b0 bcc6cc e2e8ea", "giantmoss": "18281a 2e4a28 46703a 669048 8eb060 c0d08c",
    "rune": "6a2410 b85018 f08a28 ffc04c ffe48c fff8d0",
    "tide": "10283c 1a4a68 2a6e8c 4496aa 78beC4 b8e6dc", "tidelight": "3a3c4c 8c7c78 b4a290 d4c4a8 ece0c4 fcf6e0",
    "hut": "3a2230 74444e a46a5c cc9670 eac294 fce6c4", "hutband": "2a1a2c 543044 7e4c58 a8706c cc9a86 ecc8ac", "coral": "4a1428 9a2c40 d04c50 f07c6c fcac94 ffd8c4",
    "queen": "120e20 241c3c 3c2e58 58447a 7c64a0 a890c8", "queenleg": "120e1c 2a1c34 46304e 644868 866888 b094ac", "queenmark": "54102c 9c1c3c d83c50 f8706c ffa890 ffdcc4",
    "sand2": "3a2418 7a5230 a4763e c89a5a e2c084 f6e0b2",
}
base.RAMPS.update({k: [tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) for c in v.split()] for k, v in NEW.items()})


def yeti(f, state, t):
    """White fur, long arms that nearly touch the ground, a dark face and two horns."""
    f.stout = False
    down = t if state == "die" else 0.0
    if down:
        f.place(turn(pitch=-0.9 * down), (-3.0 * down, 0, -1.0 * down))
    elif state == "hurt":
        f.place(turn(pitch=0.16), (-1.5, 0, 0))
    bob = {"idle": -0.4 * t, "walk": abs(wave(t)) * 0.8, "windup": 0.6 * t, "strike": -1.2}.get(state, 0.0)
    go = {"windup": -1.2 * t, "strike": 2.4}.get(state, 0.0)
    sway = wave(t) * 0.7 if state == "walk" else 0.0
    for s in (1, -1):
        k = 0.5 if s > 0 else 0.0
        step = wave(t, k) * 2.4 if state == "walk" else 0.0
        lift = max(0.0, wave(t, k + 0.25)) * 1.6 if state == "walk" else 0.0
        f.tube([(go * 0.3, s * 2.4, 6.6 + bob), (step, s * 2.9, 2.2 + lift)], 2.9, 2.4, "yeti", "leg%d" % s, grain=0.14)
        f.egg((step + 1.1, s * 3.0, 1.0 + lift), (2.9, 2.0, 1.2), "yetiskin", "foot%d" % s)
    f.egg((go * 0.6 - 0.4, sway, 10.0 + bob), (4.6, 5.3, 5.2), "yeti", "body", grain=0.16)
    f.egg((go - 0.6, sway, 14.0 + bob), (4.7, 6.2, 4.6), "yeti", "body", grain=0.16)
    f.egg((go + 2.8, sway, 11.4 + bob), (2.2, 3.4, 3.8), "yetidark", "body", grain=0.1)
    for y, z in ((-3.8, 6.2), (-1.3, 5.4), (1.3, 5.4), (3.8, 6.2)):          # tufts
        f.tube([(go * 0.5 + 2.4, sway + y, z + 2.6 + bob), (go * 0.5 + 3.0, sway + y, z + bob)], 1.5, 0.4, "yeti", "body", grain=0.1)
    hx, hz = go + 2.8, 18.6 + bob
    f.egg((hx - 0.6, sway, hz), (3.5, 3.6, 3.6), "yeti", "head", grain=0.14)
    f.egg((hx + 1.7, sway, hz - 0.5), (1.7, 2.5, 2.3), "yetiskin", "face", tone=0.1)
    f.egg((hx + 1.2, sway, hz + 1.7), (1.9, 2.9, 1.1), "yeti", "brow", tone=0.15)
    for s in (1, -1):
        f.tube([(hx - 0.6, sway + s * 2.8, hz + 2.2), (hx - 0.6, sway + s * 5.2, hz + 3.0), (hx + 0.2, sway + s * 5.8, hz + 5.6)], 1.15, 0.45, "ivory", "horn%d" % s, grain=0.2)
        f.eye((hx + 3.0, sway + s * 1.25, hz + 0.3), shut=state == "die", glow=None if state == "die" else (120, 226, 255))
    if state in ("windup", "strike", "hurt"):
        f.egg((hx + 2.9, sway, hz - 1.9), (0.9, 1.7, 1.3 if state == "strike" else 0.9), "tongue", "mouth", tone=-0.5)
        for s in (1, -1):
            f.mark((hx + 3.6, sway + s * 1.0, hz - 1.3), {(0, 0): WHITE}, 3)
    for s in (1, -1):
        swing = wave(t, 0.0 if s > 0 else 0.5) * 2.4 if state == "walk" else 0.0
        shoulder = (go - 0.2, sway + s * 5.8, 15.6 + bob)
        if state == "windup":
            elbow, hand = (go - 0.8, sway + s * 8.0, 17.5 + 2.5 * t), (go + 0.5, sway + s * 6.4, 20.5 + 4.5 * t)
        elif state == "strike":
            elbow, hand = (go + 4.4, sway + s * 6.8, 10.0), (go + 7.6, sway + s * 4.2, 3.4)
        else:
            elbow, hand = (go + 0.3 + swing * 0.4, sway + s * 8.0, 10.4 + bob), (go + 1.8 + swing, sway + s * 7.6, 4.8 + bob * 0.5)
        f.tube([shoulder, elbow, hand], 2.7, 2.1, "yeti", "arm%d" % s, grain=0.15)
        f.egg(hand, (2.0, 1.9, 1.8), "yetiskin", "hand%d" % s, tone=0.1)
        for c in (-1, 0, 1):
            f.tube([(hand[0] + 1.0, hand[1] + c * 1.1, hand[2] - 0.6), (hand[0] + 2.4, hand[1] + c * 1.2, hand[2] - 1.5)], 0.5, 0.3, "ivory", "hand%d" % s)


def dune_worm(f, state, t):
    """Thick rings with plates on its back, and a round mouth full of teeth."""
    down = t if state == "die" else 0.0
    sway = wave(t) * 1.8 if state == "walk" else (0.7 * t if state == "idle" else 0.0)
    high = (16.0 + {"windup": 4.5 * t, "strike": -6.0, "hurt": -2.0}.get(state, 0.0)) * (1 - down) + 0.3
    out = {"windup": -3.5 * t, "strike": 9.0, "hurt": -2.0}.get(state, 2.4) * (1 - down)
    n = 11
    spots = []
    for k in range(n):
        u = k / (n - 1)
        spots.append(np.array((-2.4 * math.sin(u * math.pi) * (1 - down) + out * u ** 2, sway * math.sin(u * 2.6), high * math.sin(u * math.pi * 0.5) ** 0.9)))
    if down < 0.95:
        for k, p in enumerate(spots):
            r = 4.7 - 0.07 * k
            f.egg(p, (r, r, 1.9), "dune" if k % 2 else "dunering", "ring%d" % k, tone=0.04, grain=0.05)
            if k % 2 and 1 < k < n - 1:                        # plates on its back
                f.egg(p + np.array((-r * 0.72, 0, 0.8)), (2.0, 3.1, 1.7), "duneplate", "plate%d" % k, grain=0.1)
                f.tube([p + np.array((-r * 0.9, 0, 1.0)), p + np.array((-r * 1.35, 0, 2.6))], 1.0, 0.3, "ivory", "plate%d" % k)
        tip = spots[-1]
        way = np.array((0.78, 0, 0.62) if state != "strike" else (0.97, 0, 0.0))
        f.egg(tip + way * 1.4, (4.3, 4.6, 4.0), "dune", "head", tone=0.1, grain=0.05)
        gape = {"windup": 1.0 * t, "strike": 1.7}.get(state, 0.45)
        f.egg(tip + way * 3.6, (2.2, 2.4 + gape * 0.6, 2.2 + gape * 0.6), "tongue", "mouth", tone=-0.5)
        f.egg(tip + way * 4.6, (1.4, 1.2 + gape * 0.5, 1.1 + gape * 0.5), "dunering", "gullet", tone=-0.9)
        side = np.cross(way, (0, 1, 0))
        for k in range(8):
            a = k / 8.0 * math.tau
            o = 2.7 + gape * 0.7
            ring = np.array((0, 1, 0)) * math.cos(a) * o + side * math.sin(a) * o
            f.tube([tip + way * 3.0 + ring, tip + way * 6.0 + ring * (0.62 if state != "strike" else 0.85)], 0.85, 0.3, "ivory", "tooth%d" % k)
    for k in range(11):                                          # the sand it threw up
        a = k / 11.0 * math.tau
        r = 7.0 - down * 2.0
        f.egg((math.cos(a) * r, math.sin(a) * r, 0.7), (2.8, 2.8, 1.8 + 0.6 * (k % 2)), "sand2", "mound", grain=0.2)
    f.egg((0, 0, 0.6 + down * 1.2), (6.0, 6.0, 1.4 + 1.8 * down), "sand2", "mound", tone=-0.1, grain=0.2)


def bog_toad(f, state, t):
    """The toad of the caves, huge, with warts, a lily leaf for a hat and a flower on it."""
    caves.recoat(caves.toad, {"toad": "bog", "toadbelly": "bogbelly", "wart": "bogwart"})(f, state, t)
    go = hop = 0.0                           # the toad has moved the whole figure already
    for x, y, z, r in ((-4.4, 3.6, 7.0, 1.2), (-5.0, -3.4, 6.6, 1.3), (-2.0, 4.6, 7.0, 0.9), (-2.6, -4.6, 7.2, 0.9), (-3.6, 0.4, 9.7, 1.3)):
        f.egg((x + go, y, z + hop), r, "bogwart", "wart%.1f" % y)
    f.egg((1.4 + go, 0, 10.9 + hop), (3.7, 3.9, 0.75), "lily", "leaf", tone=0.1, grain=0.08)
    f.egg((1.4 + go, 0, 11.3 + hop), (1.0, 1.0, 0.7), "lily", "leaf", tone=0.35)
    for k in range(5):
        a = k / 5.0 * math.tau
        f.egg((0.4 + go + math.cos(a) * 1.2, -1.2 + math.sin(a) * 1.2, 12.3 + hop), (0.9, 0.9, 1.1), "lilyflower", "flower%d" % k, tone=0.1)
    f.egg((0.4 + go, -1.2, 12.9 + hop), 0.7, "gold", "flowermiddle", tone=0.3)


def stone_giant(f, state, t):
    """A golem as tall as a house, with moss on its shoulders and fire in its cracks."""
    caves.golem(f, state, t, "giant", "giantlight", "giantmoss")
    down = t if state == "die" else 0.0
    if down > 0.5:
        return
    bob = {"idle": -0.4 * t, "walk": abs(wave(t)) * 0.9}.get(state, 0.0)
    go = caves.lunge(state, t, 1.0, 2.0)
    sway = wave(t) * 0.7 if state == "walk" else 0.0
    hot = {"windup": 0.5 * t, "strike": 0.5}.get(state, 0.1)
    f.egg((go + 4.5, sway, 11.0 + bob), (1.0, 1.5, 1.7), "rune", "core", tone=hot)
    for s in (1, -1):
        f.tube([(go + 4.1, sway + s * 2.2, 13.0 + bob), (go + 3.6, sway + s * 3.9, 11.4 + bob), (go + 3.4, sway + s * 3.6, 9.0 + bob)], 0.55, 0.4, "rune", "core", tone=hot)
        f.egg((go - 0.4, sway + s * 6.6, 15.6 + bob), (2.4, 2.2, 1.1), "giantmoss", "moss%d" % s, grain=0.2)
        for k, (x, y, h) in enumerate(((-2.0, 3.2, 4.2), (-2.6, 5.4, 3.0))):       # stones that stick out of its back
            caves.shard(f, (go + x, sway + s * y, 15.4 + bob), (go + x - 1.6, sway + s * (y + 0.8), 15.4 + h + bob), 1.3, "giantlight", "spike%d%d" % (k, s))
    f.egg((go + 3.9, sway, 17.2 + bob), (2.1, 2.6, 0.9), "giant", "brow", tone=0.05)


def tide_crab(f, state, t):
    """It lives in a shell like a tower, with coral and weed on it."""
    dip = 0.5 if state == "idle" and t else 0.0
    if state == "hurt":                      # pulled into its shell: this is also how it hides
        for s in (1, -1):
            f.egg((5.0, s * 2.9, 2.9), (2.6, 2.6, 2.7), "tide", "claw%d" % s, grain=0.1)
            f.tube([(6.4, s * 2.6, 3.8), (7.9, s * 1.0, 3.2)], 1.2, 0.6, "tidelight", "pinch%d" % s)
            f.egg((1.0, s * 6.0, 1.2), (2.4, 1.6, 1.2), "tide", "foot%d" % s)
        f.egg((2.2, 0, 2.8), (3.6, 5.2, 2.4), "tide", "low", tone=-0.3)
        dip = 1.6
    else:
        caves.recoat(crab, {"crab": "tide", "crablight": "tidelight"})(f, state, t)
    f.egg((-2.6, 0, 7.6 - dip), (5.6, 6.0, 4.6), "hut", "shell", grain=0.06)
    f.egg((-3.4, 0, 10.0 - dip), (4.7, 5.0, 3.0), "hutband", "shell2", grain=0.06)
    f.egg((-3.9, 0.3, 12.2 - dip), (3.8, 4.0, 2.9), "hut", "shell3", grain=0.06)
    f.egg((-4.5, 0.6, 14.4 - dip), (2.8, 2.9, 2.2), "hutband", "shell4", grain=0.06)
    f.tube([(-4.8, 0.7, 15.8 - dip), (-5.8, 1.2, 19.0 - dip)], 1.9, 0.5, "hut", "shell5")
    for k in range(7):                       # the rim over its eyes
        a = (k - 3) * 0.42
        f.egg((-2.6 + math.cos(a) * 5.4, math.sin(a) * 5.9, 7.3 - dip), (1.0, 1.0, 1.3), "hut", "rim", tone=0.15)
    for x, y, z, a, b in ((-3.4, 4.2, 10.6, 1.0, 2.0), (-3.4, 4.2, 10.6, -1.0, 2.6), (-1.6, -4.2, 9.6, 1.2, -1.6), (-1.6, -4.2, 9.6, -0.6, -2.4)):
        f.tube([(x, y, z - dip), (x + a, y + b * 0.7, z + 2.2 - dip), (x + a * 0.6, y + b, z + 4.2 - dip)], 0.8, 0.6, "coral", "coral%.0f" % y)
    for x, y, z in ((0.8, 2.4, 10.6), (0.2, -1.4, 11.6), (-6.6, 2.6, 9.0)):
        f.egg((x, y, z - dip), (0.9, 0.9, 0.8), "tidelight", "barnacle%.1f" % y, tone=0.2)


def spider_queen(f, state, t):
    """The spider of the caves with a great round body, marks that glow, and a crown of horns."""
    caves.recoat(spider, {"spider": "queen", "spiderleg": "queenleg", "mark": "queenmark"})(f, state, t)
    go = {"windup": -1.5 * t, "strike": 3.5}.get(state, 0.0)
    dip = 0.4 if state == "idle" and t else 0.0
    f.egg((-5.6, 0, 7.6 - dip), (6.0, 5.8, 5.5), "queen", "back", grain=0.12)
    for x, y, z in ((-3.4, 0, 12.6), (-6.4, 0, 13.0), (-9.2, 0, 11.6)):
        f.egg((x, y, z - dip), (1.0, 1.9 if x > -9 else 1.3, 0.8), "queenmark", "back", tone=0.1)
    for s in (1, -1):
        f.egg((-5.0, s * 3.4, 11.5 - dip), (1.7, 0.8, 0.9), "queenmark", "back")
        for k, (x, y, h) in enumerate(((2.6, 0.9, 4.0), (1.6, 2.2, 3.4))):
            f.tube([(x, s * y, 7.4), (x - 0.4, s * (y + 0.7), 7.4 + h * 0.6), (x + 0.3, s * (y + 1.2), 7.4 + h)], 0.75, 0.3, "gold", "crown%d%d" % (k, s), tone=0.1)
        if state != "die":
            f.mark((5.0, s * 1.1, 6.2), {(0, 0): (255, 176, 120), (0, 1): (232, 60, 80), (1, 0): (232, 60, 80), (1, 1): (150, 24, 54)}, 2.4)
    f.tube([(2.9, 0, 7.6), (3.1, 0, 12.0)], 0.85, 0.3, "gold", "crown", tone=0.2)
    f.egg((3.2, 0, 8.6), 0.9, "queenmark", "gem", tone=0.3)


CREATURES = {      # id: (figure, cell, in the water)
    "yeti": (giant(yeti, 1.9), 120, False), "dune_worm": (giant(dune_worm, 1.9), 120, False), "bog_toad": (giant(bog_toad, 2.5), 104, False),
    "stone_giant": (giant(stone_giant, 2.15), 136, False), "tide_crab": (giant(tide_crab, 2.0), 112, False), "spider_queen": (giant(spider_queen, 2.1), 112, False),
}
base.CREATURES.update(CREATURES)
base.FLOATS += ("yeti", "dune_worm", "stone_giant")


# --- What falls, and what moves under the sand ---------------------------------------------------
def icicle(f, step):
    if step == 0:
        caves.shard(f, (0, 0, 22), (0, 0, -1), 3.6, "ice", "a")
        caves.shard(f, (2.6, 1.0, 22), (1.8, 0.6, 7), 2.2, "frost", "b"); caves.shard(f, (-2.6, -1.0, 22), (-1.6, -0.6, 10), 2.0, "frost", "c")
        return
    r = random.Random(3)
    for k in range(9):
        a, far = k / 9 * math.tau, 2.5 + step * 2.4 + r.uniform(-1, 1)
        x, y, z = math.cos(a) * far, math.sin(a) * far, [3.5, 2.5, 0.6][step - 1] * r.uniform(0.4, 1.2)
        size = (4 - step) * 0.55 + 0.5
        caves.shard(f, (x, y, z), (x + math.cos(a) * size * 2.2, y + math.sin(a) * size * 2.2, z + size * 1.6), size, "ice" if k % 2 else "frost", "s%d" % k)


def boulder(f, step):
    if step == 0:
        f.egg((0, 0, 9), (8.6, 8.4, 8.2), "giant", "a", grain=0.16)
        for x, y, z, r, ramp in ((3.4, -4.6, 13.4, 5.0, "giantlight"), (4.4, 4.0, 7.0, 4.8, "giant"), (-1, 5.6, 12.4, 4.6, "giantlight"), (3.0, -4.0, 4.6, 4.6, "giant"), (-1.6, 1.0, 17.0, 3.6, "giantmoss")):
            f.egg((x, y, z), (r, r, r * 0.9), ramp, "p%d%d" % (x, y), grain=0.12)
        return
    r = random.Random(5)
    for k in range(10):
        a, far = k / 10 * math.tau, 2.0 + step * 2.9 + r.uniform(-1, 1)
        size = (4.2 - step) * 0.95 * r.uniform(0.7, 1.2)
        f.egg((math.cos(a) * far, math.sin(a) * far, size * 0.8 + [3, 2.5, 0][step - 1] * r.uniform(0, 1)), (size, size, size * 0.9), "giantlight" if k % 3 == 0 else "giant", "s%d" % k, grain=0.14)


def mound(f, step):
    r = random.Random(7)
    f.egg((0, 0, 0.5), (13, 13, 6.4), "sand2", "a", grain=0.16)
    for k in range(13):
        a = k / 13 * math.tau
        wobble = math.sin(step / 4 * math.tau + k * 2.1)
        size = 3.2 + wobble * 1.0
        f.egg((math.cos(a) * (11 + wobble), math.sin(a) * (11 + wobble), 1.0), (size, size, size * 0.8), "sand2", "l%d" % (k % 3), tone=0.05, grain=0.2)
    for k in range(5):                     # clods that jump
        a = k / 5 * math.tau + r.uniform(0, 1)
        up = abs(math.sin(step / 4 * math.pi + k * 1.3)) * 6
        f.egg((math.cos(a) * 6, math.sin(a) * 6, 6.5 + up), 1.5, "duneplate" if k % 2 else "sand2", "c%d" % k)


def things():
    sheet = Image.new("RGBA", (4 * 48, 3 * 48))
    for row, make in enumerate((icicle, boulder, mound)):
        for step in range(4):
            f = Figure("down")
            make(f, step)
            sheet.paste(printed(f, "down", 48), (step * 48, row * 48))
    sheet.save(os.path.join(base.OUT, "..", "boss_things.png"))


if __name__ == "__main__":
    from concurrent.futures import ProcessPoolExecutor
    with ProcessPoolExecutor(6) as pool:
        list(pool.map(base.draw, [name for name in sys.argv[1:] or CREATURES if name in CREATURES]))
    if not sys.argv[1:] or "things" in sys.argv:
        things()
    print("bosses")
