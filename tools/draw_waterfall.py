"""Draws the waterfall (rivers.gd): assets/art/waterfall.png, 4 frames of 48 x 72 px side by
side, and river_in.png, a river that runs into a cave (interior.gd): 32 x 40 px cells laid over
mouths.png, 4 frames across, rows: no bank, bank on the left, on the right, on both sides. It is
cut from water.png and foam.png, so it is the same water as outside. In waterfall.png the water is 32 px wide from x = 8, bends over the edge at y = 14, falls 32 px and foams
in the pool below. Original, in the colours of water.png and foam.png.

Usage (from the project folder):   python tools/draw_waterfall.py      Requires Pillow.
"""
import math
import os
import random

from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "art", "waterfall.png")
W, H, FRAMES = 48, 72, 4
LIP, FOOT = 14, 47


def rgb(t):
    return tuple(int(t[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


EDGE, DEEP, BASE, MID, LIGHT, PALE, FOAM = (rgb(c) for c in ("173a68", "215590", "2a64a8", "3d86d0", "62a8e6", "a8daf2", "f0fafc"))


NEAR = rgb("4a8fd4")   # water on a hill, which the game paints lighter


def streaks():
    """Threads of water: for each column its shade and a row of drops that repeats every 32 px."""
    rng = random.Random(12)
    out = []
    shade = 1
    for x in range(32):
        if rng.random() < 0.45:
            shade = rng.choice((0, 1, 1, 2, 2, 3))
        out.append((shade, rng.randrange(32), rng.randint(7, 17), rng.random() < 0.4))
    return out


THREADS = streaks()


def frame(n):
    img = Image.new("RGBA", (W, H))
    rng = random.Random(40 + n)
    for x in range(32):
        shade, start, long, bright = THREADS[x]
        ragged = [0, 1, 0, -1][(x // 3) % 4]
        for y in range(3, FOOT + 3):
            if y < LIP + ragged:          # the river comes to the edge
                if y < LIP - 7 + ragged:
                    continue          # there it is the river itself
                tone = NEAR if y < LIP - 2 + ragged else LIGHT if (x * 3 + n) % 5 else PALE
                if tone == NEAR and (x * 7 + y * 3 + n * 5) % 13 == 0:
                    tone = LIGHT
                alpha = 255 if y > LIP - 5 + ragged else 130
                img.putpixel((8 + x, y), tone[:3] + (alpha,))
                continue
            down = (y - n * 8 - start) % 32
            tone = [DEEP, BASE, MID, LIGHT][shade]
            if down < long:
                tone = [BASE, MID, LIGHT, PALE][shade] if down > 2 or not bright else FOAM
            if y < LIP + ragged + 3:
                tone = PALE if (x + n) % 3 else FOAM
            if x in (0, 31):
                tone = EDGE
            elif x in (1, 30):
                tone = DEEP if down >= long else BASE
            img.putpixel((8 + x, y), tone)
    # foam where it meets the pool: round heaps that rise and sink
    for i in range(9):
        cx = 9 + i * 3.8
        r = 3.4 + 1.3 * math.sin(i * 2.1 + n * math.pi / 2)
        cy = FOOT + 3 + 1.4 * math.sin(i * 1.7) - 0.6 * math.cos(i + n * math.pi / 2)
        for x in range(int(cx - r - 1), int(cx + r + 2)):
            for y in range(int(cy - r), int(cy + r + 2)):
                d = math.hypot(x - cx, (y - cy) * 1.15)
                if d <= r and 0 <= x < W:
                    img.putpixel((x, y), FOAM if y < cy + 0.6 else PALE if y < cy + r * 0.7 else LIGHT)
    # rings that run out over the pool
    for ring in range(3):
        rx = 15 + ((ring * 4 + n) % 12) * 0.75
        ry = 3 + ((ring * 4 + n) % 12) * 1.25
        fade = 1 - ((ring * 4 + n) % 12) / 12
        for step in range(150):
            a = math.pi * step / 149
            if (step // 9 + ring) % 3 == 0:
                continue
            x, y = round(24 + rx * math.cos(a)), round(FOOT + 4 + ry * math.sin(a))
            if 0 <= x < W and 0 <= y < H and img.getpixel((x, y))[3] == 0:
                img.putpixel((x, y), PALE[:3] + (int(210 * fade),))
    for _ in range(14):                   # spray
        x, y = rng.randint(6, 41), rng.randint(FOOT - 8, FOOT + 1)
        img.putpixel((x, y), FOAM[:3] + (rng.choice((150, 210)),))
    return img


def river_in():
    art = os.path.dirname(OUT)
    water = Image.open(os.path.join(art, "water.png")).convert("RGBA")
    foam = Image.open(os.path.join(art, "foam.png")).convert("RGBA")
    dark, cold = (16, 12, 22), (13, 18, 56)
    blend = lambda a, b, t: tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))
    sheet = Image.new("RGBA", (32 * 4, 40 * 4))
    for banks in range(4):
        for n in range(4):
            for y in range(15, 35):
                for x in range(16):
                    tone = water.getpixel((n * 16 + x, (y - 16) % 16))[:3]
                    if x % 16 in (3, 4, 10, 11) and (y * 2 + x + n * 3) % 11 == 0:
                        tone = blend(tone, (168, 218, 242), 0.45)     # it draws together and runs
                    for side, column in ((1, 5), (2, 10)):
                        if banks & side and (x < 8) == (side == 1):
                            f = foam.getpixel((column * 16 + (x + 8) % 16, n * 16 + y % 16))
                            tone = blend(tone, f[:3], f[3] / 255)
                    ragged = [0, 1, 0, -1, 0, 0, 1, 0][(x * 5 + banks) % 8] * 0.6
                    deep = min(1.0, max(0.0, (32 - y + ragged) / 17))
                    deep = round(deep * 7) / 7                        # steps, not a smooth fade
                    tone = blend(blend(tone, cold, 0.34), dark, deep ** 1.15)
                    sheet.putpixel((n * 32 + 8 + x, banks * 40 + y), tone + (255,))
                for side, stones in ((1, (1, 0)), (2, (14, 15))):          # wet stones along the banks
                    if banks & side and 19 < y < 32:
                        lit = 1 - (32 - y) / 14
                        for x, tone in zip(stones, ((96, 84, 104), (62, 52, 70))):
                            if (y + (x == stones[0])) % 5:
                                sheet.putpixel((n * 32 + 8 + x, banks * 40 + y), blend(dark, tone, 0.3 + 0.7 * lit) + (255,))
    sheet.save(os.path.join(art, "river_in.png"))
    print("river_in.png", sheet.size)


def main():
    river_in()
    sheet = Image.new("RGBA", (W * FRAMES, H))
    for n in range(FRAMES):
        sheet.paste(frame(n), (n * W, 0))
    sheet.save(OUT)
    print("waterfall.png", sheet.size)


if __name__ == "__main__":
    main()
