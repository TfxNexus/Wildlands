"""Art of the four seasons (seasons.gd, D-162). All original.

Usage (from the project folder):   python tools/draw_seasons.py      Requires Pillow.
Run it after draw_meals.py, before build_icons.py. It writes:
  assets/art/season_finds.png   32 px cells, laid out like cave_plants.png. Three pictures across;
                                rows: wild garlic, raspberries, chestnuts, winterberries
  assets/art/seasons.png        13 px pictures for the clock: spring to winter; below, the same with a
                                star for the special day
  assets/art/petal.png, leaf_dry.png   what drifts through the air
  tools/icons/<item>.png        the four finds and the meals made of them
"""
import math
import os

from PIL import Image

from draw_cave_plants import C, CREAM, ball, layer, leaf, stalk
from draw_crops import GREEN
from draw_deep_things import put
from draw_deeps import ICONS
from draw_holes import hexed, pick
from draw_keeping import MILK
from draw_meals import BEET, BOWL, CRUST, T, bowl, dots, new, piece, sprig
from generate_art import OUT

GARLIC = hexed("16382c", "24583a", "3a8044", "5eaa50", "94d06c", "d0f09c")
BUSH = hexed("182c28", "27482e", "3e6c36", "609444", "90bc5c", "c8e48c")
RASP = hexed("4c0a24", "8c1438", "c42a50", "e8547a", "fc90a8", "ffd4dc")
NUT = hexed("2c100c", "562014", "843a1c", "ac5c2c", "d08c4c", "f4cc90")
SHELL = hexed("34381a", "58602a", "848c38", "b0b44c", "d8d878", "f4f4b4")
HOLLY = hexed("0c2430", "14443c", "206448", "388a58", "6cb478", "b8e4b0")
SCARLET = hexed("500a14", "901420", "cc2826", "f0503c", "ff9070", "ffdccc")
SNOW = hexed("5c749c", "86a4c8", "b0c8e0", "d4e4f2", "eef6fc", "ffffff")
LITTER = hexed("3c1c14", "6c3418", "a0541e", "cc7c2c", "e8a848", "f8d88c")
ICE = hexed("24406c", "3c6ca0", "6ca0cc", "a4cce8", "d4ecf8", "ffffff")


def star(img, x, y):
    """A head of little white flowers."""
    def draw(one):
        for a, b in ((0, -2), (-2, -1), (2, -1), (-1, 1), (1, 1), (0, 0)):
            put(one, x + a, y + b, MILK[5])
            put(one, x + a + 1, y + b, MILK[4])
            put(one, x + a, y + b + 1, MILK[3])
        put(one, x, y, GARLIC[5])
    layer(img, draw, GARLIC[0])


def wild_garlic(v):
    img = Image.new("RGBA", (C, C))
    for turn, long, curl in (((-64, 10, -40), (60, 10, 42), (-34, 13, -26), (34, 12, 28), (-8, 13, -14), (14, 11, 20)),
                             ((-58, 11, -44), (66, 9, 36), (-26, 12, -20), (26, 13, 30), (4, 11, 10)),
                             ((-66, 9, -36), (56, 11, 46), (-38, 11, -30), (22, 12, 18), (-10, 12, -8)))[v]:
        layer(img, lambda one: leaf(one, 16, 29, turn, long, 5.0, GARLIC, curl), GARLIC[0])
    for x, y in (((11, 10), (20, 8)), ((17, 8),), ((12, 9), (22, 12)))[v]:
        layer(img, lambda one: stalk(one, 16, 28, x, y + 2, 0.3, GARLIC), GARLIC[0])
        star(img, x, y)
    return img


def shrub(img, parts, tones):
    """A low bush: clumps from back to front, each lit from the upper left, with leaves on top."""
    for x, y, r in parts:
        layer(img, lambda one: ball(one, x, y, r, r * 0.86, tones, -0.3), tones[0])
        for k in range(int(r * 2.4)):
            a = k * 2.4
            d = r * 0.82 * math.sqrt((k + 0.5) / (r * 2.4))
            px, py = round(x + math.cos(a) * d), round(y + math.sin(a) * d * 0.8 - 0.5)
            light = 4.3 - (px - x) / r * 1.1 - (py - y) / r * 1.3
            put(img, px, py, pick(tones, max(2, min(5, light))))
            put(img, px + 1, py, pick(tones, max(1, min(4, light - 0.8))))
            put(img, px + 1, py + 1, pick(tones, max(0, min(3, light - 2.4))))


def raspberry(img, x, y):
    def draw(one):
        for a, b, tone in ((0, 0, 4), (1, 0, 3), (2, 0, 2), (0, 1, 3), (1, 1, 4), (2, 1, 2), (0, 2, 2), (1, 2, 3), (2, 2, 1), (1, 3, 2)):
            put(one, x + a, y + b, RASP[tone])
        put(one, x, y, RASP[5])
    layer(img, draw, RASP[0])
    put(img, x + 1, y - 1, GARLIC[4])


def raspberries(v):
    img = Image.new("RGBA", (C, C))
    shrub(img, (((11, 20, 6.5), (21, 19, 7), (16, 24, 7)), ((20, 21, 6.5), (12, 22, 7.5)), ((10, 22, 6), (18, 18, 7), (22, 24, 5.5)))[v], BUSH)
    for x, y in (((8, 19), (13, 23), (20, 15), (23, 20), (17, 27)), ((9, 20), (14, 25), (20, 18), (15, 17)), ((8, 22), (16, 15), (21, 19), (20, 25), (13, 20)))[v]:
        raspberry(img, x, y)
    return img


def husk(img, x, y, r, open_=True):
    """The spiny shell, with a nut looking out of it."""
    def draw(one):
        for k in range(18):
            a = k * math.tau / 18
            for d in (r, r + 1.1):
                put(one, round(x + math.cos(a) * d), round(y + math.sin(a) * d * 0.9), pick(SHELL, 3.2 - math.cos(a) * 1.1 - math.sin(a) * 1.3))
        ball(one, x, y, r, r * 0.9, SHELL)
    layer(img, draw, SHELL[0])
    if open_:
        layer(img, lambda one: (ball(one, x + 0.5, y + 0.6, r * 0.62, r * 0.58, NUT), put(one, round(x - r * 0.2), round(y - r * 0.15), NUT[5])), NUT[0])


def nut(img, x, y):
    layer(img, lambda one: (ball(one, x, y, 2.7, 2.3, NUT), put(one, round(x - 1), round(y - 1), NUT[5]), put(one, round(x + 1), round(y + 1), NUT[4])), NUT[0])


def chestnuts(v):
    img = Image.new("RGBA", (C, C))
    for x, y, turn, tone in (((7, 26, 70, 0), (24, 27, -60, 1), (12, 29, 100, 1), (21, 22, 30, 0)), ((8, 28, 60, 1), (25, 24, -40, 0), (17, 30, 90, 0)), ((7, 23, 40, 0), (23, 29, -80, 1), (14, 30, 80, 0), (26, 22, 10, 1)))[v]:
        layer(img, lambda one: leaf(one, x, y, turn, 7, 4, LITTER if tone == 0 else NUT), LITTER[0])   # dry leaves
    for x, y, r, open_ in (((12, 22, 4.2, True), (20, 26, 3.6, True)), ((18, 23, 4.6, True),), ((12, 25, 3.8, True), (20, 21, 3.4, False)))[v]:
        husk(img, x, y, r, open_)
    for x, y in (((14, 28),), ((11, 27), (24, 28)), ((18, 28),))[v]:
        nut(img, x, y)
    up = Image.new("RGBA", (C, C))
    up.paste(img, (0, -2))
    return up


def berry(img, x, y):
    layer(img, lambda one: (ball(one, x + 0.5, y + 0.5, 1.7, 1.7, SCARLET), put(one, x, y, SCARLET[5])), SCARLET[0])


def winterberries(v):
    img = Image.new("RGBA", (C, C))
    shrub(img, (((11, 22, 6), (21, 21, 6.5), (16, 24, 7)), ((19, 20, 7), (11, 24, 6)), ((12, 20, 7), (21, 24, 6)))[v], HOLLY)
    for x, y in (((8, 22), (12, 26), (15, 21), (17, 25), (22, 22), (21, 27)), ((9, 26), (13, 22), (16, 25), (20, 21), (23, 24)), ((8, 21), (12, 24), (16, 20), (18, 25), (23, 23), (22, 27)))[v]:
        berry(img, x, y)
    for x, y, half in (((11, 16, 4), (21, 15, 4)), ((19, 14, 5), (9, 19, 3)), ((12, 14, 5), (22, 19, 3)))[v]:   # snow lies on top
        def cap(one):
            for a in range(-half, half + 1):
                high = 2.6 * (1 - (a / (half + 0.6)) ** 2)
                for b in range(round(y - high), round(y + 1 + (1 if a % 3 == 0 else 0)) + 1):
                    put(one, x + a, b, pick(SNOW, 4.9 - (b - y + high) * 0.5 - a * 0.16))
        layer(img, cap, SNOW[0])
    return img


# --- Icons ------------------------------------------------------------------------------------

def icons():
    out = {}
    a = out["wild_garlic"] = new()
    for turn, long in ((-34, 12), (30, 12), (-4, 13)):
        layer(a, lambda one: leaf(one, 8, 14, turn, long, 4.6, GARLIC, turn * 0.5), GARLIC[0])
    star(a, 8, 4)
    def band(one):
        for x in range(6, 11):
            put(one, x, 12, CREAM[4 if x < 8 else 2])
    layer(a, band)
    a = out["raspberry"] = new()
    layer(a, lambda one: (leaf(one, 8, 6, -60, 6, 3.6, GREEN), leaf(one, 8, 6, 55, 6, 3.6, GREEN)), GREEN[0])
    for cx, cy, r in ((5.0, 9.4, 3.4), (11.0, 9.8, 3.4)):
        def one_berry(one):
            ball(one, cx, cy, r, r * 1.15, RASP, -0.4)
            for k in range(14):
                t = k * 2.4
                d = r * 0.86 * math.sqrt((k + 0.5) / 14)
                x, y = round(cx - 0.5 + math.cos(t) * d), round(cy - 0.5 + math.sin(t) * d * 1.1)
                put(one, x, y, pick(RASP, 4.6 - (x - cx) * 0.4 - (y - cy) * 0.4))
                put(one, x + 1, y + 1, pick(RASP, 2.0 - (x - cx) * 0.2))
        layer(a, one_berry, RASP[0])
    a = out["chestnut"] = new()
    for cx, cy in ((10.6, 6.0), (5.4, 9.6)):
        def one_nut(one):
            ball(one, cx, cy, 4.4, 4.0, NUT, 0.2)
            for x in range(-3, 4):                                   # the pale foot
                if abs(x) < 3:
                    put(one, round(cx + x), round(cy + 3 - abs(x) * 0.3), NUT[5 if x < 0 else 4])
            put(one, round(cx), round(cy - 5), NUT[3]); put(one, round(cx - 2), round(cy - 2), NUT[5]); put(one, round(cx - 2), round(cy - 1), NUT[4])
        layer(a, one_nut, NUT[0])
    a = out["winterberry"] = new()
    for turn in (-62, 58, -4):
        layer(a, lambda one: leaf(one, 8, 9, turn, 8, 4.4, HOLLY), HOLLY[0])
    for cx, cy in ((5.2, 10.0), (10.8, 10.2), (8.0, 12.4), (8.0, 8.0)):
        layer(a, lambda one: (ball(one, cx, cy, 2.2, 2.2, SCARLET), put(one, round(cx - 1), round(cy - 1), SCARLET[5])), SCARLET[0])
    a = out["garlic_bread"] = new()
    for cx, cy in ((10.4, 5.4), (5.8, 9.4)):                       # two slices, one in front of the other
        def slice_(one):
            for x in range(T):
                for y in range(T):
                    dx, dy = (x + 0.5 - cx) / 5.4, (y + 0.5 - cy) / 4.4
                    if abs(dx) ** 2.6 + abs(dy) ** 2.6 <= 1:
                        put(one, x, y, CRUST[2 if dx + dy > 0 else 3]); put(one, x, y + 1, CRUST[1])
            for x in range(T):
                for y in range(T):
                    dx, dy = (x + 0.5 - cx) / 4.3, (y + 0.5 - cy) / 3.3
                    if abs(dx) ** 2.6 + abs(dy) ** 2.6 <= 1:
                        put(one, x, y, pick(CRUST, 4.9 - dx * 0.5 - dy * 0.5))
        layer(a, slice_, CRUST[0])
        dots(a, [(round(cx - 2), round(cy - 1), GARLIC[2]), (round(cx + 1), round(cy - 2), GARLIC[3]), (round(cx), round(cy + 1), GARLIC[2]), (round(cx + 2), round(cy), GARLIC[3]), (round(cx - 3), round(cy + 1), MILK[5])])
    a = out["raspberry_cooler"] = new()                            # a tall glass: ice, berries and a leaf
    for y in range(3, 15):
        half = 4.6 - (y - 3) * 0.1
        for x in range(T):
            u = (x + 0.5 - 7.5) / half
            if abs(u) <= 1:
                drink = pick(RASP, max(2, min(5, 3.8 - u * 1.3 - (y - 6) * 0.09)))
                put(a, x, y, ICE[4 if u < 0 else 3] if y < 5 else drink)
                if abs(u) > 0.78:
                    put(a, x, y, ICE[5 if u < 0 else 2])
                if y >= 13:
                    put(a, x, y, ICE[4 if u < 0 else 2])
    for x, y in ((5, 5), (8, 6)):
        for b in range(3):
            for c in range(3):
                put(a, x + b, y + c, ICE[5 if b + c < 2 else 4 if b + c < 3 else 3])
    for y in range(6, 12):
        put(a, 4, y, RASP[5])
    raspberry(a, 5, 2); layer(a, lambda one: leaf(one, 9, 5, 48, 6, 3.4, GREEN), GREEN[0])
    a = out["roast_chestnuts"] = new()                             # a paper cone full of them
    def cone(one):
        for y in range(7, 16):
            half = 5.6 - (y - 7) * 0.58
            for x in range(T):
                u = (x + 0.5 - 8) / half
                if abs(u) <= 1:
                    put(one, x, y, pick(CREAM, 4.6 - u * 1.4 - (0.9 if (x + y) % 5 == 0 else 0)))
    for cx, cy in ((5.2, 4.8), (10.8, 4.6), (8.0, 3.0), (6.4, 6.8), (9.8, 6.8)):
        layer(a, lambda one: (ball(one, cx, cy, 2.6, 2.4, NUT), put(one, round(cx - 1), round(cy), CRUST[5]), put(one, round(cx), round(cy - 1), CRUST[5]), put(one, round(cx), round(cy), CRUST[4])), NUT[0])
    layer(a, cone, CREAM[0])
    a = out["winter_punch"] = bowl(BOWL, SCARLET, BEET)
    for x, y in ((5.0, 6.4), (9.0, 5.0), (11.0, 7.0)):
        piece(a, x, y, SCARLET, 1.4, 1.3, 1.2)
    sprig(a, 7, 7); dots(a, [(4, 1, MILK[4]), (5, 0, MILK[5]), (9, 1, MILK[5]), (10, 0, MILK[4]), (10, 2, MILK[3]), (4, 2, MILK[3])])   # steam
    return out


# --- The clock and the air ----------------------------------------------------------------------

LETTERS = {"p": "f49ac0", "P": "ffd6e6", "m": "b8507c", "y": "f8d050", "g": "62a848", "G": "a8d868", "d": "2f6a3c", "o": "e88028", "O": "ffbc58", "r": "b83c20", "n": "743018",
           "w": "f4faff", "l": "b4d4f0", "b": "6c9cd0", "Y": "fff0a4"}
SMALL = {
    "spring": "...pp.pp... ..pPPpPPp.. ..pPPPPPp.. ...pPyPp... ..pPyyyPp.. ..pPPyPPp.. ...pp.pp... .....d..... .gG..d.gG. ..ggGdgg... .....d.....",
    "summer": "..gggg..... .gGGggg.... gGGGgggg... gGGggggdgg. gGggggdgGGg ggggddgGggg .gddn.gggd. ....nn.dd.. ....nn..... ....nn..... ...nnnn....",
    "autumn": ".....r..... ....rOr.... .r..rOr..r. rOr.oOo.rOr roOroOoroOr .rooOOOoor. ..roooooor. ...rooor... ....rnr.... .....n..... ....n......",
    "winter": ".....w..... ..w..l..w.. ...l.w.l... .w..lbl..w. ..l.bwb.l.. wlwlwwwlwlw ..l.bwb.l.. .w..lbl..w. ...l.w.l... ..w..l..w.. .....w.....",
}
STAR = "..Y.. .YyY. YyyyY .yyy. .y.y."


def small(rows, img, at):
    from draw_weather import INK, rgb
    for y, row in enumerate(rows):
        for x, key in enumerate(row):
            if key != ".":
                for a, b in ((0, 1), (1, 0), (-1, 0), (0, -1)):
                    spot = (at[0] + x + a, at[1] + y + b)
                    inside_ = 0 <= y + b < len(rows) and 0 <= x + a < len(rows[y + b]) and rows[y + b][x + a] != "."
                    if not inside_ and at[0] // 13 == spot[0] // 13 and spot[1] // 13 == at[1] // 13:
                        img.putpixel(spot, rgb(INK))
    for y, row in enumerate(rows):
        for x, key in enumerate(row):
            if key != ".":
                img.putpixel((at[0] + x, at[1] + y), rgb(LETTERS[key]))


if __name__ == "__main__":
    kinds = [wild_garlic, raspberries, chestnuts, winterberries]
    sheet = Image.new("RGBA", (C * 3, C * len(kinds)))
    for y, make in enumerate(kinds):
        for v in range(3):
            sheet.paste(make(v), (v * C, y * C))
    sheet.save(os.path.join(OUT, "season_finds.png"))
    clock = Image.new("RGBA", (13 * 4, 26))
    for n, name in enumerate(SMALL):
        for row in (0, 1):
            small(SMALL[name].split(), clock, (n * 13 + 1, row * 13 + 1))
        small(STAR.split(), clock, (n * 13 + 7, 13 + 7))
    clock.save(os.path.join(OUT, "seasons.png"))
    was = Image.open(os.path.join(OUT, "leaf.png")).convert("RGBA")
    light = [(255, 216, 90), (232, 162, 44), (184, 106, 28), (92, 58, 31)]
    for name, tones in (("petal", ((255, 226, 238), (250, 184, 210), (222, 134, 172), (222, 134, 172))), ("leaf_dry", ((240, 150, 60), (212, 96, 36), (150, 50, 26), (84, 30, 22)))):
        img = was.copy()
        for x in range(img.width):
            for y in range(img.height):
                r, g, b, a = img.getpixel((x, y))
                if a:
                    img.putpixel((x, y), tones[light.index((r, g, b))] + (a,))
        img.save(os.path.join(OUT, name + ".png"))
    for name, icon in icons().items():
        icon.save(os.path.join(ICONS, name + ".png"))
    print("seasons")
