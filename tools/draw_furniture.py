"""Bed, chests, furnace, anvil and campfire, drawn again with depth (D-103): assets/art/pack/stations.png
and their icons. All original but the flames (tools/masters/flames.png, free Pixel Crawler pack).

Usage (from the project folder):   python tools/draw_furniture.py      Requires Pillow.
Run it after draw_stations.py and draw_depth.py, and before build_icons.py.

48 px cells; the tile is the square from (16, 32) to (31, 47), and nothing solid leaves its columns.
"""
import math
import os

from PIL import Image

from draw_holes import hexed, mix, noise, pick, rnd
from draw_shafts import INK, IRON, OAK, ROPE, STONE, Layer

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SHEET = os.path.join(ROOT, "assets", "art", "pack", "stations.png")
CELL = 48
SHADOW = (18, 16, 30, 84)
CLOTH = hexed("14233f", "1f3d66", "2e5b8e", "4680b4", "6ea8d2", "a4d0ea")
LINEN = hexed("8a7a66", "b8a88e", "dccdb0", "f2e8d0", "fffaec")
GOLD = hexed("5e3608", "99600f", "d8981e", "f6c93e", "fff0a0")
TEAL = hexed("16282e", "2f5058", "4e8a8c", "8cc8c0", "ccf0e4")
RED = hexed("2c0f12", "4a1c1c", "74291f", "9c3a2a", "c25a3a", "e28455", "f6b284")
GREY = hexed("1c1822", "2f2936", "453c4c", "5f5364", "7c6e80", "9c8ea0", "c0b2c2")
EMBER = hexed("3a0f12", "7a1c14", "c2321a", "f07a20", "ffc93e", "fff3b0")


def shaded(layer):
    """The finished part with its shadow on the ground, to the lower right."""
    out = Image.new("RGBA", (CELL, CELL))
    for x in range(CELL):
        for y in range(24, CELL):
            if layer.has(x - 1, y) or layer.has(x - 2, y - 1):
                out.putpixel((x, y), SHADOW)
    out.alpha_composite(layer.img)
    return out


def boards(layer, x0, y0, x1, y1, tones, lit, seed, tall=3):
    for y in range(y0, y1 + 1):
        row, part = divmod(y - y0, tall)
        for x in range(x0, x1 + 1):
            tone = lit + (rnd(row, seed) - 0.5) * 0.9 + (0.9 if part == 0 else -1.7 if part == tall - 1 else 0)
            if part != tall - 1 and noise(x / 3, row * 4 + part, seed) < 0.27:
                tone -= 0.9
            layer.put(x, y, pick(tones, max(0, min(6.4, tone))))


# --- Bed ---------------------------------------------------------------------------------------

def bed():
    base = Layer(CELL)
    head = Layer(CELL)
    boards(head, 18, 22, 29, 26, OAK, 3.9, 4)
    head.onto(base)
    rail = Layer(CELL).log(18, 21, 29, 21, 1.4, 5)
    rail.onto(base, cast=(0, 2))
    mattress = Layer(CELL)
    for y in range(27, 43):
        for x in range(18, 30):
            edge = x in (18, 29)
            mattress.put(x, y, LINEN[1 if x == 29 else 2 if edge else 3])
    mattress.onto(base, cast=(0, 0))
    pillow = Layer(CELL)
    for y in range(26, 32):
        for x in range(19, 29):
            a, b = (x - 23.5) / 5.2, (y - 28.7) / 3.1
            if abs(a) ** 3 + abs(b) ** 3 > 1:
                continue
            tone = 3.5 - b * 1.3 - a * 0.7 - (1.1 if math.hypot(a * 1.6, b * 1.8 + 0.1) < 0.45 else 0)
            pillow.put(x, y, pick(LINEN, max(0, min(4.4, tone))))
    pillow.onto(base, ink=(94, 78, 74), cast=(1, 2), dark=0.3)
    cover = Layer(CELL)
    for y in range(32, 45):
        for x in range(17, 31):
            side = abs(x - 23.5) / 6.5
            fold = math.sin((x * 0.75 + y * 0.42)) * 0.55 + math.sin(x * 0.3 - y * 0.8) * 0.35
            tone = 3.2 + fold - 1.7 * max(0, side - 0.6) * (1.6 if x > 23 else 0.5) - max(0, y - 40) * 0.4
            colour = pick(CLOTH, max(0.3, min(5.2, tone)))
            if y in (32, 33):                     # turned back at the top
                colour = LINEN[4 if y == 32 and x < 26 else 3 if y == 32 else 2]
            elif y == 34:
                colour = CLOTH[1]
            elif y in (36, 37, 40, 41) and side < 0.98:   # a woven band
                colour = mix(LINEN[3 if (x + y) % 3 else 1], colour, 0.25)
            cover.put(x, y, colour)
    cover.onto(base, cast=(0, 0))
    foot = Layer(CELL)
    boards(foot, 18, 45, 29, 46, OAK, 3.4, 9, 4)
    foot.onto(base, cast=(0, 0))
    Layer(CELL).log(18, 44, 29, 44, 1.2, 6).onto(base, cast=(0, 2))
    for x, y0, y1 in ((17.5, 20, 27), (29.5, 20, 27), (17.5, 43, 46), (29.5, 43, 46)):
        post = Layer(CELL)
        for y in range(y0, y1 + 1):
            for i, tone in enumerate((5.6, 3.4)):
                post.put(int(x) + i, y, pick(OAK, tone - (y == y1)))
        post.box(int(x), y0, int(x) + 1, y0, OAK[6])
        post.onto(base, cast=(0, 0))
    return trimmed(base)


def trimmed(layer):
    """Outlines never leave the columns of the tile."""
    for y in range(CELL):
        for x in list(range(0, 16)) + list(range(32, CELL)):
            layer.p[x, y] = (0, 0, 0, 0)
    return layer


# --- Chests ------------------------------------------------------------------------------------

def band(layer, x, y0, y1, metal, wide=2):
    for y in range(y0, y1 + 1):
        for i in range(wide):
            layer.put(x + i, y, metal[3 if i == 0 else 2 if i < wide - 1 else 1])


def chest(wood, metal, lock, is_open=False):
    base = Layer(CELL)
    box = Layer(CELL)
    boards(box, 17, 39, 30, 45, wood, 3.8, 3, 3)
    box.onto(base, cast=(0, 0))
    for x in (17, 29):
        band(base, x, 39, 45, metal)
        base.put(x, 40, metal[4]); base.put(x, 44, metal[4]); base.put(x + 1, 45, metal[0])
    base.box(17, 45, 30, 45, mix(wood[1], INK, 0.3))
    if is_open:
        inside = Layer(CELL)
        for x in range(17, 31):
            for y in range(33, 39):               # the lid from the inside, and the dark box
                tone = 2.6 - (y - 33) * 0.25 - (x % 4 == 0) if y < 37 else 0
                inside.put(x, y, pick(wood, max(0, tone)) if y < 37 else (16, 10, 16))
        inside.onto(base, cast=(0, 0))
        for x in (17, 29):
            band(base, x, 33, 36, metal[:1] + metal)
        base.box(17, 33, 30, 33, metal[3]); base.box(17, 36, 30, 36, metal[1])
        for x in range(19, 29):                   # a glint of what was in it
            if rnd(x, 7) > 0.6:
                base.put(x, 38, mix(GOLD[1], (16, 10, 16), 0.5))
        base.box(17, 39, 30, 39, metal[3]); base.box(17, 40, 30, 40, metal[1])
        return trimmed(base)
    lid = Layer(CELL)                             # half a barrel, seen from above and in front
    for y in range(33, 40):
        inset = 1 if y == 33 else 0
        for x in range(17 + inset, 31 - inset):
            part = (y - 33) / 6
            tone = (5.7, 6.0, 5.3, 3.6, 5.0, 4.1, 2.8)[y - 33] - (0.8 if noise(x / 3, y, 6) < 0.3 else 0) - (0.4 if x > 26 else 0)
            lid.put(x, y, pick(wood, max(0, tone)))
    lid.onto(base, cast=(0, 2), dark=0.5)
    for x in (18, 28):
        for y in range(33, 40):
            base.put(x, y, pick(metal, (4.3, 4.4, 3.6, 3.2, 3.0, 2.4, 1.6)[y - 33])); base.put(x + 1, y, metal[1 if y < 38 else 0])
    base.box(17, 40, 30, 40, INK)
    base.box(17, 39, 30, 39, metal[2]); base.box(17, 39, 22, 39, metal[3])
    plate = Layer(CELL)
    # four px wide, in the very middle of the chest, with the keyhole in the middle of that
    plate.box(22, 38, 25, 42, lock[2]); plate.box(22, 38, 25, 38, lock[4]); plate.box(22, 42, 25, 42, lock[1])
    plate.box(22, 39, 22, 41, lock[3]); plate.box(25, 39, 25, 41, lock[3])
    plate.box(23, 40, 24, 41, INK)
    plate.onto(base, cast=(1, 1))
    return trimmed(base)


# --- Furnace -----------------------------------------------------------------------------------

STONES = [   # middle and half size, from the back of the chimney down to the foot
    (20.5, 26.5, 2.4, 2.2), (24.4, 26.2, 2.0, 2.0), (27.9, 26.6, 2.3, 2.2),
    (19.8, 30.6, 2.6, 2.3), (24.0, 30.3, 2.2, 2.1), (28.3, 30.6, 2.5, 2.3),
    (19.0, 34.9, 2.3, 2.4), (23.6, 34.5, 2.6, 2.3), (28.6, 34.9, 2.5, 2.4),
    (18.7, 39.3, 2.0, 2.3), (29.4, 39.3, 1.9, 2.3), (18.7, 43.6, 2.0, 2.4), (29.4, 43.6, 1.9, 2.4)]


def flames(layer, x0, x1, y0, y1, frame, seed):
    """Tongues of fire inside a dark hole, white at the bottom."""
    for x in range(x0, x1 + 1):
        a = (x - (x0 + x1) / 2) / ((x1 - x0) / 2 + 0.6)
        tall = (y1 - y0) * (0.62 + 0.3 * math.sin(x * 2.1 + frame * 1.57 + seed)) * (1 - 0.55 * a * a)
        for y in range(y0, y1 + 1):
            up = y1 - y
            if up <= tall:
                layer.put(x, y, pick(EMBER, max(1.4, 5.3 - 3.6 * up / max(1, tall) - 1.2 * abs(a))))


def furnace(frame):
    base = Layer(CELL)
    body = Layer(CELL)                            # mortar behind the stones
    for y in range(26, 47):
        half = 5.6 + min(1.4, max(0, y - 29) * 0.24)
        for x in range(int(24 - half), int(23.5 + half) + 1):
            body.put(x, y, STONE[0])
    body.onto(base, cast=(0, 0))
    for i, (x, y, rx, ry) in enumerate(STONES):
        Layer(CELL).rock(x, y, rx, ry, 20 + i, STONE, 0.4 if x > 26 else 0.0).onto(base, ink=STONE[0], cast=(1, 1), dark=0.3)
    lip = Layer(CELL)                             # the rim of the chimney: you look into it
    for x in range(18, 30):
        for y in range(23, 27):
            a, b = (x - 23.5) / 6, (y - 24.6) / 2.2
            if a * a + b * b <= 1.08:
                hole = (a / 0.68) ** 2 + (b / 0.52) ** 2 <= 1
                heat = 2.2 + ((x + frame) % 3 == 0) * 0.9
                lip.put(x, y, pick(EMBER, heat - (1.4 if y == 24 else 0)) if hole else STONE[6 if b < -0.3 or a < -0.7 else 3 if a > 0.6 else 4])
    lip.onto(base, cast=(0, 2), dark=0.45)
    arch = Layer(CELL)                            # cut stones round the mouth
    for x in range(19, 30):
        for y in range(36, 47):
            d = math.hypot((x - 24) / 5.0, (y - 41) / 4.8 if y < 41 else 0)
            if d <= 1.05:
                turn = math.atan2(y - 41, x - 24) if y < 41 else (y - 41) * 0.35
                joint = int((turn + 4) * 2.1) % 2 and abs((turn + 4) * 2.1 % 1) < 0.24
                arch.put(x, y, STONE[1 if joint else 6 if x < 23 and y < 41 else 5 if y < 39 or x < 22 else 3])
    arch.onto(base, cast=(0, 0))
    mouth = Layer(CELL)
    for x in range(21, 28):
        for y in range(38, 47):
            if y >= 41 or math.hypot((x - 24) / 3.5, (y - 41) / 3.3) <= 1.02:
                mouth.put(x, y, (24, 10, 14))
    fire = Layer(CELL)
    flames(fire, 21, 27, 38, 45, frame, 1)
    for x in range(21, 28):
        for y in range(38, 47):
            if mouth.has(x, y) and fire.has(x, y):
                mouth.p[x, y] = fire.p[x, y]
    mouth.onto(base, ink=(70, 22, 18), cast=(0, 0))
    for x in (19, 20, 28, 29):                    # its light on the arch
        for y in (42, 43, 44):
            if base.has(x, y):
                base.put(x, y, mix(base.p[x, y], EMBER[3], 0.28 if (x + y + frame) % 2 else 0.18))
    sill = Layer(CELL)
    sill.box(19, 46, 29, 46, STONE[4]); sill.box(19, 46, 23, 46, STONE[6])
    sill.onto(base, cast=(0, 0))
    base.box(17, 47, 30, 47, STONE[0])
    return trimmed(base)


# --- Anvil -------------------------------------------------------------------------------------

def anvil():
    base = Layer(CELL)
    stump = Layer(CELL)
    for y in range(39, 47):
        for x in range(17, 31):
            a = (x - 23.5) / 7.2
            low = 45 + 1.9 * math.sqrt(max(0, 1 - a * a))
            top = 40.6 - 2.2 * math.sqrt(max(0, 1 - a * a))
            if not top <= y <= low:
                continue
            ring = ((x - 23.5) / 7.0) ** 2 + ((y - 40.4) / 2.2) ** 2
            if ring <= 1:
                stump.put(x, y, pick(OAK, 5.8 if ring > 0.75 else 4.6 if ring > 0.45 else 5.5))
            else:
                bark = 4.2 - 2.2 * a - 1.4 * (noise(x / 1.1, y / 4, 8) < 0.36)
                stump.put(x, y, pick(OAK, max(0.6, bark)))
                if y == round(43.5 + 1.2 * math.sqrt(max(0, 1 - a * a))):
                    stump.put(x, y, pick(IRON, 3.8 - 1.8 * a))
    stump.onto(base, cast=(0, 0))
    waist = Layer(CELL)
    for y in range(35, 42):
        half = (3.4, 2.5, 2.2, 2.4, 3.2, 4.4, 4.6)[y - 35]
        for x in range(round(24 - half), round(23 + half) + 1):
            waist.put(x, y, pick(IRON, 3.5 - 1.5 * (x - 23.5) / half - (0.9 if y == 35 or y == 41 else 0) + (0.9 if y == 40 else 0)))
    waist.onto(base, cast=(1, 1))
    head = Layer(CELL)
    for y in range(31, 36):
        x0, x1 = ((19, 31), (17, 31), (17, 31), (18, 30), (20, 29))[y - 31]
        for x in range(x0, x1 + 1):
            tone = (5.2, 4.6, 3.2, 2.5, 1.6)[y - 31] - (0.7 if x > 27 else 0) + (0.6 if x < 20 and y < 34 else 0)
            tone -= 0.6 if noise(x / 2, y, 3) < 0.25 else 0
            head.put(x, y, pick(IRON, max(0, min(5, tone))))
    head.put(28, 32, IRON[0]); head.put(29, 32, IRON[0])      # the hardy hole
    head.onto(base, cast=(0, 2), dark=0.45)
    return base


# --- Campfire ----------------------------------------------------------------------------------

def campfire(flame):
    base = Layer(CELL)
    ash = Layer(CELL)
    for x in range(18, 30):
        for y in range(39, 46):
            if ((x - 23.5) / 6) ** 2 + ((y - 42.5) / 3.3) ** 2 <= 1:
                hot = noise(x / 1.4, y / 1.2, 5)
                ash.put(x, y, EMBER[2] if hot > 0.74 else (58, 44, 46) if hot > 0.4 else (30, 20, 24))
    ash.onto(base, cast=(0, 0))
    for i, (x, y) in enumerate(((20.4, 39.6), (24, 38.9), (27.4, 39.7))):
        Layer(CELL).rock(x, y, 1.9, 1.5, 30 + i, STONE, 0.5).onto(base, cast=(0, 1))
    Layer(CELL).log(19.5, 43.5, 27.5, 39.6, 1.2, 12, OAK, 0.3).onto(base, cast=(0, 1))
    Layer(CELL).log(27.5, 43.5, 19.5, 39.6, 1.2, 13).onto(base, cast=(0, 1))
    for x in range(16):
        for y in range(43):
            if flame.getpixel((x, y))[3]:
                base.put(16 + x, y, flame.getpixel((x, y)))
    for i, (x, y, rx) in enumerate(((18.2, 41.6, 1.4), (28.9, 41.6, 1.4), (19.8, 44.6, 2.1), (24, 45.2, 1.9), (28.0, 44.6, 2.0))):
        stone = Layer(CELL).rock(x, y, rx, 1.6, 40 + i, STONE, 0.5 if x > 27 else 0)
        stone.onto(base, cast=(0, 0))
        for k in range(round(x - 1), round(x + 1)):           # firelight on their upper edge
            if stone.has(k, round(y - 1.4)) and 19 < k < 29:
                base.put(k, round(y - 1.4), mix(base.p[k, round(y - 1.4)], EMBER[3], 0.45))
    return trimmed(base)


# --- Icons -------------------------------------------------------------------------------------

def without(img, rows, columns=()):
    keep_y = [y for y in range(img.height) if y not in rows]
    keep_x = [x for x in range(img.width) if x not in columns]
    out = Image.new("RGBA", (len(keep_x), len(keep_y)))
    for i, x in enumerate(keep_x):
        for j, y in enumerate(keep_y):
            out.putpixel((i, j), img.getpixel((x, y)))
    return out


def icon(name, img):
    out = Image.new("RGBA", (16, 16))
    out.alpha_composite(img, ((16 - img.width) // 2, (16 - img.height + 1) // 2))
    out.save(os.path.join(ROOT, "tools", "icons", name + ".png"))


def main():
    sheet = Image.open(SHEET).convert("RGBA")
    flame = Image.open(os.path.join(ROOT, "tools", "masters", "flames.png")).convert("RGBA")
    parts = {0: bed(), 1: chest(OAK, IRON[1:], GOLD), 2: chest(RED, GOLD, IRON[1:]), 3: chest(RED, GOLD, IRON[1:], True),
             4: chest(GREY, TEAL, GOLD), 5: chest(GREY, TEAL, GOLD, True), 10: anvil()}
    for i in range(4):
        parts[6 + i] = furnace(i)
        parts[11 + i] = campfire(flame.crop((i * 16, 0, i * 16 + 16, 48)))
    for column, part in parts.items():
        alone = 6 <= column <= 9 or column >= 11      # furnace and fire stay within their own tile
        sheet.paste(part.img if alone else shaded(part), (column * CELL, 0))
    sheet.save(SHEET)
    icon("bed", without(parts[0].img.crop((16, 19, 32, 48)), (5, 6, 9, 10, 12, 16, 17, 20, 21, 22, 23, 26, 27)))
    icon("storage", parts[1].img.crop((16, 32, 32, 47)))
    icon("furnace", without(parts[6].img.crop((16, 22, 32, 48)), (5, 6, 7, 8, 9, 10, 11, 12, 13, 25)))
    icon("anvil", without(parts[10].img.crop((16, 30, 33, 48)), (6, 12), (14,)))
    icon("campfire", parts[12].img.crop((16, 32, 32, 48)))
    print("stations.png", sheet.size)


if __name__ == "__main__":
    main()
