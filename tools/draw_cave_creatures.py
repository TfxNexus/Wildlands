"""Draws the creatures of the caves, the Deeps and the Core, two or three for each region, and the bandits of
the surface (original art).

    python tools/draw_cave_creatures.py            all of them
    python tools/draw_cave_creatures.py toad       only these

Figures, poses and sheets are those of draw_creatures.py. Creatures that sleep (creatures.json,
"sleeps") have no picture for it: their last picture of dying is what they look like asleep, a heap
of stones, a mushroom, a mound. They wake up by playing that backwards."""
import math
import sys

import numpy as np

import draw_creatures as base
from draw_creatures import BLACK, WHITE, Figure, crab, bat, fall, four_legs, giant, legs, turn, wave, wolf

NEW = {
    "granite": "1c1b26 3a3c4c 565b6c 757c8c 98a1ac c0c8ce", "granitelight": "2c2c3a 5a6070 7c8494 a0a9b4 c2cad0 e6ecee",
    "moss": "1c2a1c 34502c 4e743a 6e964a 94b862 c4d88e",
    "beetle": "1a1a28 2c3448 40506a 5a708c 7e98ae b0c6d2", "beetlelegs": "14141e 262a38 3a4054 525a70 6e788e 929cae",
    "rat": "2a1c1e 4c3632 6a4e44 8a6a58 aa8a72 ccb094", "rattail": "4a2c30 845458 a87472 c49690 dcb6aa f0d6c8",
    "centipede": "2c1014 5a2020 86322a b04e34 d47a48 f0ac70", "centilegs": "3a2010 7c4a1c ac7028 d49a3c ecc068 fae2a4",
    "frost": "141f40 34508a 5278b0 78a2ce a6cbe6 def2fc", "ice": "14284c 2f5f94 4c8aba 76b2d8 aad8ee ecfbff",
    "icedark": "10193a 223a68 365a8a 5078a6 7298c0 a2c4de", "mothfur": "4c5878 8c9cb8 b0c0d6 d0dcea e8f0f8 ffffff",
    "sand": "3a2418 6e4a2c 96693c bc8c54 dab07a f2d6a8", "sandlight": "5a4028 a4814e c4a26c dcc08c eedaac faf0d0",
    "sandstripe": "2c1a18 503024 744830 966440 b48458 d0a880",
    "scarab": "12283a 1c4a5c 28747c 3ea494 74ceac c0f0cc", "scarabgold": "4a2c10 8c5a1a c08a2a e6b640 f8da74 fff4bc",
    "worm": "44201c 84443a ac6450 cc8a6c e4b090 f6d6bc", "wormring": "3a1a1c 6e3632 945246 b47460 d09a80 e8c2a8",
    "mud": "241a1c 48362e 6a5040 8a6c54 a88a6e c8ae90",
    "toad": "1c2a18 38502a 587438 7c9648 a4b864 d2dc94", "toadbelly": "4a4428 948a50 b8ae6a d2ca88 e6e0aa f8f4d0",
    "wart": "3a1c30 703450 9c4e6a c4707e e09c98 f6ccb8",
    "cap": "4a1a24 8c2c34 bc443e dc6c50 f0a078 fcd4ac", "stem": "4c4038 94826e b8a68c d4c4a6 e8dcc2 faf4e2",
    "slug": "2c2818 5a5428 80783a a49c50 c4be74 e4e2a6", "slugback": "1e2214 3a4420 566430 748444 98a65e c2cc8c",
    "seacrab": "10283c 1c4c68 2c7088 46969e 74bcb4 b2e0cc", "seacrablight": "3a4450 7c94a0 a0b8bc c0d4d0 dceae0 f6fcf2",
    "snail": "3a3440 74687a 9a8c9a bcb0b6 d8d0d0 f2ecea", "shell": "3c2228 7c4640 a86a50 cc9268 e6ba88 f8e0b6", "shellband": "2c1c28 5a3440 825050 a87064 c8947e e4bca2",
    "salt": "2c5464 4c8c98 74b4b4 9cd2ca c4eadc effcf2", "saltarm": "2c5464 4a8490 6aa8aa 90c6c0 b8dfd2 e0f4e8",
    "glowback": "0e3440 14606c 1f9a98 4fd6bc a6f7d8 f0fff4", "glowdark": "161430 28264c 3e3c6a 585888 787aa6 a2a6c8",
    "stalker": "120f24 221e3e 352f5a 4c4678 6a6698 9490ba", "stalkerpale": "28264c 4e4c7c 6e6e9e 9092bc b4b8d6 dcdff0",
    "crystal": "2b2f5e 46549a 6a82c4 93b0e2 c2dcf6 f4fbff", "crystalrose": "3d2a5c 66488c 9070b4 b89ad2 dcc6ea faf2fc",
    "violet": "1c1638 342a60 4e4288 6c60ae 948aca c4bee4", "violetlight": "3a3468 6a64a0 8c88c0 aeacd8 ceceea f0f0fb",
    "salamander": "5a3a4a a07c86 c09ca0 dabcb8 eed8d0 fcf2ea", "gill": "5a1830 a03450 cc5468 e8808a f6b0ae ffdcd4",
    "lantern": "142c54 24548c 3c84b4 68b4cc a4dcdc e4faf0", "lanternarm": "142c54 224c80 3674a4 5a9cbe 8cc4d2 c4e6e4",
    "abyss": "1c1a30 38365a 545682 747aa4 9ca4c2 ccd2e0", "abysslight": "3a3a4c 74788e 989eb0 bac0cc d8dce2 f4f6f6",
    "statue": "2a2430 4a414c 6b6066 8d8280 b0a496 d6c9b2", "statuelight": "3c3440 746a6c 98908a b8aea0 d4cab6 f0e8d4",
    "bronze": "3a2620 6b4a30 a07840 d0aa5c f2dc98 fff4cc",
    "ghost": "3c5468 74a0ac 9cc8c8 c0e4da dcf6ea ffffff", "flame": "14606c 1f9a98 4fd6bc a6f7d8 e4fff0 ffffff",
    "raidhood": "161c30 2a3858 3e5480 5c78a6 86a2c6 b8cce0", "raidcoat": "1e1a22 3a3240 564a58 746672 968894 bcb0b8", "raidplate": "24262e 4a505e 6e7686 949cac bcc4d0 e8eef4",
    "leather": "2a1c1e 4c3430 6c4c3c 8e6a4e b08c68 d0b08a", "hood": "2a1420 5a2030 82303a a84848 c86c5c e49c80",
    "skin": "4a2a28 94604c bc846a d8a688 ecc4a4 fae0c6", "steel": "1e2230 48506a 717c94 9ca8ba c4ced8 f0f6fa", "trousers": "1c1c2c 30344a 464c64 5e667e 7a8498 a0aab8",
    "cinder": "140e14 2c2026 46343a 64504e 8a7068 b89c8a", "hot": "5a1414 a42c14 e05a1c fa9a34 ffd470 fff6cc",
    "obsidian": "08060f 191430 2c2450 483c7c 7a6cb8 d4caff", "obsidianlight": "120d22 2a2148 463a78 6a5ca6 a498dc f4f0ff",
    "void": "1a0a30 3c1c68 6a34a4 a060d8 d4a4f8 faecff", "gun": "14161e 2c303c 464c5a 666e7e 8e98a6 c0c8d0", "brass": "3a2620 6b4a30 a07840 d0aa5c f2dc98 fff4cc",
    "bone": "3a3038 807270 a89a90 c8bcaa e2d8c2 f8f2e0", "bonedark": "241c28 4a3e48 6a5c60 8a7c78 a89a90 c8bcaa",
}
base.RAMPS.update({k: [tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) for c in v.split()] for k, v in NEW.items()})
RAMPS = base.RAMPS


def recoat(kind, change):
    """The same figure in other colours. {} of old ramp: new ramp."""
    def drawn(f, state, t):
        kind(f, state, t)
        f.eggs = [(p, a, change.get(r, r), part, tone, grain) for p, a, r, part, tone, grain in f.eggs]
    return drawn


def lunge(state, t, back=1.5, out=3.0):
    return {"windup": -back * t, "strike": out, "hurt": -1.5}.get(state, 0.0)


def shard(f, foot, tip, r, ramp, part):
    """A pointed crystal."""
    foot, tip = np.array(foot, float), np.array(tip, float)
    f.tube([foot, foot + (tip - foot) * 0.6], r, r * 0.95, ramp, part)
    f.tube([foot + (tip - foot) * 0.6, tip], r * 0.95, 0.25, ramp, part, tone=0.25)


# --- On six legs and more -------------------------------------------------------------------
def beetle(f, state, t, coat="beetle", leg="beetlelegs", horn=True, dots=None, big=1.0):
    dead = fall(f, state, t, 3, 0)
    f.at = f.at + f.spin @ np.array([lunge(state, t, 2.0, 4.0), 0, 0])
    legs(f, state, t, 3, 7.6 * big, 3.8, (0.75, 2.35), leg, 0.85, dead=dead)
    dip = 0.4 if state == "idle" and t else 0.0
    z = 5.4 * big - dip
    for s in (1, -1):                                         # two wing cases with a seam
        f.egg((-1.8 * big, s * 1.7 * big, z), (6.0 * big, 3.2 * big, 4.2 * big), coat, "case%d" % s)
        if dots:
            for x in (-4.6, -1.4, 1.4):
                f.egg((x * big, s * 2.9 * big, z + (3.0 - abs(x + 1.4) * 0.22) * big), (0.9, 0.8, 0.7), dots, "case%d" % s, tone=0.6)
    f.egg((4.0 * big, 0, 4.8 * big - dip), (2.5 * big, 3.3 * big, 2.9 * big), coat, "neck", tone=0.12)
    head = (6.4 * big, 0, 4.1 * big - dip)
    f.egg(head, (2.0 * big, 2.1 * big, 1.8 * big), leg, "head", tone=0.1)
    lift = {"windup": -1.5 * t, "strike": 3.0}.get(state, 0.0)
    if horn:
        f.tube([(head[0] + 0.8, 0, head[2] + 0.6), (head[0] + 3.4, 0, head[2] + 2.2 + lift * 0.5), (head[0] + 4.4, 0, head[2] + 5.0 + lift)], 1.1, 0.5, coat, "horn", tone=0.15)
    else:
        for s in (1, -1):
            f.tube([(head[0] + 1, s * 0.8, head[2] + 0.8), (head[0] + 3.4, s * 2.6, head[2] + 2.6)], 0.45, 0.4, leg, "feeler%d" % s)
    for s in (1, -1):
        f.eye((head[0] + 1.2 * big, s * 1.4 * big, head[2] + 0.9), shut=dead, glow=None if dead else (255, 226, 150))


def centipede(f, state, t):
    dead = state == "die"
    if dead:
        f.place(None, (0, 0, 0))
    go = lunge(state, t, 1.0, 3.5)
    n = 11
    phase = t if state == "walk" else 0.1 * t
    rise = {"windup": 7.5 * t, "strike": 2.5}.get(state, 1.2 if state != "die" else 0.0)
    for k in range(n):
        u = k / (n - 1)
        x = -12.5 + u * 20 + go * u
        if dead:                                              # it rolls up
            a = u * 5.2 * t
            x, y = -3 + (x + 3) * (1 - t) + math.cos(a) * 4.6 * t * (0.5 + u * 0.6), math.sin(a) * 4.6 * t * (0.5 + u * 0.6)
        else:
            y = math.sin(u * 1.3 * math.tau - phase * math.tau) * 2.4 * (1 - u * 0.5)
        z = 2.6 + rise * max(0.0, u - 0.62) / 0.38
        r = 2.0 + 0.5 * math.sin(u * math.pi)
        f.egg((x, y, z), (1.9, r, 1.75), "centipede", "ring%d" % k, tone=0.1 * (k % 2))
        if k in (0, n - 1):
            continue
        for s in (1, -1):
            swing = math.sin((phase * 2 + k * 0.27 + (s > 0) * 0.5) * math.tau) * 1.5 if state == "walk" else 0.0
            f.tube([(x, y + s * r * 0.8, z), (x + swing * 0.5, y + s * (r + 1.8), z + 0.5), (x + swing - 0.6, y + s * (r + 3.4), 0.5 if not dead else 2.0)], 0.55, 0.4, "centilegs", "leg%d%d" % (k, s))
    hx, hz = x + 1.9, z + 0.3
    f.egg((hx, y, hz), (2.5, 2.5, 2.0), "centipede", "head", tone=0.22)
    open_ = {"windup": 1.4 * t, "strike": 0.2}.get(state, 0.7)
    for s in (1, -1):
        f.tube([(hx + 1.2, y + s * 1.4, hz - 0.6), (hx + 3.2, y + s * (1.4 + open_), hz - 1.0), (hx + 4.6, y + s * (0.4 + open_ * 0.6), hz - 1.3)], 0.75, 0.4, "centilegs", "jaw%d" % s)
        f.tube([(hx + 0.8, y + s * 0.9, hz + 1.2), (hx + 3.6, y + s * 3.2, hz + 3.6)], 0.4, 0.35, "centipede", "feeler%d" % s)
        f.eye((hx + 1.3, y + s * 1.3, hz + 1.0), shut=dead, glow=None if dead else (255, 236, 140))


# --- On four ---------------------------------------------------------------------------------
def rat(f, state, t):
    d = {"coat": "rat", "sock": "rattail", "toe": "rattail", "leg": 3.6, "wide": 2.1, "stride": 2.4, "thigh": 1.5, "shin": 0.8, "paw": 0.9,
         "chest": (2.6, 5.6, (3.4, 3.0, 3.1)), "rump": (-2.8, 6.0, (4.0, 3.5, 3.7)), "neck": (2.6, 2.1), "head": (6.8, 7.4),
         "aim": ((-1.0, 0.4), (2.0, -0.6)), "lean": 0.1, "grain": 0.16}
    x, h, dead = four_legs(f, state, t, d)
    sway = wave(t) * 2.0 if state == "walk" else (1.0 if state == "idle" and t else 0.0)
    f.tube([(-6.2, 0, 5.2), (-9.5, sway * 0.4, 3.4), (-13.0, sway, 3.0), (-16.0, -sway * 0.6, 4.4)], 0.95, 0.45, "rattail", "tail")
    f.egg((x, 0, h), (2.7, 2.5, 2.4), "rat", "head", tone=0.1)
    f.tube([(x + 1.6, 0, h - 0.5), (x + 4.6, 0, h - 1.1)], 1.6, 0.8, "rat", "snout", tone=0.2)
    f.egg((x + 5.4, 0, h - 1.0), 0.7, "rattail", "nose")
    for s in (1, -1):
        f.egg((x - 0.8, s * 2.3, h + 2.4), (0.8, 1.9, 2.0), "rat", "ear%d" % s, tone=-0.1)
        f.egg((x - 0.2, s * 2.3, h + 2.4), (0.6, 1.2, 1.3), "rattail", "ear%d" % s)
        f.eye((x + 1.6, s * 1.7, h + 0.8), shut=dead)


def lizard(f, state, t, coat="sand", light="sandlight", back="sandstripe", frill=None, glow=(252, 226, 96)):
    """Low, legs to the sides, a long tail."""
    dead = fall(f, state, t, 3, 0)
    f.stout = True
    f.at = f.at + f.spin @ np.array([lunge(state, t, 2.0, 4.0), 0, 0])
    for i, (x, s, shift) in enumerate(((4.0, 1, 0), (4.0, -1, 0.5), (-4.4, 1, 0.5), (-4.4, -1, 0))):
        swing = wave(t, shift) * 2.4 if state == "walk" else 0.0
        lift = max(0.0, wave(t, shift + 0.25)) * 1.4 if state == "walk" else 0.0
        out = 5.6 if not dead else 4.0
        f.tube([(x, s * 2.2, 4.0), (x + swing * 0.4 - 0.4, s * out * 0.9, 3.8 + lift), (x + swing + 1.0, s * out, 0.7 + lift)], 1.3, 0.8, coat, "leg%d" % i)
        f.egg((x + swing + 1.8, s * out, 0.6 + lift), (1.5, 1.0, 0.6), light, "leg%d" % i)
    bend = wave(t) * 1.6 if state == "walk" else (0.9 if state == "idle" and t else 0.0)
    f.tube([(-6.5, 0, 4.0), (-11.0, bend * 0.5, 2.8), (-15.0, bend, 2.0), (-19.0, -bend * 0.6, 1.8)], 2.7, 0.5, coat, "body", grain=0.08)
    f.tube([(-6.5, 0, 4.2), (0, 0, 4.7), (5.5, 0, 4.8)], 2.9, 3.0, coat, "body", grain=0.08)
    f.tube([(-5, 0, 3.0), (5, 0, 3.4)], 2.4, 2.5, light, "body")
    for x in (-9.5, -6.0, -2.6, 0.8, 4.0):                    # bands over the back
        z = 6.8 if x > -7 else 4.6
        f.tube([(x, -1.7, z - 0.5), (x, 0, z + 0.2), (x, 1.7, z - 0.5)], 0.75, 0.75, back, "body")
    nod = -0.4 if state == "idle" and t else 0.0
    up = {"windup": 1.8 * t, "strike": 0.4}.get(state, 0.0)
    x, h = 9.4, 5.8 + nod + up
    f.tube([(5.0, 0, 4.9), (x - 1, 0, h)], 2.7, 2.4, coat, "body")
    f.egg((x, 0, h), (3.1, 2.8, 2.2), coat, "head", tone=0.12)
    gape = {"windup": 1.0 * t, "strike": 1.8}.get(state, 0.0)
    f.tube([(x + 1.6, 0, h + 0.1), (x + 4.4, 0, h - 0.2 + gape * 0.4)], 2.0, 1.4, coat, "head", tone=0.2)
    f.tube([(x + 1.2, 0, h - 1.0 - gape * 0.6), (x + 3.9, 0, h - 1.4 - gape)], 1.6, 1.0, "tongue" if gape else light, "jaw")
    if frill:
        for s in (1, -1):
            for k, a in enumerate((0.1, 0.65, 1.2)):
                flick = 0.7 * wave(t, k * 0.2) if state in ("walk", "idle") else 0.0
                f.tube([(x - 2.0, s * 2.2, h + 0.4), (x - 4.6 - k * 0.3 + flick, s * (4.8 + 0.6 * math.cos(a)), h + 0.2 + 5.0 * math.sin(a))], 0.8, 0.45, frill, "gill%d%d" % (s, k))
    for s in (1, -1):
        f.eye((x + 1.0, s * 2.0, h + 1.5), shut=dead, glow=None if dead else glow)


def stalker(f, state, t):
    """A big cat of the dark, with shining spots."""
    d = {"coat": "stalker", "sock": "stalker", "toe": "stalkerpale", "leg": 7.4, "wide": 2.6, "stride": 3.4, "thigh": 2.1, "shin": 1.3, "paw": 1.5,
         "chest": (4.6, 10.0, (4.8, 3.9, 4.3)), "rump": (-5.2, 9.8, (4.6, 3.6, 4.0)), "neck": (3.4, 3.0), "head": (10.6, 13.2),
         "aim": ((-2.0, -3.5), (3.4, -1.0)), "lean": 0.16, "dive": -0.05, "grain": 0.05}
    x, h, dead = four_legs(f, state, t, d)
    wag = wave(t) * 2.0 if state == "walk" else (1.4 if state == "idle" and t else 0.0)
    f.tube([(-9.0, 0, 11.0), (-13.0, wag * 0.5, 9.0), (-16.5, wag, 10.5), (-18.4, wag * 1.2, 14.0)], 1.4, 1.0, "stalker", "tail")
    f.egg((-18.6, wag * 1.2, 14.8), 1.5, "glowback", "tail", tone=0.4)
    for px, s, z in ((5, 1, 12.6), (1.6, 1, 11.8), (-2, 1, 12.2), (-5.6, 1, 12.2), (3.2, 1, 9.6), (-4, 1, 9.4)):
        for side in (1, -1):
            f.egg((px, side * 3.0, z), (0.95, 0.9, 0.95), "glowback", tone=0.5)
    f.egg((x, 0, h), (3.5, 3.5, 3.1), "stalker", "head", tone=0.1)
    f.tube([(x + 2, 0, h - 0.8), (x + 4.6, 0, h - 1.2)], 2.0, 1.5, "stalkerpale", "snout")
    f.egg((x + 5.7, 0, h - 0.5), (0.8, 0.9, 0.7), "glowback", "nose")
    for s in (1, -1):
        f.tube([(x - 0.8, s * 2.0, h + 2.2), (x - 1.8, s * 3.6, h + 6.4)], 1.5, 0.4, "stalker", "ear%d" % s)
        if state in ("windup", "strike"):
            f.mark((x + 5.0, s * 1.0, h - 2.4), {(0, 0): WHITE, (0, 1): WHITE}, 3)
        f.eye((x + 2.5, s * 2.0, h + 0.8), shut=dead, glow=None if dead else (166, 247, 216), big=not dead)


def toad(f, state, t):
    dead = fall(f, state, t, 3, 0)
    hop = [0, 2.5, 5.0, 4.0, 1.5, 0][int(round(t * 6)) % 6] if state == "walk" else 0.0
    puff = {"windup": 1.6 * t, "idle": 0.5 * t}.get(state, 0.0)
    f.at = f.at + f.spin @ np.array([lunge(state, t, 1.0, 1.5), 0, hop])
    for s in (1, -1):
        back = 2.0 if hop > 2 else 0.0
        f.tube([(-3.5, s * 4.0, 4.4), (-1.2 - back, s * 7.0, 4.6 - back * 0.5), (-4.4 - back * 2, s * 6.8, 0.8)], 2.1, 1.1, "toad", "hind%d" % s)
        f.egg((-2.8 - back * 2, s * 7.2, 0.6), (2.4, 1.3, 0.7), "toadbelly", "hind%d" % s)
        f.tube([(3.2, s * 3.8, 3.6), (4.6, s * 5.0, 0.8)], 1.3, 0.9, "toad", "front%d" % s)
        f.egg((5.4, s * 5.2, 0.6), (1.5, 1.2, 0.6), "toadbelly", "front%d" % s)
    f.egg((-0.6, 0, 5.4), (6.2, 5.6, 4.6), "toad", grain=0.14)
    f.egg((1.8, 0, 3.6), (4.4 + puff * 0.5, 4.8 + puff, 3.0 + puff * 0.6), "toadbelly", tone=0.05)
    f.egg((3.4, 0, 7.0), (4.0, 5.0, 3.0), "toad", "head", tone=0.08)
    for x, y, z, r in ((-3.4, 2.6, 8.8, 1.1), (-1.2, -2.6, 9.4, 1.2), (-4.6, -1.4, 8.4, 1.0), (0.2, 1.0, 9.8, 0.9)):
        f.egg((x, y, z), r, "wart")
    if state in ("windup", "strike") and f.way != "up":
        wide = 3 if state == "strike" else 2
        f.mark((7.0, 0, 5.6), {(i, j): RAMPS["mark"][1 if j else 0] for i in range(-wide, wide + 1) for j in range(2 if state == "strike" else 1)}, 6)
    for s in (1, -1):
        f.egg((3.8, s * 3.2, 9.6), (1.8, 1.7, 1.8), "toad", "lid%d" % s, tone=0.12)
        f.eye((5.2, s * 3.4, 10.0), shut=dead, glow=None if dead else (252, 196, 70), big=not dead)


# --- What sleeps ------------------------------------------------------------------------------
def golem(f, state, t, coat="granite", light="granitelight", extra="moss", spikes=False):
    """Boulders that got up. Its last picture of dying is a heap."""
    down = t if state == "die" else 0.0
    bob = {"idle": -0.4 * t, "walk": abs(wave(t)) * 0.9}.get(state, 0.0)
    go = lunge(state, t, 1.0, 2.0)
    mix = lambda a, b: tuple(x + (y - x) * down for x, y in zip(a, b))
    sway = wave(t) * 0.7 if state == "walk" else 0.0
    for s in (1, -1):
        step = wave(t, 0.5 if s > 0 else 0.0) * 2.4 if state == "walk" else 0.0
        lift = max(0.0, wave(t, (0.5 if s > 0 else 0.0) + 0.25)) * 1.6 if state == "walk" else 0.0
        f.egg(mix((step, s * 3.0, 4.2 + lift), (1.5, s * 4.8, 2.4)), (2.3, 2.3, 2.8), coat, "leg%d" % s, grain=0.12)
        f.egg(mix((step + 0.8, s * 3.1, 1.6 + lift), (4.0, s * 2.4, 1.8)), (2.9, 2.5, 1.7), light, "foot%d" % s, grain=0.1)
    f.egg(mix((go, sway, 11.0 + bob), (-1.6, 0, 4.6)), (4.8, 6.0, 5.2), coat, "body", grain=0.16)
    f.egg(mix((go - 0.6, sway, 14.2 + bob), (-2.6, 0.6, 7.4)), (4.0, 5.4, 2.8), light, "top", grain=0.12)
    f.egg(mix((go - 1.4, sway - 1.6, 16.6 + bob), (-3.4, -1.0, 9.6)), (2.6, 2.6, 1.1), extra, "top")
    f.egg(mix((go + 4.2, sway, 14.6 + bob), (4.2, 1.2, 4.0)), (2.9, 3.0, 2.7), light, "head", grain=0.08)
    raise_ = {"windup": 8.5 * t, "strike": -1.5}.get(state, 0.0)
    out = {"windup": -1.0 * t, "strike": 6.0}.get(state, 0.0)
    for s in (1, -1):
        swing = wave(t, 0.0 if s > 0 else 0.5) * 2.2 if state == "walk" else 0.0
        f.egg(mix((go, sway + s * 6.8, 13.2 + bob), (-2.0, s * 6.4, 3.2)), (2.7, 2.6, 2.8), coat, "shoulder%d" % s, grain=0.14)
        f.egg(mix((go + 1.2 + swing * 0.5 + out * 0.4, sway + s * 8.2, 9.4 + bob + raise_ * 0.6), (0.4, s * 7.8, 2.2)), (2.0, 2.0, 2.6), coat, "arm%d" % s, grain=0.1)
        f.egg(mix((go + 2.4 + swing + out, sway + s * (8.2 - (2.0 if state == "strike" else 0.0)), 5.2 + bob + raise_), (3.6, s * 6.6, 1.9)), (2.9, 2.6, 2.7), light, "fist%d" % s, grain=0.12)
    if spikes:
        for x, y, z, a, b in ((-2, 2.4, 14.5, -1.2, 1.6), (-2.6, -2.0, 14.8, -1.8, -1.4), (0, 0, 15.6, -0.4, 0.2), (-3.6, 0.4, 12.6, -2.6, 0.3)):
            foot = mix((go + x, sway + y, z + bob), (x - 1.6, y, 6.6))
            shard(f, foot, (foot[0] + a, foot[1] + b, foot[2] + 5.6), 1.4, extra, "spike%.1f" % y)
    if down < 0.6:
        for s in (1, -1):
            f.eye((go + 6.6, sway + s * 1.3, 15.2 + bob), glow=(150, 236, 255) if spikes else (255, 208, 96))


def guard(f, state, t):
    """A statue of the buried city, with a bronze shield and mace. In pieces when it sleeps."""
    down = t if state == "die" else 0.0
    mix = lambda a, b: tuple(x + (y - x) * down for x, y in zip(a, b))
    bob = {"idle": 0.0, "walk": abs(wave(t)) * 0.7}.get(state, 0.0)
    go = lunge(state, t, 1.0, 2.5)
    for s in (1, -1):
        step = wave(t, 0.5 if s > 0 else 0.0) * 2.6 if state == "walk" else 0.0
        lift = max(0.0, wave(t, (0.5 if s > 0 else 0.0) + 0.25)) * 1.4 if state == "walk" else 0.0
        a, b = mix((step * 0.3, s * 2.0, 8.0), (2.0, s * 3.4, 2.0)), mix((step, s * 2.1, 1.5 + lift), (5.4, s * 4.0, 1.6))
        f.tube([a, b], 1.9, 1.6, "statue", "leg%d" % s, grain=0.08)
        f.egg((b[0] + 0.8, b[1], b[2] - 0.4), (2.2, 1.6, 1.1), "statuelight", "leg%d" % s)
    f.egg(mix((go * 0.6, 0, 8.6 + bob), (-1.0, 0, 2.6)), (3.0, 3.7, 2.6), "bronze", "skirt")
    f.egg(mix((go, 0, 13.0 + bob), (-3.0, 0.8, 4.0)), (3.4, 4.4, 4.4), "statue", "body", grain=0.1)
    f.egg(mix((go + 0.8, 0, 14.6 + bob), (-2.0, 0.8, 5.8)), (3.0, 4.0, 2.6), "statuelight", "body")
    head = mix((go + 1.2, 0, 19.6 + bob), (6.0, -4.6, 2.8))
    f.egg(head, (2.8, 2.7, 3.0), "statuelight", "head")
    f.egg((head[0] - 0.4, head[1], head[2] + 1.6), (2.9, 2.9, 1.9), "bronze", "helm")
    f.tube([(head[0] + 1.6, head[1], head[2] + 3.4), (head[0] - 0.6, head[1], head[2] + 5.0), (head[0] - 3.4, head[1], head[2] + 3.0)], 0.9, 0.8, "ruby", "crest")
    # a shield on its left arm, a mace in its right hand
    hold = {"windup": -1.0 * t, "strike": -1.5}.get(state, 0.0)
    arm = mix((go + 2.6 + hold, 5.8, 12.0 + bob), (-1.0, 7.0, 1.6))
    f.tube([mix((go, 4.4, 15.4 + bob), (-3.0, 4.6, 3.4)), arm], 1.6, 1.3, "statue", "armL")
    f.egg((arm[0] + 1.4, arm[1] + 0.8, arm[2]), (1.1, 3.6, 4.2) if down < 0.5 else (3.8, 3.6, 0.9), "bronze", "shield")
    f.egg((arm[0] + 2.4, arm[1] + 0.9, arm[2]) if down < 0.5 else (arm[0] + 1.4, arm[1] + 0.8, arm[2] + 1.0), 1.2, "statuelight", "boss")
    if state == "windup":
        hand, tip = (go - 0.6, -6.4, 13 + 6.5 * t), (go - 4.5 * t, -6.4, 19 + 6 * t)
    elif state == "strike":
        hand, tip = (go + 5.5, -4.0, 11.5), (go + 11.5, -3.0, 8.5)
    else:
        swing = wave(t) * 1.6 if state == "walk" else 0.0
        hand, tip = mix((go + 2.4 + swing, -6.4, 10.4 + bob), (0.6, -7.6, 1.4)), mix((go + 5.0 + swing, -7.0, 17.0 + bob), (7.4, -8.6, 1.6))
    f.tube([mix((go, -4.4, 15.4 + bob), (-3.0, -4.0, 3.2)), hand], 1.6, 1.3, "statue", "armR")
    f.tube([hand, tip], 0.8, 0.8, "bonedark", "mace")
    f.egg(tip, 2.3, "bronze", "maceend", grain=0.3)
    if down < 0.6:
        for s in (1, -1):
            f.eye((head[0] + 2.6, s * 1.1, head[2]), glow=(134, 240, 218))


def capling(f, state, t, cap="cap", spots="stem", stem="stem", eyes=None):
    """A mushroom on two feet. Asleep it is only a mushroom."""
    down = t if state == "die" else 0.0
    bob = abs(wave(t)) * 1.4 if state == "walk" else (-0.4 * t if state == "idle" else 0.0)
    tilt = {"windup": 0.35 * t, "strike": -0.55, "hurt": 0.3}.get(state, wave(t) * 0.1 if state == "walk" else 0.0)
    go = lunge(state, t, 1.0, 3.0)
    for s in (1, -1):
        step = wave(t, 0.5 if s > 0 else 0.0) * 2.2 if state == "walk" else 0.0
        lift = max(0.0, wave(t, (0.5 if s > 0 else 0.0) + 0.25)) * 1.6 if state == "walk" else 0.0
        f.egg((step * (1 - down) + 0.6, s * 2.0, 1.2 + lift - down * 1.6), (2.0, 1.5, 1.3), stem, "foot%d" % s, tone=-0.15)
    z = 1.0 + (1 - down) * 1.6 + bob
    f.tube([(go * 0.4, 0, z), (go * 0.8, 0, z + 8.0)], 3.4, 2.7, stem, "stem", grain=0.05)
    for s in (1, -1):
        up = {"windup": 3.5 * t, "strike": 0.5}.get(state, 0.0)
        if down < 0.7:
            f.tube([(go * 0.7, s * 2.6, z + 3.4), (go + 1.6, s * 4.8, z + 2.4 + up)], 0.9, 0.8, stem, "hand%d" % s, tone=-0.05)
    old = f.spin, f.at.copy()
    f.spin, f.at = old[0] @ turn(pitch=tilt), old[1] + old[0] @ np.array([go, 0, z + 8.4])
    f.egg((0, 0, 1.0), (7.6, 7.6, 2.0), spots, "gills", tone=-0.35)
    for k in range(9):                                        # the cap: rings that get narrower
        u = k / 8.0
        r = 8.0 * math.sqrt(1 - (u * 0.94) ** 2)
        f.egg((0, 0, 1.6 + u * 5.4), (r, r, 1.4), cap, "cap")
    for a, u, r in ((0.3, 0.55, 1.6), (1.5, 0.35, 1.4), (2.7, 0.6, 1.7), (3.9, 0.35, 1.5), (5.1, 0.6, 1.5), (0.9, 0.95, 1.7), (4.6, 0.05, 1.1), (2.1, 0.08, 1.2)):
        out = 8.0 * math.sqrt(1 - (u * 0.94) ** 2) * 0.93
        f.egg((math.cos(a) * out, math.sin(a) * out, 2.3 + u * 5.4), (r, r, r * 0.8), spots, "cap", tone=0.15)
    f.spin, f.at = old
    if down < 0.6:
        for s in (1, -1):
            f.eye((go * 0.7 + 3.0, s * 1.4, z + 2.2), glow=eyes, big=True)


def worm(f, state, t):
    """Comes up out of the sand. Asleep there is only a mound."""
    down = t if state == "die" else 0.0
    sway = wave(t) * 1.6 if state == "walk" else (0.6 * t if state == "idle" else 0.0)
    high = (15.0 + {"windup": 4.0 * t, "strike": -5.0, "hurt": -2.0}.get(state, 0.0)) * (1 - down) + 0.5
    out = {"windup": -3.5 * t, "strike": 9.5, "hurt": -2.0}.get(state, 2.0) * (1 - down)
    n = 13
    for k in range(n):
        u = k / (n - 1)
        x = -2.0 * math.sin(u * math.pi) * (1 - down) + out * u ** 2
        y = sway * math.sin(u * 2.6)
        z = high * math.sin(u * math.pi * 0.5) ** 0.9
        r = 3.5 - 0.6 * u
        if down < 0.95:
            f.egg((x, y, z), (r, r, 1.7), "worm" if k % 2 else "wormring", "ring%d" % (k // 2), tone=0.05)
    if down < 0.95:
        tip = np.array((x, y, z))
        way = np.array((0.75 if state != "strike" else 0.95, 0, 0.65 if state != "strike" else 0.1))
        f.egg(tip + way * 1.2, (2.9, 3.1, 2.7), "worm", "head", tone=0.12)
        gape = {"windup": 1.0 * t, "strike": 1.6}.get(state, 0.35)
        f.egg(tip + way * 2.9, (1.4, 1.5 + gape * 0.5, 1.3 + gape * 0.5), "tongue", "mouth", tone=-0.3)
        for k in range(6):
            a = k / 6.0 * math.tau
            o = 1.7 + gape * 0.7
            f.tube([tip + way * 2.2 + np.array((0, math.cos(a) * o, math.sin(a) * o)), tip + way * 4.2 + np.array((0, math.cos(a) * o * 0.6, math.sin(a) * o * 0.6))], 0.65, 0.35, "ivory", "tooth%d" % k)
    for k in range(9):                                        # the sand it threw up
        a = k / 9.0 * math.tau
        r = 5.2 - down * 1.4
        f.egg((math.cos(a) * r, math.sin(a) * r, 0.7), (2.5, 2.5, 1.7 + 0.5 * (k % 2)), "sand", "mound", grain=0.2)
    f.egg((0, 0, 0.6 + down * 1.0), (4.6, 4.6, 1.3 + 1.6 * down), "sandstripe" if down < 0.8 else "sand", "mound", tone=-0.1, grain=0.2)


def sentinel(f, state, t):
    """A watcher of the people before: an iron ball that hangs in the air, with one eye."""
    down = t if state == "die" else 0.0
    bob = {"idle": 0.9 * t, "walk": wave(t) * 0.8}.get(state, 0.0)
    z = (13.0 + bob) * (1 - down) + 4.6 * down
    go = {"windup": -2.0 * t, "strike": 2.5, "hurt": -2.0}.get(state, 0.0)
    lean = -0.5 * down
    f.egg((go, 0, z), (5.6, 5.6, 5.4), "gun", "ball", grain=0.06)
    f.egg((go, 0, z + 2.6), (4.8, 4.8, 3.2), "gun", "ball", tone=0.14)
    for k in range(18):                                       # a belt of brass round it
        a = k / 18 * math.tau
        f.egg((go + math.cos(a) * 5.7, math.sin(a) * 5.7, z - 0.4 + lean * math.sin(a) * 4), (1.2, 1.2, 1.0), "brass", "belt")
    f.egg((go + 4.4, 0, z + 1.2), (2.2, 2.9, 2.7), "brass", "rim")
    eye = "cinder" if down > 0.3 else "hot"
    f.egg((go + 5.7, 0, z + 1.2), (1.5, 2.0, 1.9), eye, "eye", tone={"windup": 0.5 * t, "strike": 0.7}.get(state, 0.25))
    f.tube([(go - 0.5, 0, z + 5), (go - 1.0, 0, z + 8.6)], 0.7, 0.5, "brass", "rod")
    f.egg((go - 1.0, 0, z + 9.2), 1.1, eye, "rod", tone=0.3)
    for s in (1, -1):                                         # two thin arms hang down
        swing = wave(t, 0.25 * s) * 1.4 if state == "walk" else 0.0
        reach = {"windup": 2.0 * t, "strike": 3.5}.get(state, 0.0)
        low = max(0.8, z - 9.5)
        f.tube([(go, s * 5.0, z - 2.4), (go - 0.6 + swing * 0.5, s * (6.8 + down * 2), z - 5.4), (go + 1.0 + swing + reach, s * (5.6 + down * 4), low)], 0.95, 0.7, "gun", "arm%d" % s)
        f.egg((go + 1.2 + swing + reach, s * (5.6 + down * 4), low), 1.3, "brass", "arm%d" % s)


# --- What creeps -------------------------------------------------------------------------------
def slug(f, state, t, coat="slug", back="slugback", load=""):
    """Alone, under a shell ("shell") or with crystals on its back ("crystals")."""
    dead = state == "die"
    ripple = wave(t) if state in ("walk", "idle") else 0.0
    long = 1.0 + 0.08 * ripple - (0.35 * t if dead else 0.0)
    f.at = f.at + f.spin @ np.array([lunge(state, t, 0.5, 1.0), 0, 0])
    f.tube([(-9.0 * long, 0, 1.0), (-4, 0, 2.2), (3, 0, 2.4), (6.0 * long, 0, 2.6)], 1.2, 3.0, coat, "body")
    f.tube([(-8.6 * long, 0, 0.7), (7.4 * long, 0, 0.8)], 1.7, 2.9, back, "foot", flat=1.15)
    if not load:
        f.tube([(-5.0, 0, 4.0), (0, 0, 5.2), (3.4, 0, 4.4)], 2.2, 2.6, back, "mantle", grain=0.2)
        for x, y in ((-3.4, 1.4), (-0.6, -1.6), (1.6, 1.3), (-2.0, -0.6)):
            f.egg((x, y, 6.6), 0.8, "wart", "mantle")
    elif load == "shell":
        turns = 26
        for k in range(turns):                                # wound up from the middle
            u = k / (turns - 1)
            a = -0.6 + u * 2.3 * math.tau
            r = 0.4 + 3.9 * u
            size = 1.4 + 2.3 * u
            f.egg((-2.2 + math.cos(a) * r, 0, 7.6 + math.sin(a) * r), (size, 3.6 - 1.0 * u + 1.2 * (1 - u), size), "shellband" if int(u * 9) % 2 else "shell", "turn%d" % int(u * 2.3 + 0.35))
    else:
        for k, (x, y, a, b, h, r) in enumerate(((-1.5, 0, -1.4, 0, 10.5, 2.3), (-4.6, 1.2, -3.6, 2.0, 7.5, 1.7), (1.6, -1.0, 1.4, -1.6, 7.6, 1.7), (-3.6, -1.6, -2.4, -3.4, 6.2, 1.5), (1.4, 1.8, 1.6, 3.2, 5.6, 1.4))):
            shard(f, (x, y, 3.0), (x + a, y + b, 3.0 + h), r, "crystal" if k % 2 == 0 else "crystalrose", "shard%d" % k)
    x = 7.4 * long
    tuck = 1.0 if state in ("hurt", "windup") or dead else 0.0
    f.egg((x, 0, 3.4 - tuck), (2.5, 2.4, 2.3), coat, "head", tone=0.12)
    for s in (1, -1):
        tall = 4.6 - 3.4 * tuck
        f.tube([(x + 0.4, s * 1.0, 4.8 - tuck), (x + 1.6, s * 1.9, 4.8 - tuck + tall)], 0.6, 0.55, coat, "stalk%d" % s)
        f.egg((x + 1.7, s * 2.0, 5.2 - tuck + tall), 1.0, "hoof", "stalk%d" % s)
        if not dead:
            f.mark((x + 2.5, s * 2.0, 5.5 - tuck + tall), {(0, 0): WHITE}, 3)


# --- What flies and floats ----------------------------------------------------------------------
def moth(f, state, t):
    up = 12.0
    flap = {"idle": 0.9 if not t else -0.3, "walk": math.cos(t * math.tau) * 1.0, "windup": 1.1 * t, "strike": -0.6, "hurt": 0.2, "die": -0.5}[state]
    if state == "die":
        up = 12.0 * (1 - t) + 2.2
    f.place(turn(yaw=-0.75 if f.way == "side" else 0.0), (lunge(state, t), 0, up - flap * 1.2))
    f.tube([(-4.4, 0, -1.6), (0, 0, 0)], 1.4, 2.1, "mothfur", grain=0.15)
    f.egg((1.4, 0, 0.8), (2.0, 2.2, 2.0), "mothfur", "neck", tone=0.15, grain=0.2)
    f.egg((3.4, 0, 1.2), (1.7, 1.8, 1.7), "mothfur", "head")
    for s in (1, -1):
        for wing, (x0, reach, deep, ramp) in enumerate(((1.4, 10.0, 5.2, "frost"), (-1.8, 7.6, 4.6, "ice"))):
            for k in range(1, 15):
                u = k / 14.0
                y, z = s * (1.2 + reach * u * math.cos(flap * 0.8)), 1.2 + reach * u * math.sin(flap * 0.8)
                wide = deep * math.sin(math.pi * min(1, 0.18 + u * 0.82)) ** 0.7
                x = x0 + (1.6 - wing * 2.4) * u
                f.tube([(x + wide * 0.5, y, z), (x - wide * 0.5, y, z - 0.3)], 0.55, 0.5, ramp, "wing%d%d" % (wing, s))
            y, z = s * (1.2 + reach * 0.62 * math.cos(flap * 0.8)), 1.6 + reach * 0.62 * math.sin(flap * 0.8)
            f.egg((x0 + (1.6 - wing * 2.4) * 0.62, y, z), (1.2, 1.2, 0.7), "icedark", "wing%d%d" % (wing, s), tone=0.2)
        f.tube([(4.4, s * 0.8, 2.2), (6.6, s * 2.4, 4.8)], 0.45, 0.5, "mothfur", "feeler%d" % s)
        f.eye((4.6, s * 1.1, 1.6), shut=state == "die")


def drifter(f, state, t, bell="salt", arm="saltarm", heart=None):
    """A jellyfish that floats in the damp air."""
    pulse = {"idle": 0.4 * t, "walk": wave(t) * 0.7, "windup": 1.0 * t, "strike": -1.0, "hurt": -0.5, "die": -1.2 * t}[state]
    up = 12.5 + pulse * 0.8
    if state == "die":
        up = 12.5 - 9.0 * t
    wide, tall = 5.8 - pulse, 4.8 + pulse * 0.9
    go = lunge(state, t, 1.0, 2.0)
    f.egg((go, 0, up), (wide, wide, tall), bell, "bell")
    f.egg((go, 0, up - 1.8), (wide * 1.06, wide * 1.06, 1.7), bell, "bell", tone=-0.15)
    if heart:
        f.egg((go + 0.6, 0, up + 1.4), (3.0, 3.0, 2.8), heart, "bell", tone=0.4)
    reach = 3.0 if state == "strike" else 0.0
    for k in range(8):
        a = (k + 0.5) / 8.0 * math.tau
        x, y = math.cos(a) * wide * 0.72, math.sin(a) * wide * 0.72
        sway = math.sin(t * math.tau + k) * 1.1
        low = max(0.6, up - 11.5 + reach)
        f.tube([(go + x, y, up - 3), (go + x * (1.1 + reach * 0.2) + sway * 0.5, y * (1.1 + reach * 0.2) + sway, (up - 3 + low) * 0.5), (go + x * (0.9 + reach * 0.35) - sway, y * (0.9 + reach * 0.35), low)], 0.75, 0.5, arm, "arm%d" % k)
    for s in (1, -1):
        f.eye((go + wide * 0.9, s * 1.8, up - 0.4), shut=state == "die")


def wisp(f, state, t):
    """The ghost of somebody from the city: a hood, two hands, a cold flame where the heart was."""
    up = 6.0 + {"idle": 0.8 * t, "walk": wave(t) * 0.9}.get(state, 0.0)
    thin = 1.0 - (0.75 * t if state == "die" else 0.0)
    go = lunge(state, t, 1.0, 2.0)
    n = 12
    for k in range(n):                                        # a robe that ends in shreds
        u = k / (n - 1)
        r = (1.4 + 3.9 * u ** 0.6 - 1.4 * max(0, u - 0.7) / 0.3) * thin
        x = go * u - (1 - u) * 3.2 + math.sin(u * 4 - t * math.tau) * 0.9 * (1 - u)
        f.egg((x, math.sin(u * 5 + t * math.tau) * 1.0 * (1 - u), up - 3.5 + u * 13.0 * (1 - (0.5 * t if state == "die" else 0))), (r, r * 1.08, 1.5), "ghost", "robe", tone=-0.25 * (1 - u))
    top = up + 11.6 * (1 - (0.55 * t if state == "die" else 0))
    f.egg((go + 0.6, 0, top), (3.7 * thin, 3.6 * thin, 3.7 * thin), "ghost", "hood", tone=0.1)
    if state != "die" or t < 0.6:
        f.egg((go + 2.5, 0, top - 0.3), (2.1, 2.5, 2.5), "stalker", "face")
        raise_ = {"windup": 4.0 * t, "strike": 2.0}.get(state, 0.0)
        for s in (1, -1):
            f.tube([(go + 0.4, s * 3.6, up + 7.0), (go + 3.0, s * 5.6, up + 5.4 + raise_), (go + (6.0 if state == "strike" else 4.6), s * 4.8, up + 5.6 + raise_)], 1.5, 0.8, "ghost", "arm%d" % s)
            f.eye((go + 4.4, s * 1.1, top + 0.2), glow=(166, 247, 216), big=True)
        f.egg((go + 4.0, 0, up + 4.6), (1.5, 1.7, 2.2), "flame", "heart", tone=0.4)


def shell_crab(f, state, t):
    """A crab that carries crystals."""
    recoat(crab, {"crab": "violet", "crablight": "violetlight"})(f, state, t)
    dip = 0.5 if state == "idle" and t else 0.0
    for k, (x, y, a, b, h, r) in enumerate(((-0.6, 0, -0.8, 0, 9.0, 2.1), (-1.0, 3.2, -1.4, 2.0, 6.6, 1.7), (-1.0, -3.2, -1.4, -2.2, 6.2, 1.7), (-3.0, 1.0, -3.0, 0.6, 5.6, 1.5))):
        shard(f, (x, y, 7.0 - dip), (x + a, y + b, 7.0 - dip + h), r, "crystalrose" if k in (1, 3) else "crystal", "shard%d" % k)


def bandit(f, state, t):
    """Someone in a red hood, with a short sword."""
    down = t if state == "die" else 0.0
    mix = lambda a, b: tuple(x + (y - x) * down for x, y in zip(a, b))
    bob = {"idle": wave(t) * 0.25, "walk": abs(wave(t)) * 0.8}.get(state, 0.0)
    go = lunge(state, t, 1.2, 3.0)
    for s in (1, -1):
        step = wave(t, 0.5 if s > 0 else 0.0) * 3.0 if state == "walk" else 0.0
        lift = max(0.0, wave(t, (0.5 if s > 0 else 0.0) + 0.25)) * 1.6 if state == "walk" else 0.0
        a, b = mix((step * 0.3, s * 1.7, 7.6), (-2.0, s * 2.0, 1.8)), mix((step, s * 1.9, 1.4 + lift), (-7.4, s * 2.6, 1.4))
        f.tube([a, b], 1.7, 1.4, "trousers", "leg%d" % s)
        f.egg((b[0] + 0.8, b[1], b[2] - 0.3), (2.1, 1.5, 1.2), "leather", "leg%d" % s)
    f.egg(mix((go * 0.6, 0, 9.4 + bob), (0.0, 0, 2.2)), (2.7, 3.2, 3.0), "leather", "body")
    f.egg(mix((go, 0, 12.8 + bob), (2.6, 0, 2.4)), (2.8, 3.7, 3.4), "leather", "body", grain=0.08)
    f.tube([mix((go + 2.0, 2.6, 15 + bob), (4, 2.6, 4)), mix((go + 2.4, -2.4, 9.4 + bob), (0, -2.4, 3.6))], 0.7, 0.7, "hood", "belt")
    head = mix((go + 0.8, 0, 18.6 + bob), (8.0, 0.4, 2.8))
    f.egg(head, (2.9, 2.8, 3.0), "skin", "head")
    f.egg((head[0] - 0.9, head[1], head[2] + 0.9), (3.3, 3.4, 3.2), "hood", "hood")
    f.egg((head[0] + 1.3, head[1], head[2] - 1.6), (2.3, 2.7, 1.5), "hood", "mask")
    f.tube([(head[0] - 2.6, head[1], head[2] + 1.0), (head[0] - 5.0, head[1], head[2] - 1.4)], 1.9, 0.6, "hood", "hood")
    swing = wave(t) * 1.8 if state == "walk" else 0.0
    left = mix((go + 1.6 - swing, 5.0, 9.6 + bob), (3.0, 6.4, 1.4))
    f.tube([mix((go, 3.6, 14.8 + bob), (4.0, 3.4, 2.8)), left], 1.5, 1.2, "leather", "armL"); f.egg(left, 1.3, "skin", "handL")
    if state == "windup":
        hand, tip = (go - 1.0, -5.6, 13 + 6 * t), (go - 7.0 * t, -5.8, 21 + 5 * t)
    elif state == "strike":
        hand, tip = (go + 5.4, -3.4, 11.0), (go + 14.0, -1.6, 9.0)
    else:
        hand, tip = mix((go + 2.4 + swing, -5.4, 9.8 + bob), (3.6, -6.4, 1.4)), mix((go + 7.4 + swing, -6.6, 16.2 + bob), (11.6, -8.6, 1.2))
    f.tube([mix((go, -3.6, 14.8 + bob), (4.0, -3.4, 2.8)), hand], 1.5, 1.2, "leather", "armR"); f.egg(hand, 1.3, "skin", "handR")
    f.tube([hand, tip], 1.0, 0.7, "steel", "sword", tone=0.2)
    if down < 0.6:
        for s in (1, -1):
            f.eye((head[0] + 2.7, s * 1.1, head[2] + 0.4))


def bones(f, state, t):
    """A hound that nobody buried: the wolf, all ribs."""
    recoat(wolf, {"wolf": "bone", "wolfdark": "bonedark", "pale": "bone", "earpink": "bonedark"})(f, state, t)
    f.eggs = [e for e in f.eggs if not (e[3] == "tail" and np.linalg.norm(e[1], axis=0)[1] > 2.2)]
    for x in (-3.6, -1.4, 0.8, 3.0, 5.2):
        for s in (1, -1):
            f.tube([(x, s * 0.8, 14.6), (x + 0.4, s * 3.9, 11.6), (x + 0.6, s * 2.8, 8.2)], 0.55, 0.45, "bonedark", "rib", tone=-0.3)


CREATURES = {
    "stone_beetle": (beetle, 48),
    "rock_golem": (golem, 56),
    "root_rat": (rat, 48),
    "centipede": (centipede, 56),
    "ice_hound": (recoat(wolf, {"wolf": "frost", "wolfdark": "icedark", "pale": "mothfur", "earpink": "ice", "hoof": "icedark"}), 64),
    "ice_golem": (lambda f, s, t: golem(f, s, t, "icedark", "ice", "ice", True), 56),
    "frost_moth": (moth, 48),
    "sand_lizard": (lizard, 64),
    "scarab": (lambda f, s, t: beetle(f, s, t, "scarab", "scarabgold", False, None, 0.8), 40),
    "sand_worm": (worm, 56),
    "toad": (toad, 48),
    "capling": (capling, 48),
    "bog_slug": (slug, 40),
    "blue_crab": (recoat(crab, {"crab": "seacrab", "crablight": "seacrablight"}), 40),
    "cave_snail": (lambda f, s, t: slug(f, s, t, "snail", "snail", "shell"), 48),
    "salt_jelly": (drifter, 48),
    "glow_beetle": (lambda f, s, t: beetle(f, s, t, "glowdark", "glowdark", False, "glowback", 0.8), 40),
    "sporeling": (lambda f, s, t: capling(f, s, t, "glowback", "stem", "stalkerpale", (240, 255, 244)), 48),
    "stalker": (stalker, 64),
    "crystal_crab": (shell_crab, 48),
    "shard_bat": (recoat(bat, {"bat": "crystalrose", "wing": "crystal"}), 40),
    "crystal_slug": (lambda f, s, t: slug(f, s, t, "violetlight", "violet", "crystals"), 48),
    "salamander": (lambda f, s, t: lizard(f, s, t, "salamander", "salamander", "salamander", "gill", BLACK), 64),
    "lantern_jelly": (lambda f, s, t: drifter(f, s, t, "lantern", "lanternarm", "flame"), 48),
    "abyss_crab": (giant(recoat(crab, {"crab": "abyss", "crablight": "abysslight"}), 1.55), 64),
    "stone_guard": (guard, 64),
    "wisp": (wisp, 48),
    "grave_hound": (bones, 64),
    "ember_hound": (recoat(wolf, {"wolf": "cinder", "wolfdark": "hot", "pale": "hot"}), 64),
    "magma_slug": (recoat(lambda f, s, t: slug(f, s, t, "hot", "cinder", "crystals"), {"crystal": "cinder", "crystalrose": "hot"}), 48),
    "cinder_bat": (recoat(bat, {"bat": "cinder", "wing": "hot"}), 40),
    "obsidian_golem": (lambda f, s, t: golem(f, s, t, "obsidian", "obsidianlight", "void", True), 64),
    "glass_crawler": (recoat(shell_crab, {"crystal": "obsidian", "crystalrose": "void", "violet": "obsidian", "violetlight": "obsidianlight"}), 48),
    "shade": (recoat(wisp, {"ghost": "void", "flame": "void"}), 48),
    "sentinel": (sentinel, 48),
    "automaton": (giant(recoat(guard, {"statue": "gun", "statuelight": "gun", "ruby": "hot", "bonedark": "cinder"}), 1.12), 72),
    "clockwork_beetle": (lambda f, s, t: beetle(f, s, t, "brass", "gun", False, "hot", 0.9), 40),
    "bandit": (bandit, 64),
    "raider": (recoat(bandit, {"hood": "raidhood", "leather": "raidcoat"}), 64),
    "raid_chief": (giant(recoat(bandit, {"leather": "raidplate", "trousers": "raidcoat"}), 1.25), 72),
}
base.CREATURES.update({k: (kind, cell, False) for k, (kind, cell) in CREATURES.items()})
base.FLOATS += ("shard_bat", "frost_moth", "salt_jelly", "lantern_jelly", "wisp", "rock_golem", "ice_golem", "capling",
                "sporeling", "obsidian_golem", "cinder_bat", "shade", "sentinel", "magma_slug", "sand_worm", "bog_slug", "cave_snail", "crystal_slug")


if __name__ == "__main__":
    from concurrent.futures import ProcessPoolExecutor
    with ProcessPoolExecutor(5) as pool:
        list(pool.map(base.draw, sys.argv[1:] or list(CREATURES)))
    print("cave creatures")
