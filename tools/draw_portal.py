"""Draws the portal (3.5, D-168), sculpted with sculpt_big.py, all original: assets/art/portal.png,
six frames of 48 x 64 px in a row, one row per colour (Portals.COLOURS), the last row
asleep (no other portal to go to), and tools/icons/portal.png. Run build_icons.py and draw_held.py
afterwards.

    python tools/draw_portal.py"""
import os
import math

from PIL import Image

from draw_seabed import ICONS
from sculpt_big import Sculpture, grain, ramp, spin

CELL, HIGH, FRAMES = 48, 64, 6
STONE = ramp("15121e 2c2840 484464 6a6688 9490ae c2c0d4")
STEP = ramp("1c1a28 3a3a4c 585a6e 7c8096 a4a8ba ced2dc")
GOLD = ramp("3a2410 7a4c1c b47c2c dca844 f4d074 fff0b4")
RUNE = [(1, i, 250) for i in range(6)]        # markers, painted over below
VEIL = [(2, i, 250) for i in range(6)]
## Dark to light: the swirl, and the last two also the signs.
COLOURS = [ramp(text) for text in (
    "1c1040 3a2080 6038c0 9464f0 c8a4ff f4e8ff",
    "08203c 104878 1c7cb8 3cb4ec 90e0ff eafcff",
    "0c2c1c 14583a 229058 4cc87c 9cf0b0 eefff0",
    "3c1404 7c2c08 c05410 f08c28 ffc868 fff6d4",
    "3c0818 781430 b82850 ec5478 ffa0b0 fff0f0",
    "383010 6c5c18 a89428 dcc848 fcf088 fffff0")]
ASLEEP = ramp("14121c 1c1a28 242234 2e2c42 3a3850 5a5870")
ARCH, WIDE = 36.0, 13.6                       # where the arch begins, and how far its stones are from the middle


ICON = """
.....kkkkkk.....
...kkEDgYDCkk...
..kEDCkPPkCCBk..
..kDCkPvvPkBBk..
.kDCkPvhvVPkBAk.
.kDBkPvVhvPkBAk.
.kgYkPhvVvPkYgk.
.kDCkPvhvvPkBAk.
.kCuPPVvhvPPuAk.
.kDCkPvVvhPkBAk.
.kCuPPvhvVPPuAk.
.kDCkPvvvvPkBAk.
.kgYkPPPPPPkYgk.
kEDDDDDDDDDCCCBk
kBBBBBBBBBBAAAAk
.kkkkkkkkkkkkkk."""
INKS = {"k": "15121e", "A": "484464", "B": "5a5678", "C": "6a6688", "D": "9490ae", "E": "c2c0d4", "g": "b47c2c", "Y": "f4d074",
        "P": "c8a4ff", "v": "9464f0", "V": "6038c0", "h": "f4e8ff", "u": "9464f0"}


def icon():
    out = Image.new("RGBA", (16, 16))
    for y, row in enumerate(ICON.split()):
        assert len(row) == 16, row
        for x, letter in enumerate(row):
            if letter != ".":
                out.putpixel((x, y), ramp(INKS[letter])[0] + (255,))
    return out


def gate():
    s = Sculpture(CELL, HIGH, (24, 57))
    s.box((0, 1.5, 1.5), (42, 14, 3), STEP, None, grain(0.06, 3), soft=1.0)
    s.box((0, 0.5, 4.2), (36, 10, 2.8), STEP, None, grain(0.06, 3), soft=0.8)
    for side in (-1, 1):                      # two pillars of three blocks
        for i in range(3):
            s.box((side * WIDE, 0, 11 + i * 8.6), (8.0, 8, 8.2), STONE, None, grain(0.07, 3), soft=1.2)
            s.box((side * WIDE, 4.2, 11 + i * 8.6), (2.0, 1.0, 4.0), RUNE, soft=0.2)
        s.box((side * WIDE, 0, 6.6), (9.6, 9.6, 2.4), GOLD, None, soft=0.6)
        s.box((side * WIDE, 0, ARCH - 2.4), (9.6, 9.6, 2.4), GOLD, None, soft=0.6)
    for i in range(7):                        # the stones of the arch, the middle one of gold
        turn = 180 / 7 * (i + 0.5)
        x, z = math.cos(math.radians(turn)) * WIDE, math.sin(math.radians(turn)) * WIDE * 1.1
        s.box((x, 0, ARCH + z), (8.4, 8, 7.4), GOLD if i == 3 else STONE, spin(pitch=turn), None if i == 3 else grain(0.07, 3), soft=1.0)
    s.ball((0, 4.6, ARCH + WIDE * 1.1), (2.6, 1.6, 2.6), RUNE)
    s.box((0, -1.4, 21), (19.4, 0.8, 31), VEIL, soft=0.1)
    s.drum((0, -1.4, ARCH), 10.6, 10.6, 0.8, VEIL, turn=spin(roll=90), soft=0.1)
    return s.print()


def paint(plain, colours, frame, awake=True):
    out = plain.copy()
    veil = [(x, y) for x in range(CELL) for y in range(HIGH) if plain.getpixel((x, y))[0] == 2 and plain.getpixel((x, y))[2] == 250]
    inside = set(veil)
    cx = (min(x for x, _ in veil) + max(x for x, _ in veil) + 1) / 2
    cy = (min(y for _, y in veil) + max(y for _, y in veil) + 1) / 2
    wide, high = max(x for x, _ in veil) + 1 - cx, max(y for _, y in veil) + 1 - cy
    for x, y in veil:
        a, b = (x + 0.5 - cx) / wide, (y + 0.5 - cy) / high
        far, way = math.hypot(a, b), math.atan2(b, a)
        if awake:
            arms = math.sin(3 * way + 7.5 * far - math.tau * frame / FRAMES)     # three arms, a third of a turn in one round
            tone = 2.1 + 1.25 * arms + 2.6 * max(0, 0.45 - far) - 1.1 * max(0, far - 0.8)
            if any((x + i, y + j) not in inside for i, j in ((1, 0), (-1, 0), (0, -1), (0, 1))):
                tone = 4    # a bright edge where it meets the stone
        else:
            tone = 1.4 + 0.9 * math.sin(3 * way + 7.5 * far) - 1.2 * max(0, far - 0.6)
        out.putpixel((x, y), colours[max(0, min(5, round(tone)))] + (255,))
    for x in range(CELL):
        for y in range(HIGH):
            r, level, mark, seen = plain.getpixel((x, y))
            if (r, mark) == (1, 250) and seen:
                out.putpixel((x, y), (colours if awake else ASLEEP)[max(0 if level == 0 else 2, level)] + (255,))
    return out


if __name__ == "__main__":
    plain = gate()
    sheet = Image.new("RGBA", (CELL * FRAMES, HIGH * (len(COLOURS) + 1)))
    for row, colours in enumerate(COLOURS + [ASLEEP]):
        for frame in range(FRAMES):
            sheet.paste(paint(plain, colours, frame, row < len(COLOURS)), (frame * CELL, row * HIGH))
    sheet.save("assets/art/portal.png")
    icon().save(os.path.join(ICONS, "portal.png"))
    print("portal", sheet.size, plain.getbbox())
