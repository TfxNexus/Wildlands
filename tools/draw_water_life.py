"""Draws assets/art/water_creatures.png: the water creatures of 2.0.
One 16 x 16 row per creature, four frames each, facing right:
  row 0 fish shoal, row 1 turtle, row 2 jellyfish, row 3 shark (fin and shadow).
Run from the project folder: python3 tools/draw_water_life.py"""
from PIL import Image

CELL = 16
FRAMES = 4
OUT = "assets/art/water_creatures.png"
INK = (24, 18, 30, 255)


def colour(code, alpha=255):
    return tuple(int(code[i:i + 2], 16) for i in (0, 2, 4)) + (alpha,)


def put(img, x, y, c):
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), c)


def shoal(img, ox, frame):
    """Three dark fish under the surface, tails flicking in turn."""
    body = colour("1c3a5a", 170)
    fin = colour("2c5478", 150)
    glint = colour("cfe8f6", 200)
    for n, (fx, fy) in enumerate([(3, 4), (8, 8), (2, 11)]):
        sway = 1 if (frame + n) % 2 else 0
        x0 = ox + fx + (frame + n) % 2
        for dx in range(4):
            put(img, x0 + dx, fy, body)
            put(img, x0 + dx, fy + 1, body)
        put(img, x0 + 4, fy, body)          # nose
        put(img, x0 - 1, fy - sway, fin)    # tail
        put(img, x0 - 1, fy + 1 + (1 - sway), fin)
        put(img, x0 + 3, fy, glint)


def turtle(img, ox, frame):
    """Seen from above: shell, head forward, flippers paddling."""
    shell = colour("5e7a3a")
    rim = colour("3c5226")
    plate = colour("8aa25a")
    skin = colour("9ab878")
    paddle = 1 if frame % 2 else -1
    for y in range(4, 12):
        for x in range(4, 12):
            d = ((x - 7.5) / 4.0) ** 2 + ((y - 7.5) / 4.0) ** 2
            if d <= 1.0:
                put(img, ox + x, y, rim if d > 0.6 else shell)
    for x, y in [(6, 6), (9, 6), (7, 8), (6, 9), (9, 9)]:
        put(img, ox + x, y, plate)
    for x, y in [(12, 7), (13, 7), (12, 8), (13, 8)]:   # head
        put(img, ox + x, y, skin)
    put(img, ox + 13, 7, INK)                            # eye
    for x, y in [(10, 3 + paddle), (11, 3 + paddle), (10, 12 - paddle), (11, 12 - paddle),
                 (4, 4 - paddle), (4, 11 + paddle)]:     # flippers
        put(img, ox + x, y, skin)


def jellyfish(img, ox, frame):
    """A see-through bell that pulses, trailing wavy strands."""
    bell = colour("e090d8", 190)
    rim = colour("b060b8", 210)
    light = colour("fff0fc", 230)
    strand = colour("d8a0e0", 150)
    wide = [3, 4, 3, 2][frame]   # half width of the bell
    for y in range(3, 8):
        half = wide if y > 3 else wide - 1
        for x in range(8 - half, 8 + half):
            put(img, ox + x, y, rim if y == 7 else bell)
    put(img, ox + 6, 4, light)
    put(img, ox + 7, 4, light)
    for n, x in enumerate(range(8 - wide + 1, 8 + wide, 2)):
        for y in range(8, 14):
            wave = ((y + frame + n) // 2) % 2
            put(img, ox + x + wave, y, strand)


def shark(img, ox, frame):
    """A long shadow under the water with a grey fin cutting the surface."""
    shadow = colour("10243a", 120)
    fin = colour("7a8898")
    fin_dark = colour("4a5664")
    foam = colour("f2f8ff", 220)
    for x in range(1, 15):
        thick = 2 if 3 < x < 12 else 1
        for y in range(10 - thick, 10 + thick):
            put(img, ox + x, y, shadow)
    tail = 1 if frame % 2 else -1
    put(img, ox, 9 + tail, shadow)
    put(img, ox, 10 + tail, shadow)
    for row, (start, end) in enumerate([(9, 10), (8, 10), (8, 11), (7, 11), (7, 12), (6, 12)]):
        y = 3 + row
        for x in range(start, end):
            put(img, ox + x, y, fin_dark if x == start else fin)
    for x in range(5, 13):            # the line where the fin meets the water
        put(img, ox + x, 9, fin_dark)
    spray = frame % 2
    for x, y in [(13 + spray, 8), (14 - spray, 9), (4 - spray, 9), (3 + spray, 10)]:
        put(img, ox + x, y, foam)


sheet = Image.new("RGBA", (CELL * FRAMES, CELL * 4), (0, 0, 0, 0))
for row, draw in enumerate([shoal, turtle, jellyfish, shark]):
    strip = Image.new("RGBA", (CELL * FRAMES, CELL), (0, 0, 0, 0))
    for frame in range(FRAMES):
        draw(strip, frame * CELL, frame)
    sheet.paste(strip, (0, row * CELL))
sheet.save(OUT)
