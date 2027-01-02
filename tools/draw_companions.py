"""Animals that come along (companions.gd, D-163). All original.

    python tools/draw_companions.py            all of them
    python tools/draw_companions.py horse      only these (no icons)

Requires Pillow and numpy. Run it after draw_creatures.py, before build_icons.py. It writes:
  assets/art/creatures/<id>.png        fox, horse, horse_grey, donkey and camel as they live wild; the same
                                       with "_tame" wear a collar or halter, with "_ready" a saddle, bags or both
  assets/art/creatures/<id>_front.png  one row of columns: head and neck of a mount that looks at you. They
                                       are drawn over the rider
  tools/icons/<item>.png               saddle, pack bags, whistle"""
import math
import os
import sys

from PIL import Image

import draw_creatures as base
from draw_creatures import COLUMNS, OUT, Figure, four_legs, printed, wave, wolf

base.RAMPS.update({k: [tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) for c in v.split()] for k, v in {
    "fox": "3a1410 7c2c18 a8441c d06426 ec8a3c fcb868", "foxdark": "180e14 2a1a20 3c262a 503436 6a4844 886458",
    "horse": "28120e 54281a 743a22 96502c b86c3e d8925c", "horsemane": "140c12 241620 36222a 4a3034 624442 806058",
    "horsegrey": "2a2a38 64667a 888a9c acaebc ced0d8 f0f0f2", "horsegreymane": "1c1e2c 383c50 50566c 6c748a 8e96a8 b4bcc8",
    "camel": "3a2014 7c5230 a07040 c09054 dcb074 f2d49c", "camelwool": "30180e 5e3a20 7e522c 9c6c3a b88850 d4a86c",
    "leather": "26100c 54241a 7a3a22 9c5430 bc7444 dc9c64", "strap": "1c0e10 3c1c18 582c20 743e2a 905438 b07450",
    "red": "3c0a14 7c1824 a82830 cc4440 e8705c fcae90", "metal": "3c3844 74748a a0a0b4 c4c4d0 e4e4ea ffffff",
}.items()})


def girth(f, x, high, wide, ramp, part):
    """A strap round the body."""
    points = [(x, math.sin(a) * wide, high + math.cos(a) * wide * 1.02) for a in [i * math.tau / 14 for i in range(15)]]
    f.tube(points, 0.55, 0.55, ramp, part)


def saddle(f, high, x=-0.6, wide=4.4):
    f.egg((x, 0, high - 0.8), (5.0, wide, 2.6), "blanketblue", "blanket")
    f.egg((x, 0, high + 1.0), (3.8, wide * 0.62, 1.5), "leather", "saddle")
    f.tube([(x + 3.0, -1.6, high + 2.0), (x + 3.5, 0, high + 3.0), (x + 3.0, 1.6, high + 2.0)], 0.9, 0.9, "leather", "saddle", tone=0.2)
    f.tube([(x - 3.4, -2.2, high + 2.0), (x - 3.9, 0, high + 2.9), (x - 3.4, 2.2, high + 2.0)], 1.0, 1.0, "leather", "saddle", tone=0.1)
    for s in (1, -1):
        f.tube([(x + 0.6, s * wide * 0.9, high), (x + 0.8, s * (wide + 0.9), high - 5.6)], 0.6, 0.6, "strap", "stirrup" + str(s))
        f.egg((x + 0.9, s * (wide + 1.0), high - 6.2), (1.2, 0.7, 0.9), "metal", "stirrup" + str(s))


def bags(f, high, x=-1.0, wide=4.6, roll=True):
    f.egg((x, 0, high - 0.8), (5.4, wide, 2.6), "blanket", "blanket")
    for s in (1, -1):
        f.egg((x, s * (wide + 0.8), high - 3.0), (4.2, 2.2, 3.7), "sack", "sack" + str(s), grain=0.1)
        f.egg((x, s * (wide + 1.5), high - 0.8), (4.0, 1.7, 1.5), "leather", "flap" + str(s))
        f.tube([(x, s * (wide + 2.4), high - 0.6), (x, s * (wide + 3.0), high - 3.4)], 0.6, 0.6, "strap", "flap" + str(s))
        f.egg((x, s * (wide + 3.0), high - 3.2), (0.8, 0.6, 0.8), "metal", "flap" + str(s))
    if roll:
        f.tube([(x, -3.8, high + 2.6), (x, 3.8, high + 2.6)], 2.1, 2.1, "blanketblue", "roll")
        f.egg((x, 0, high + 2.7), (2.35, 0.8, 2.35), "strap", "band")


def halter(f, x, h, long=5.0):
    """A band round the nose and straps behind the cheeks, clear of the eyes."""
    nose = [(x + long * 0.72, math.sin(a) * 2.35, h - 1.9 + math.cos(a) * 2.1) for a in [i * math.tau / 12 for i in range(13)]]
    f.tube(nose, 0.5, 0.5, "red", "halter", tone=0.15)
    for s in (1, -1):
        f.tube([(x + long * 0.66, s * 2.3, h - 2.4), (x - 0.8, s * 2.5, h - 1.9), (x - 1.4, s * 2.3, h + 1.4)], 0.42, 0.42, "strap", "halter")


def horse(f, state, t, coat="horse", mane="horsemane", gear=""):
    d = {"coat": coat, "sock": mane if coat == "horse" else coat, "leg": 10.4, "wide": 2.9, "stride": 4.4, "thigh": 2.3, "shin": 1.3, "paw": 1.5, "bob": 1.2,
         "chest": (5.6, 14.8, (5.2, 4.4, 5.2)), "rump": (-6.2, 14.9, (5.3, 4.5, 5.1)), "neck": (4.0, 2.7), "head": (12.6, 24.4),
         "aim": ((-1.0, 1.5), (1.0, -7.0)), "lean": 0.10, "grain": 0.04}
    x, h, dead = four_legs(f, state, t, d)
    f.egg((x, 0, h), (3.1, 2.9, 3.2), coat, "head", tone=0.16)
    f.tube([(x + 1.0, 0, h - 0.6), (x + 5.8, 0, h - 3.8)], 2.5, 1.9, coat, "snout", tone=0.16)
    f.egg((x + 6.4, 0, h - 4.2), (1.5, 1.7, 1.6), mane if coat == "horse" else "horsegreymane", "snout")
    if coat == "horse":
        f.tube([(x + 2.6, 0, h + 1.2), (x + 5.8, 0, h - 2.2)], 0.9, 0.7, "pale", "blaze")
    sway = wave(t, 0.2) * 0.7 if state == "walk" else 0.0
    for k in range(9):
        f.egg((x - 1.2 - k * 1.05, sway * k * 0.12, h + 3.0 - k * 1.2), (1.5, 1.05, 2.1), mane, "mane", grain=0.15)
    f.tube([(x - 0.2, 0, h + 3.2), (x + 2.2, 0, h + 1.8)], 1.1, 0.8, mane, "mane")
    for s in (1, -1):
        f.tube([(x - 0.8, s * 1.5, h + 2.2), (x - 0.9, s * 2.1, h + 5.6)], 1.25, 0.5, coat, "ear" + str(s), tone=0.1)
        f.eye((x + 2.3, s * (1.75 if f.way == "down" else 2.5), h + 0.5), big=f.way != "side", shut=dead)
    swish = wave(t) * 1.4 if state == "walk" else (0.9 if state == "idle" and t else 0.0)
    back = 2.0 if state == "walk" else 0.0
    f.tube([(-11.0, 0, 17.2), (-13.4 - back * 0.5, swish * 0.5, 14.6), (-14.0 - back, swish, 7.6)], 1.3, 1.9, mane, "tail", grain=0.12)
    if gear:
        halter(f, x, h - 0.6, 6.0)
    if "ready" in gear:
        girth(f, 0.6, 14.6, 4.9, "strap", "girth")
        saddle(f, 19.6)
        for s in (1, -1):                       # reins
            f.tube([(x + 4.0, s * 2.3, h - 3.0), (x - 4.0, s * 3.6, h - 4.6), (3.0, s * 2.2, 21.8)], 0.42, 0.42, "strap", "reins")


def donkey(f, state, t, gear=""):
    d = {"coat": "mule", "sock": "mulelight", "leg": 8.0, "wide": 2.7, "stride": 2.9, "thigh": 2.1, "shin": 1.3, "paw": 1.45, "bob": 0.7,
         "chest": (4.8, 12.0, (4.7, 4.1, 4.8)), "rump": (-5.2, 12.0, (4.7, 4.1, 4.6)), "neck": (3.5, 2.7), "head": (10.4, 18.4),
         "aim": ((-0.6, 0.6), (1.0, -5.0)), "grain": 0.10, "belly": "mulelight"}
    x, h, dead = four_legs(f, state, t, d)
    f.egg((x, 0, h), (3.1, 2.8, 3.1), "mule", "head")
    f.tube([(x + 1.0, 0, h - 0.4), (x + 4.8, 0, h - 2.6)], 2.5, 2.0, "mule", "snout")
    f.egg((x + 5.6, 0, h - 2.9), (1.8, 2.0, 1.7), "mulelight", "snout")
    for k in range(6):
        f.egg((x - 1.4 - k * 1.25, 0, h + 3.0 - k * 1.35), (1.2, 0.8, 1.6), "hoof", "mane")
    f.egg((1.0, 0, 16.0), (6.5, 0.9, 0.9), "hoof", tone=0.0)      # the dark stripe along its back
    for s in (1, -1):
        f.tube([(x - 0.8, s * 1.5, h + 2.2), (x - 1.8, s * 3.0, h + 8.2)], 1.5, 0.7, "mule", "ear" + str(s))
        f.egg((x - 0.5, s * 2.4, h + 5.2), (0.5, 0.7, 2.1), "earpink", "ear" + str(s))
        f.egg((x + 2.0, s * 2.0, h + 0.4), (1.2, 0.9, 1.2), "mulelight", "head")
        f.eye((x + 2.3, s * (1.75 if f.way == "down" else 2.6), h + 0.7), big=f.way != "side", shut=dead)
    swish = wave(t) if state == "walk" else (0.8 if state == "idle" and t else 0.0)
    f.tube([(-9.6, 0, 13.4), (-11.4, swish, 10.4)], 0.8, 0.7, "mule", "tail")
    f.tube([(-11.4, swish, 10.4), (-11.8, swish * 1.6, 6.8)], 0.9, 1.5, "hoof", "tail")
    if gear:
        halter(f, x, h - 0.2, 5.2)
    if "ready" in gear:
        girth(f, -0.4, 12.0, 4.5, "strap", "girth")
        bags(f, 16.2)


def camel(f, state, t, gear=""):
    d = {"coat": "camel", "leg": 12.0, "wide": 3.0, "stride": 4.0, "thigh": 2.2, "shin": 1.35, "paw": 1.9, "bob": 1.0, "toe": "camelwool",
         "chest": (5.6, 16.4, (5.4, 4.6, 5.0)), "rump": (-6.0, 16.2, (5.2, 4.3, 4.8)), "neck": (3.4, 2.3), "head": (15.0, 27.4),
         "aim": ((-0.6, 0.8), (1.5, -6.0)), "grain": 0.12}
    x, h, dead = four_legs(f, state, t, d)
    f.tube([(9.0, 0, 15.4), (12.4, 0, 17.6), (13.2, 0, 22.0), (x - 0.6, 0, h - 1.0)], 3.0, 2.1, "camel", "neck", grain=0.12)
    f.tube([(9.4, 0, 13.6), (12.9, 0, 16.2)], 1.8, 1.5, "camelwool", "neck", grain=0.3)     # the shaggy throat
    hump = -4.6 if "ready" in gear else -0.8
    f.egg((hump, 0, 21.4), (4.4, 3.2, 4.6), "camelwool", "hump", grain=0.18)
    f.egg((hump, 0, 20.0), (5.8, 3.9, 3.6), "camel", "body", grain=0.12)
    f.egg((x, 0, h), (2.9, 2.9, 2.8), "camel", "head", tone=0.18)
    f.egg((x - 0.8, 0, h + 2.2), (1.9, 1.8, 1.3), "camelwool", "head", grain=0.3)
    f.tube([(x + 1.0, 0, h - 0.4), (x + 5.2, 0, h - 1.5)], 2.1, 1.7, "camel", "snout", tone=0.25)
    f.egg((x + 5.8, 0, h - 2.2), (1.3, 1.5, 1.2), "cream", "snout")
    for s in (1, -1):
        f.tube([(x - 1.2, s * 1.9, h + 1.4), (x - 2.0, s * 3.2, h + 2.8)], 0.9, 0.5, "camelwool", "ear" + str(s))
        f.eye((x + 2.0, s * (1.75 if f.way == "down" else 2.5), h + 0.6), big=f.way != "side", shut=dead)
    swish = wave(t) if state == "walk" else (0.8 if state == "idle" and t else 0.0)
    f.tube([(-10.8, 0, 17.4), (-12.6, swish, 13.8), (-12.8, swish * 1.5, 10.0)], 0.8, 1.3, "camelwool", "tail")
    if gear:
        halter(f, x, h - 0.2, 5.0)
    if "ready" in gear:
        girth(f, 2.2, 16.4, 5.0, "strap", "girth")
        saddle(f, 21.2, 1.6, 4.5)
        for s in (1, -1):
            f.egg((-6.0, s * 5.2, 16.8), (3.3, 2.0, 3.4), "sack", "sack" + str(s), grain=0.1)
            f.egg((-6.0, s * 5.8, 18.8), (3.2, 1.6, 1.3), "leather", "flap" + str(s))
            f.egg((-6.0, s * 7.0, 16.8), (0.7, 0.5, 0.8), "metal", "flap" + str(s))


def fox(f, state, t, gear=""):
    d = {"coat": "fox", "sock": "foxdark", "toe": "foxdark", "leg": 5.6, "wide": 1.9, "stride": 2.8, "thigh": 1.6, "shin": 0.95, "paw": 1.1,
         "chest": (3.4, 8.2, (3.6, 2.9, 3.3)), "rump": (-3.8, 8.0, (3.4, 2.7, 3.0)), "neck": (2.7, 2.2), "head": (8.2, 12.8),
         "aim": ((-1.2, -2.2), (2.0, -3.0)), "lean": 0.12, "grain": 0.08}
    x, h, dead = four_legs(f, state, t, d)
    wag = wave(t) * 1.4 if state == "walk" else (1.0 if state == "idle" and t else 0.0)
    f.tube([(-6.6, 0, 9.0), (-10.0, wag * 0.6, 8.4), (-13.6, wag, 9.4)], 1.5, 3.0, "fox", "tail", grain=0.15)   # a brush of a tail
    f.egg((-15.8, wag * 1.1, 10.2), (2.3, 2.1, 2.0), "pale", "tail")
    f.egg((5.8, 0, 8.6), (2.1, 2.2, 2.7), "pale", "neck")
    f.egg((x, 0, h), (3.2, 3.3, 2.9), "fox", "head", tone=0.1)
    for s in (1, -1):
        f.egg((x + 0.9, s * 2.3, h - 1.3), (2.0, 1.5, 1.4), "pale", "head")
        f.tube([(x - 0.7, s * 2.0, h + 1.9), (x - 1.2, s * 2.8, h + 5.8)], 1.7, 0.45, "fox", "ear" + str(s))
        f.egg((x - 1.1, s * 2.75, h + 5.4), (0.7, 0.8, 1.0), "foxdark", "ear" + str(s))
        f.egg((x - 0.1, s * 2.1, h + 3.0), (0.6, 0.7, 1.3), "foxdark", "ear" + str(s))
        f.eye((x + 2.3, s * 2.0, h + 0.5), shut=dead)
    f.tube([(x + 2.0, 0, h - 0.7), (x + 5.4, 0, h - 1.3)], 1.5, 0.8, "fox", "snout", tone=0.15)
    f.egg((x + 6.0, 0, h - 1.0), (0.8, 0.8, 0.7), "foxdark", "nose")
    if gear:
        collar(f, 6.0, 10.6, 2.9)


def collar(f, x, h, r):
    points = [(x + math.cos(a) * r * 0.55, math.sin(a) * r, h - math.cos(a) * r * 0.8) for a in [i * math.tau / 14 for i in range(15)]]
    f.tube(points, 0.75, 0.75, "red", "collar", tone=0.1)
    f.egg((x + r * 0.8, 0, h - r * 0.95), (0.9, 0.9, 0.9), "gold", "collar")


def dog(f, state, t):
    wolf(f, state, t)
    collar(f, 7.6, 14.0, 3.9)


def made(figure, **more):
    return lambda f, s, t: figure(f, s, t, **more)


SHEETS = {"fox": (fox, 56), "fox_tame": (made(fox, gear="tame"), 56), "wolf_tame": (dog, 64), "donkey": (donkey, 72)}
for name in ("tame", "ready"):
    SHEETS["donkey_" + name] = (made(donkey, gear=name), 72)
for kind, extra in (("horse", {}), ("horse_grey", {"coat": "horsegrey", "mane": "horsegreymane"})):
    SHEETS[kind] = (made(horse, **extra), 96)
    for name in ("tame", "ready"):
        SHEETS[kind + "_" + name] = (made(horse, gear=name, **extra), 96)
SHEETS["camel"] = (camel, 104)
for name in ("tame", "ready"):
    SHEETS["camel_" + name] = (made(camel, gear=name), 104)
BEFORE = ("neck", "head", "snout", "mane", "blaze", "ear1", "ear-1", "halter", "reins")   # what hides the rider from the front


def draw(name):
    figure, cell = SHEETS[name]
    sheet = Image.new("RGBA", (cell * len(COLUMNS), cell * 3))
    front = Image.new("RGBA", (cell * len(COLUMNS), cell))
    for column, (state, t) in enumerate(COLUMNS):
        for row, way in enumerate(("down", "side", "up")):
            shown = "side" if state == "die" else way
            f = Figure(shown)
            figure(f, state, t)
            whole = printed(f, shown, cell)
            sheet.paste(whole, (column * cell, row * cell))
            if row == 0 and state in ("idle", "walk") and name.endswith("_ready"):
                f.eggs = [egg for egg in f.eggs if egg[3] in BEFORE]
                front.paste(printed(f, shown, cell), (column * cell, 0))
    sheet.save(os.path.join(OUT, name + ".png"))
    if name.endswith("_ready") and not name.startswith("donkey"):
        front.save(os.path.join(OUT, "..", name.replace("_ready", "_front.png")))


# --- Icons --------------------------------------------------------------------------------------

def icons():
    from draw_cave_plants import layer
    from draw_deep_things import put
    from draw_holes import hexed
    from draw_seabed import ICONS
    leather = hexed("32140e", "5e2c1a", "8a4828", "b46c3c", "d8965c", "f4c490")
    blue, sack = hexed("16203c", "2c4470", "3c5c90", "5480b4", "84acd4", "c0dcf0"), hexed("3a2a20", "7c6040", "a07c54", "c4a474", "dcc294", "f4e4bc")
    metal, copper = hexed("2c2a38", "686880", "9898ac", "c4c4d0", "e8e8ee", "ffffff"), hexed("421408", "7c3418", "b45828", "dc8444", "f8b878", "ffe4c0")
    tones = {"l": leather, "b": blue, "s": sack, "m": metal, "c": copper}

    def drawn(*parts):
        """Each part: its letter, where it starts, and rows of shades 0 to 5. A dot is empty."""
        out = Image.new("RGBA", (16, 16))
        for letter, x0, y0, rows in parts:
            def one(img):
                for y, row in enumerate(rows.split()):
                    for x, shade in enumerate(row):
                        if shade != ".":
                            put(img, x0 + x, y0 + y, tones[letter][int(shade)])
            layer(out, one, tones[letter][0])
        return out

    made = {
        "saddle": drawn(("b", 2, 6, "433333333332 433333333321 .3322222221. ..4.3.2.2.1."), ("l", 1, 2, "44.........43 543.......433 .5433333343.. ..44443332... ...333222...."),
                        ("l", 5, 7, "4332 4332 3322 .32."), ("m", 5, 12, ".54. 5..3 4322")),
        "pack_bags": drawn(("l", 4, 2, ".544332. 53....21 4......1"), ("s", 1, 7, "44333 54333 54332 43332 43322 .322."), ("s", 9, 7, "44333 54333 54332 43332 43322 .322."),
                           ("l", 1, 5, "54433 44332 .332."), ("l", 9, 5, "54433 44332 .332."), ("m", 3, 9, "5 3"), ("m", 11, 9, "5 3")),
        "whistle": drawn(("c", 7, 4, "5444444 4333332 3222221"), ("c", 2, 4, "..5443.. .544333. 54433332 54333322 43333221 .333221. ..2221.."), ("l", 5, 6, "00 00"), ("l", 9, 3, "00"), ("m", 1, 11, "54. 4.3 .32")),
    }
    for name, icon in made.items():
        icon.save(os.path.join(ICONS, name + ".png"))


if __name__ == "__main__":
    from concurrent.futures import ProcessPoolExecutor
    with ProcessPoolExecutor(4) as pool:
        list(pool.map(draw, sys.argv[1:] or list(SHEETS)))
    if not sys.argv[1:]:
        icons()
