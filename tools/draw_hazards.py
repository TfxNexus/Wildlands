"""Draws assets/art/hazards.png: dangerous ground, 16 px cells. All original.

Usage (from the project folder):   python tools/draw_hazards.py      Requires Pillow.
Run it after generate_art.py.

Columns: bramble, thin ice, quicksand, bog, steam vent, sea urchins. Rows 0-2: three
versions. Rows 3-5: the vent again, 4 animation frames across (TileArt.hazard_picture).
"""
import math
import os
import random

from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "art", "hazards.png")
T = 16


def rgb(text, alpha=255):
    return tuple(int(text[i:i + 2], 16) for i in (0, 2, 4)) + (alpha,)


def new():
    return Image.new("RGBA", (T, T), (0, 0, 0, 0))


def put(img, x, y, colour):
    if 0 <= x < T and 0 <= y < T:
        img.putpixel((int(x), int(y)), colour)


def pool(rng, wide=7.4, high=6.6):
    """An uneven puddle: {(x, y): 0 at the edge .. 1 in the middle}."""
    waves = [(rng.uniform(0, math.tau), n, rng.uniform(0.03, 0.09)) for n in (2, 3, 5)]
    out = {}
    for y in range(T):
        for x in range(T):
            dx, dy = (x - 7.5) / wide, (y - 7.5) / high
            angle = math.atan2(dy, dx)
            edge = 0.9 + sum(math.sin(angle * n + start) * size for start, n, size in waves)
            far = math.hypot(dx, dy) / edge
            if far <= 1:
                out[x, y] = 1 - far
    return out


def bramble(rng):
    """A low tangle of leaves with thorny stems winding through it."""
    img = new()
    ink, leaves = rgb("1c2e1c"), [rgb("2a4a24"), rgb("3c6a2c"), rgb("5a8c34")]
    stem, light, thorn = rgb("5c3428"), rgb("9a6248"), rgb("f2e6c8")
    shape = pool(rng, 7.6, 6.4)
    for x, y in shape:
        put(img, x, y, ink)
    for _ in range(26):  # small leaves, lit from the top left
        x, y = rng.choice(list(shape))
        for a, b, c in ((0, 0, 2), (1, 0, 1), (0, 1, 1), (1, 1, 0)):
            if (x + a, y + b) in shape:
                put(img, x + a, y + b, leaves[c])
    # two long stems winding across, never standing up like legs
    for base, height, start in ((5 + rng.randint(-1, 0), 1.6, rng.uniform(0, 6)), (10 + rng.randint(0, 1), 1.9, rng.uniform(0, 6))):
        line = [(x, round(base + math.sin(x * 0.62 + start) * height)) for x in range(1, 15)]
        for x, y in line:
            put(img, x, y + 1, ink)
            put(img, x, y, stem if x % 4 == 0 else light)
        for x, y in line[1::3]:
            up = -1 if x % 2 else 2
            put(img, x, y + up, thorn)
    x, y = rng.randint(3, 11), rng.randint(8, 11)
    put(img, x, y, rgb("f0788a")); put(img, x + 1, y, rgb("c02c48")); put(img, x, y + 1, rgb("c02c48")); put(img, x + 1, y + 1, rgb("701830"))
    return img


def ice(rng):
    """A thin blue sheet with cracks running from one weak spot."""
    img = new()
    shape = pool(rng)
    for (x, y), deep in shape.items():
        c = "7fb2de" if deep < 0.1 else "a4d0ee" if deep < 0.3 else "96c8ea"
        put(img, x, y, rgb(c))
    for x, y in list(shape):
        if (x, y + 1) not in shape:
            put(img, x, y, rgb("5488bc"))
    for k in range(3):  # shine
        put(img, 4 + k, 5 - k, rgb("f0faff"))
        put(img, 5 + k, 5 - k, rgb("d4eefc"))
    cx, cy = 8 + rng.randint(-1, 1), 8 + rng.randint(0, 1)
    turn = rng.uniform(0, math.tau)
    for arm in range(4):
        angle, x, y = turn + arm * math.tau / 4, cx, cy
        for step in range(7):
            x += math.cos(angle)
            y += math.sin(angle)
            if step % 2:
                angle += rng.uniform(-0.7, 0.7)
            at = (round(x), round(y))
            if at in shape:
                put(img, at[0], at[1], rgb("2f5c94"))
                if (at[0], at[1] + 1) in shape and step == 3:
                    put(img, at[0], at[1] + 1, rgb("e4f6ff"))
    for a, b in ((0, 0), (1, 0), (0, 1), (-1, 0)):
        put(img, cx + a, cy + b, rgb("1f3f70"))
    return img


def sunken(img, shape, dark, light):
    """The ground stands higher than the pool: a shaded wall at the top, a lit rim below."""
    for x, y in shape:
        if (x, y - 1) not in shape:
            put(img, x, y, dark[0])
        elif (x, y - 2) not in shape:
            put(img, x, y, dark[1])
        elif (x, y + 1) not in shape:
            put(img, x, y, light)


def quicksand(rng):
    """Wet sand turning slowly around a sinking middle."""
    img = new()
    ramp = [rgb(c) for c in ("a87a42", "bd8c4e", "cf9f5c", "8d6236", "6d4828")]
    turn = rng.uniform(0, math.tau)
    shape = pool(rng)
    for (x, y), deep in shape.items():
        angle = math.atan2((y - 7.5) * 1.2, x - 7.5)
        swirl = (angle / math.tau * 2 + deep * 3.2 + turn) % 1
        level = 2 if swirl < 0.3 else 1 if swirl < 0.65 else 0
        if swirl > 0.86:
            level = 3
        if deep > 0.82:
            level = 4
        if deep < 0.09:
            level = 3 if y < 8 else 2
        put(img, x, y, ramp[level])
    side = rng.choice((-1, 1))  # a bone going under
    for k in range(4):
        put(img, 7 + side * (k + 1), 6 - k // 2, rgb("efe3c4") if k else rgb("bda983"))
    put(img, 7 + side * 5, 4, rgb("efe3c4")); put(img, 7 + side * 5, 6, rgb("efe3c4"))
    sunken(img, shape, (rgb("5a3a22"), rgb("7c5630")), rgb("ecc684"))
    return img


def bog(rng):
    """A sour green pool with scum along the edge and gas bubbles."""
    img = new()
    shape = pool(rng)
    for (x, y), deep in shape.items():
        c = "2a3a1c" if deep < 0.1 else "7c9a2c" if deep < 0.22 else "546c22" if (x * 2 + y * 5) % 9 > 1 else "6a8428"
        put(img, x, y, rgb(c))
    for x, y in list(shape):
        if (x, y - 1) not in shape:
            put(img, x, y, rgb("1e2a16"))
    for x, y, big in ((4, 8, True), (9 + rng.randint(0, 1), 5, False), (8 + rng.randint(-1, 2), 10, True), (11, 8, False)):
        y += rng.randint(-1, 1)
        if big:
            for a in range(-1, 3):
                for b in range(-1, 3):
                    if (a in (-1, 2)) and (b in (-1, 2)):
                        continue
                    put(img, x + a, y + b, rgb("33481a") if b == 2 or a == 2 else rgb("a8cc3c"))
            put(img, x, y, rgb("f0ffa8")); put(img, x + 1, y, rgb("cdea62"))
        else:
            put(img, x, y, rgb("d8f070")); put(img, x + 1, y, rgb("8cb02c")); put(img, x, y + 1, rgb("33481a"))
    sunken(img, shape, (rgb("16200f"), rgb("2c3c18")), rgb("9ab84a"))
    return img


STONE = [rgb(c) for c in ("2e2428", "4c3e42", "6e5e5e", "92807a", "b4a296")]


def vent(rng, frame):
    """A cracked cone of rock, glowing inside, with steam drifting up."""
    img = new()
    waves = [rng.uniform(-0.08, 0.08) for _ in range(12)]
    for y in range(6, T):
        for x in range(T):
            dx, dy = (x - 7.5) / 7.3, (y - 11) / 4.8
            far = math.hypot(dx, dy) + waves[int((math.atan2(dy, dx) + math.pi) / math.tau * 11.99)]
            if far > 1:
                continue
            level = 1 if far > 0.88 else 3 if dx + dy < -0.35 else 2
            if level == 3 and (x * 3 + y) % 5 == 0:
                level = 4
            if y >= 14:
                level = min(level, 1)
            put(img, x, y, STONE[level])
    glow = ("e85a18", "f89a2c", "ffd860")
    for x in range(4, 12):
        for y in range(8, 13):
            far = math.hypot((x - 7.5) / 3.8, (y - 10) / 2.3)
            if far <= 1:
                heat = 0 if far > 0.62 else 1 if far > 0.3 or frame % 2 else 2
                put(img, x, y, STONE[0] if y == 8 or far > 0.9 else rgb(glow[heat]))
    for k in range(3):  # cracks
        x, y = rng.choice(((3, 12), (12, 12), (8, 14), (2, 10), (13, 10)))
        put(img, x, y, rgb("e85a18")); put(img, x + rng.choice((-1, 1)), y + 1, STONE[0])
    for k, (size, base) in enumerate(((2, 6), (2, 2), (1, -1))):
        rise = (base * 4 + frame * -4 + 32) % 32 / 4 - 1  # climbs, then starts again at the bottom
        x, y = 7.5 + math.sin(rise * 0.9 + k) * 2, rise
        r = size + (6 - rise) * 0.12
        for a in range(-3, 4):
            for b in range(-3, 4):
                if a * a + b * b <= r * r:
                    put(img, round(x) + a, round(y) + b, rgb("ffffff" if a + b < 0 else "d8d4da", 205 if a + b < 0 else 165))
    return img


URCHIN = ["...o..o..o.", ".o..o.o.o..", "..oopppoo.o", "o.oplmppo..", ".oplsmmppoo", "oo.pmmmpo..", "..oppmppoo.",
          ".o.oppoo..o", "o..o.o.o...", "...o..o..o."]


def urchins(rng):
    """Dark purple balls of spines, one big and one small."""
    img = new()
    colours = {"o": rgb("2a1836"), "p": rgb("52306a"), "m": rgb("7c4a98"), "l": rgb("b07cc8"), "s": rgb("e8c4f0")}
    flip = rng.random() < 0.5
    for x in range(2, 13):  # shadow on the sand
        for y in range(9, 13):
            if ((x - 6.5) / 5) ** 2 + ((y - 10) / 2.4) ** 2 <= 1:
                put(img, 15 - x if flip else x, y, rgb("9a7c50"))
    for y, row in enumerate(URCHIN):
        for x, key in enumerate(row):
            if key != ".":
                put(img, 15 - x if flip else x, y + 1, colours[key])
    x, y = (3 if flip else 12), 12
    for a, b in ((-2, -2), (0, -3), (2, -2), (3, 0), (-3, 0), (2, 2), (-2, 2), (0, 3)):
        put(img, x + a, y + b, colours["o"])
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            put(img, x + a, y + b, colours["p"])
    put(img, x, y, colours["m"]); put(img, x - 1, y - 1, colours["l"])
    return img


def main():
    sheet = Image.new("RGBA", (6 * T, 6 * T), (0, 0, 0, 0))
    for v in range(3):
        for col, draw in enumerate((bramble, ice, quicksand, bog, None, urchins)):
            rng = random.Random(v * 10 + col)
            sheet.paste(draw(rng) if draw else vent(rng, 0), (col * T, v * T))
        for frame in range(4):
            sheet.paste(vent(random.Random(v * 10 + 4), frame), (frame * T, (3 + v) * T))
    sheet.save(OUT)


if __name__ == "__main__":
    main()
