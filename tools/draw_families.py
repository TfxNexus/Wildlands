"""Draws the enemy families of 3.3 (D-157), all original: assets/art/creatures/<family>_<role>.png, and
assets/art/mound.png (a digger on its way, 4 steps, rows: earth, snow, sand).

    python tools/draw_families.py              all of them
    python tools/draw_families.py thorn_guard  only these

Sheets and figures as in draw_creatures.py. Each family is one small figure in its own skin; each role
has its own outline, so you know who is who from afar: a big shield, a long pipe, a staff with a
light, two huge claws, or a club."""
import math
import os
import sys

from PIL import Image

import draw_cave_creatures as caves
import draw_creatures as base
from draw_cave_creatures import lunge, recoat, shard
from draw_creatures import BLACK, WHITE, Figure, printed, turn, wave

NEW = {
    "bark": "1e1420 3c2624 563830 72503c 90704e b49468", "leaf": "14281c 24502c 387438 58984a 86bc58 c0e080", "petal": "4a1430 8c2c54 b84474 dc6c94 f4a0b8 ffd8e0",
    "fur": "2a3654 6480a8 88a6c8 b0cadf d6e6f0 ffffff", "furdark": "1a2240 2c3c64 40568a 5878ac 7c9ccc a8c4e4",
    "wrap": "3a2820 80603c a4824e c4a468 dcc48c f4e6bc", "dune": "3a1c18 7a3c24 a05a2c c47c38 e0a450 f6d080", "teal": "0c2830 145058 1c7478 309c94 60c4ac b0ecc8",
    "grey": "1c2028 3c4450 566070 74808c 98a4a4 c4ccc0", "rag": "241424 44283c 643c50 84545c a8746c d0a088", "lamp": "5a2c0c b06018 e49028 ffc44c ffe890 fffce0",
    "club": "24161a 4c2e24 6c4630 8c6440 b08854 d4b07c", "plate": "1c2030 444c64 626c86 848ea6 acb6c6 e0e8ee",
    "glowgreen": "0c3a24 1c8048 38b860 74e080 b4f8a4 f0ffdc", "glowblue": "14306c 2868c0 44a0ec 84d0ff bcecff f4ffff", "glowred": "4a1020 a82c2c e05c34 ff9c4c ffd488 fff8dc",
    "mudslime": "24141a 4a2c24 6a4430 8a603e ac8254 d4b080", "shellslime": "1c2448 2c448c 3c62b4 5886d0 86aee4 c4dcf8", "kindslime": "4a1844 90387c b8549c dc7cb8 f4a8d0 ffdcec",
    "earth": "24161a 46302a 644838 84644a a88862 ccb084", "snowy": "2c4068 5c7ca8 84a4c8 acc8e0 d4e6f2 ffffff", "sandy": "5a3c24 a07c48 c4a060 dcbe7c f0d8a0 fff2cc",
}
base.RAMPS.update({k: [tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) for c in v.split()] for k, v in NEW.items()})

# skin, darker skin, clothes, light of the eyes, light of the staff
SKINS = {
    "thorn": ("bark", "bark", "leaf", (226, 255, 120), "glowgreen"),
    "frost": ("fur", "furdark", "furdark", (150, 240, 255), "glowblue"),
    "dust": ("wrap", "dune", "teal", (255, 176, 72), "glowred"),
    "delve": ("grey", "grey", "rag", (255, 222, 96), "lamp"),
}


def imp(family, role):
    skin, dark, cloth, eyes, glow = SKINS[family]
    stout = {"guard": 1.16, "digger": 1.08, "healer": 0.94}.get(role, 1.0)

    def drawn(f, state, t):
        down = t if state == "die" else 0.0
        if f.way == "side" and not down:
            f.place(turn(yaw=-0.55))                                       # so that you see the face
        mix = lambda a, b: tuple(x + (y - x) * down for x, y in zip(a, b))
        bob = {"idle": wave(t) * 0.3, "walk": abs(wave(t)) * 1.0}.get(state, 0.0)
        go = lunge(state, t, 1.4, 2.8) * (0.3 if role in ("shooter", "healer") else 1.0)
        for s in (1, -1):                                                  # legs
            step = wave(t, 0.5 if s > 0 else 0.0) * 2.4 if state == "walk" else 0.0
            lift = max(0.0, wave(t, (0.5 if s > 0 else 0.0) + 0.25)) * 1.5 if state == "walk" else 0.0
            a, b = mix((step * 0.3, s * 1.8, 5.0), (-1.6, s * 2.0, 1.8)), mix((step, s * 2.1, 1.2 + lift), (-5.6, s * 2.6, 1.3))
            f.tube([a, b], 1.5, 1.3, dark, "leg%d" % s)
            f.egg((b[0] + 0.9, b[1], b[2] - 0.1), (2.0, 1.5, 1.1), dark, "leg%d" % s, tone=-0.1)
        wide = stout
        belly = mix((go * 0.6, 0, 7.4 + bob), (0.4, 0, 2.6))
        f.egg(belly, (3.1 * wide, 3.7 * wide, 3.7), cloth if role == "healer" else skin, "body", grain=0.14)
        if role == "healer":                                               # a robe down to the ground
            for k in range(5):
                u = k / 4.0
                f.egg(mix((go * 0.4, 0, 6.4 - 4.6 * u + bob * 0.5), (-1.0 - u * 3.4, 0, 2.2)), (2.9 + 1.0 * u, 3.5 + 1.0 * u, 1.5), cloth, "robe", tone=-0.06 * k)
        elif family == "dust":
            for k in range(3):                                             # strips of cloth wound round it
                f.egg((belly[0] + 0.3, 0, belly[2] - 1.8 + k * 1.8), (3.2 * wide, 3.8 * wide, 0.55), "dune" if k == 1 else "wrap", "strip%d" % k, tone=0.2)
        elif family == "delve":
            f.egg((belly[0], 0, belly[2] - 1.2), (3.3 * wide, 3.9 * wide, 2.6), cloth, "vest", grain=0.1)
        elif family == "thorn":
            for k in range(6):
                a = k / 6.0 * math.tau
                f.tube([(belly[0] + math.cos(a) * 2.8, math.sin(a) * 3.4, belly[2] - 1.0), (belly[0] + math.cos(a) * 4.0, math.sin(a) * 4.7, belly[2] - 4.0 * (1 - 0.6 * down))], 1.3, 0.4, "leaf", "skirt%d" % k)
        else:
            f.egg((belly[0] + 1.3, 0, belly[2]), (2.4, 2.7, 3.0), "fur", "chest", tone=0.25, grain=0.1)
        # the head is big and round
        nod = -0.6 if state == "windup" else 0.0
        head = mix((go + 0.9, 0, 13.4 + bob + nod), (6.4, 0.6, 3.6))
        f.egg(head, (4.1, 4.5, 3.9), skin, "head", tone=0.05, grain=0.1)
        hx, hy, hz = head
        lie = down * 1.2
        if family == "thorn":
            for k in range(7):                                             # a mop of leaves
                a = k / 7.0 * math.tau + 0.3
                f.tube([(hx - 0.6 + math.cos(a) * 1.2, hy + math.sin(a) * 1.2, hz + 3.0), (hx - 1.2 + math.cos(a) * 4.4, hy + math.sin(a) * 4.9, hz + 2.6 - lie)], 1.7, 0.5, "leaf", "mop%d" % k, tone=0.1 * math.sin(a * 2), flat=1.3)
            f.tube([(hx - 0.8, hy, hz + 3.0), (hx - 1.6, hy + 0.5, hz + 6.6 - lie * 2)], 1.0, 0.4, "leaf", "sprig", tone=0.2)
            if role == "healer":
                for k in range(5):
                    a = k / 5.0 * math.tau
                    f.egg((hx - 1.0 + math.cos(a) * 1.5, hy + math.sin(a) * 1.5, hz + 5.0 - lie), 1.25, "petal", "flower")
                f.egg((hx - 0.8, hy, hz + 5.7 - lie), 0.9, "gold", "pollen")
        elif family == "frost":
            f.egg((hx - 1.9, hy, hz + 1.1), (3.9, 4.8, 3.9), "furdark" if role == "healer" else "fur", "hood", tone=0.1, grain=0.2)
            f.egg((hx + 2.2, hy, hz + 0.1), (2.6, 3.5, 3.1), "stalker", "face")
            for s in (1, -1):
                shard(f, (hx - 0.4, hy + s * 2.6, hz + 3.0), (hx - 2.0, hy + s * 5.0, hz + 7.4 - lie * 2), 1.15, "glowblue", "horn%d" % s)
        elif family == "dust":
            f.egg((hx - 1.4, hy, hz + 1.2), (4.0, 4.9, 3.9), "teal", "shell", tone=0.05)      # a scarab's shell for a helmet
            f.tube([(hx - 5.0, hy, hz + 1.0), (hx - 1.4, hy, hz + 5.2), (hx + 1.6, hy, hz + 3.6)], 0.6, 0.6, "gold", "seam")
            f.egg((hx + 2.3, hy, hz - 0.3), (2.4, 3.5, 2.5), "stalker", "face")
            f.tube([(hx + 1.6, hy, hz + 3.6), (hx + 4.2, hy, hz + 7.0 - lie * 2)], 1.0, 0.45, "gold", "horn")
        else:
            for s in (1, -1):                                              # ears like a bat's
                f.tube([(hx - 0.6, hy + s * 3.4, hz + 0.6), (hx - 2.2, hy + s * 8.4, hz + 2.8 - lie)], 2.0, 0.45, "grey", "ear%d" % s, tone=0.05, flat=0.7)
            f.egg((hx - 0.5, hy, hz + 2.2), (4.0, 4.5, 2.6), "rag", "cap", tone=0.1)
            f.egg((hx + 3.9, hy, hz - 0.9), (1.3, 1.1, 1.1), "grey", "nose", tone=0.3)
            if role in ("digger", "rusher"):                               # a candle on the cap
                f.tube([(hx + 1.6, hy, hz + 4.0), (hx + 1.7, hy, hz + 6.2 - lie)], 0.9, 0.9, "ivory", "candle")
                f.egg((hx + 1.7, hy, hz + 7.4 - lie), (0.9, 0.9, 1.4), "lamp", "candle flame", tone=0.5)
        if state == "die":
            for s in (1, -1):
                f.eye((hx + 3.6, hy + s * 1.7, hz + 0.2), shut=True)
        else:
            for s in (1, -1):
                f.mark((hx + 3.9, hy + s * 1.8, hz + 0.1), {(0, 0): eyes, (0, 1): eyes} if state != "hurt" else {(0, 0): BLACK, (1, 0): BLACK}, 4)
        arms(f, state, t, mix, go, bob, down, wide)

    def arms(f, state, t, mix, go, bob, down, wide):
        swing = wave(t) * 1.8 if state == "walk" else 0.0
        reach = {"windup": t, "strike": -1.0}.get(state, 0.0)
        left_at, right_at = (go + 2.2 - swing, 5.0 * wide, 6.4 + bob), (go + 2.2 + swing, -5.0 * wide, 6.4 + bob)
        if role == "guard":
            left_at = (go + 4.6, 2.6, 7.4 + bob + (2.0 * reach if reach > 0 else 0))
        elif role == "shooter":
            left_at, right_at = (go + 5.4, 1.4, 11.2 + bob), (go + 3.6, -1.6, 11.0 + bob)
        elif role == "digger":
            left_at = (go + 3.4 - swing + (2.6 if reach < 0 else 0), 4.6, 6.2 + bob + 5.0 * max(0, reach))
            right_at = (go + 3.4 + swing + (2.6 if reach < 0 else 0), -4.6, 6.2 + bob + 5.0 * max(0, reach))
        elif role == "healer":
            right_at = (go + 3.0, -4.6, 7.4 + bob + 3.4 * max(0, reach))
        if state == "windup" and role in ("rusher", "guard"):
            right_at = (go - 1.0, -5.4, 11.0 + 3.0 * t)
        elif state == "strike" and role in ("rusher", "guard"):
            right_at = (go + 5.6, -3.0, 7.2)
        left, right = mix(left_at, (2.4, 6.2, 1.4)), mix(right_at, (2.8, -6.2, 1.4))
        for s, hand in ((1, left), (-1, right)):
            f.tube([mix((go, s * 3.4 * wide, 10.0 + bob), (2.4, s * 3.2, 2.8)), hand], 1.5, 1.25, cloth if role == "healer" else skin, "arm%d" % s)
            f.egg(hand, 1.5, dark, "hand%d" % s, tone=0.1)
        if role == "guard":
            x, y, z = mix((left[0] + 1.6, 1.4, 7.0 + bob), (3.4, 5.0, 2.0))
            tilt = turn(pitch=-1.35 * down)
            face, rim = {"thorn": ("club", "leaf"), "frost": ("glowblue", "furdark"), "dust": ("gold", "teal"), "delve": ("plate", "rag")}[family]
            f.egg((x, y, z), (1.1, 5.0, 6.2), rim, "shield", spin=tilt)
            f.egg((x + 0.7, y, z), (1.1, 4.0, 5.2), face, "shieldface", spin=tilt, grain=0.06)
            f.egg((x + 1.7, y, z), (0.9, 1.3, 1.5), rim if family != "delve" else "gold", "boss", spin=tilt, tone=0.25)
        elif role == "shooter":                                            # a blowpipe to the mouth
            far = 12.4 if state != "windup" else 12.4 - 1.2 * t
            f.tube([mix((go + 3.6, 0, 11.8 + bob), (4.0, -4.6, 1.3)), mix((go + far, 0, 11.4 + bob + (1.4 if state == "windup" else 0)), (12.0, -6.4, 1.1))], 1.0, 1.25, "club", "pipe", tone=0.15)
            f.egg(mix((go + far + 0.2, 0, 11.4 + bob + (1.4 if state == "windup" else 0)), (12.2, -6.4, 1.1)), (0.9, 1.7, 1.7), "gold" if family == "dust" else cloth, "muzzle")
            f.tube([mix((go - 2.6, 2.8, 11.0 + bob), (-1, 3.0, 3.4)), mix((go - 3.2, -2.0, 6.0 + bob), (-3, -2, 2.4))], 1.3, 1.5, "club", "quiver")
        elif role == "healer":
            x, y, z = right
            top = mix((x + 0.8, y - 0.6, z + 9.4), (12.4, -7.6, 1.6))
            f.tube([mix((x - 0.3, y, max(0.6, z - 6.6)), (-3.0, -5.6, 1.1)), top], 0.8, 0.8, "club", "staff")
            big = 1.9 + (1.3 * reach if reach > 0 else 0.9 if reach < 0 else 0.0)
            for s in (1, -1):
                f.tube([top, (top[0], top[1] + s * 2.1, top[2] + 1.2), (top[0], top[1] + s * 1.7, top[2] + 3.6 * (1 - down * 0.8))], 0.75, 0.5, "club", "fork%d" % s)
            f.egg((top[0], top[1], top[2] + 2.1), big if not down else 1.6, glow, "light", tone=0.45 if not down else -0.3)
        elif role == "digger":                                             # claws as long as its arms
            for s, hand in ((1, left), (-1, right)):
                for k in (-1, 0, 1):
                    f.tube([hand, (hand[0] + 2.6, hand[1] + k * 1.5 + s * 0.3, hand[2] + 0.8 * (1 - down)), (hand[0] + 5.2, hand[1] + k * 1.7, max(0.8, hand[2] - 1.0))], 1.1, 0.4, "ivory", "claw%d%d" % (s, k), tone=0.1)
        else:                                                              # a club with something sharp in it
            x, y, z = right
            if state == "windup":
                tip = (x - 4.2 * t, y - 0.6, z + 6.6)
            elif state == "strike":
                tip = (x + 7.4, y + 1.4, z - 0.8)
            else:
                tip = mix((x + 3.0, y - 1.0, z + 6.6), (10.4, -8.0, 1.5))
            f.tube([(x, y, z), tip], 0.9, 1.9, "club", "club")
            f.egg(tip, 2.0, "club", "club")
            for k in range(4):
                a = k / 4.0 * math.tau + 0.5
                f.tube([tip, (tip[0] + math.cos(a) * 2.6, tip[1] + math.sin(a) * 2.6, tip[2] + 1.2)], 0.8, 0.3, {"thorn": "ivory", "frost": "glowblue", "dust": "gold", "delve": "plate"}[family], "spike%d" % k, tone=0.3)
    return drawn


# --- The slimes that are new ------------------------------------------------------------------
def body_of(state, t):
    """Roughly where the top and the front of a slime are at this moment: (forward, width, top)."""
    wide, tall, up, lean = 1.0, 1.0, 0.0, 0.0
    if state == "idle":
        wide, tall = (1.04, 0.94) if t else (1.0, 1.0)
    elif state == "walk":
        wide, tall, up = [(1.14, 0.78, 0), (0.88, 1.18, 1), (0.90, 1.12, 5), (0.94, 1.06, 6), (0.92, 1.12, 3), (1.18, 0.72, 0)][int(round(t * 6))]
    elif state == "windup":
        wide, tall, lean = 1.0 + 0.2 * t, 1.0 - 0.32 * t, -1.5 * t
    elif state == "strike":
        wide, tall, up, lean = 0.96, 1.12, 2.5, 3.0
    elif state == "hurt":
        wide, tall, lean = 0.9, 1.05, -2.0
    elif state == "die":
        wide, tall = 1.0 + 0.45 * t, 1.0 - 0.75 * t
    return lean, wide, up, tall


def shell_slime(f, state, t):
    """Wears half a turtle's shell like a helmet pulled down in front."""
    base.slime(f, state, t, "shellslime", 1.15)
    lean, wide, up, tall = body_of(state, t)
    r = 7.4 * 1.15
    top = up + r * 0.80 * tall
    for k in range(7):
        a = (k - 3) / 3.0 * 1.25
        for j in range(3):
            b = 0.55 + j * 0.42
            p = (lean + math.cos(a) * math.cos(b) * r * 1.02 * wide, math.sin(a) * math.cos(b) * r * 1.02 * wide, top + math.sin(b) * r * 0.96 * tall)
            f.egg(p, (2.2, 2.2, 1.8 * max(0.5, tall)), "plate", "plate%d%d" % (k % 2, j), tone=0.12 * (j - 1))
    f.tube([(lean + r * 0.2, 0, top + r * 0.9 * tall), (lean + r * 0.1, 0, top + r * 0.9 * tall + 4.0 * tall)], 1.5, 0.5, "gold", "spike", tone=0.2)


def kind_slime(f, state, t):
    """A light shines in the middle of it, and a leaf sprouts on top."""
    base.slime(f, state, t, "kindslime", 1.0)
    lean, wide, up, tall = body_of(state, t)
    top = up + 7.4 * 1.68 * tall
    sway = wave(t) * 0.8 if state in ("walk", "idle") else 0.0
    f.tube([(lean, 0, top - 1.0), (lean - 0.6, sway * 0.5, top + 3.0 * tall)], 0.7, 0.6, "leaf", "stem")
    grow = 1.0 * t if state == "windup" else 0.8 if state == "strike" else 0.0
    f.egg((lean - 0.6, sway, top + 5.0 * tall), 2.0 + grow, "glowgreen", "bulb", tone=0.45 if state != "die" else -0.2)
    for s in (1, -1):
        f.tube([(lean - 0.4, 0, top + 1.0), (lean - 0.8, s * 4.2, top + 2.6 * tall)], 1.0, 0.4, "leaf", "leaf%d" % s, flat=1.6, tone=0.1)


def mud_slime(f, state, t):
    base.slime(f, state, t, "mudslime", 1.05)
    lean, wide, up, tall = body_of(state, t)
    for s in (1, -1):
        for k in (-1, 0, 1):
            lift = 3.0 * t if state == "windup" else 0.0
            out = 2.4 if state == "strike" else 0.0
            a = (lean + 4.0, s * 6.4 * wide, up + 3.4 * tall + lift)
            f.tube([a, (a[0] + 3.0 + out, a[1] + k * 1.4, a[2] + 1.0), (a[0] + 5.2 + out, a[1] + k * 1.6, max(0.8, a[2] - 1.6))], 1.1, 0.4, "ivory", "claw%d%d" % (s, k))
    for x, y, z in ((-1.5, 2.6, 1.5), (1.0, -2.4, 1.55), (-2.6, -1.4, 1.5)):   # pebbles stuck to it
        f.egg((lean + x, y, up + 7.6 * z * tall), 1.3, "plate", "pebble", tone=0.1)


CREATURES = {"slime_guard": (shell_slime, 48), "slime_healer": (kind_slime, 48), "slime_digger": (mud_slime, 48)}
for family in SKINS:
    for role in ("rusher", "guard", "shooter", "healer", "digger"):
        CREATURES["%s_%s" % (family, role)] = (base.giant(imp(family, role), 1.1), 56)
base.CREATURES.update({k: (kind, cell, False) for k, (kind, cell) in CREATURES.items()})
base.FLOATS += ("slime_guard", "slime_healer", "slime_digger")


def mounds():
    sheet = Image.new("RGBA", (4 * 32, 3 * 32))
    for row, ramp in enumerate(("earth", "snowy", "sandy")):
        for step in range(4):
            f = Figure("down")
            for k in range(11):
                a = k / 11.0 * math.tau
                r = 4.2 + 1.2 * math.sin(k * 2.3)
                high = 1.6 + 1.1 * math.sin(k * 1.9 + step * math.tau / 4)
                f.egg((math.cos(a) * r, math.sin(a) * r * 1.25, high * 0.5), (2.2, 2.3, max(0.9, high)), ramp, "clod%d" % (k % 3), tone=0.15 * math.sin(k * 3.1))
            f.egg((0, 0, 2.2 + 0.7 * math.sin(step * math.tau / 4)), (3.4, 4.2, 2.6), ramp, "top", tone=0.1, grain=0.2)
            sheet.paste(printed(f, "down", 32), (step * 32, row * 32))
    sheet.save(os.path.join(base.OUT, "..", "mound.png"))


if __name__ == "__main__":
    from concurrent.futures import ProcessPoolExecutor
    with ProcessPoolExecutor(5) as pool:
        list(pool.map(base.draw, sys.argv[1:] or list(CREATURES)))
    mounds()
    print("families")
