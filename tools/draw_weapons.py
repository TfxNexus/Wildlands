"""Draws the weapons of 3.3 (D-156), all original:
  assets/art/character/weapons.png   one row per weapon ("art" in data/items.json), 48 px cells,
                                     turned in 16 steps clockwise, the fist in the middle
  tools/icons/<id>.png               the icons of the new ones
Swords are turned from their icons. The others are built from simple parts and lit from the top left
at every angle, so a spear that points down is not a spear turned upside down.
Run after build_icons.py (swords), then build_icons.py again (new icons), then draw_held.py."""
import json
import math
import os

from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
INK = (29, 22, 38, 255)
CELL, TURNS = 48, 16
SUN = (-0.6, -0.8)
# dark to light
WOOD = ["5a3420", "84502c", "b0743c", "d8a05c"]
LEATHER = ["4e1a22", "7c2a30", "a8443c", "cc6a50"]
GOLD = ["7a3f10", "b8701a", "e8a428", "ffe07c"]
STONE = ["4c5068", "74788e", "a0a4b8", "dce0ea"]
IRON = ["3f6076", "5f8ba0", "90c0ce", "eefafa"]
STEEL = ["2a3654", "46597f", "7088b0", "c8daf0"]
NIGHT = ["2a1048", "5a2490", "9a4cd0", "ecb8fc"]
EMBER = ["8a1c14", "d8481c", "ff9a34", "fff0a0"]
TOOTH = ["7a5c48", "b49878", "e0cca6", "fffaea"]
SAND = ["6a2c28", "a45640", "d08c58", "fadcae"]
VENOM = ["3c1a5c", "6c34a0", "a868e0", "ecc8ff"]
FROST = ["1c3c8c", "3c84d8", "7cd0ff", "f0ffff"]


def code(c):
    return tuple(int(c[k:k + 2], 16) for k in (0, 2, 4)) + (255,)


class Part:
    """`u` runs along the weapon, `v` across it. width(u) is how far it reaches to each side, or None."""
    def __init__(self, u0, u1, width, tones, kind="round"):
        self.u0, self.u1, self.tones, self.kind = u0, u1, tones, kind
        self.width = width if callable(width) else (lambda u: width)

    def tone(self, u, v, angle):
        if not self.u0 <= u <= self.u1:
            return None
        w = self.width(u)
        if w is None or w <= 0 or abs(v) > w:
            return None
        across = (-math.sin(angle), math.cos(angle))
        lit = v * (1 if across[0] * SUN[0] + across[1] * SUN[1] > 0 else -1)   # above 0: the sunny side
        s = lit / w
        if self.kind == "blade":      # two faces that meet in a ridge
            return self.tones[3] if s > 0.35 else self.tones[2] if s >= -0.1 else self.tones[1]
        if self.kind == "block":      # a heavy head: lit edge, face, shade, and its ends
            along = math.cos(angle) * SUN[0] + math.sin(angle) * SUN[1]
            near_end = (self.u1 - u if along > 0 else u - self.u0) < 1.0
            far_end = (u - self.u0 if along > 0 else self.u1 - u) < 1.0
            if s > 0.72 or (near_end and s > -0.5):
                return self.tones[3]
            return self.tones[0] if s < -0.72 else self.tones[1] if far_end or s < -0.3 else self.tones[2]
        return self.tones[3] if s > 0.45 else self.tones[1] if s < -0.3 else self.tones[2]


class Orb:
    def __init__(self, u, radius, tones):
        self.u, self.radius, self.tones = u, radius, tones

    def tone(self, u, v, angle):
        x, y = (u - self.u), v
        d = math.hypot(x, y)
        if d > self.radius:
            return None
        sx = x * math.cos(angle) - y * math.sin(angle)
        sy = x * math.sin(angle) + y * math.cos(angle)
        s = (sx * SUN[0] + sy * SUN[1]) / self.radius
        return self.tones[3] if s > 0.35 else self.tones[2] if s > -0.15 else self.tones[1] if s > -0.6 else self.tones[0]


class Arc:
    """The bow of a crossbow, bent back towards you, or its string."""
    def __init__(self, tip, half, bend, thick, tones):
        self.tip, self.half, self.bend, self.thick, self.tones = tip, half, bend, thick, tones

    def tone(self, u, v, angle):
        if abs(v) > self.half:
            return None
        at = self.tip - self.bend * (abs(v) / self.half) ** 2
        if abs(u - at) > self.thick:
            return None
        return self.tones[3] if abs(v) > self.half - 1.2 else self.tones[2] if u >= at else self.tones[1]


def point(u0, u1, wide, shoulder=0.35):
    """A leaf: quickly wide, then to a point."""
    long = float(u1 - u0)

    def width(u):
        t = (u - u0) / long
        return wide * min(1.0, 0.45 + t / shoulder * 0.55) if t < shoulder else wide * (1.0 - (t - shoulder) / (1.0 - shoulder)) + 0.35
    return width


def spear(metal, back, front, head=10, wide=2.9):
    return [Part(-back, front, 1.0, WOOD), Part(-back, -back + 2, 1.3, metal), Part(front - 4, front, 1.5, LEATHER),
            Part(front, front + head, point(front, front + head, wide), metal, "blade")]


def war_hammer(metal, back, front, half, head=8):
    return [Part(-back, front, 1.0, WOOD), Part(-back, -back + 2, 1.5, metal), Part(-3, 3, 1.4, LEATHER),
            Part(front - 1, front + head, half, metal, "block"), Part(front + head / 2 - 2, front + head / 2 + 1, half + 0.1, GOLD), Part(front + head, front + head + 1.6, 1.4, metal)]


def dagger(metal, front):
    return [Part(-4, 1, 1.1, LEATHER), Part(-5.5, -4, 1.5, GOLD), Part(2, front, point(2, front, 2.0, 0.2), metal, "blade"), Part(0.6, 2.2, 3.1, GOLD)]


def crossbow(size):
    return [Arc(-1.0 * size, 7.2 * size, -4.5 * size, 0.5, [WOOD[3]] * 2 + ["efe6d0", "efe6d0"]),
            Part(-8 * size, 8 * size, 1.6, WOOD), Part(-8 * size, -5.5 * size, 2.3, WOOD), Arc(8 * size, 8 * size, 5 * size, 1.2, STEEL),
            Part(-1 * size, 10 * size, 0.6, [GOLD[1], GOLD[1], "d8c090", "fff0c0"]), Part(9 * size, 11.5 * size, 1.2, STEEL, "blade"), Part(6 * size, 7.5 * size, 2.0, GOLD)]


def staff(stone, metal, back, front, ball=3.2):
    return [Part(-back, front, 1.0, WOOD), Part(-back, -back + 2, 1.3, metal), Part(-2.5, 2.5, 1.3, LEATHER),
            Part(front - 2, front + 1, 2.0, metal), Part(front + 1, front + 1 + ball * 1.5, ball + 0.7, metal), Orb(front + 1.3 + ball, ball, stone)]


def throwing_knife():
    return [Part(-5, 0, 0.9, LEATHER), Part(-6.5, -4.5, 1.5, STEEL), Part(0, 8, point(0, 8, 2.0, 0.3), IRON, "blade")]


def outlined(core):
    out = core.copy()
    w, h = core.size
    for x in range(w):
        for y in range(h):
            if core.getpixel((x, y))[3] == 0 and any(0 <= x + a < w and 0 <= y + b < h and core.getpixel((x + a, y + b))[3]
                                                     for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                out.putpixel((x, y), INK)
    return out


def paint(parts, angle, size, middle):
    core = Image.new("RGBA", (size, size))
    for x in range(size):
        for y in range(size):
            dx, dy = x - middle[0], y - middle[1]
            u, v = dx * math.cos(angle) + dy * math.sin(angle), -dx * math.sin(angle) + dy * math.cos(angle)
            for part in parts:
                tone = part.tone(u, v, angle)
                if tone:
                    core.putpixel((x, y), code(tone))
    return outlined(core)


def longest(made):
    """The one with the longest handle that still fits an icon."""
    for back in range(14, 3, -1):
        box = paint(made(back), -math.pi / 4, 40, (20, 20)).getbbox()
        if max(box[2] - box[0], box[3] - box[1]) <= 16:
            return [part for part in made(back) if part.tones is not LEATHER]   # no room for the wrap


def icon(parts):
    """Leaning like every weapon icon, in the middle of its 16 px."""
    big = paint(parts, -math.pi / 4, 40, (20, 20))
    box = big.getbbox()
    w, h = box[2] - box[0], box[3] - box[1]
    if max(w, h) > 16:
        raise SystemExit("icon too big: %s" % ((w, h),))
    out = Image.new("RGBA", (16, 16))
    out.paste(big.crop(box), ((16 - w) // 2, (16 - h) // 2))
    return out


# in the hand, and a shorter one that fits an icon
MADE = {}
for name, metal in (("stone", STONE), ("iron", IRON), ("steel", STEEL)):
    MADE[name + "_spear"] = (spear(metal, 14, 13), longest(lambda back: spear(metal, back, 2, 7.5, 2.3)))
    MADE[name + "_warhammer"] = (war_hammer(metal, 6, 9, 5.0), longest(lambda back: war_hammer(metal, back, 0, 4.0, 6)))
    MADE[name + "_dagger"] = (dagger(metal, 12), dagger(metal, 10.5))
MADE["nightsteel_warhammer"] = (war_hammer(NIGHT, 6, 9, 5.6, 9), longest(lambda back: war_hammer(NIGHT, back, 0, 4.2, 6)))
MADE["crossbow"] = (crossbow(1.0), crossbow(0.8))
MADE["ember_staff"] = (staff(EMBER, GOLD, 12, 10), longest(lambda back: staff(EMBER, GOLD, back, 2, 2.8)))
MADE["frost_staff"] = (staff(FROST, STEEL, 12, 10), longest(lambda back: staff(FROST, STEEL, back, 2, 2.8)))
# the prizes of bosses (D-160)
MADE["worm_lance"] = ([Part(-15, 13, 1.1, SAND), Part(-15, -12, 1.7, TOOTH), Part(8, 13, 1.9, LEATHER), Part(12, 25, point(12, 25, 3.6, 0.15), TOOTH, "blade")],
                      longest(lambda back: [Part(-back, 2, 1.1, SAND), Part(-back, -back + 2, 1.5, TOOTH), Part(1, 10, point(1, 10, 2.9, 0.2), TOOTH, "blade")]))
def fist(back, front, half, head):
    return [Part(-back, front, 1.2, WOOD), Part(-back, -back + 2, 1.7, GOLD), Part(front - 1, front + head, half, STONE, "block"), Part(front + 1, front + head - 1, half * 0.34, EMBER)]
MADE["giants_fist"] = (fist(6, 9, 6.2, 10), longest(lambda back: fist(back, 0, 4.4, 7)))
MADE["queens_fang"] = ([Part(-4, 1, 1.2, VENOM), Part(-6, -4, 1.7, GOLD), Part(2, 14, point(2, 14, 2.3, 0.15), TOOTH, "blade"), Part(9.5, 14, point(2, 14, 2.0, 0.15), VENOM, "blade"), Part(0.6, 2.4, 3.4, GOLD)],
                       [Part(-4, 1, 1.2, VENOM), Part(-5, -4, 1.6, GOLD), Part(2, 11, point(2, 11, 2.2, 0.15), TOOTH, "blade"), Part(7.5, 11, point(2, 11, 1.9, 0.15), VENOM, "blade"), Part(0.6, 2.2, 3.1, GOLD)])
MADE["throwing_knife"] = (throwing_knife(), throwing_knife())


def turned(picture, angle):
    """A sword from its icon, which leans up to the right, gripped where draw_held.py says."""
    core = Image.new("RGBA", (16, 16))
    for x in range(16):
        for y in range(16):
            c = picture.getpixel((x, y))
            if c[3] > 127 and sum(c[:3]) > 190:
                core.putpixel((x, y), c)
    out = Image.new("RGBA", (CELL, CELL))
    lean = angle + math.pi / 4
    for x in range(CELL):
        for y in range(CELL):
            dx, dy = x - CELL // 2, y - CELL // 2
            sx = round(3.5 + dx * math.cos(lean) + dy * math.sin(lean))
            sy = round(11.5 - dx * math.sin(lean) + dy * math.cos(lean))
            if 0 <= sx < 16 and 0 <= sy < 16 and core.getpixel((sx, sy))[3]:
                out.putpixel((x, y), core.getpixel((sx, sy)))
    return outlined(out)


def main():
    path = lambda *p: os.path.join(ROOT, *p)
    items = [i for i in json.load(open(path("data", "items.json"), encoding="utf8"))["items"] if i.get("art")]
    names = json.load(open(path("data", "icons.json")))
    grid = Image.open(path("assets", "art", "pack", "icon_grid.png")).convert("RGBA")
    sheet = Image.new("RGBA", (TURNS * CELL, max(i["art"] for i in items) * CELL))
    for item in items:
        name = item["id"]
        if name in MADE:
            icon(MADE[name][1]).save(path("tools", "icons", name + ".png"))
        else:
            k = names.index(name)
            picture = grid.crop((k % 16 * 16, k // 16 * 16, k % 16 * 16 + 16, k // 16 * 16 + 16))
        for turn in range(TURNS):
            angle = turn * math.tau / TURNS
            cell = paint(MADE[name][0], angle, CELL, (CELL // 2, CELL // 2)) if name in MADE else turned(picture, angle)
            sheet.paste(cell, (turn * CELL, (item["art"] - 1) * CELL))
    sheet.save(path("assets", "art", "character", "weapons.png"))


if __name__ == "__main__":
    main()
