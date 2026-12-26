#!/usr/bin/env python3
"""
Generates all Wildlands pixel art into assets/art/.

Usage (from the repo root):   python tools/generate_art.py
Requires: Pillow  (pip install pillow)

The PNGs are committed to the repo, so you only need to run this if you want to
tweak the art. Everything is deterministic (fixed random seeds), so re-running
produces identical files. To replace any asset with hand-made art, just overwrite
the PNG with one of the same size/layout (see docs/ART_GUIDE.md).
"""
import tool_art
import math
import os
import random

from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "art")
os.makedirs(OUT, exist_ok=True)
T = 16  # tile size


def hexc(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


# ------------------------------------------------------------------ palette
OUTLINE = hexc("1d1626")

WATER_SHALLOW = [hexc("3d86d0"), hexc("2f72b8"), hexc("62a8e6"), hexc("c8ecf8")]  # base, dark, light, sparkle
WATER_DEEP = [hexc("2a64a8"), hexc("215590"), hexc("3f7cc4"), hexc("8cc4ec")]
FOAM = [hexc("f2fbff"), hexc("b9e3f6"), hexc("86c6ec")]

SAND = [hexc("e9d59c"), hexc("d6bd7e"), hexc("f5e8bb"), hexc("bfa264")]  # base, shade, light, dark speck
GRASS = [hexc("8aab48"), hexc("74963c"), hexc("a6c456"), hexc("567c30")]  # base, dark, light, deep
FOREST_FLOOR = [hexc("5c843a"), hexc("4b7032"), hexc("759c42"), hexc("385a28")]
STONE_FLOOR = [hexc("767a8c"), hexc("626678"), hexc("9095a8"), hexc("4d5062")]
FLOWERS = [hexc("f7f3e1"), hexc("f4cf3a"), hexc("ee6f93"), hexc("7aaaf5")]
FLOWER_CENTER = hexc("f0a020")

TRUNK = [hexc("7a4e2b"), hexc("5c3a1f"), hexc("9a6a3c")]
CANOPIES = [  # dark, mid, light, highlight
    [hexc("245f2a"), hexc("34802f"), hexc("56a844"), hexc("86d060")],
    [hexc("2f6a2a"), hexc("4a8c32"), hexc("73b046"), hexc("a4d868")],
    [hexc("1f5a3a"), hexc("2f7a4a"), hexc("4a9c5e"), hexc("78c88a")],
    [hexc("2a6030"), hexc("3c8238"), hexc("5eaa4a"), hexc("92d46c")],
]
BLOSSOM = [hexc("f4a8c4"), hexc("e4749c")]
ROCK = [hexc("5a5e72"), hexc("7b8096"), hexc("9fa5ba"), hexc("c8cddc")]  # dark, mid, light, highlight
MOSS = [hexc("4a8a36"), hexc("6cb048")]
BUSH = [hexc("2c6a2c"), hexc("3f8a38"), hexc("62ac48")]
BERRY = [hexc("c8283c"), hexc("f0586c"), hexc("ffd0d6")]
WOOD = [hexc("8a5a2c"), hexc("b8803f"), hexc("e0aa66"), hexc("5e3a1c")]

SKIN = [hexc("f2c795"), hexc("d99c6c")]
HAIR = [hexc("6a4326"), hexc("8a5e36")]
TUNIC = [hexc("3aa6a0"), hexc("2a7e86"), hexc("6cd0c0")]
PANTS = [hexc("4c4c8e"), hexc("383872")]
BOOT = [hexc("6a4326"), hexc("4a2c16")]
BELT = hexc("3a2616")
BUCKLE = hexc("f2c23a")

SHADOW = (20, 16, 30, 70)


# ------------------------------------------------------------------ helpers
def new(w, h):
    return Image.new("RGBA", (w, h), (0, 0, 0, 0))


def put(img, x, y, c):
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), c)


def put_wrap(img, x, y, c):
    img.putpixel((x % img.width, y % img.height), c)


def rect(img, x0, y0, x1, y1, c):
    """Inclusive rectangle."""
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            put(img, x, y, c)


def disc(img, cx, cy, r, c):
    for y in range(int(cy - r) - 1, int(cy + r) + 2):
        for x in range(int(cx - r) - 1, int(cx + r) + 2):
            if (x - cx) ** 2 + (y - cy) ** 2 <= r * r + 0.4:
                put(img, x, y, c)


def ellipse(img, cx, cy, rx, ry, c):
    for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
        for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
            if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1.0:
                put(img, x, y, c)


def outline(img, color=OUTLINE):
    """Returns a copy with a 1px outline around every opaque pixel."""
    out = img.copy()
    for y in range(img.height):
        for x in range(img.width):
            if img.getpixel((x, y))[3] > 200:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < img.width and 0 <= ny < img.height and img.getpixel((nx, ny))[3] > 200:
                    out.putpixel((x, y), color)
                    break
    return out


def composite(*layers):
    base = new(layers[0].width, layers[0].height)
    for l in layers:
        base.alpha_composite(l)
    return base


def sheet(cols, rows, cell=T):
    return new(cols * cell, rows * cell)


def paste(dst, src, col, row, cell=T):
    dst.alpha_composite(src, (col * cell, row * cell))


# ------------------------------------------------------------------ terrain
def water_tile(pal, frame, variant):
    base, dark, light, sparkle = pal
    img = new(T, T)
    rect(img, 0, 0, T - 1, T - 1, base)
    rng = random.Random(100 + variant)
    # drifting ripple dashes (wrap so the tile tiles seamlessly)
    dashes = [(rng.randrange(16), rng.randrange(16), rng.choice([3, 4, 5])) for _ in range(6)]
    for i, (x, y, ln) in enumerate(dashes):
        shift = (frame * (2 if i % 2 else -2)) % 16
        col = light if i % 3 else dark
        for k in range(ln):
            put_wrap(img, x + k + shift, y, col)
        if i % 2 == 0:
            for k in range(ln - 2):
                put_wrap(img, x + k + 1 + shift, y + 1, dark)
    # a sparkle that blinks in a frame-dependent place
    sx, sy = (rng.randrange(16), rng.randrange(16))
    put_wrap(img, sx + frame * 5, sy + frame * 3, sparkle)
    return img


def sand_tile(v):
    base, shade, light, dark = SAND
    rng = random.Random(200 + v)
    img = new(T, T)
    rect(img, 0, 0, T - 1, T - 1, base)
    for _ in range(14):
        put(img, rng.randrange(T), rng.randrange(T), shade)
    for _ in range(8):
        put(img, rng.randrange(T), rng.randrange(T), light)
    for _ in range(3):
        put(img, rng.randrange(T), rng.randrange(T), dark)
    # little wind ripples
    for _ in range(2):
        x, y = rng.randrange(2, 12), rng.randrange(1, 15)
        for k in range(3):
            put(img, x + k, y + (1 if k == 1 else 0), shade)
    if v == 3:  # pebble
        x, y = rng.randrange(3, 12), rng.randrange(3, 12)
        put(img, x, y, dark); put(img, x + 1, y, dark); put(img, x, y + 1, shade); put(img, x + 1, y + 1, dark)
        put(img, x, y - 1, light)
    return img


def forest_floor_tile(v):
    base, dark, light, deep = FOREST_FLOOR
    rng = random.Random(400 + v)
    img = new(T, T)
    rect(img, 0, 0, T - 1, T - 1, base)
    for _ in range(30):
        put(img, rng.randrange(T), rng.randrange(T), dark)
    for _ in range(12):
        put(img, rng.randrange(T), rng.randrange(T), light)
    for _ in range(5):
        put(img, rng.randrange(T), rng.randrange(T), deep)
    for _ in range(2):  # fallen leaves / twigs
        x, y = rng.randrange(1, 14), rng.randrange(1, 14)
        put(img, x, y, TRUNK[0]); put(img, x + 1, y + 1, TRUNK[1])
    return img


def stone_floor_tile(v):
    base, dark, light, deep = STONE_FLOOR
    rng = random.Random(500 + v)
    img = new(T, T)
    rect(img, 0, 0, T - 1, T - 1, base)
    for _ in range(24):
        put(img, rng.randrange(T), rng.randrange(T), dark)
    for _ in range(14):
        put(img, rng.randrange(T), rng.randrange(T), light)
    for _ in range(2):  # cracks
        x, y = rng.randrange(2, 13), rng.randrange(2, 13)
        for _ in range(rng.choice([4, 5, 6])):
            put(img, x, y, deep)
            x += rng.choice([1, 1, 0]); y += rng.choice([1, 0, 1])
    return img


def biome_tile(base, shade, light, seed):
    rng = random.Random(seed)
    img = new(T, T)
    rect(img, 0, 0, T - 1, T - 1, base)
    for color, count in ((shade, 14), (light, 10)):
        for _ in range(count):
            put(img, rng.randrange(T), rng.randrange(T), color)
    for _ in range(2):  # small drifts / ripples
        x, y = rng.randrange(2, 11), rng.randrange(2, 14)
        for k in range(4):
            put(img, x + k, y + (0 if k in (1, 2) else 1), shade)
    return img


SNOW = [hexc("e6eef6"), hexc("c4d4e6"), hexc("ffffff")]
DESERT = [hexc("dcae62"), hexc("c4924c"), hexc("eec880")]
CACTUS = [hexc("3f8a4a"), hexc("2c6a3a"), hexc("6cb066")]


def snow_tree(v):
    """A tree from the normal set with snow settled on top."""
    img = tree(v % 3)
    rng = random.Random(900 + v)
    for y in range(1, 9):
        for x in range(T):
            r, gr, b, a = img.getpixel((x, y))
            if a == 255 and gr > r and gr > 70 and rng.random() < (0.85 if y < 5 else 0.35):
                put(img, x, y, SNOW[2] if rng.random() < 0.6 else SNOW[1])
    return img


def cactus(v):
    mid, dark, light = CACTUS
    body = new(T, T)
    top = 2 + v % 2
    rect(body, 6, top, 9, 14, mid)
    rect(body, 9, top, 9, 14, dark)
    rect(body, 7, top + 1, 7, 13, light)
    for side, y in ((-1, 7 + v % 3), (1, 5 + (v // 2) % 3)):
        x = 3 if side < 0 else 11
        rect(body, x, y - 2, x + 1, y + 1, mid)
        rect(body, min(x, 7), y + 1, max(x + 1, 8), y + 2, mid)
    if v == 3:  # fruit
        rect(body, 7, top - 1, 8, top, BERRY[1])
    shadow = new(T, T)
    ellipse(shadow, 8, 14, 5, 1.6, SHADOW)
    return composite(shadow, outline(body, hexc("17301c")), body)


RABBIT_POSES = [  # height, stretch, ear lean, tail lift
    (0, 0.0, 0, 0),   # sitting
    (0, 0.0, -1, 0),  # ear twitch
    (0, -0.6, 0, 0),  # crouch
    (2, 1.0, -1, 1),  # leap
    (3, 0.6, -2, 1),  # top of the hop
    (1, 0.2, 0, 0),   # landing
]


def rabbit(v):
    fur, shade, white = hexc("c9a889"), hexc("a3826a"), hexc("f7f0e6")
    body = new(T, T)
    lift, stretch, lean, tail = RABBIT_POSES[v]
    y = -lift
    ellipse(body, 7, 11 + y, 4.2 + stretch, 3.0 - stretch * 0.4, fur)
    ellipse(body, 11, 9 + y, 2.6, 2.4, fur)
    for x, color in ((10, fur), (12, shade)):
        for k in range(4):
            put(body, x + round(lean * (3 - k) / 3), 4 + k + y, color)
    disc(body, 3, 10 + y - tail, 1.4, white)
    if stretch > 0.5:  # legs stretched out behind and in front
        rect(body, 2, 13 + y, 4, 13 + y, shade)
        rect(body, 11, 12 + y, 12, 12 + y, shade)
    else:
        rect(body, 5, 13 + y, 6, 13, shade)
        rect(body, 9, 13 + y, 10, 13, shade)
    put(body, 12, 9 + y, OUTLINE)
    shadow = new(T, T)
    ellipse(shadow, 8, 14, 5.5 - lift * 0.6, 1.4, SHADOW)
    return composite(shadow, outline(body), body)


def build_animals():
    img = sheet(len(RABBIT_POSES), 1)
    for v in range(len(RABBIT_POSES)):
        paste(img, rabbit(v), v, 0)
    img.save(os.path.join(OUT, "animals.png"))


def build_particles():
    """Tiny sprites for drifting leaves, snow and sand."""
    leaf = new(5, 4)  # autumn yellow, so it shows against green grass
    for x, y, c in ((1, 0, "ffd85a"), (2, 0, "ffd85a"), (0, 1, "e8a22c"), (1, 1, "ffd85a"), (2, 1, "b86a1c"),
                    (3, 1, "e8a22c"), (1, 2, "b86a1c"), (2, 2, "e8a22c"), (3, 2, "b86a1c"), (4, 3, "5c3a1f")):
        put(leaf, x, y, hexc(c))
    leaf.save(os.path.join(OUT, "leaf.png"))
    flake = new(3, 3)  # blue-grey arms, so it shows against white snow
    for x, y in ((1, 0), (0, 1), (2, 1), (1, 2)):
        put(flake, x, y, hexc("8fa6cc", 220))
    put(flake, 1, 1, (255, 255, 255, 255))
    flake.save(os.path.join(OUT, "snowflake.png"))
    grain = new(5, 1)
    for x, a in enumerate((70, 120, 180, 230, 255)):
        put(grain, x, 0, hexc("fff0c0", a))
    grain.save(os.path.join(OUT, "sand_grain.png"))


def meat_icon():
    body = new(T, T)
    ellipse(body, 8, 8, 6, 4.5, hexc("c83c48"))
    ellipse(body, 8, 8, 4, 2.8, hexc("e86a6a"))
    disc(body, 9, 8, 1.4, hexc("f4ecd8"))
    return outline(body, hexc("3a1020"))


def fish_icon():
    body = new(T, T)
    ellipse(body, 7, 8, 5.5, 3.5, hexc("5aa0d8"))
    ellipse(body, 7, 9.5, 4, 1.6, hexc("c8ecf8"))
    for k in range(4):
        rect(body, 12 + k // 2, 8 - k, 12 + k // 2, 8 + k, hexc("3d78b0"))
    put(body, 4, 7, OUTLINE)
    return outline(body)


def rod_icon():
    body = new(T, T)
    for k in range(12):
        put(body, 2 + k, 13 - k, WOOD[1])
    for y in range(3, 12):
        put(body, 13, y, hexc("f4efe6"))
    rect(body, 12, 12, 13, 13, BERRY[0])
    return outline(body, hexc("23232f"))


def fiber_icon():
    body = new(T, T)
    for x, lean in ((4, -1), (7, 0), (10, 1)):
        for k in range(11):
            put(body, x + lean * (k // 4), 13 - k, hexc("8fbf4a"))
            put(body, x + 1 + lean * (k // 4), 13 - k, hexc("5f8f32"))
    rect(body, 4, 10, 11, 11, WOOD[2])
    return outline(body)


def resin_icon():
    body = new(T, T)
    disc(body, 8, 10, 3.8, hexc("d8861c"))
    for k in range(5):
        rect(body, 8 - k // 2, 3 + k, 8 + k // 2, 3 + k, hexc("d8861c"))
    disc(body, 6.5, 9, 1.2, hexc("ffd070"))
    return outline(body, hexc("4a2a08"))


def from_rows(rows, colours):
    """A 16x16 picture typed out: one character per pixel, "." is empty."""
    img = new(T, T)
    for y, line in enumerate(rows):
        for x, key in enumerate(line):
            if key != ".":
                put(img, x, y, hexc(colours[key]))
    return img


def hide_icon():
    # a stretched pelt: neck at the top, four legs, fur side lit from the top left
    return from_rows([
        "................",
        "......####......",
        "..##..#ll#..##..",
        ".#ll###lm###mm#.",
        ".#lllllmmmmmmd#.",
        "..#lllmmmmmmd#..",
        "...#llmddmmm#...",
        "...#lmmmmmmd#...",
        "...#lmmmddmd#...",
        "..#llmmmmmmmd#..",
        ".#llmmmmmmmmdd#.",
        ".#mm###md###dd#.",
        "..##..#md#..##..",
        ".......##.......",
        "................",
        "................",
    ], {"#": "3a2412", "l": "d3a06a", "m": "a9733f", "d": "7d4f28"})


def rope_icon():
    # a coil seen from above at an angle, with the loose end trailing
    return from_rows([
        "................",
        "................",
        ".....######.....",
        "...##llhllh##...",
        "..#lhl####hlm#..",
        ".#hl##....##hl#.",
        ".#lm#......#lm#.",
        ".#mhl##..##hlm#.",
        ".#dmmlh##lhmmd#.",
        "..#ddmmlhmmdd#..",
        "...##ddmmdd##...",
        ".....####hl#....",
        "..........#lm#..",
        "...........#hd#.",
        "............##..",
        "................",
    ], {"#": "4a3418", "h": "f2dca6", "l": "d6bd7e", "m": "b8925a", "d": "8c6a3a"})


def raft_icon():
    body = new(T, T)
    for i, x in enumerate((2, 5, 8)):  # three logs, cut ends towards you
        top = 3 - (i == 1)
        rect(body, x, top, x + 2, 13, WOOD[0])
        rect(body, x, top, x, 13, WOOD[1])
        rect(body, x + 2, top, x + 2, 13, WOOD[3])
        rect(body, x, 12, x + 2, 13, hexc("d9a866"))
        put(body, x + 1, 13, WOOD[3])
    for y in (5, 9):  # rope
        rect(body, 2, y, 10, y, hexc("d6bd7e"))
        put(body, 4, y, hexc("9c8450"))
        put(body, 7, y, hexc("9c8450"))
    for i in range(10):  # paddle leaning across
        put(body, 14 - i // 3, 14 - i, WOOD[2])
    rect(body, 11, 1, 13, 4, WOOD[1])
    rect(body, 11, 1, 11, 4, WOOD[2])
    return outline(body, hexc("3a2412"))


# ------------------------------------------------------------------ objects
def tree(v):
    pal = CANOPIES[v % 4]
    dark, mid, light, hi = pal
    rng = random.Random(600 + v)
    body = new(T, T)
    # trunk
    rect(body, 6, 10, 9, 14, TRUNK[0])
    rect(body, 9, 10, 9, 14, TRUNK[1])
    rect(body, 6, 10, 6, 13, TRUNK[2])
    rect(body, 5, 14, 10, 14, TRUNK[1])
    # canopy layers (dark base -> light top-left)
    jitter = lambda: rng.choice([-1, 0, 0, 1])
    for cx, cy, r in [(8, 6, 5), (4, 8, 3.6), (12, 8, 3.6), (8, 9, 3.6)]:
        disc(body, cx + jitter() * 0.5, cy, r, dark)
    for cx, cy, r in [(7.2, 5.2, 4.2), (4, 7, 2.8), (11, 7, 2.8), (8, 8, 2.8)]:
        disc(body, cx, cy, r, mid)
    for cx, cy, r in [(6.2, 4, 3.0), (10, 5, 2.0), (4, 6, 1.6)]:
        disc(body, cx, cy, r, light)
    for cx, cy, r in [(5.5, 3.5, 1.3), (8.5, 3.2, 1.0)]:
        disc(body, cx, cy, r, hi)
    # leaf speckle texture inside canopy
    for _ in range(22):
        x, y = rng.randrange(2, 14), rng.randrange(1, 12)
        if body.getpixel((x, y))[3] == 255 and body.getpixel((x, y)) in (mid, light, dark):
            put(body, x, y, rng.choice([dark, light, mid]))
    if v == 3:  # blossoms
        for _ in range(7):
            x, y = rng.randrange(3, 13), rng.randrange(2, 11)
            if body.getpixel((x, y))[3] == 255:
                put(body, x, y, rng.choice(BLOSSOM))
    shadow = new(T, T)
    ellipse(shadow, 8, 14, 6.5, 1.8, SHADOW)
    return composite(shadow, outline(body, hexc("142818")), body)


def boulder(v):
    rng = random.Random(700 + v)
    dark, mid, light, hi = ROCK
    body = new(T, T)
    shapes = [
        [(8, 8.5, 5.6), (5, 10, 3.2), (11.5, 10, 3.4)],
        [(7.5, 8, 5.0), (11, 9.5, 3.6), (4.5, 10.5, 2.8)],
        [(8, 9, 5.8), (5, 7.5, 3.0)],
        [(8.5, 8.5, 5.2), (5, 10, 3.4), (11.5, 7.5, 2.8)],
    ][v % 4]
    mask = new(T, T)
    for cx, cy, r in shapes:
        disc(mask, cx, cy, r, (255, 255, 255, 255))
    lx, ly = 5.5, 4.5  # light source (top-left)
    for y in range(T):
        for x in range(T):
            if mask.getpixel((x, y))[3] == 0:
                continue
            d = math.hypot(x - lx, y - ly)
            t = d / 11.0
            c = hi if t < 0.18 else light if t < 0.38 else mid if t < 0.62 else dark
            # dither at the band edges for a hand-pixelled look
            if (x + y) % 2 == 0 and abs(t - 0.38) < 0.04:
                c = mid
            put(body, x, y, c)
    for _ in range(2):  # cracks
        x, y = rng.randrange(5, 11), rng.randrange(6, 11)
        for _ in range(rng.choice([3, 4])):
            put(body, x, y, dark)
            x += rng.choice([0, 1]); y += 1
    if v == 3:  # moss patch
        for _ in range(8):
            x, y = rng.randrange(4, 12), rng.randrange(4, 8)
            if body.getpixel((x, y))[3] == 255:
                put(body, x, y, rng.choice(MOSS))
    shadow = new(T, T)
    ellipse(shadow, 8, 13.5, 7, 2, SHADOW)
    return composite(shadow, outline(body, hexc("23232f")), body)


def campfire(v):
    body = new(T, T)
    # ring of stones
    for (x, y) in [(3, 11), (5, 12), (7, 12), (9, 12), (11, 11), (12, 9), (2, 9), (4, 13), (10, 13)]:
        rect(body, x, y, x + 1, y + 1, ROCK[1]); put(body, x, y, ROCK[3])
    # crossed logs
    for k in range(7):
        put(body, 4 + k, 11 - (k // 2), WOOD[0]); put(body, 4 + k, 12 - (k // 2), WOOD[3])
        put(body, 11 - k, 11 - (k // 2), WOOD[1])
    # flame (two flicker frames)
    h = 6 if v == 0 else 7
    flame = new(T, T)
    ellipse(flame, 8, 9, 3.2, h / 2 + 1.5, hexc("e8501c"))
    ellipse(flame, 8, 9.5, 2.2, h / 2 + 0.5, hexc("f8a21c"))
    ellipse(flame, 8, 10, 1.2, h / 2 - 1, hexc("fff0a0"))
    put(flame, 8, 9 - h // 2 - 1, hexc("e8501c"))
    layer = composite(body, flame)
    shadow = new(T, T)
    ellipse(shadow, 8, 14, 7, 1.6, SHADOW)
    return composite(shadow, outline(layer, hexc("1d1626")), layer)


def build_objects():
    img = sheet(4, 6)
    for v in range(4):
        paste(img, snow_tree(v), v, 4)
        paste(img, cactus(v), v, 5)
    for v in range(2):
        paste(img, campfire(v), v, 3)
    for v in range(4):
        paste(img, tree(v), v, 0)
        paste(img, boulder(v), v, 1)
    for v in range(2):
        paste(img, bush(v, True), v, 2)
        paste(img, bush(v, False), 2 + v, 2)
    img.save(os.path.join(OUT, "objects.png"))
    return img


# ------------------------------------------------------------------ enemy
SLIME = [hexc("8a5ad8"), hexc("633ab0"), hexc("b690f4"), hexc("3a2070")]  # base, dark, light, deep


SLIME_POSES = [  # centre y, radius x, radius y, height off the ground
    (10.5, 6.6, 4.6, 0),  # resting
    (11.5, 7.4, 3.6, 0),  # crouch
    (9.0, 5.2, 5.6, 1),   # spring
    (8.0, 6.0, 5.0, 3),   # in the air
    (9.5, 5.6, 5.2, 1),   # falling
    (11.8, 7.5, 3.3, 0),  # splat
]


def slime(v):
    body = new(T, T)
    cy, rx, ry, air = SLIME_POSES[v]
    cy -= air * 0.5
    ellipse(body, 8, cy, rx, ry, SLIME[0])
    ellipse(body, 8, cy + 1.6, rx - 1, ry - 2.0, SLIME[1])  # darker belly
    ellipse(body, 8, cy - 0.8, rx - 1.5, ry - 2.2, SLIME[0])
    ey = int(round(cy - 1))
    for (x, y) in [(5, ey - 2), (6, ey - 2), (5, ey - 1)]:
        put(body, x, y, SLIME[2])  # shine
    for ex in (6, 10):
        if v == 5:  # eyes shut on landing
            put(body, ex, ey + 1, SLIME[3]); put(body, ex + (1 if ex == 6 else -1), ey + 1, SLIME[3])
        else:
            put(body, ex, ey, hexc("ffffff")); put(body, ex, ey + 1, hexc("ffffff"))
            put(body, ex + 1 if ex == 6 else ex, ey + 1, SLIME[3])
    shadow = new(T, T)
    ellipse(shadow, 8, 14, 7 - air, 1.6, SHADOW)
    return composite(shadow, outline(body, hexc("2a1650")), body)


def build_enemy():
    img = sheet(len(SLIME_POSES), 1)
    for v in range(len(SLIME_POSES)):
        paste(img, slime(v), v, 0)
    img.save(os.path.join(OUT, "enemy.png"))
    return img


# ------------------------------------------------------------------ player
def shaded(img, x0, y0, x1, y1, base, light=None, dark=None):
    rect(img, x0, y0, x1, y1, base)
    if dark is not None and y1 - y0 >= 1:
        rect(img, x0, y1, x1, y1, dark)
    if dark is not None and x1 - x0 >= 2:
        rect(img, x1, y0, x1, y1, dark)
    if light is not None:
        put(img, x0, y0, light)
        if x1 - x0 >= 3:
            put(img, x0 + 1, y0, light)


# columns of player.png: lifted foot (-1 left, 1 right), body bob, arm swing, extra
PLAYER_POSES = [
    (0, 0, 0, ""), (0, 1, 0, ""), (0, 0, 0, "blink"),                                    # idle
    (0, 0, 1, ""), (-1, -1, 1, ""), (-1, 0, 0, ""), (0, 0, -1, ""), (1, -1, -1, ""), (1, 0, 0, ""),  # walk
    (0, -1, 0, "raise"), (0, 1, 0, "strike"),                                            # swing
]


def player_frame(direction, pose):
    body = new(T, T)
    step, bob, swing, extra = PLAYER_POSES[pose]
    top = 1 + bob

    if direction in ("down", "up"):
        # legs + boots
        lf = 1 if step == -1 else 0
        rf = 1 if step == 1 else 0
        shaded(body, 5, 12, 7, 13 - lf, PANTS[0], None, PANTS[1])
        shaded(body, 8, 12, 10, 13 - rf, PANTS[0], None, PANTS[1])
        rect(body, 5, 14 - lf, 7, 14 - lf, BOOT[0]); rect(body, 8, 14 - rf, 10, 14 - rf, BOOT[0])
        put(body, 5, 14 - lf, BOOT[1]); put(body, 8, 14 - rf, BOOT[1])
        # torso + arms
        shaded(body, 5, top + 8, 10, top + 11, TUNIC[0], TUNIC[2], TUNIC[1])
        rect(body, 5, top + 11, 10, top + 11, BELT)
        put(body, 8 if direction == "down" else 7, top + 11, BUCKLE)
        arm_l = max(0, swing)
        arm_r = max(0, -swing)
        shaded(body, 4, top + 8 + arm_l, 4, top + 10 + arm_l, TUNIC[1])
        shaded(body, 11, top + 8 + arm_r, 11, top + 10 + arm_r, TUNIC[1])
        put(body, 4, top + 11 + arm_l, SKIN[0]); put(body, 11, top + 11 + arm_r, SKIN[0])
        if extra:  # the right arm swings: up over the shoulder, then down in front
            ax = 11 if direction == "down" else 4
            rect(body, ax, top + 8, ax, top + 11, (0, 0, 0, 0))
            out = 1 if ax == 11 else -1
            if extra == "raise":
                rect(body, ax + out, top + 5, ax + out, top + 8, TUNIC[1]); put(body, ax + out, top + 4, SKIN[0])
            else:
                rect(body, ax, top + 8, ax + out, top + 9, TUNIC[1])
                rect(body, ax + out, top + 10, ax + out, top + 12, SKIN[0])
        # head
        if direction == "down":
            rect(body, 5, top + 4, 10, top + 7, SKIN[0])
            rect(body, 5, top + 7, 10, top + 7, SKIN[1])
            rect(body, 4, top + 1, 11, top + 3, HAIR[0])
            rect(body, 5, top, 10, top, HAIR[0])
            rect(body, 4, top + 4, 4, top + 5, HAIR[0]); rect(body, 11, top + 4, 11, top + 5, HAIR[0])
            put(body, 5, top + 1, HAIR[1]); put(body, 6, top + 1, HAIR[1]); put(body, 6, top, HAIR[1])
            rect(body, 5, top + 3, 10, top + 3, HAIR[0])
            put(body, 6, top + 5, hexc("2a1c33")); put(body, 9, top + 5, hexc("2a1c33"))
            put(body, 7, top + 7, SKIN[1]); put(body, 8, top + 7, SKIN[1])
        else:  # up: back of the head + a small pack
            rect(body, 4, top + 1, 11, top + 7, HAIR[0])
            rect(body, 5, top, 10, top, HAIR[0])
            rect(body, 5, top + 7, 10, top + 7, HAIR[0])
            put(body, 5, top + 1, HAIR[1]); put(body, 6, top + 1, HAIR[1]); put(body, 6, top, HAIR[1]); put(body, 5, top + 2, HAIR[1])
            rect(body, 7, top + 3, 8, top + 4, HAIR[1])
            shaded(body, 6, top + 8, 9, top + 10, WOOD[0], WOOD[2], WOOD[3])
    else:  # side view, facing right
        lf = 1 if step == -1 else 0
        rf = 1 if step == 1 else 0
        shaded(body, 5 + step, 12, 7 + step, 13 - lf, PANTS[0], None, PANTS[1])
        shaded(body, 8 - step, 12, 10 - step, 13 - rf, PANTS[1], None, PANTS[1])
        rect(body, 5 + step, 14 - lf, 8 + step, 14 - lf, BOOT[0])
        rect(body, 8 - step, 14 - rf, 11 - step, 14 - rf, BOOT[0])
        shaded(body, 5, top + 8, 10, top + 11, TUNIC[0], TUNIC[2], TUNIC[1])
        rect(body, 5, top + 11, 10, top + 11, BELT); put(body, 9, top + 11, BUCKLE)
        if not extra:
            shaded(body, 7 - swing, top + 8, 8 - swing, top + 10, TUNIC[1], TUNIC[2], TUNIC[1])
            put(body, 8 - swing, top + 11, SKIN[0])
        # head
        rect(body, 5, top + 4, 10, top + 7, SKIN[0])
        rect(body, 5, top + 7, 10, top + 7, SKIN[1])
        put(body, 11, top + 6, SKIN[0])  # nose
        rect(body, 4, top + 1, 10, top + 3, HAIR[0])
        rect(body, 5, top, 9, top, HAIR[0])
        rect(body, 4, top + 4, 6, top + 6, HAIR[0])
        put(body, 5, top + 1, HAIR[1]); put(body, 6, top + 1, HAIR[1]); put(body, 6, top, HAIR[1])
        put(body, 9, top + 5, hexc("2a1c33"))
        rect(body, 9, top + 3, 10, top + 3, HAIR[0])
        if extra == "raise":  # drawn last so the arm sits in front of the head
            rect(body, 4, top + 6, 5, top + 9, TUNIC[1]); put(body, 4, top + 5, SKIN[0]); put(body, 5, top + 5, SKIN[0])
        elif extra == "strike":
            rect(body, 8, top + 8, 12, top + 9, TUNIC[1]); rect(body, 13, top + 8, 13, top + 9, SKIN[0])
    if extra == "blink":
        for x in (6, 9):
            if body.getpixel((x, top + 5)) == hexc("2a1c33"):
                put(body, x, top + 5, SKIN[1])
    shadow = new(T, T)
    ellipse(shadow, 8, 14.3, 5.2, 1.5, SHADOW)
    return composite(shadow, outline(body), body)


def build_player():
    img = sheet(len(PLAYER_POSES), 3)
    for row, d in enumerate(["down", "up", "side"]):
        for f in range(len(PLAYER_POSES)):
            paste(img, player_frame(d, f), f, row)
    img.save(os.path.join(OUT, "player.png"))
    return img


# ------------------------------------------------------------------ icons
HEART_MASK = [
    ".XXX...XXX.",
    "XXXXX.XXXXX",
    "XXXXXXXXXXX",
    "XXXXXXXXXXX",
    "XXXXXXXXXXX",
    ".XXXXXXXXX.",
    "..XXXXXXX..",
    "...XXXXX...",
    "....XXX....",
    ".....X.....",
]


def heart(state):
    """state: 'full' | 'half' | 'empty'"""
    body = new(T, T)
    ox, oy = 2, 2
    for y, row in enumerate(HEART_MASK):
        for x, ch in enumerate(row):
            if ch != "X":
                continue
            filled = state == "full" or (state == "half" and x < 5.5)
            if filled:
                c = hexc("e0344c")
                if y >= 6 or x >= 8:
                    c = hexc("b82040")
                if (x, y) in ((1, 1), (2, 1), (1, 2), (2, 0), (8, 1)):
                    c = hexc("ff8aa0")
            else:
                c = hexc("4a3a56") if (y < 6 and x < 8) else hexc("3a2c46")
            put(body, ox + x, oy + y, c)
    return outline(body)


DRUM_MASK = None


def drumstick(state):
    body = new(T, T)
    def meat(img, full):
        for cy, cx, r in ((6.0, 6.0, 4.4),):
            for y in range(T):
                for x in range(T):
                    if (x - cx) ** 2 + (y - cy) ** 2 <= r * r:
                        right = x >= 6
                        if full or not right:
                            c = hexc("c4682c")
                            if (x - cx) + (y - cy) > 2.5:
                                c = hexc("96431c")
                            if (x - cx) + (y - cy) < -3.2:
                                c = hexc("ee9a48")
                        else:
                            c = hexc("4a3a56")
                        put(img, x, y, c)
    full = state == "full"
    if state == "empty":
        for y in range(T):
            for x in range(T):
                if (x - 6) ** 2 + (y - 6) ** 2 <= 4.4 ** 2:
                    put(body, x, y, hexc("4a3a56") if (x + y) < 11 else hexc("3a2c46"))
    else:
        meat(body, full)
    bone = hexc("f4ecd8") if state != "empty" else hexc("5a4a66")
    bone_d = hexc("c8bca0") if state != "empty" else hexc("463856")
    for i in range(5):
        put(body, 9 + i, 9 + i, bone)
        put(body, 9 + i, 10 + i, bone_d) if 10 + i < 15 else None
    for (x, y) in ((13, 12), (12, 13), (13, 13), (14, 13), (13, 14)):
        put(body, x, y, bone)
    put(body, 14, 14, bone_d)
    return outline(body)


def wood_icon():
    body = new(T, T)
    # two stacked logs
    for oy, ox in ((8, 1), (3, 3)):
        shaded(body, ox, oy, ox + 9, oy + 4, WOOD[0], WOOD[1], WOOD[3])
        for k in range(0, 10, 3):
            put(body, ox + k, oy + 2, WOOD[3])
        ellipse(body, ox + 10, oy + 2, 2.2, 2.7, WOOD[2])
        ellipse(body, ox + 10, oy + 2, 1.3, 1.7, WOOD[1])
        put(body, ox + 10, oy + 2, WOOD[3])
    return outline(body)


def stone_icon():
    body = new(T, T)
    for cx, cy, r in ((5.5, 9.5, 3.8), (10.5, 8, 3.2)):
        for y in range(T):
            for x in range(T):
                if (x - cx) ** 2 + (y - cy) ** 2 <= r * r:
                    d = math.hypot(x - (cx - 1.4), y - (cy - 1.4)) / (r * 1.6)
                    put(body, x, y, ROCK[3] if d < 0.2 else ROCK[2] if d < 0.45 else ROCK[1] if d < 0.75 else ROCK[0])
    return outline(body, hexc("23232f"))


def berries_icon():
    body = new(T, T)
    put(body, 7, 2, BUSH[1]); put(body, 8, 2, BUSH[1]); put(body, 9, 3, BUSH[2]); put(body, 6, 3, BUSH[0])
    put(body, 7, 3, BUSH[0]); put(body, 8, 3, BUSH[1])
    for cx, cy in ((5, 8), (10, 8), (7.5, 11.5)):
        disc(body, cx, cy, 2.6, BERRY[0])
        put(body, int(cx - 1), int(cy - 1), BERRY[1]); put(body, int(cx), int(cy - 1), BERRY[1])
        put(body, int(cx - 1), int(cy - 2), BERRY[2])
        put(body, int(cx + 1), int(cy + 1), hexc("96182c"))
    return outline(body, hexc("3a1020"))


def axe_icon():
    body = new(T, T)
    for k in range(10):  # handle, bottom-left to top-right
        put(body, 3 + k, 13 - k, WOOD[0]); put(body, 4 + k, 13 - k, WOOD[1])
    # steel head
    for (x, y) in [(8, 2), (9, 2), (10, 2), (7, 3), (8, 3), (9, 3), (10, 3), (11, 3), (7, 4), (8, 4), (9, 4), (10, 5)]:
        put(body, x, y, ROCK[2])
    for (x, y) in [(7, 3), (7, 4), (8, 2)]:
        put(body, x, y, ROCK[3])
    for (x, y) in [(10, 3), (9, 4), (10, 5)]:
        put(body, x, y, ROCK[1])
    return outline(body, hexc("23232f"))


def pickaxe_icon():
    body = new(T, T)
    for k in range(10):
        put(body, 3 + k, 13 - k, WOOD[0]); put(body, 4 + k, 13 - k, WOOD[1])
    # curved steel head across the top
    for (x, y) in [(3, 5), (4, 4), (5, 3), (6, 3), (7, 3), (8, 3), (9, 3), (10, 3), (11, 4), (12, 5), (13, 7)]:
        put(body, x, y, ROCK[2]); put(body, x, y + 1, ROCK[1])
    for (x, y) in [(5, 3), (6, 3), (7, 3)]:
        put(body, x, y, ROCK[3])
    return outline(body, hexc("23232f"))


def campfire_icon():
    return campfire(0)


# ------------------------------------------------------------------ M12: biomes and scenery (all original)
SWAMP = [hexc("5a6440"), hexc("4a5234"), hexc("6e7a4c")]
MOUNTAIN = [hexc("8c8478"), hexc("766e66"), hexc("a39b8e")]


# ------------------------------------------------------------------ 1.7: the raft
# raft.png cells are 32x32: column 0 is the raft, 1-4 a paddle stroke (reach, pull,
# finish, lift), 5 the paddle laid on the deck. Rows: down, up, side (facing right).
BOAT_CELL = 32
LOG_EDGE = hexc("3a2412")     # dark wood outline (D-049)
LOG_END = hexc("d9a866")
ROPE_ART = [hexc("d6bd7e"), hexc("9c8450")]
WET = (16, 34, 66, 90)        # the raft's shadow on the water


def _log_along_y(img, x, top, bottom):
    """A log pointing up and down the screen; its near end shows the grain."""
    rect(img, x, top, x + 3, bottom, WOOD[0])
    rect(img, x, top, x, bottom, WOOD[1])
    rect(img, x + 3, top, x + 3, bottom, WOOD[3])
    for y in range(top + 2 + x % 3, bottom - 4, 6):
        rect(img, x + 1, y, x + 1, y + 1, WOOD[3])
        put(img, x + 2, y + 3, WOOD[1])
    rect(img, x, bottom - 2, x + 3, bottom, LOG_END)
    put(img, x + 1, bottom - 1, WOOD[0])
    put(img, x + 2, bottom - 1, WOOD[3])
    for y in (top, bottom):  # rounded ends
        for cx in (x, x + 3):
            put(img, cx, y, (0, 0, 0, 0))


def _log_along_x(img, y, left, right):
    """A log pointing left and right, lit from above, with a cut face at each end."""
    rect(img, left, y, right, y + 3, WOOD[0])
    rect(img, left, y, right, y, WOOD[1])
    rect(img, left, y + 3, right, y + 3, WOOD[3])
    for x in range(left + 3 + y % 4, right - 3, 7):
        rect(img, x, y + 2, x + 2, y + 2, WOOD[3])
        put(img, x + 3, y + 1, WOOD[1])
    for x0 in (left, right - 1):
        rect(img, x0, y, x0 + 1, y + 3, LOG_END)
        put(img, x0, y + 2, WOOD[0])
    for x in (left, right):
        for cy in (y, y + 3):
            put(img, x, cy, (0, 0, 0, 0))


def raft_hull(row):
    logs = new(BOAT_CELL, BOAT_CELL)
    if row < 2:  # seen from the front (0, bow at the bottom) or behind (1, bow at the top)
        for i, x in enumerate((6, 11, 16, 21)):
            point = 2 if i in (1, 2) else 0  # the middle logs stick out at the bow
            top = 7 - (point if row == 1 else 0) + (i % 2 if row == 0 else 0)
            bottom = 26 + (point if row == 0 else 0) - (i % 2 if row == 1 else 0)
            _log_along_y(logs, x, top, bottom)
            rect(logs, x + 4, top + 2, x + 4, bottom - 2, LOG_EDGE) if i < 3 else None
        for y in (11, 21):  # lashed cross beams
            rect(logs, 6, y, 24, y, ROPE_ART[0])
            rect(logs, 6, y + 1, 24, y + 1, ROPE_ART[1])
            for x in (10, 15, 20):
                put(logs, x, y, ROPE_ART[1])
    else:  # side on, bow to the right
        for i, y in enumerate((10, 14, 18, 22)):
            point = 2 if i in (1, 2) else 0
            _log_along_x(logs, y, 3 + i % 2, 27 + point)
        for x in (7, 22):
            rect(logs, x, 11, x, 24, ROPE_ART[0])
            rect(logs, x + 1, 11, x + 1, 24, ROPE_ART[1])
            for y in (13, 17, 21):
                put(logs, x, y, ROPE_ART[1])
    logs = outline(logs, LOG_EDGE)
    img = new(BOAT_CELL, BOAT_CELL)
    shadow = logs.split()[3].point(lambda a: WET[3] if a > 0 else 0)
    img.paste(Image.new("RGBA", logs.size, WET), (1, 2), shadow)
    img.alpha_composite(logs)
    return img


# (grip, blade, blade in the water) for each paddle frame, per row
PADDLE = [
    [((19, 13), (27, 23), True), ((20, 13), (28, 19), True),
     ((20, 12), (27, 13), True), ((20, 11), (29, 10), False)],
    [((19, 13), (27, 9), True), ((20, 13), (28, 14), True),
     ((20, 14), (27, 21), True), ((20, 11), (29, 13), False)],
    [((17, 12), (27, 24), True), ((15, 13), (18, 26), True),
     ((13, 13), (7, 24), True), ((15, 10), (19, 19), False)],
]
STOWED = [((25, 9), (25, 20)), ((25, 23), (25, 12)), ((7, 23), (18, 23))]


def _line(img, a, b, c):
    steps = max(abs(b[0] - a[0]), abs(b[1] - a[1]), 1)
    for i in range(steps + 1):
        put(img, round(a[0] + (b[0] - a[0]) * i / steps), round(a[1] + (b[1] - a[1]) * i / steps), c)


def paddle(grip, blade, wet):
    body = new(BOAT_CELL, BOAT_CELL)
    _line(body, grip, blade, WOOD[2])
    bx, by = blade
    dx, dy = bx - grip[0], by - grip[1]
    along = (0, 1 if dy > 0 else -1) if abs(dy) >= abs(dx) else (1 if dx > 0 else -1, 0)
    for k in range(-1, 3):  # the blade widens along the shaft
        cx, cy = bx + along[0] * k, by + along[1] * k
        for side in (-1, 0, 1):
            if k == 2 and side:
                continue
            put(body, cx + side * abs(along[1]), cy + side * abs(along[0]),
                WOOD[2] if side < 0 else WOOD[1] if side == 0 else WOOD[0])
    put(body, grip[0], grip[1], WOOD[3])
    body = outline(body, LOG_EDGE)
    if wet:  # foam where the blade breaks the surface
        for ox, oy in ((-3, 1), (-2, 2), (2, 2), (3, 1), (0, 3)):
            if 0 <= bx + ox < BOAT_CELL and 0 <= by + oy < BOAT_CELL \
                    and body.getpixel((bx + ox, by + oy))[3] == 0:
                put(body, bx + ox, by + oy, FOAM[1])
    return body


def build_boat():
    sheet = new(BOAT_CELL * 6, BOAT_CELL * 3)
    for row in range(3):
        cells = [raft_hull(row)] + [paddle(*frame) for frame in PADDLE[row]]
        cells.append(paddle(*STOWED[row], False))
        for col, cell in enumerate(cells):
            sheet.paste(cell, (col * BOAT_CELL, row * BOAT_CELL))
    sheet.save(os.path.join(OUT, "raft.png"))


def build_water_props():
    """bobber.png (8x8, the fishing float), and the raft."""
    build_boat()

    bobber = new(8, 8)
    rect(bobber, 2, 2, 5, 3, BERRY[0])
    rect(bobber, 2, 4, 5, 5, hexc("fff4e0"))
    put(bobber, 2, 2, BERRY[1])
    outline(bobber).save(os.path.join(OUT, "bobber.png"))


def build_props():
    """16 px walk-up props: mushrooms x2, chest closed, chest open."""
    img = sheet(4, 1)
    for v in range(2):
        body = new(T, T)
        for cx, cy, r in (((5, 9, 3.4), (11, 11, 2.6)), ((10, 8, 3.6), (5, 11, 2.4)))[v]:
            rect(body, cx - 1, cy, cx, 13, hexc("efe6d0"))
            ellipse(body, cx - 0.5, cy - 0.5, r, r * 0.65, BERRY[0] if v == 0 else hexc("b8763c"))
            put(body, cx - 2, cy - 1, hexc("fff4e0")); put(body, cx, cy - 2, hexc("fff4e0"))
        shadow = new(T, T)
        ellipse(shadow, 8, 14, 6, 1.4, SHADOW)
        paste(img, composite(shadow, outline(body), body), v, 0)
    for opened in (False, True):
        body = new(T, T)
        rect(body, 2, 8, 13, 13, WOOD[0])
        rect(body, 2, 13, 13, 13, WOOD[3])
        if opened:
            rect(body, 2, 3, 13, 5, WOOD[3])
            rect(body, 3, 4, 12, 4, WOOD[0])
            rect(body, 3, 8, 12, 9, hexc("1d1626"))
        else:
            rect(body, 2, 5, 13, 7, WOOD[1])
            rect(body, 3, 4, 12, 4, WOOD[2])
            rect(body, 7, 7, 8, 9, hexc("ffe48a"))
        for x in (3, 12):
            rect(body, x, 5 if not opened else 8, x, 13, hexc("8a5a18"))
        shadow = new(T, T)
        ellipse(shadow, 8, 14, 7, 1.4, SHADOW)
        paste(img, composite(shadow, outline(body), body), 2 + int(opened), 0)
    img.save(os.path.join(OUT, "props.png"))


def build_structures():
    """96 px cells: column 0 cave entrance, column 1 shipwreck. Feet on the bottom edge."""
    C = 96
    img = sheet(2, 1, C)
    rng = random.Random(1212)
    # cave: a mound of boulders around a dark mouth
    cave = new(C, C)
    ellipse(cave, 48, 74, 33, 21, ROCK[0])
    for _ in range(46):
        a = rng.uniform(math.pi, math.tau)
        d = rng.uniform(0.45, 1.0)
        x, y = 48 + math.cos(a) * 31 * d, 82 + math.sin(a) * 30 * d
        r = rng.uniform(4, 8)
        disc(cave, x, y, r, ROCK[0])
        disc(cave, x - 1, y - 1, r - 1.5, ROCK[1])
        disc(cave, x - 2, y - 2, r - 4, ROCK[2])
    for y in range(62, 94):
        for x in range(30, 67):
            if ((x - 48) / 15.0) ** 2 + ((y - 84) / 20.0) ** 2 <= 1.0:
                put(cave, x, y, hexc("0e0a14") if y > 70 else hexc("1d1626"))
    for x, y in ((28, 91), (68, 91), (34, 93), (63, 93)):
        disc(cave, x, y, 3, ROCK[1])
        put(cave, x - 1, y - 2, ROCK[3])
    cave = cave.crop((0, 0, C, C))
    shadow = new(C, C)
    ellipse(shadow, 48, 92, 38, 4, SHADOW)
    paste(img, composite(shadow, outline(cave), cave), 0, 0, C)
    # shipwreck: a broken hull lying on its side, ribs showing, mast snapped
    ship = new(C, C)
    for y in range(64, 92):
        k = (y - 64) / 27.0
        x0, x1 = int(8 + 16 * k * k), int(86 - 10 * k * k)
        for x in range(x0, x1):
            if 46 < x < 58 and y < 80 - abs(x - 52):
                continue  # the hole in the side
            put(ship, x, y, WOOD[3] if (y - 64) % 6 == 0 else WOOD[0])
    for x in range(8, 86):
        if not 46 < x < 58:
            rect(ship, x, 62, x, 64, WOOD[1])
    for x in (47, 51, 55):
        rect(ship, x, 66, x + 1, 82, WOOD[2])
    for k in range(34):
        rect(ship, 30 + k // 5, 62 - k, 32 + k // 5, 62 - k, WOOD[3])
    for k in range(18):
        rect(ship, 39, 34 + k, 39 + (17 - k), 34 + k, hexc("d8d0bc") if k % 5 else hexc("b0a890"))
    for x, y in ((14, 70), (24, 76), (66, 72), (72, 84)):
        rect(ship, x, y, x + 3, y + 1, hexc("4a6a48"))
    shadow = new(C, C)
    ellipse(shadow, 48, 91, 40, 4, SHADOW)
    paste(img, composite(shadow, outline(ship), ship), 1, 0, C)
    img.save(os.path.join(OUT, "structures.png"))


def build_hazards():
    """Flat overlays, one per column: bramble, thin ice, quicksand, bog, steam vent, sea urchins."""
    img = sheet(6, 1)
    rng = random.Random(77)
    bramble, ice, sand, bog, vent, urchin = (new(T, T) for _ in range(6))
    for _ in range(7):
        x, y = rng.randrange(1, 12), rng.randrange(3, 13)
        for k in range(4):
            put(bramble, x + k, y - (k % 2), hexc("3a2616"))
        put(bramble, x + 1, y - 2, hexc("d8d0bc")); put(bramble, x + 3, y, BERRY[0])
    ellipse(ice, 8, 8, 7, 5.5, hexc("a8d4f0", 230))
    ellipse(ice, 6, 6, 3, 1.6, hexc("e4f6ff", 230))
    for x, y in ((4, 9), (5, 9), (6, 8), (7, 9), (8, 10), (9, 9), (10, 9), (11, 8), (8, 11), (8, 12)):
        put(ice, x, y, hexc("3f6c9c"))
    for r, c in ((7, "b08a48"), (5.2, "d0aa60"), (3.4, "a47c40"), (1.6, "805c2c")):
        ellipse(sand, 8, 8, r, r * 0.75, hexc(c))
    ellipse(bog, 8, 8, 7, 5.5, hexc("34421c", 235))
    ellipse(bog, 8, 8, 5, 3.6, hexc("566a20", 235))
    for x, y, r in ((5, 7, 1.6), (10, 9, 2.0), (9, 5, 1.0)):
        disc(bog, x, y, r, hexc("9cc83c"))
        put(bog, x - 1, y - 1, hexc("e4ff8c"))
    ellipse(vent, 8, 11, 6, 3, hexc("3a3230"))
    ellipse(vent, 8, 11, 3.5, 1.6, hexc("f07020"))
    for x, y, r in ((7, 7, 2.0), (10, 4, 1.6), (6, 2, 1.0)):
        disc(vent, x, y, r, hexc("f4efe6", 150))
    for cx, cy in ((5, 6), (11, 10)):
        for dx, dy in ((-3, 0), (3, 0), (0, -3), (0, 3), (-2, -2), (2, 2), (2, -2), (-2, 2)):
            put(urchin, cx + dx, cy + dy, hexc("2a1c33"))
        disc(urchin, cx, cy, 1.6, hexc("6a3a7a"))
        put(urchin, cx - 1, cy - 1, hexc("b07ac0"))
    for i, layer in enumerate((bramble, ice, sand, bog, vent, urchin)):
        paste(img, layer, i, 0)
    img.save(os.path.join(OUT, "hazards.png"))


def creature(kind, f):
    """16 px animal facing right. Frames: 0 stand, 1 look, 2 and 3 walk."""
    body = new(T, T)
    step = (0, 0, 1, -1)[f]
    bob = 1 if f == 1 else 0

    def legs(xs, top, c):
        for i, x in enumerate(xs):
            rect(body, x + (step if i % 2 else -step), top, x + (step if i % 2 else -step), 13, c)

    if kind == "boar":
        hide, dark = hexc("7a5238"), hexc("4e3222")
        legs((4, 6, 9, 11), 11, dark)
        ellipse(body, 7, 9, 5.5, 3.4, hide)
        ellipse(body, 11.5, 9 + bob, 3, 2.8, hide)
        rect(body, 4, 5, 9, 5, dark)
        rect(body, 13, 10 + bob, 14, 11 + bob, hexc("c88a78"))
        put(body, 13, 12 + bob, hexc("fff4e0")); put(body, 10, 6 + bob, dark); put(body, 12, 8 + bob, OUTLINE)
    elif kind == "wolf":
        fur, dark = hexc("8c93a4"), hexc("5a6072")
        legs((4, 6, 9, 11), 10, dark)
        ellipse(body, 7, 9, 5, 2.6, fur)
        ellipse(body, 11.5, 7 + bob, 2.6, 2.4, fur)
        rect(body, 13, 8 + bob, 14, 8 + bob, dark)
        rect(body, 10, 3 + bob, 10, 4 + bob, dark); rect(body, 12, 3 + bob, 12, 4 + bob, dark)
        for k in range(4):
            put(body, 3 - k // 2, 8 - k, fur); put(body, 2 - k // 2, 8 - k, dark)
        put(body, 12, 6 + bob, hexc("ffd040"))
    elif kind == "scorpion":
        shell, light = hexc("9c3c28"), hexc("d0683c")
        for x in (4, 6, 8, 10):
            put(body, x - step * (1 if x % 4 else -1), 13, shell); put(body, x, 12, shell)
        ellipse(body, 7, 11, 4, 2, shell)
        for x, y in ((3, 10), (2, 9), (2, 8), (2, 7), (3, 6), (4, 5), (5, 5 + bob)):
            rect(body, x, y, x + 1, y, light)
        put(body, 6, 6 + bob, hexc("2a1c33"))
        for y in (9, 12):
            rect(body, 11, y, 13, y, shell); put(body, 14, y - 1, light); put(body, 14, y + 1, light)
        put(body, 9, 10, OUTLINE)
    elif kind == "snake":
        skin, belly = hexc("5c9c34"), hexc("c8d860")
        for x in range(1, 12):
            y = 11 + round(math.sin((x + f * 1.6) * 0.9) * 1.4)
            rect(body, x, y, x, y + 1, skin)
            if x % 3 == 0:
                put(body, x, y, belly)
        ellipse(body, 12, 8 + bob, 2.2, 1.8, skin)
        rect(body, 11, 9 + bob, 12, 11, skin)
        put(body, 13, 7 + bob, OUTLINE); put(body, 14, 9 + bob, BERRY[0]); put(body, 15, 8 + bob, BERRY[0])
    elif kind == "goat":
        wool, shade = hexc("e8e0d0"), hexc("b4a894")
        legs((4, 6, 9, 11), 10, hexc("6a5a48"))
        ellipse(body, 7, 9, 4.8, 3, wool)
        rect(body, 4, 10, 10, 11, shade)
        ellipse(body, 11.5, 6 + bob, 2.6, 2.4, wool)
        rect(body, 13, 7 + bob, 14, 8 + bob, shade)
        for x, y in ((10, 3), (9, 2), (8, 2), (7, 3)):
            put(body, x, y + bob, hexc("8a6a3c"))
        put(body, 12, 5 + bob, OUTLINE); put(body, 13, 10 + bob, shade); put(body, 2, 7, wool)
    elif kind == "crab":
        shell, light = hexc("d8502c"), hexc("f89058")
        for x, d in ((3, -1), (5, 0), (10, 0), (12, 1)):
            put(body, x + d, 12, shell); put(body, x + d + step * d, 13, shell)
        ellipse(body, 8, 10.5, 4.6, 2.6, shell)
        rect(body, 6, 9, 9, 9, light)
        for x in (2, 13):
            disc(body, x, 7 + bob + (step if x > 8 else -step), 1.6, light)
        for x in (6, 9):
            put(body, x, 7, shell); put(body, x, 6, OUTLINE)
    shadow = new(T, T)
    ellipse(shadow, 8, 14, 6, 1.4, SHADOW)
    return composite(shadow, outline(body), body)


CREATURES = ["boar", "wolf", "scorpion", "snake", "goat", "crab"]  # rows of creatures.png


def build_creatures():
    img = sheet(4, len(CREATURES))
    for row, kind in enumerate(CREATURES):
        for f in range(4):
            paste(img, creature(kind, f), f, row)
    img.save(os.path.join(OUT, "creatures.png"))


def mushroom_icon():
    body = new(T, T)
    rect(body, 7, 8, 9, 13, hexc("efe6d0"))
    ellipse(body, 8, 7, 6, 3.8, BERRY[0])
    for x, y in ((5, 6), (9, 5), (11, 8)):
        rect(body, x, y, x + 1, y, hexc("fff4e0"))
    return outline(body, hexc("3a1020"))


def coconut_icon():
    body = new(T, T)
    disc(body, 8, 9, 5, hexc("7a4e2b"))
    disc(body, 6.5, 7.5, 2, hexc("9a6a3c"))
    for x, y in ((7, 7), (10, 8), (9, 10)):
        put(body, x, y, hexc("2a1c10"))
    return outline(body)


def herb_icon():
    body = new(T, T)
    for k in range(9):
        put(body, 5 + k // 2, 13 - k, hexc("5f8f32"))
    for cx, cy in ((5, 8), (10, 6), (9, 3), (10, 11)):
        ellipse(body, cx, cy, 2.4, 1.4, hexc("8fbf4a"))
    return outline(body)


def salve_icon():
    body = new(T, T)
    ellipse(body, 8, 10, 5, 4, hexc("b06c38"))
    rect(body, 6, 3, 9, 6, hexc("d8d0bc"))
    rect(body, 6, 9, 10, 10, hexc("f4efe6")); rect(body, 7, 8, 8, 11, hexc("f4efe6"))
    return outline(body)


def ore_icon():
    body = new(T, T)
    for cx, cy, r in ((6, 9, 4), (10.5, 8, 3.2)):
        disc(body, cx, cy, r, hexc("4a3c38"))
    for x, y in ((5, 8), (8, 10), (10, 6), (11, 9)):
        rect(body, x, y, x + 1, y, hexc("f08830")); put(body, x, y - 1, hexc("ffd070"))
    return outline(body)


def iron_tool(icon):
    """The stone tool recoloured with a rust-orange iron head."""
    out = icon.copy()
    swaps = {ROCK[1]: hexc("b85c24"), ROCK[2]: hexc("e89048"), ROCK[3]: hexc("ffd098")}
    for y in range(T):
        for x in range(T):
            out.putpixel((x, y), swaps.get(out.getpixel((x, y)), out.getpixel((x, y))))
    return out


def tinted(icon, mul):
    """A copy of an icon multiplied by a colour (the outline stays dark)."""
    out = icon.copy()
    for y in range(T):
        for x in range(T):
            r, g, b, a = out.getpixel((x, y))
            out.putpixel((x, y), (min(255, int(r * mul[0])), min(255, int(g * mul[1])), min(255, int(b * mul[2])), a))
    return out


def bowl_icon(fill, steam=True):
    body = new(T, T)
    ellipse(body, 8, 11, 6, 3.5, WOOD[0])
    ellipse(body, 8, 9, 6, 2, WOOD[2])
    ellipse(body, 8, 9, 4.5, 1.3, hexc(fill))
    out = outline(body)
    if steam:
        for x, y in ((6, 5), (6, 4), (7, 3), (10, 6), (10, 5), (11, 4)):
            put(out, x, y, hexc("f4efe6", 200))
    return out


def drop_icon(state):
    body = new(T, T)
    for y in range(T):
        for x in range(T):
            inside = (x - 7.5) ** 2 + (y - 9.5) ** 2 <= 4.4 ** 2 or (y < 9 and y >= 2 and abs(x - 7.5) <= (y - 1) * 0.55)
            if inside:
                full = state == "full" or (state == "half" and x < 8)
                put(body, x, y, hexc("3d86d0" if full else "3a2c46"))
    if state != "empty":
        put(body, 5, 9, hexc("c8ecf8")); put(body, 5, 8, hexc("c8ecf8"))
    return outline(body)


def shape_icon(rows, color):
    body = new(T, T)
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch == "X":
                put(body, x + (T - len(row)) // 2, y + (T - len(rows)) // 2, hexc(color))
    return outline(body)


def waterskin_icon():
    body = new(T, T)
    ellipse(body, 8, 10, 4.5, 4.5, hexc("9a6a3c"))
    rect(body, 7, 3, 8, 6, hexc("7a4e2b"))
    rect(body, 7, 2, 8, 2, hexc("d8d0bc"))
    put(body, 6, 8, hexc("c89050")); put(body, 6, 9, hexc("c89050"))
    return outline(body)


def clothing_icon(color, light):
    body = new(T, T)
    rect(body, 5, 3, 10, 13, hexc(color))
    rect(body, 2, 4, 4, 8, hexc(color))
    rect(body, 11, 4, 13, 8, hexc(color))
    rect(body, 6, 3, 9, 3, hexc(light))
    rect(body, 5, 12, 10, 13, hexc(light))
    return outline(body)


def leanto_art(size):
    """A slanted roof of poles and leaves on two posts, facing the viewer."""
    body = new(size, size)
    s = size / 16.0
    rect(body, int(2 * s), int(6 * s), int(3 * s) - 1, int(14 * s), WOOD[3])
    rect(body, int(13 * s), int(6 * s), int(14 * s) - 1, int(14 * s), WOOD[3])
    rect(body, int(4 * s), int(8 * s), int(12 * s), int(14 * s) - 1, hexc("2a1c10"))
    rect(body, int(5 * s), int(12 * s), int(11 * s), int(14 * s) - 1, hexc("a47c40"))  # straw bed
    for i in range(int(6 * s)):
        y = int(4 * s) + i
        rect(body, int(2 * s) - i // 3 - 1, y, int(14 * s) + i // 3, y, hexc("c89a4a" if (i // 2) % 2 else "e0b868"))
    for x in range(int(2 * s), int(14 * s), max(3, int(2 * s))):
        rect(body, x, int(4 * s), x, int(10 * s) - 1, WOOD[0])
    return outline(body)


def build_camp():
    """camp.png: 32 px cells. Column 0 is the lean-to."""
    img = sheet(1, 1, 32)
    shadow = new(32, 32)
    ellipse(shadow, 16, 29, 14, 2.6, SHADOW)
    paste(img, composite(shadow, leanto_art(32)), 0, 0, 32)
    img.save(os.path.join(OUT, "camp.png"))


FLAKE = ["....X....", ".X..X..X.", "..X.X.X..", "...XXX...", "XXXXXXXXX", "...XXX...", "..X.X.X..", ".X..X..X.", "....X...."]
SUN = ["....X....", ".X.....X.", "...XXX...", "..XXXXX..", "X.XXXXX.X", "..XXXXX..", "...XXX...", ".X.....X.", "....X...."]
BOLT = [".....XX.", "....XX..", "...XX...", "..XXXXX.", ".....XX.", "....XX..", "...XX...", "..XX....", "..X....."]
FLAME = ["....X....", "...XX....", "...XXX...", "..XXXXX..", ".XXXXXXX.", ".XXX.XXX.", ".XX...XX.", "..XXXXX.."]


# ------------------------------------------------------------------ M14: building pieces (all original)
# walls.png and furniture.png use 24 px cells. The tile is the 16 px square at (4, 8);
# whatever rises above y = 8 overlaps the tile behind.
BUILD_CELL = 24
LOG = [hexc("5e3a1c"), hexc("8a5a2c"), hexc("b8803f"), hexc("e0aa66")]  # deep, shade, face, top


def wall_art(mask):
    """A log wall. Mask bits: 1 north, 2 east, 4 south, 8 west neighbour is a wall or door."""
    img = new(BUILD_CELL, BUILD_CELL)
    x0, x1, y0, y1 = 9, 14, 7, 16   # the post in the middle: top of the wall
    arms = [(x0, x1, 3, y1) if mask & 1 else None, (x0, 19, y0, y1) if mask & 2 else None,
            (x0, x1, y0, 23) if mask & 4 else None, (4, x1, y0, y1) if mask & 8 else None]
    cells = {(x, y) for x in range(x0, x1 + 1) for y in range(y0, y1 + 1)}
    for arm in arms:
        if arm:
            cells |= {(x, y) for x in range(arm[0], arm[1] + 1) for y in range(arm[2], arm[3] + 1)}
    for x, y in cells:
        front = (x, y + 4) not in cells and y + 4 <= 23  # the lower rows show the wall's face
        if front:
            c = LOG[1] if (x + 1) % 4 else LOG[0]
            if (x, y + 1) not in cells:
                c = LOG[0]
        else:
            c = LOG[2] if x % 4 else LOG[1]
            if (x, y - 1) not in cells and y > 3:
                c = LOG[3]
        put(img, x, y, c)
    # outline, but not across the joins with the next tile
    out = img.copy()
    for y in range(BUILD_CELL):
        for x in range(BUILD_CELL):
            if img.getpixel((x, y))[3]:
                continue
            if (x < 4 and mask & 8) or (x > 19 and mask & 2) or (y < 3 and mask & 1):
                continue
            if any(0 <= x + dx < BUILD_CELL and 0 <= y + dy < BUILD_CELL and img.getpixel((x + dx, y + dy))[3]
                   for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                out.putpixel((x, y), OUTLINE)
    return out


def door_art(vertical, is_open):
    img = new(BUILD_CELL, BUILD_CELL)
    if not vertical:   # seen from the front, in a wall running east-west
        rect(img, 4, 5, 6, 22, LOG[1]); rect(img, 17, 5, 19, 22, LOG[1])
        rect(img, 4, 5, 19, 7, LOG[2]); rect(img, 4, 5, 19, 5, LOG[3])
        if not is_open:
            rect(img, 7, 8, 16, 22, LOG[2])
            for x in (9, 12, 15):
                rect(img, x, 8, x, 22, LOG[1])
            rect(img, 7, 11, 16, 11, LOG[0]); rect(img, 7, 19, 16, 19, LOG[0])
            put(img, 14, 15, BUCKLE)
    else:              # seen from the side, in a wall running north-south
        rect(img, 9, 3, 14, 9, LOG[2]); rect(img, 9, 3, 14, 3, LOG[3])
        rect(img, 9, 19, 14, 23, LOG[1]); rect(img, 9, 19, 14, 19, LOG[3])
        if not is_open:
            rect(img, 10, 10, 13, 18, LOG[1]); rect(img, 11, 10, 12, 18, LOG[2]); put(img, 11, 14, BUCKLE)
        else:          # swung open
            rect(img, 14, 17, 19, 18, LOG[2])
    return outline(img)


def bed_art():
    img = new(BUILD_CELL, BUILD_CELL)
    rect(img, 6, 8, 17, 22, LOG[1])                     # frame
    rect(img, 6, 7, 17, 9, LOG[2])                      # head board
    rect(img, 7, 10, 16, 20, hexc("d8d0bc"))            # sheet
    rect(img, 8, 10, 15, 13, hexc("f4efe6"))            # pillow
    rect(img, 7, 14, 16, 20, hexc("b0404c"))            # blanket
    rect(img, 7, 14, 16, 15, hexc("d8606a"))
    return outline(img)


def chest_art():
    img = new(BUILD_CELL, BUILD_CELL)
    rect(img, 5, 12, 18, 21, LOG[1])
    rect(img, 5, 11, 18, 15, LOG[2])
    rect(img, 6, 10, 17, 10, LOG[3])
    rect(img, 5, 15, 18, 15, LOG[0])
    for x in (7, 16):
        rect(img, x, 10, x, 21, hexc("6a6e80"))
    rect(img, 11, 14, 12, 17, BUCKLE)
    return outline(img)


def floor_tile():
    img = new(T, T)
    rect(img, 0, 0, 15, 15, hexc("a47438"))
    rng = random.Random(14)
    for row in range(4):
        y = row * 4
        rect(img, 0, y, 15, y, hexc("b8894a"))
        rect(img, 0, y + 3, 15, y + 3, hexc("7a5226"))
        joint = (3, 11, 7, 14)[row]
        rect(img, joint, y, joint, y + 2, hexc("7a5226"))
        for _ in range(4):
            put(img, rng.randrange(16), y + 1 + rng.randrange(2), hexc("946630"))
    return img


def wall_icon():
    return wall_art(10).crop((4, 4, 20, 20))


def door_icon():
    return door_art(False, False).crop((4, 7, 20, 23))


def bed_icon():
    return bed_art().crop((4, 7, 20, 23))


def chest_icon():
    return chest_art().crop((4, 7, 20, 23))


def build_buildings():
    walls = sheet(16, 1, BUILD_CELL)
    for mask in range(16):
        paste(walls, wall_art(mask), mask, 0, BUILD_CELL)
    walls.save(os.path.join(OUT, "walls.png"))
    # columns: door east-west (shut, open), door north-south (shut, open), bed, chest
    furniture = sheet(6, 1, BUILD_CELL)
    for col, art in enumerate((door_art(False, False), door_art(False, True), door_art(True, False),
                               door_art(True, True), bed_art(), chest_art())):
        paste(furniture, art, col, 0, BUILD_CELL)
    furniture.save(os.path.join(OUT, "furniture.png"))
    floor_tile().save(os.path.join(OUT, "floor.png"))


def build_icons():
    img = sheet(48 + len(tool_art.EXTRA), 1)
    for i, ic in enumerate([
        wood_icon(), stone_icon(), berries_icon(),
        heart("full"), heart("half"), heart("empty"),
        drumstick("full"), drumstick("half"), drumstick("empty"),
        tool_art.icon("axe"), tool_art.icon("pickaxe"), campfire_icon(),
        meat_icon(), fish_icon(), tool_art.icon("rod"),
        fiber_icon(), resin_icon(), hide_icon(), rope_icon(), raft_icon(),
        mushroom_icon(), coconut_icon(), herb_icon(), salve_icon(), ore_icon(),
        tool_art.icon("iron_axe"), tool_art.icon("iron_pickaxe"),
        # M13: cooked food, drinks, clothing, shelter, then the HUD's thirst, stamina and warmth
        tinted(meat_icon(), (0.72, 0.55, 0.45)), tinted(fish_icon(), (1.3, 0.8, 0.45)),
        bowl_icon("c4682c"), bowl_icon("8fbf4a"), waterskin_icon(), drop_icon("full"),
        clothing_icon("8a5a2c", "e0d2b4"), clothing_icon("d8c89c", "f4efe6"), leanto_art(16),
        drop_icon("full"), drop_icon("half"), drop_icon("empty"),
        shape_icon(BOLT, "ffd23c"), shape_icon(FLAKE, "a8d4f0"), shape_icon(FLAME, "f0a020"), shape_icon(SUN, "ffb030"),
        # M14: wall, door, floor, bed, chest
        wall_icon(), door_icon(), floor_tile(), bed_icon(), chest_icon(),
        *[tool_art.icon(name) for name in tool_art.EXTRA],
    ]):
        paste(img, ic, i, 0)
    img.save(os.path.join(OUT, "icons.png"))
    return img


# ------------------------------------------------------------------ UI
def round_box(w, h, fill, hi, lo, border):
    img = new(w, h)
    rect(img, 0, 0, w - 1, h - 1, border)
    rect(img, 1, 1, w - 2, h - 2, fill)
    rect(img, 1, 1, w - 2, 1, hi); rect(img, 1, 1, 1, h - 2, hi)
    rect(img, 1, h - 2, w - 2, h - 2, lo); rect(img, w - 2, 1, w - 2, h - 2, lo)
    for (x, y) in ((0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)):
        put(img, x, y, (0, 0, 0, 0))
    for (x, y) in ((1, 1), (w - 2, 1), (1, h - 2), (w - 2, h - 2)):
        put(img, x, y, border)
    return img


# ------------------------------------------------------------------ rounded ground and water
# Each picture covers the point where four cells meet. Mask bits say which cells it fills:
# 1 NW, 2 NE, 4 SW, 8 SE. tile_art.gd / chunk_renderer.gd draw them shifted by half a tile.
CORNERS = [(0, 0), (T, 0), (0, T), (T, T)]
INSET = 3.0  # terrains above sand stop this far short, so a sandy rim meets the water


def edge_distance(mask, x, y):
    """Signed distance (px) from pixel (x, y) to the rounded border; negative is inside."""
    u, v = x + 0.5, y + 0.5
    if mask == 0:
        return 8.0
    if mask == 15:
        return -8.0
    near = [math.hypot(u - cx, v - cy) for cx, cy in CORNERS]
    filled = [i for i in range(4) if mask >> i & 1]
    empty = [i for i in range(4) if not mask >> i & 1]
    if len(filled) == 1:
        d = near[filled[0]] - 8
    elif len(filled) == 3:
        d = 8 - near[empty[0]]
    elif filled in ([0, 1], [2, 3]):
        d = v - 8 if filled == [0, 1] else 8 - v
    elif filled in ([0, 2], [1, 3]):
        d = u - 8 if filled == [0, 2] else 8 - u
    else:  # diagonal neighbours stay joined
        d = max(8 - near[i] for i in empty)
    # a gentle scallop; it repeats every 8 px, so neighbouring pictures still line up
    return d + 0.25 * (math.sin(u * math.pi / 4) + math.sin(v * math.pi / 4))


def terrain_variants():
    """8 plain pictures per land terrain, lowest first (order matches "terrain" in tiles.json)."""
    return [
        [sand_tile(v % 4) for v in range(8)],
        [stone_floor_tile(v % 4) for v in range(8)],
        [biome_tile(*DESERT, 1100 + v % 4) for v in range(8)],
        [forest_floor_tile(v % 4) for v in range(8)],
        [grass_tile(v) for v in range(5)] + [grass_tile(v + 10, flowers=True) for v in range(3)],
        [biome_tile(*SNOW, 1000 + v % 4) for v in range(8)],
        [biome_tile(*SWAMP, 1200 + v % 4) for v in range(8)],
        [biome_tile(*MOUNTAIN, 1300 + v % 4) for v in range(8)],
    ]


def shade(c, k):
    return tuple(min(255, int(c[i] * k)) for i in range(3)) + (255,)


def build_ground():
    variants = terrain_variants()
    img = sheet(24, len(variants))
    for level, pictures in enumerate(variants):
        for mask in range(1, 16):
            tile = new(T, T)
            for x in range(T):
                for y in range(T):
                    d = edge_distance(mask, x, y)
                    if level > 0 and mask != 15:
                        d += INSET
                    if d > 0:
                        continue
                    c = pictures[0].getpixel((x, y))
                    if mask != 15:
                        if level == 0 and d > -3:
                            c = shade(c, 0.9)  # wet sand
                        elif level > 0 and d > -1.1:
                            c = shade(c, 0.82)  # rim
                        elif level > 0 and d > -2.2:
                            c = shade(c, 1.06)
                    tile.putpixel((x, y), c)
            paste(img, tile, mask, level)
        for v, picture in enumerate(pictures):
            paste(img, picture, 16 + v, level)
    img.save(os.path.join(OUT, "ground.png"))


def build_foam():
    """Foam line and see-through shallows on the water side of every coast."""
    img = sheet(16, 1)
    bands = [(1.3, (240, 250, 252, 245)), (2.2, (178, 228, 238, 185)),
             (4.0, (128, 206, 226, 125)), (6.0, (112, 192, 222, 65))]
    for mask in range(1, 15):
        for x in range(T):
            for y in range(T):
                d = edge_distance(mask, x, y)
                for limit, color in bands:
                    if 0 < d <= limit:
                        img.putpixel((mask * T + x, y), color)
                        break
    img.save(os.path.join(OUT, "foam.png"))


def build_water():
    img = sheet(4, 17)
    for f in range(4):
        paste(img, water_tile(WATER_SHALLOW, f, 0), f, 0)
        deep = water_tile(WATER_DEEP, f, 1)
        for mask in range(16):
            tile = new(T, T)
            for x in range(T):
                for y in range(T):
                    d = edge_distance(mask, x, y)
                    if mask and d <= 2.5:
                        r, g, b, _ = deep.getpixel((x, y))
                        tile.putpixel((x, y), (r, g, b, 255 if d <= 0 else 120))
            paste(img, tile, f, 1 + mask)
    img.save(os.path.join(OUT, "water.png"))


# ------------------------------------------------------------------ M11: walk-over ground decoration
def build_decor():
    """8 variants per row. Row order matches tiles.json "decor": sand, stone, desert, forest, grass, snow, swamp, mountain."""
    img = sheet(8, 8)
    shell = [hexc("f7efe0"), hexc("e0a890")]
    for row in range(8):
        for v in range(8):
            rng = random.Random(1600 + row * 8 + v)
            tile = new(T, T)
            x, y = rng.randrange(3, 10), rng.randrange(5, 11)

            def tuft(dark, light):
                for dx, h in ((0, 3), (2, 5), (4, 3)):
                    for k in range(h):
                        put(tile, x + dx, y + 3 - k, light if k == h - 1 else dark)

            def pebbles(c, hi):
                for dx, dy in ((0, 0), (4, 2)):
                    rect(tile, x + dx, y + dy, x + dx + 1, y + dy + 1, c)
                    put(tile, x + dx, y + dy, hi)

            def cap(c):
                rect(tile, x + 1, y + 1, x + 2, y + 3, shell[0])
                rect(tile, x, y, x + 3, y + 1, c)

            def twig(c):
                for k in range(6):
                    put(tile, x + k, y + k // 2, c)
                put(tile, x + 3, y - 1, c)

            if row == 0:
                (lambda: pebbles(SAND[3], SAND[2]))() if v % 2 else (rect(tile, x, y, x + 2, y + 1, shell[v % 4 // 2]), put(tile, x + 1, y - 1, shell[0]))
            elif row == 1:
                pebbles(ROCK[0], ROCK[2])
            elif row == 2:
                tuft(hexc("8a7a3a"), hexc("c0a850")) if v % 3 else twig(shell[0])
            elif row == 3:
                cap(BERRY[0] if v % 2 else WOOD[2]) if v < 3 else twig(TRUNK[1]) if v < 5 else tuft(FOREST_FLOOR[3], FOREST_FLOOR[2])
            elif row == 4:
                if v < 5:
                    tuft(GRASS[3], GRASS[2])
                elif v < 7:
                    for k, (dx, dy) in enumerate(((0, 0), (4, 1), (2, 3))):
                        put(tile, x + dx, y + dy, FLOWERS[(v + k) % 4])
                        put(tile, x + dx, y + dy + 1, GRASS[3])
                else:
                    pebbles(ROCK[1], ROCK[3])
            elif row == 6:
                tuft(hexc("2e3a1c"), hexc("8a9c50")) if v % 3 else twig(hexc("3a2c1c"))
            elif row == 7:
                pebbles(MOUNTAIN[1], MOUNTAIN[2]) if v % 3 else tuft(hexc("5a6a3c"), hexc("9aa868"))
            else:
                if v % 2:
                    ellipse(tile, x + 2, y + 1, 3.5, 1.6, SNOW[1])
                    ellipse(tile, x + 2, y, 3, 1.2, SNOW[2])
                else:
                    tuft(hexc("7a8a9a"), SNOW[2])
            paste(img, tile, v, row)
    img.save(os.path.join(OUT, "decor.png"))


# ------------------------------------------------------------------ M11: detailed foliage, rocks, UI
def ramp(*h):
    return [hexc(x) for x in h]


LEAVES = {  # darkest -> highlight
    "oak": ramp("1f4a2a", "2f6b2c", "4a8c30", "74ad38", "a8d04c"),
    "autumn": ramp("4a1c1c", "7a2a1e", "a84222", "d0682a", "f09a3c"),
    "blossom": ramp("4e2444", "7a3658", "a84e68", "d0727a", "f0a08c"),
    "pine": ramp("123830", "1c5236", "2a7038", "44923a", "76b848"),
}


def canopy(body, lobes, pal, seed, leaf=2):
    """Rounded leaf masses, lit from the top left, built from many small leaf clumps."""
    rng = random.Random(seed)
    for cx, cy, r in lobes:
        disc(body, cx, cy, r, pal[1])
    for cx, cy, r in sorted(lobes, key=lambda l: l[1]):
        disc(body, cx, cy + 1, r - 0.5, pal[0])  # shade under each mass
        disc(body, cx - 0.5, cy - 0.5, r - 1, pal[1])
        clumps = []
        for _ in range(int(r * r * 0.9)):
            a, d = rng.random() * math.tau, math.sqrt(rng.random()) * (r - 0.6)
            clumps.append((round(cx + math.cos(a) * d), round(cy + math.sin(a) * d)))
        for x, y in sorted(clumps, key=lambda p: p[1]):
            light = ((cx - x) * 0.55 + (cy - y) * 0.85) / r + rng.uniform(-0.2, 0.2)
            i = 4 if light > 0.62 else 3 if light > 0.22 else 2 if light > -0.3 else 1
            for k in range(leaf):
                put(body, x + k, y, pal[i])
            put(body, x, y - 1, pal[min(4, i + (light > 0))])
            put(body, x + leaf - 1, y + 1, pal[max(0, i - 2)])


def bush(v, berries):
    body = new(T, T)
    canopy(body, [(8, 8, 5), (5, 10.5, 3.5), (11, 10.5, 3.5)], LEAVES["pine" if v else "oak"], 800 + v, 1)
    if berries:
        for x, y in ((5, 7), (9, 5), (11, 9), (7, 11), (3, 10)):
            rect(body, x, y, x + 1, y + 1, BERRY[0])
            put(body, x, y, BERRY[1])
    shadow = new(T, T)
    ellipse(shadow, 8, 14, 6.5, 1.6, SHADOW)
    return composite(shadow, outline(body, hexc("182418")), body)


def grass_tile(v, flowers=False):
    base, dark, light, deep = GRASS
    rng = random.Random(300 + v + (50 if flowers else 0))
    img = new(T, T)
    rect(img, 0, 0, T - 1, T - 1, base)
    for color, n in ((dark, 5), (light, 4)):  # short blade pairs, calmer than single-pixel noise
        for _ in range(n):
            x, y = rng.randrange(1, 14), rng.randrange(1, 15)
            put(img, x, y, color)
            put(img, x + 1, y - 1, color)
    if v in (1, 3):
        x, y = rng.randrange(3, 11), rng.randrange(5, 13)
        for dx, dy in ((0, 0), (1, 1), (2, 1), (3, 0), (2, -1)):
            put(img, x + dx, y + dy, deep if dy > 0 else light)
    if flowers:
        x, y = rng.randrange(3, 11), rng.randrange(3, 11)
        for ox, oy in ((0, 0), (3, 3)):
            petal = rng.choice(FLOWERS)
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                put(img, x + ox + dx, y + oy + dy, petal)
            put(img, x + ox, y + oy, FLOWER_CENTER)
    return img


# ------------------------------------------------------------------ M11: UI (wood, brass, dark inlay)
WOODUI = ramp("24140e", "4a2a18", "7a4a26", "a86c34", "d29a50")
BRASS = ramp("8a5a18", "e0a830", "ffe48a")


def wood_frame(w, h, inner, wood=WOODUI, studs=True):
    img = new(w, h)
    for i, c in enumerate((wood[0], wood[4], wood[3], wood[2], wood[0])):
        rect(img, i, i, w - 1 - i, h - 1 - i, c)
    rect(img, 5, 5, w - 6, h - 6, inner)
    rect(img, 5, 5, w - 6, 5, hexc("150e14"))
    for x in (0, w - 1):
        for y in (0, h - 1):
            put(img, x, y, (0, 0, 0, 0))
    if studs:
        for x in (1, w - 4):
            for y in (1, h - 4):
                rect(img, x, y, x + 2, y + 2, BRASS[0])
                rect(img, x, y, x + 1, y + 1, BRASS[1])
                put(img, x, y, BRASS[2])
    return img


def build_ui():
    wood_frame(24, 24, hexc("2e2028", 242)).save(os.path.join(OUT, "ui_panel.png"))
    slot = wood_frame(22, 22, hexc("3a2a2a"), studs=False)
    slot.save(os.path.join(OUT, "ui_slot.png"))
    wood_frame(24, 24, WOODUI[1], studs=False).save(os.path.join(OUT, "ui_button.png"))
    lit = [WOODUI[0], BRASS[2], BRASS[1], BRASS[0]]
    wood_frame(24, 24, WOODUI[2], lit + [BRASS[2]]).save(os.path.join(OUT, "ui_button_focus.png"))


def build_title(picture, path):
    """480x270 title scene: meadow, winding path and pond, framed by forest.
    `picture(rng, r)` returns a tree, rock or bush image (see tools/import_assets.py)."""
    w, h = 480, 270
    img = new(w, h)
    rng = random.Random(77)
    grass = [grass_tile(v) for v in range(5)] + [grass_tile(12, True)]
    for y in range(0, h, T):
        for x in range(0, w, T):
            img.alpha_composite(rng.choice(grass), (x, y))
    path_at = lambda y: 240 + math.sin(y / 38.0) * 46
    for y in range(0, h, 5):
        for k in range(-3, 4):
            x = path_at(y) + k * 7 + (y % 10) / 2 + rng.randrange(-1, 2)
            ellipse(img, x, y + 1, 4, 3, hexc("a8906c"))
            ellipse(img, x - 0.5, y, 3, 2, rng.choice(ramp("e8d8b4", "d8c49c", "cbb48e")))
    for rx, c in ((70, "5a7a34"), (66, "c8b070"), (62, "3d86d0")):
        ellipse(img, 400, 236, rx, rx * 0.55, hexc(c))
    for _ in range(26):
        x, y = rng.randrange(360, 440), rng.randrange(215, 258)
        rect(img, x, y, x + rng.randrange(3, 9), y, hexc("8cc8f0"))
    spots = []
    for row, y in enumerate(range(-6, 270, 36)):
        for x in range(-12 + (row % 2) * 22, 480, 44):
            px, py = x + rng.randrange(-6, 7), y + rng.randrange(-5, 6)
            edge = px < 110 or px > 335 or py < 25
            pond = ((px + 16 - 400) / 82) ** 2 + ((py + 26 - 236) / 56) ** 2 < 1
            if edge and not pond and abs(px + 16 - path_at(py + 28)) > 34:
                spots.append((py, px))
    for py, px in sorted(spots):
        art = picture(rng, rng.random())
        # (px, py) is the top left of a 32 px box; bigger art keeps the same foot position
        img.alpha_composite(art, (max(0, px + 16 - art.width // 2), max(0, py + 31 - art.height)))
    img.save(path)


if __name__ == "__main__":
    build_ground()
    build_foam()
    build_water()
    build_objects()
    build_player()
    build_enemy()
    build_animals()
    build_icons()
    build_ui()
    build_decor()
    build_particles()
    build_props()
    build_water_props()
    build_structures()
    build_hazards()
    build_creatures()
    build_camp()
    build_buildings()
    print("Art written to", os.path.abspath(OUT))
