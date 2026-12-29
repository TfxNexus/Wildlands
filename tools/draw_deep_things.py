"""Draws what stands in the regions of the Deeps, and crystals. All original.

Usage (from the project folder):   python tools/draw_deep_things.py      Requires Pillow.
Run it after draw_deeps.py, before build_icons.py. It writes:
  assets/art/deep_things.png   48 x 64 px cells, the tile is the 16 px square at (16, 46): three
                               clusters of crystals, two crystal spires, two great glowcaps, two old
                               pillars, a lamp of the buried city
  tools/icons/crystal.png
"""
import math
import os

from PIL import Image

from draw_deeps import GLOW, ICONS, INK, STEM, box, cap, put
from draw_holes import hexed, mix, pick, rnd
from generate_art import OUT

W, H = 48, 64
# soft blue to lilac: the hue of the rock around them, only lighter
BLUE = hexed("2b2f5e", "46549a", "6a82c4", "93b0e2", "c2dcf6", "f4fbff")
ROSE = hexed("3d2a5c", "66488c", "9070b4", "b89ad2", "dcc6ea", "faf2fc")
BASE = hexed("1f1a33", "383052", "564c74", "7a7098", "a098bc")
STONE = hexed("2a2430", "4a414c", "6b6066", "8d8280", "b0a496", "d6c9b2")
BRONZE = hexed("3a2620", "6b4a30", "a07840", "d0aa5c", "f2dc98")


def outline(img, ink):
    """A dark line round everything; softer than black."""
    old = img.copy()
    for x in range(img.width):
        for y in range(img.height):
            if old.getpixel((x, y))[3] == 0 and any(0 <= x + a < img.width and 0 <= y + b < img.height and old.getpixel((x + a, y + b))[3] == 255
                                                    for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                put(img, x, y, ink)


def prism(img, x0, foot, tall, wide, lean, colours):
    """One crystal with three long faces and a cut tip. `lean`: px its tip is off to the side."""
    tip = max(3, round(wide * 0.8))
    for y in range(foot - tall, foot + 1):
        up = foot - y
        middle = x0 + lean * up / tall
        half = wide / 2
        if up > tall - tip:
            half *= (tall - up + 0.6) / tip
        half *= 0.86 + 0.14 * min(1, up / (tall * 0.5))        # a little narrower at the foot
        for x in range(math.ceil(middle - half), math.floor(middle + half) + 1):
            at = (x - middle) / max(half, 0.5)
            tone = 3.7 if at < -0.3 else 2.7 if at < 0.38 else 1.6
            if up > tall - tip:                                # the cut tip catches the light
                tone += 1.0 if at < 0.2 else 0.5
            tone += 0.5 * up / tall - 0.4
            put(img, x, y, pick(colours, max(1, min(5, tone))))
        if wide >= 5 and 2 < up <= tall - tip:                 # one clean bright ridge
            put(img, round(middle - half * 0.3), y, colours[5 if up > tall * 0.45 else 4])


def bed(img, cx, foot, half):
    """The rock they grow out of."""
    for x in range(cx - half, cx + half + 1):
        high = 2.6 * math.sqrt(max(0, 1 - ((x - cx) / (half + 0.5)) ** 2)) + rnd(x, cx, 7) * 0.9
        for y in range(round(foot - high), foot + 1):
            put(img, x, y, pick(BASE, 3.6 - (y - foot + high) * 0.9 - (x - cx) / half * 0.7))


def crystals(parts, half, wide=W, high=H, foot=60, cx=24):
    """`parts`, the back ones first: x and y from the foot, height, width, lean, colours."""
    img = Image.new("RGBA", (wide, high))
    bed(img, cx, foot, half)
    outline(img, BASE[0])
    for x, y, tall, thick, lean, colours in parts:
        one = Image.new("RGBA", (wide, high))
        prism(one, cx + x, foot + y, tall, thick, lean, colours)
        outline(one, colours[0])
        img.alpha_composite(one)
    small = Image.new("RGBA", (wide, high))                    # pebbles in front hide the feet
    for i in range(half // 2):
        x = cx - half + 2 + i * 4 + int(rnd(i, half, 3) * 2)
        box(small, x, foot - 1, x + 1 + i % 2, foot, BASE[2]); put(small, x, foot - 1, BASE[4])
    outline(small, BASE[0])
    img.alpha_composite(small)
    return img


def great_glowcap(turn):
    """As tall as a tree."""
    img = Image.new("RGBA", (W, H))
    flip = -1 if turn else 1
    foot, top, cx = 60, 27, 24
    for y in range(top, foot + 1):                             # the stem, wider at its foot
        t = (y - top) / (foot - top)
        middle = cx + flip * 1.8 * math.sin(t * 2.6)
        half = 2.6 + 0.8 * abs(t - 0.4) + 2.6 * max(0, t - 0.8) / 0.2
        for x in range(round(middle - half), round(middle + half) + 1):
            at = (x - middle) / half
            tone = 2.7 - 1.5 * at + (-0.6 if (x * 3 + y // 5) % 4 == 0 else 0)
            c = pick(STEM, max(0, min(3, tone)))
            put(img, x, y, mix(c, GLOW[3], max(0, 0.65 - t * 1.6)))
    for i in range(-5, 6):                                     # a skirt below the cap
        for y in range(32 + abs(i) // 3, 35 + (i % 2)):
            put(img, cx + flip * 1 + i, y, STEM[3] if i * flip < 0 else STEM[2])
    outline(img, INK)
    crown = Image.new("RGBA", (W, H))
    wide, high, low = 21, 19, 25
    for y in range(low - high, low + 5):
        for x in range(1, W - 1):
            dx = (x - cx + 0.5) / wide
            if abs(dx) > 1:
                continue
            rim = low + 2.4 * math.sqrt(1 - dx * dx)
            roof = low - high * (1 - abs(dx) ** 2.3) ** 0.62
            if not roof <= y <= rim:
                continue
            if y > rim - 2.2 and abs(dx) < 0.93:               # the glowing underside
                put(crown, x, y, GLOW[4 if (x + (y > rim - 1)) % 3 else 2])
            else:
                deep = (y - roof) / high
                tone = 4.1 - 1.7 * (dx * 0.8 + 0.2) - 1.9 * deep + (0.5 if deep < 0.12 and dx < 0.2 else 0)
                put(crown, x, y, pick(GLOW, max(1, min(4, tone))))
    for x, y, r in ((14, 15, 2.6), (24, 10, 2.0), (32, 17, 2.8), (22, 20, 1.8), (39, 21, 1.6), (8, 21, 1.6)):   # pale spots
        x = W - x if turn else x
        for a in range(-3, 4):
            for b in range(-3, 4):
                if math.hypot(a, b * 1.35) < r and 0 <= x + a < W and crown.getpixel((x + a, y + b))[3]:
                    put(crown, x + a, y + b, GLOW[5] if a + b < 0 else GLOW[4])
    outline(crown, GLOW[0])
    img.alpha_composite(crown)
    small = Image.new("RGBA", (W, H))
    cap(small, 34 if not turn else 14, 60, 5, 8, 0)
    img.alpha_composite(small)
    return img


def block(img, x0, y0, x1, y1, tone=3.0):
    for x in range(x0, x1 + 1):
        for y in range(y0, y1 + 1):
            t = tone + (1.2 if x == x0 or y == y0 else 0) - (1.3 if x == x1 or y == y1 else 0) - 0.9 * (x - x0) / (x1 - x0) + (rnd(x, y, 5) - 0.5) * 0.5
            put(img, x, y, pick(STONE, max(0.6, min(5, t))))


def pillar(broken):
    img = Image.new("RGBA", (W, H))
    top = 38 if broken else 18
    for y in range(top, 55):                                   # the shaft, with grooves
        for x in range(19, 29):
            if broken and y < top + 6 * rnd((x - 19) // 3, 3, 9) + (x - 19) * 0.4:
                continue
            at = (x - 23.5) / 5
            tone = 3.7 - 1.5 * at + (-1.1 if (x - 19) % 3 == 2 else 0) + (rnd(x, y, 6) - 0.5) * 0.4 - (0.9 if (y - 17) % 13 == 12 else 0)
            put(img, x, y, pick(STONE, max(0.7, min(5, tone))))
    if not broken:
        block(img, 17, 14, 30, 17); block(img, 15, 9, 32, 13, 3.4)
    block(img, 17, 52, 30, 55); block(img, 15, 56, 32, 60, 2.8)
    if broken:                                                 # what fell off lies beside it
        block(img, 33, 56, 39, 60, 2.6); block(img, 9, 58, 12, 61, 2.4)
    outline(img, INK)
    for x, long in (((18, 13), (20, 7)) if not broken else ((27, 9), (28, 5))):   # ivy
        for y in range(long):
            at = (12 if not broken else 44) + y
            put(img, x + (y // 3) % 2, at, (74, 117, 82)); put(img, x + 1 + (y // 3) % 2, at, (44, 74, 56) if y % 3 else (124, 165, 108))
    return img


def lamp():
    """Still burning, nobody knows on what."""
    img = Image.new("RGBA", (W, H))
    block(img, 18, 57, 29, 60, 2.8); block(img, 20, 54, 27, 56)
    for y in range(35, 54):
        for x in range(22, 26):
            put(img, x, y, BRONZE[(3, 2, 2, 1)[x - 22] if y % 7 else 4 - (x - 22)])
    for y, half in ((34, 4), (33, 5), (20, 5), (19, 4), (18, 2), (17, 1)):   # foot and roof of the lantern
        for x in range(24 - half, 24 + half):
            put(img, x, y, pick(BRONZE, 3.6 - (x - 24 + half) / half * 1.2 + (0.6 if y in (19, 33) else 0)))
    for y in range(21, 33):
        for x in range(20, 28):
            far = math.hypot(x - 23.5, (y - 28) * 0.72)
            put(img, x, y, BRONZE[2] if x in (20, 27) else pick(GLOW, max(2, min(5, 5.6 - far * 0.85))))
    outline(img, INK)
    return img


if __name__ == "__main__":
    cells = [
        crystals([(-5, -1, 13, 6, -3, BLUE), (5, -1, 11, 6, 3, ROSE), (0, 0, 19, 8, 0, BLUE), (-8, 0, 6, 4, -2, ROSE), (8, 0, 6, 4, 2, BLUE)], 10),
        crystals([(4, -1, 16, 7, 3, BLUE), (-4, 0, 12, 7, -3, BLUE), (1, 1, 7, 5, 0, ROSE), (9, 0, 6, 4, 2, BLUE)], 10),
        crystals([(-3, -1, 17, 7, -2, ROSE), (5, 0, 13, 7, 2, BLUE), (-8, 0, 8, 5, -3, BLUE), (1, 1, 6, 4, 0, BLUE)], 10),
        crystals([(-8, -2, 29, 9, -4, BLUE), (9, -2, 24, 9, 4, ROSE), (0, -1, 45, 13, 1, BLUE), (-12, 0, 13, 6, -4, ROSE), (12, 0, 12, 6, 3, BLUE), (-4, 1, 11, 6, -1, BLUE), (5, 1, 8, 5, 1, ROSE)], 16),
        crystals([(7, -2, 36, 11, 4, BLUE), (-7, -1, 39, 12, -3, ROSE), (1, 0, 22, 9, 0, BLUE), (13, 0, 13, 6, 3, ROSE), (-13, 0, 11, 6, -3, BLUE), (6, 1, 9, 5, 1, BLUE)], 16),
        great_glowcap(0), great_glowcap(1), pillar(False), pillar(True), lamp()]
    sheet = Image.new("RGBA", (W * len(cells), H))
    for i, cell in enumerate(cells):
        sheet.paste(cell, (i * W, 0))
    sheet.save(os.path.join(OUT, "deep_things.png"))
    icon = crystals([(-4, -1, 8, 4, -2, BLUE), (4, -1, 7, 4, 2, ROSE), (0, 0, 12, 6, 0, BLUE)], 6, 16, 16, 14, 8)
    icon.save(os.path.join(ICONS, "crystal.png"))
    print("crystals and the things of the Deeps")
