"""Draws the banner of your settlement (3.0). Original, sculpted with sculpt_big.py.

Usage (from the project folder):   python tools/draw_settlement.py      Requires Pillow and numpy.
Run it after draw_surface_places.py, and before build_icons.py. It writes:
  assets/art/settlement.png       48 x 72 px cells, the tile at the bottom in the middle. A row for
                                  each colour (COLOURS in settlement.gd), six pictures of the wind
  tools/icons/settlement_banner.png
"""
import math
import os
from concurrent.futures import ProcessPoolExecutor

from PIL import Image

from draw_places import BRONZE, GOLD, ROCK, WOOD
from sculpt_big import Sculpture, grain, ramp

WIDE, HIGH, FRAMES = 48, 72, 6
DYES = [ramp(text) for text in (
    "3c1018 641a2a 8e2836 b83c44 da6458 f09a80", "141f42 1e3266 2c4c8c 3f70b4 6a9cd4 a6cdee", "142a20 1f4632 2f6640 4a8a4e 7ab268 b6d894",
    "4a2c10 7a4c16 ac7420 d69c34 f0c45c fce698", "261638 41265c 603c84 8258a8 aa82c8 d4b4e4", "22222e 38384a 565668 7c7c8e a6a6b4 d4d4da")]
LENGTH, TOP, TALL = 20, 52, 18
# a house in thread of gold, from the top; the wind bends it with the cloth
SIGN = ("...##...", "..####..", ".######.", "########", ".##..##.", ".##..##.", ".##..##.")


def banner(job):
    colour, frame = job
    s = Sculpture(WIDE, HIGH, (24, 68))
    for x, y, r in ((-5, -1, 3.0), (5, -2, 3.2), (0, 1, 3.4), (-2.4, -6, 3.0), (3.4, -6, 2.8)):   # stones round the foot
        s.ball((x, y - 1, 1.4), (r, r * 0.9, r * 0.8), ROCK, look=grain(0.1))
    s.tube([(0, -4, 0), (0, -4, 56)], 1.5, 1.25, WOOD)
    for z in (6, 33, 52):
        s.drum((0, -4, z), 2.0, 2.0, 1.6, BRONZE)
    s.ball((0, -4, 57.6), (2.3, 2.3, 2.6), GOLD)
    dye = DYES[colour]
    thread = dye if colour == 3 else GOLD
    cloth = [dye[0], dye[1], dye[2], dye[3], dye[4], dye[5]]
    phase = frame / FRAMES * math.tau
    for i in range(LENGTH):
        out = i / (LENGTH - 1)
        wave = math.sin(phase - i * 0.42)
        y = -4 + wave * 3.4 * min(1, out * 1.6)
        top = TOP - out * out * 3.0 + math.sin(phase - i * 0.42 + 0.9) * 1.1 * out
        tall = TALL - out * 1.5
        bite = max(0, i - 14) * 1.05                      # two tails
        x = 1.6 + i
        lean = grain(0.05)
        half = tall / 2
        for up, high in ((top - tall, half - bite), (top - half + bite, half - bite)):
            if high > 0.6:
                s.box((x, y, up + high / 2), (1.35, 1.3, high), cloth, None, lean, soft=0.2)
        for edge in (top - 0.4, top - tall + 0.4):        # hem
            if not (bite and edge < top - 1):
                s.box((x, y + 0.25, edge), (1.35, 1.3, 1.1), thread, None, None, soft=0.2)
        col = i - 4
        if 0 <= col < 8:
            for row, line in enumerate(SIGN):
                if line[col] == "#":
                    z = top - 4.4 - row * 1.45
                    s.box((x, y + 0.5, z), (1.3, 1.2, 1.6), GOLD if colour != 3 else DYES[0], None, None, soft=0.2)
    return s.print()


# o outline, w W wood, g G gold, 1-5 the red from dark to light
ICON = """
.oo.............
oGgo............
oggoooooo..ooo..
oWwGGGgggooGGgo.
oWw4444433ggg3o.
oWw45433332222o.
oWw443GG33222o..
oWw43GGGG322o...
oWw3GGggGg21o...
oWw33G11g3221o..
oWw33g11g32221o.
oWwggg33ggg2221o
oWwooogggoogggo.
oWwo..ooo..ooo..
oWwo............
.oo............."""


def icon():
    red = DYES[0]
    tones = {"o": (42, 22, 30), "W": WOOD[4], "w": WOOD[2], "G": GOLD[4], "g": GOLD[2], "1": red[0], "2": red[1], "3": red[2], "4": red[3], "5": red[4]}
    img = Image.new("RGBA", (16, 16))
    for y, line in enumerate(ICON.strip().split("\n")):
        for x, key in enumerate(line):
            if key != ".":
                img.putpixel((x, y), tuple(tones[key]) + (255,))
    return img


def main():
    jobs = [(c, f) for c in range(len(DYES)) for f in range(FRAMES)]
    sheet = Image.new("RGBA", (FRAMES * WIDE, len(DYES) * HIGH))
    with ProcessPoolExecutor(6) as pool:
        for (colour, frame), img in zip(jobs, pool.map(banner, jobs)):
            sheet.paste(img, (frame * WIDE, colour * HIGH))
    sheet.save(os.path.join("assets", "art", "settlement.png"))
    icon().save(os.path.join("tools", "icons", "settlement_banner.png"))
    print("banners in", len(DYES), "colours")


if __name__ == "__main__":
    main()
