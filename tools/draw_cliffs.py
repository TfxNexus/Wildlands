"""Draws what hills.gdshader needs to paint the hills. All original.

Usage (from the project folder):   python tools/draw_cliffs.py      Requires Pillow.

One row (or block of rows) for each kind of land in LANDS:
  cliffs.png          64 x 64 px of rock that repeats every way. Grey steps of 40 stand for the
                      colours 0 (cracks) to 5 (lit edges) of that land, so the shader can make
                      a side darker or lighter and stay within the palette.
  cliff_colours.png   12 colours: the six of the rock, the edge of the ground on top (lit,
                      plain, dark), the light on higher ground, plants at the foot (light, dark).
  hill_sites.png      two 32 px pictures for the creative menu: a hill and a peak.
  slopes.png          48 x 32 px of small ledges and stones that lie on a slope, seen with its
                      foot at the bottom. See-through: the real ground shows.
"""
import math
import os
import random

from PIL import Image

ART = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "art")
SIZE = 64


def rgb(text, alpha=255):
    return tuple(int(text[i:i + 2], 16) for i in (0, 2, 4)) + (alpha,)


# name, rock from dark to light, edge (lit, plain, dark), light, plants (light, dark),
# stones: width, height
LANDS = [
    ("grassland", ["3a2622", "5c4034", "7c5a45", "9a755a", "b89272", "d6b592"], ["bcd668", "9cbc50", "527a34"], "f6f2a8", ["8cb446", "4a7030"], (12, 24)),
    ("forest", ["26211f", "433a34", "5e5248", "7a6c5e", "968878", "b4a794"], ["8fb452", "6b9440", "31522a"], "e8f0a8", ["5f8c3a", "2f4f28"], (13, 22)),
    ("desert", ["5a3020", "8c5230", "b06f3e", "cc8c50", "e4ab6c", "f8d298"], ["fff0c0", "f2cf88", "a86c38"], "fff2c4", ["e0b060", "a86c38"], (20, 9)),
    ("snow", ["2c3856", "4a6084", "6680a4", "86a0c0", "a8c0d8", "d0e2f0"], ["ffffff", "eaf4fc", "8aa6c4"], "ffffff", ["e4f0fa", "a4bcd6"], (12, 26)),
    ("swamp", ["22241e", "44463a", "5f6150", "7a7c66", "96987c", "b6b896"], ["b0bc74", "7e8c50", "2e3a22"], "d8dc9c", ["5c6e3a", "2c3820"], (12, 18)),
    ("mountains", ["2a2a34", "464652", "62626e", "80808a", "a0a0a6", "c6c4c4"], ["e2ddd0", "b2aca2", "5a5660"], "f6f0e0", ["8a8a86", "56565e"], (11, 28)),
]


def rock(land, row):
    """{(x, y): tone} of upright blocks of stone with cracks between them."""
    name, _, _, _, _, (wide, high) = land
    rng = random.Random(300 + row)
    points = []
    rows = max(2, round(SIZE / high))
    count = max(3, round(SIZE / wide))
    for j in range(rows):
        shift = rng.random()
        for i in range(count):
            points.append((((i + shift + rng.uniform(-0.25, 0.25)) * SIZE / count) % SIZE,
                           ((j + rng.uniform(-0.28, 0.28) + (i % 2) * 0.35) * SIZE / rows) % SIZE, rng.choice((-1, 0, 0, 0, 1))))
    out = {}
    for x in range(SIZE):
        for y in range(SIZE):
            bend = 1.2 * math.sin((y / SIZE) * math.tau * 2 + x * 0.2)
            near = []
            for px, py, light in points:
                dx = (x + bend - px + SIZE / 2) % SIZE - SIZE / 2
                dy = (y - py + SIZE / 2) % SIZE - SIZE / 2
                near.append((max(abs(dx) / wide, abs(dy) / high) * 0.6 + math.hypot(dx / wide, dy / high) * 0.4, dx / wide, dy / high, light))
            near.sort()
            gap = near[1][0] - near[0][0]
            _, dx, dy, light = near[0]
            facing = -(dx * 0.75 + dy) / max(0.12, math.hypot(dx, dy))      # towards the light, -1 to 1
            if gap < 0.06:
                tone = 0
            elif gap < 0.12:
                tone = 1 if facing < 0.15 else 3         # the stone bends away into the crack
            elif gap < 0.24:
                tone = 5 if facing > 0.75 else 4 if facing > 0.1 else 1 if facing < -0.75 else 2
            else:                                        # flat faces: top, left and right
                tone = 4 if dy < -0.26 - dx * 0.3 else 3 if dx < 0.08 + 0.12 * math.sin(y * 0.7) else 2
                if light:
                    tone = max(2, min(4, tone + light))
            out[x, y] = tone
    for _ in range(38):                              # chips and short cracks
        x, y, long = rng.randrange(SIZE), rng.randrange(SIZE), rng.randint(2, 5)
        for i in range(long):
            if name == "desert":
                at = ((x + i) % SIZE, y)
            else:
                at = ((x + (i // 3)) % SIZE, (y + i) % SIZE)
            if out[at] > 1:
                out[at] = 1 if out[at] < 4 else 2
                beside = ((at[0] + 1) % SIZE, at[1])
                if out[beside] in (2, 3):
                    out[beside] += 1
    return out


def slope(land, row):
    """Little ledges that rain and roots have cut, sagging down the slope."""
    name, tones, _, light, plants, _ = land
    lit, dark = rgb(light, 70), rgb(plants[1], 150)
    rng = random.Random(500 + row)
    img = Image.new("RGBA", (48, 32))
    for j in range(5):
        y = 3.5 + j * 6
        x = rng.randint(-3, 3) + (j % 2) * 7
        while x < 44:
            long = rng.randint(6, 9)
            sag = rng.uniform(1.6, 2.6)
            y += rng.uniform(-0.8, 0.8)
            if rng.random() < 0.35:
                x += long
                continue
            for i in range(long):
                at = int(y + sag * math.sin(math.pi * i / max(1, long - 1)))
                px = x + i
                if 0 <= px < 48:
                    for dy, colour in ((0, lit), (1, dark), (2, dark[:3] + (60,))):
                        if 0 <= at + dy < 32 and not (dy == 2 and i in (0, 1, long - 2, long - 1)):
                            img.putpixel((px, at + dy), colour)
            x += long + rng.randint(5, 10)
    stones = [rgb(c) for c in tones]
    for _ in range(5):
        x, y = rng.choice((rng.randint(6, 11), rng.randint(36, 41))), rng.randint(3, 27)
        big = rng.random() < 0.4
        for dx in range(4 if big else 2):
            for dy in range(3 if big else 2):
                if big and (dx, dy) in ((0, 0), (3, 0)):
                    continue
                tone = 4 if dy == 0 or (big and dy == 1 and dx < 2) else 1 if dy == (2 if big else 1) else 3
                img.putpixel((x + dx, y + dy), stones[tone])
    return img


def site(peak):
    """A small picture of a hill with a slope, or of a peak, for the creative menu."""
    _, tones, edge, _, plants, _ = LANDS[5 if peak else 0]
    stone = rock(LANDS[5 if peak else 0], 5 if peak else 0)
    img = Image.new("RGBA", (32, 32))
    low, high = ("6e6a70", "a8a29c") if peak else ("5f8c3a", "9cbc50")

    def hill(x0, y0, x1, y1, tall, top, gap=None):
        for x in range(x0, x1 + 1):
            cut = 1 if x in (x0, x1) else 0
            for y in range(y0 + cut, y1 + tall - cut + 1):
                if gap and gap[0] <= x <= gap[1] and y > y1:
                    colour = rgb(plants[0] if (x + y * 2) % 7 else edge[2])
                elif y > y1:
                    tone = stone[x % SIZE, (y - y1) % SIZE] - (1 if y > y1 + tall - 3 else 0)
                    colour = rgb(tones[max(0, tone if y > y1 + 1 else 1)])
                elif x == x0 or y == y0 or y == y1:
                    colour = rgb(edge[0])
                else:
                    colour = rgb(top)
                img.putpixel((x, y), colour)

    for x in range(32):
        for y in range(3, 32):
            if (x - 15.5) ** 2 / 250 + (y - 18) ** 2 / 190 < 1:
                img.putpixel((x, y), rgb(low))
    hill(3, 6, 28, 15, 10, high, None if peak else (12, 19))
    if peak:
        hill(9, 1, 23, 6, 8, "d8d4cc")
    return img


def main():
    cliffs = Image.new("RGB", (SIZE, SIZE * len(LANDS)))
    colours = Image.new("RGBA", (12, len(LANDS)))
    slopes = Image.new("RGBA", (48, 32 * len(LANDS)))
    for row, land in enumerate(LANDS):
        for (x, y), tone in rock(land, row).items():
            cliffs.putpixel((x, row * SIZE + y), (tone * 40,) * 3)
        _, tones, edge, light, plants, _ = land
        for i, colour in enumerate(tones + edge + [light] + plants):
            colours.putpixel((i, row), rgb(colour))
        slopes.paste(slope(land, row), (0, row * 32))
    sites = Image.new("RGBA", (64, 32))
    sites.paste(site(False), (0, 0))
    sites.paste(site(True), (32, 0))
    sites.save(os.path.join(ART, "hill_sites.png"))
    cliffs.save(os.path.join(ART, "cliffs.png"))
    colours.save(os.path.join(ART, "cliff_colours.png"))
    slopes.save(os.path.join(ART, "slopes.png"))
    print("cliffs.png", cliffs.size, "cliff_colours.png", colours.size, "slopes.png", slopes.size)


if __name__ == "__main__":
    main()
