"""Draws the creatures of the island chains, and the kraken with its arms (3.1, D-150). Original art.

    python tools/draw_isle_creatures.py             all of them
    python tools/draw_isle_creatures.py seal        only these

Figures, poses and sheets are those of draw_creatures.py. An arm of the kraken comes up by playing
its dying backwards (kraken.gd)."""
import math
import sys

import numpy as np

import draw_creatures as base
import draw_cave_creatures as caves
from draw_creatures import BLACK, WHITE, crab, giant, turn, wave

NEW = {
    "pengu": "12141e 20283a 303c54 445470 5e7290 8ca4bc", "pengubelly": "4a5468 9aa6b4 c2ccd4 e0e6e8 f4f6f4 ffffff", "pengucheek": "6a4414 c0842c e4ac3c f8cc5c fce48c fff4c0",
    "seal": "262a38 444c5e 626c7e 838d9a a6aeb6 ccd2d4", "sealbelly": "3c3e4a 767c86 9ca0a6 bebfbf d8d8d2 f0eee6", "sealspot": "1e2230 363e50 4c5668 667080 808a96 a0a8b0",
    "tort": "2a2018 4e3c26 6e5834 927848 b49a62 d6c08a", "tortplate": "241a14 403020 5c482c 7c643c 9e8452 c4aa74", "tortskin": "26281e 4a4c38 686a4e 88896a aaa888 ccc9ac",
    "coco": "221a2a 3c3048 5a4460 7c5a72 a47a82 cfa79c", "cocolight": "3c2a30 7a5650 a07a66 c09c80 dcbc9c f2dcc0",
    "iguana": "14161c 262c34 3a444a 525e60 707c78 98a294", "iguanaback": "2c1214 5c2022 86322a b04c34 d47048 f0a070", "iguanalight": "241e22 4c4244 6c5e5a 8e7e74 b0a092 d2c4b2",
    "ash": "161218 2a2228 40343a 5a4a4c 786664 9c8a84", "ashlight": "2c1c1e 5a3a36 7c5248 9c6c5c be8e78 dcb49a", "ember": "7a1c10 c83c14 ec6c1c fc9c34 ffcc60 fff0b0",
    "kraken": "2a1030 521e46 7a2e54 a24860 c86c6e eca294", "krakenlight": "4a2038 94505a bc746a d89c84 eec2a2 fce4c8", "krakendark": "1c0c26 381636 542244 723452 924c62 b87078",
    "krakeneye": "5a3a08 b88414 e8b424 fcdc4c fff088 ffffd0",
}
base.RAMPS.update({k: [tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) for c in v.split()] for k, v in NEW.items()})


def penguin(f, state, t):
    dead = base.fall(f, state, t, 3, 3)
    roll = wave(t) * 0.13 if state == "walk" else 0.0
    for s, shift in ((1, 0.0), (-1, 0.5)):
        swing = wave(t, shift) * 1.7 if state == "walk" else 0.0
        lift = max(0.0, wave(t, shift + 0.25)) * 1.2 if state == "walk" else 0.0
        f.tube([(swing - 0.8, s * 1.9, 0.7 + lift), (swing + 2.4, s * 2.3, 0.5 + lift)], 1.1, 0.9, "beak", "foot" + str(s))
    if not dead and state != "hurt":
        lean = {"windup": 0.12 * t, "strike": -0.25}.get(state, 0.0)
        f.place(turn(roll=roll, pitch=lean), (0, 0, -0.3 if state == "idle" and t else 0.0))
    f.egg((0, 0, 7.0), (3.9, 4.2, 6.2), "pengu")
    f.egg((1.5, 0, 6.5), (3.0, 3.4, 5.3), "pengubelly", "belly")
    f.tube([(-3.0, 0, 3.0), (-5.2, 0, 1.2)], 1.4, 0.7, "pengu", "tail")
    f.egg((0.4, 0, 14.0), (3.1, 3.0, 2.9), "pengu", "head")
    flap = {"strike": 3.4, "windup": 1.5 * t, "walk": 0.9 + abs(wave(t)) * 0.8, "hurt": 3.0}.get(state, 0.3)
    for s in (1, -1):
        f.egg((1.5, s * 2.0, 13.4), (1.6, 1.1, 1.5), "pengucheek", "head")
        f.tube([(0, s * 3.7, 10.2), (-0.4, s * (4.6 + flap * 0.6), 7.0), (-0.9, s * (4.6 + flap), 4.3 + flap * 0.4)], 1.2, 0.8, "pengu", "wing" + str(s), tone=0.1)
        f.eye((2.7, s * 1.7, 14.9), shut=dead)
    f.tube([(3.0, 0, 13.9), (5.6, 0, 13.3)], 0.95, 0.4, "beak", "beak")


def seal(f, state, t):
    f.stout = True
    if state == "die":
        f.place(turn(roll=t * 0.9), (0, 0, 0), (0, -4, 0))
    elif state == "hurt":
        f.place(turn(pitch=0.1), (-1.5, 0, 0))
    hump = abs(wave(t)) * 2.2 if state == "walk" else 0.4 if state == "idle" and t else 0.0
    up = {"windup": 2.0 * t, "strike": -1.5, "die": -3.5 * t}.get(state, 0.0)
    fwd = {"windup": -1.5 * t, "strike": 3.0}.get(state, 0.0)
    f.tube([(-11.0, 0, 1.8), (-6.0, 0, 3.0 + hump * 0.6), (0, 0, 4.6 + hump), (5.0, 0, 5.4 + up * 0.4)], 1.5, 5.0, "seal", grain=0.06)
    f.egg((-1.0, 0, 4.4 + hump), (6.6, 5.2, 4.4), "seal")
    f.tube([(-5.0, 0, 1.9 + hump * 0.3), (1.0, 0, 2.4 + hump * 0.5), (6.2, 0, 3.6)], 2.2, 3.6, "sealbelly", tone=0.05)
    for x, y, z in ((-4.5, 2.4, 6.0), (-1.0, -2.6, 8.0), (1.8, 2.8, 8.0), (-6.5, -1.5, 5.0), (3.5, -2.8, 8.4), (-2.5, 0.8, 8.5)):
        f.egg((x, y, z + hump * 0.8 - 0.3), (1.5, 1.2, 0.9), "sealspot")
    x, h = 9.0 + fwd, 10.0 + up
    f.tube([(5.6, 0, 6.6 + up * 0.4), (x - 0.5, 0, h - 0.6)], 4.2, 3.0, "seal", "neck")
    f.egg((x, 0, h), (3.6, 3.3, 3.2), "seal", "neck")
    f.egg((x + 2.8, 0, h - 0.9), (1.9, 2.0, 1.5), "sealbelly", "nose")
    f.egg((x + 4.5, 0, h - 0.2), (0.7, 0.9, 0.6), "hoof", "nose")
    for s in (1, -1):
        f.eye((x + 2.3, s * 1.9, h + 1.0), shut=state == "die", big=True)
        swing = wave(t, 0.1) * 2.0 if state == "walk" else 0.0
        f.tube([(4.2, s * 4.4, 3.2), (4.0 + swing, s * 7.6, 1.0), (2.4 + swing, s * 9.0, 0.6)], 1.7, 0.9, "seal", "flip" + str(s), tone=-0.1)
        f.tube([(-10.4, s * 0.6, 1.8), (-14.0, s * 2.6, 1.2 + hump * 0.8)], 1.1, 1.5, "seal", "tail" + str(s), flat=0.8)


def tortoise(f, state, t):
    f.stout = True
    dead = base.fall(f, state, t, 4, 6)
    tuck = {"hurt": 4.5, "windup": 2.0 * t, "die": 2.0 * t}.get(state, 0.0)
    sink = 1.6 if state == "hurt" else 0.4 if state == "idle" and t else abs(wave(t)) * 0.4 if state == "walk" else 0.0
    for s in (1, -1):
        for x, shift in ((5.0, 0.0), (-5.0, 0.5)):
            go = wave(t, shift + (0.5 if s < 0 else 0)) if state == "walk" else 0.0
            lift = max(0.0, wave(t, shift + (0.5 if s < 0 else 0) + 0.25)) if state == "walk" else 0.0
            f.tube([(x, s * 4.6, 4.6), (x + go * 1.9, s * 5.6, 1.3 + lift * 1.3)], 2.3, 1.9, "tortskin", "leg%d%d" % (s, x))
    f.egg((0, 0, 5.4 - sink), (9.4, 7.7, 2.6), "tort", "rim")
    f.egg((-0.3, 0, 6.6 - sink), (8.7, 7.1, 7.4), "tort", "shell")
    for x, y in ((0, 0), (4.6, 0), (-4.8, 0), (2.3, 3.9), (2.3, -3.9), (-2.7, 3.9), (-2.7, -3.9), (6.0, 3.0), (6.0, -3.0), (-6.2, 3.0), (-6.2, -3.0)):
        top = 6.6 + 7.4 * math.sqrt(max(0.0, 1 - ((x + 0.3) / 8.7) ** 2 - (y / 7.1) ** 2))
        f.egg((x, y, top - 0.5 - sink), (2.0, 1.7, 1.0), "tortplate", "shell", tone=0.15)
        f.egg((x, y, top - 0.1 - sink), (1.0, 0.8, 0.75), "tort", "shell", tone=0.25)
    bob = wave(t) * 0.6 if state == "walk" else 0.0
    f.tube([(7.0, 0, 5.4 - sink), (11.0 - tuck, 0, 7.6 + bob)], 2.0, 1.9, "tortskin", "neck")
    f.egg((12.4 - tuck, 0, 8.2 + bob), (2.8, 2.3, 2.2), "tortskin", "head")
    f.egg((14.4 - tuck, 0, 7.5 + bob), (1.1, 1.4, 1.0), "tortskin", "head", tone=0.1)
    for s in (1, -1):
        f.eye((13.5 - tuck, s * 1.8, 9.0 + bob), shut=dead)
    f.tube([(-8.6, 0, 4.6), (-11.0, 0, 3.2)], 1.1, 0.5, "tortskin", "tail")


def fire_crab(f, state, t):
    """Its back is cooled lava that still glows in the cracks."""
    caves.recoat(crab, {"crab": "ash", "crablight": "ashlight"})(f, state, t)
    dip = 0.5 if state == "idle" and t else 0.0
    for k, (x, y, z, r) in enumerate(((-0.5, 0, 8.6, 2.9), (-1.0, 3.5, 7.4, 2.2), (-1.0, -3.5, 7.4, 2.2), (-3.2, 1.4, 7.0, 2.0), (-3.0, -1.8, 7.0, 1.9))):
        f.egg((x, y, z - dip), (r, r, r * 0.9), "ash", "lump%d" % k, grain=0.12)
    for x, y, z in ((-0.4, 1.8, 9.0), (-0.6, -1.8, 9.0), (-2.2, 0.2, 9.4), (1.4, 0.9, 9.0), (1.5, -1.1, 8.8), (-2.4, 2.9, 7.9), (-2.4, -3.1, 7.9)):
        f.egg((x, y, z + 0.9 - dip), (1.7, 1.3, 1.2), "ember", "glow", tone=0.05)


def sucker_row(f, points, r0, r1, side, part):
    """Pale suckers along the inner side of an arm."""
    n = len(points)
    for i in range(1, n, 2):
        p, r = np.array(points[i], float), r0 + (r1 - r0) * i / (n - 1)
        way = np.array(points[min(i + 1, n - 1)], float) - np.array(points[i - 1], float)
        way /= np.linalg.norm(way) + 1e-9
        out = np.array([way[2], 0.0, -way[0]]) * side
        for s in (1, -1):
            f.egg(p + out * r * 0.8 + np.array([0, s * r * 0.45, 0]), max(0.55, r * 0.36), "krakenlight", part, tone=0.1)


def arm(f, state, t):
    """One arm out of the sea: it sways, draws back and slams down in front of it."""
    sway = math.sin(t * math.tau) * 2.6 if state in ("walk", "idle") else 0.0
    if state == "idle":
        sway = 1.6 if t else -1.2
    down = 0.0
    bend = 0.25
    if state == "windup":
        bend = 0.25 - 1.0 * t
    elif state == "strike":
        bend = 2.35
    elif state == "hurt":
        bend, sway = -0.3, 3.0
    elif state == "die":
        down = -50.0 * t
        bend = 0.25 + 0.5 * t
    points, at, angle = [], np.array([0.0, 0.0, -9.0 + down]), 0.0
    n = 26
    for i in range(n):
        points.append(tuple(at))
        u = i / n
        angle = bend * min(1.0, u * 1.9) + (1.5 * u ** 3 if state != "strike" else -0.25 * u ** 2)
        step = 2.05
        curl = math.cos(u * 5.4) * 0.95 * (0.3 if state == "strike" else 1.0)      # never a straight needle
        at = at + np.array([math.sin(angle) * step, sway * 0.26 * u + curl, math.cos(angle) * step])
    f.tube(points, 6.4, 1.3, "kraken", "arm", grain=0.05)
    sucker_row(f, points, 6.4, 1.3, 1, "arm")
    for i in range(2, n - 3, 4):       # darker spots on its back
        r = 6.4 - 5.1 * i / (n - 1)
        way = np.array(points[i + 1]) - np.array(points[i - 1]); way /= np.linalg.norm(way)
        f.egg(np.array(points[i]) - np.array([way[2], 0, -way[0]]) * r * 0.7, (r * 0.5, r * 0.55, r * 0.45), "krakendark", "arm")


def kraken(f, state, t):
    """The head: a tall mantle, heavy brows and two yellow eyes. Short arms curl round it in the water."""
    down = -36.0 * t if state == "die" else {"idle": -1.0 if t else 0.0, "windup": -3.0 * t, "strike": 3.0, "hurt": -2.0}.get(state, 0.0)
    lean = {"windup": 0.16 * t, "strike": -0.22, "hurt": 0.14}.get(state, 0.0)
    f.place(turn(pitch=lean), (0, 0, down))
    swell = 0.6 if state == "windup" else 0.0
    f.egg((-5.0, 0, 20.0), (15.5 + swell, 15.0 + swell, 21.0), "kraken", grain=0.07)
    f.egg((-9.0, 0, 33.0), (10.5, 10.5, 12.0), "kraken", grain=0.07)
    f.egg((3.0, 0, 6.0), (14.5, 16.0, 10.0), "kraken")
    for x, y, z, r in ((-2.0, 7.0, 36.0, 2.8), (-4.0, -6.0, 40.0, 2.4), (3.5, 9.0, 27.0, 2.3), (4.5, -8.0, 30.0, 2.9), (-14.0, 9.0, 27.0, 2.9), (-15.0, -9.0, 30.0, 2.6), (2.0, 0.5, 37.5, 2.2), (-9.0, 12.0, 20.0, 2.6), (-9.0, -12.5, 19.0, 2.6)):
        f.egg((x, y, z), (r * 0.8, r, r), "krakendark", "body", tone=0.05)
    for s in (1, -1):                       # fins at the top
        f.tube([(-12.0, s * 7.0, 38.0), (-15.0, s * 14.5, 41.0), (-17.0, s * 18.0, 37.0)], 4.0, 1.0, "krakendark", "fin" + str(s), flat=1.0)
        f.egg((9.0, s * 8.0, 15.0), (5.0, 5.2, 5.0), "krakendark", "socket" + str(s))
        if state != "die" or t < 0.5:
            f.egg((11.8, s * 8.6, 15.0), (3.0, 3.6, 3.6), "krakeneye", "eye" + str(s), tone=0.25)
            f.mark((14.6, s * 9.0, 15.2), {(i, j): BLACK for i in (-1, 0, 1, 2) for j in (0, 1)}, 5)
            f.mark((14.6, s * 9.0, 16.8), {(0, -1): WHITE}, 5)
        angry = -2.0 if state in ("windup", "strike") else 0.0
        f.tube([(11.0, s * 4.0, 18.6 + angry), (11.6, s * 9.0, 20.2), (8.0, s * 13.0, 19.6)], 2.5, 1.8, "kraken", "brow" + str(s))
    if state in ("strike", "windup"):
        open_ = 1.0 if state == "strike" else 0.5 * t
        f.egg((15.8, 0, 5.0), (2.6, 4.2 * (0.6 + open_ * 0.4), 3.6 * open_ + 0.6), "krakendark", "mouth", tone=-0.6)
        f.tube([(16.0, 0, 7.6 + open_), (19.5, 0, 5.8 + open_)], 2.2, 0.7, "horn", "beak")
    phase = t if state in ("walk", "idle") else 0.3
    for k in range(7):                       # arms in the water round it
        a = (k - 3) * 0.62
        c, s = math.cos(a), math.sin(a)
        curl = math.sin(phase * math.tau + k * 1.7) * 2.2
        pts = [(3 + c * 10, s * 13, 0.5), (4 + c * 18, s * 20 + curl, 0.0), (5 + c * 24, s * 26 + curl * 1.4, 3.0 + abs(curl)), (4 + c * 25, s * 30 + curl, 6.5 + abs(curl) * 1.3)]
        f.tube(pts, 4.2, 1.1, "kraken", "feeler%d" % k)


CREATURES = {      # id: (figure, cell, in the water)
    "penguin": (penguin, 48, False), "seal": (seal, 64, False),
    "tortoise": (giant(tortoise, 1.2), 72, False),
    "coconut_crab": (giant(caves.recoat(crab, {"crab": "coco", "crablight": "cocolight"}), 1.4), 56, False),
    "iguana": (lambda f, s, t: caves.lizard(f, s, t, "iguana", "iguanalight", "iguanaback", "iguanaback", BLACK), 64, False),
    "fire_crab": (fire_crab, 48, False),
    "kraken": (kraken, 200, True), "kraken_arm": (giant(arm, 1.25), 136, True),
}
base.CREATURES.update(CREATURES)
base.FLOATS += ("kraken", "kraken_arm")


if __name__ == "__main__":
    from concurrent.futures import ProcessPoolExecutor
    with ProcessPoolExecutor(3) as pool:
        list(pool.map(base.draw, sys.argv[1:] or list(CREATURES)))
    print("isle creatures")
