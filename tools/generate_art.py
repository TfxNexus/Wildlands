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


def build_terrain():
    img = sheet(8, 8)
    for v in range(4):
        paste(img, biome_tile(*SNOW, 1000 + v), v, 6)
        paste(img, biome_tile(*DESERT, 1100 + v), v, 7)
    for f in range(4):
        paste(img, water_tile(WATER_SHALLOW, f, 0), f, 0)
        paste(img, water_tile(WATER_DEEP, f, 1), f, 1)
    for v in range(4):
        paste(img, sand_tile(v), v, 2)
        paste(img, forest_floor_tile(v), v, 4)
        paste(img, stone_floor_tile(v), v, 5)
    for v in range(5):
        paste(img, grass_tile(v), v, 3)
    for v in range(3):
        paste(img, grass_tile(v + 10, flowers=True), 5 + v, 3)
    img.save(os.path.join(OUT, "terrain.png"))
    return img


# ------------------------------------------------------------------ shore overlay (256 tiles)
# index bits: 0=N 1=E 2=S 3=W (land on that side), 4=NE 5=SE 6=SW 7=NW (land only on that diagonal)
def foam_side(side):
    """Foam strip along one side of a water tile (land is on `side`)."""
    img = new(T, T)
    for d in range(4):  # d = distance from land
        for k in range(T):
            if d == 0:
                c = FOAM[0] if (k % 5) != 2 else FOAM[1]
            elif d == 1:
                c = FOAM[1] if (k + 1) % 4 != 0 else None
            elif d == 2:
                c = (*FOAM[2][:3], 200) if k % 3 == 0 else None
            else:
                c = (*FOAM[2][:3], 110) if k % 6 == 1 else None
            if c is None:
                continue
            x, y = {"N": (k, d), "S": (k, T - 1 - d), "W": (d, k), "E": (T - 1 - d, k)}[side]
            put(img, x, y, c)
    return img


def foam_corner(corner):
    img = new(T, T)
    pts = [(0, 0, 0), (1, 0, 0), (0, 1, 0), (2, 0, 1), (0, 2, 1), (1, 1, 1), (3, 0, 2), (0, 3, 2), (2, 1, 2), (1, 2, 2)]
    for dx, dy, lvl in pts:
        c = FOAM[lvl]
        if lvl == 2:
            c = (*c[:3], 190)
        x = {"NE": T - 1 - dx, "SE": T - 1 - dx, "SW": dx, "NW": dx}[corner]
        y = {"NE": dy, "NW": dy, "SE": T - 1 - dy, "SW": T - 1 - dy}[corner]
        put(img, x, y, c)
    return img


def build_shore():
    sides = ["N", "E", "S", "W"]
    corners = ["NE", "SE", "SW", "NW"]
    side_imgs = {s: foam_side(s) for s in sides}
    corner_imgs = {c: foam_corner(c) for c in corners}
    img = sheet(16, 16)
    for idx in range(256):
        tile = new(T, T)
        for i, s in enumerate(sides):
            if idx & (1 << i):
                tile.alpha_composite(side_imgs[s])
        for i, c in enumerate(corners):
            if idx & (1 << (4 + i)):
                tile.alpha_composite(corner_imgs[c])
        paste(img, tile, idx % 16, idx // 16)
    img.save(os.path.join(OUT, "shore.png"))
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


def rabbit(v):
    fur, shade, white = hexc("c9a889"), hexc("a3826a"), hexc("f7f0e6")
    body = new(T, T)
    lift = v  # second frame is mid-hop
    ellipse(body, 7, 11 - lift, 4.2, 3.0, fur)
    ellipse(body, 11, 9 - lift, 2.6, 2.4, fur)
    rect(body, 10, 4 - lift, 10, 7 - lift, fur)
    rect(body, 12, 4 - lift, 12, 7 - lift, shade)
    disc(body, 3, 10 - lift, 1.4, white)
    rect(body, 5, 13 - lift, 6, 13, shade)
    rect(body, 9, 13 - lift, 10, 13, shade)
    put(body, 12, 9 - lift, OUTLINE)
    shadow = new(T, T)
    ellipse(shadow, 8, 14, 5.5, 1.4, SHADOW)
    return composite(shadow, outline(body), body)


def build_animals():
    img = sheet(2, 1)
    for v in range(2):
        paste(img, rabbit(v), v, 0)
    img.save(os.path.join(OUT, "animals.png"))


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


def hide_icon():
    body = new(T, T)
    rect(body, 4, 4, 11, 12, hexc("a3826a"))
    for x, y in ((2, 3), (12, 3), (2, 11), (12, 11)):
        rect(body, x, y, x + 1, y + 2, hexc("a3826a"))
    rect(body, 6, 6, 9, 10, hexc("c9a889"))
    return outline(body)


def rope_icon():
    body = new(T, T)
    for cy in (6, 8, 10):
        ellipse(body, 8, cy, 5.5, 3, hexc("b8925a"))
        ellipse(body, 8, cy - 1, 5.5, 2.4, hexc("e0c08a"))
    ellipse(body, 8, 5, 2.4, 1.2, hexc("7a5a30"))
    return outline(body)


def raft_icon():
    body = new(T, T)
    for x in (2, 5, 8, 11):
        shaded(body, x, 9, x + 2, 13, WOOD[0], WOOD[2], WOOD[3])
    rect(body, 7, 1, 7, 9, WOOD[3])
    for k in range(6):
        rect(body, 8, 2 + k, 8 + k, 2 + k, hexc("f4efe6"))
    return outline(body)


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


def slime(v):
    body = new(T, T)
    cy, rx, ry = (10, 6.5, 5.2) if v == 0 else (11, 7.4, 4.2)  # tall / squashed bounce frames
    ellipse(body, 8, cy, rx, ry, SLIME[0])
    ellipse(body, 8, cy + 2, rx - 1, ry - 2.2, SLIME[1])  # darker belly
    ellipse(body, 8, cy - 1, rx - 1.5, ry - 2.6, SLIME[0])
    for (x, y) in [(5, cy - 3), (6, cy - 3), (5, cy - 2)]:
        put(body, x, y, SLIME[2])  # shine
    for ex in (6, 10):
        put(body, ex, cy - 1, hexc("ffffff")); put(body, ex, cy, hexc("ffffff"))
        put(body, ex + 1 if ex == 6 else ex, cy, SLIME[3])
    shadow = new(T, T)
    ellipse(shadow, 8, 14, 7, 1.6, SHADOW)
    return composite(shadow, outline(body, hexc("2a1650")), body)


def build_enemy():
    img = sheet(2, 1)
    for v in range(2):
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


def player_frame(direction, frame):
    body = new(T, T)
    step = {0: 0, 1: -1, 2: 0, 3: 1}[frame]  # -1 = left foot lifted, 1 = right foot lifted
    bob = -1 if frame in (1, 3) else 0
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
        arm_l = 1 if step == 1 else 0
        arm_r = 1 if step == -1 else 0
        shaded(body, 4, top + 8 + arm_l, 4, top + 10 + arm_l, TUNIC[1])
        shaded(body, 11, top + 8 + arm_r, 11, top + 10 + arm_r, TUNIC[1])
        put(body, 4, top + 11 + arm_l, SKIN[0]); put(body, 11, top + 11 + arm_r, SKIN[0])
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
        arm = step  # arm swings opposite to leg
        shaded(body, 7 - arm, top + 8, 8 - arm, top + 10, TUNIC[1], TUNIC[2], TUNIC[1])
        put(body, 8 - arm, top + 11, SKIN[0])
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
    shadow = new(T, T)
    ellipse(shadow, 8, 14.3, 5.2, 1.5, SHADOW)
    return composite(shadow, outline(body), body)


def build_player():
    img = sheet(4, 3)
    for row, d in enumerate(["down", "up", "side"]):
        for f in range(4):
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


def build_icons():
    img = sheet(20, 1)
    for i, ic in enumerate([
        wood_icon(), stone_icon(), berries_icon(),
        heart("full"), heart("half"), heart("empty"),
        drumstick("full"), drumstick("half"), drumstick("empty"),
        axe_icon(), pickaxe_icon(), campfire_icon(),
        meat_icon(), fish_icon(), rod_icon(),
        fiber_icon(), resin_icon(), hide_icon(), rope_icon(), raft_icon(),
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


# ------------------------------------------------------------------ M11: ground transitions
# edges.png: one 16x16 block of 256 tiles per terrain, using the same neighbour mask as shore.png.
# Block order is the priority: a later terrain spills over an earlier one (tiles.json "edge").
def edge_sources():
    return [stone_floor_tile(0), biome_tile(*DESERT, 1100), forest_floor_tile(0), grass_tile(0), biome_tile(*SNOW, 1000)]


def fringe_depths(seed):
    """Ragged but repeatable depth (2 to 6 px) along one tile side."""
    rng = random.Random(seed)
    depths = [3]
    for _ in range(T - 2):
        depths.append(max(2, min(6, depths[-1] + rng.choice([-1, -1, 0, 1, 1]))))
    return depths + [3]


def build_edges():
    sources = edge_sources()
    img = new(16 * T, 16 * T * len(sources))
    for block, src in enumerate(sources):
        depths = [fringe_depths(1200 + block * 4 + i) for i in range(4)]  # N E S W
        for idx in range(256):
            inside = set()
            for x in range(T):
                for y in range(T):
                    dist = [y, T - 1 - x, T - 1 - y, x]
                    along = [x, y, x, y]
                    sides = any(idx & (1 << i) and dist[i] < depths[i][along[i]] for i in range(4))
                    corners = [(T - 1 - x, y), (T - 1 - x, T - 1 - y), (x, T - 1 - y), (x, y)]  # NE SE SW NW
                    corner = any(idx & (16 << i) and math.hypot(*corners[i]) < 4.2 for i in range(4))
                    if sides or corner:
                        inside.add((x, y))
            tile = new(T, T)
            for x, y in inside:
                r, g, b, a = src.getpixel((x, y))
                rim = any(0 <= x + dx < T and 0 <= y + dy < T and (x + dx, y + dy) not in inside
                          for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
                k = 0.82 if rim else 1.0
                tile.putpixel((x, y), (int(r * k), int(g * k), int(b * k), a))
            img.alpha_composite(tile, ((idx % 16) * T, (block * 16 + idx // 16) * T))
    img.save(os.path.join(OUT, "edges.png"))


# ------------------------------------------------------------------ M11: large objects (32x32 cells)
BIG = 32


def build_large_objects():
    img = sheet(4, 3, BIG)
    for v in range(4):
        for row, make in enumerate((big_tree, big_snow_tree, big_boulder)):
            paste(img, make(v), v, row, BIG)
    img.save(os.path.join(OUT, "objects_large.png"))


# ------------------------------------------------------------------ M11: walk-over ground decoration
def build_decor():
    """8 variants per row. Row order matches tiles.json "decor": sand, stone, desert, forest, grass, snow."""
    img = sheet(8, 6)
    shell = [hexc("f7efe0"), hexc("e0a890")]
    for row in range(6):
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


def big_trunk(body):
    for y in range(18, 30):
        half = 2 + max(0, y - 26)
        rect(body, 16 - half, y, 15 + half, y, TRUNK[0])
        put(body, 16 - half, y, TRUNK[2])
        rect(body, 15, y, 15 + half, y, TRUNK[1])
    for x, y in ((11, 30), (13, 30), (18, 30), (21, 30), (15, 22), (14, 25), (16, 27)):
        put(body, x, y, TRUNK[1])


def big_tree(v):
    body = new(BIG, BIG)
    big_trunk(body)
    kind = ("oak", "autumn", "pine", "oak")[v]
    pal = LEAVES[kind]
    canopy(body, [(16, 9, 8), (9, 14, 7), (23, 14, 7), (16, 17, 7.5)], pal, 1300 + v)
    rng = random.Random(1350 + v)
    if v == 3:  # apples
        for x, y in ((10, 10), (18, 7), (22, 14), (13, 17), (19, 19), (7, 15), (15, 12)):
            rect(body, x, y, x + 1, y + 1, BERRY[0])
            put(body, x, y, BERRY[1])
            put(body, x + 1, y + 2, pal[0])
    shadow = new(BIG, BIG)
    ellipse(shadow, 16, 29, 12, 2.6, SHADOW)
    return composite(shadow, outline(body, hexc("182418")), body)


def big_snow_tree(v):
    body = new(BIG, BIG)
    big_trunk(body)
    lobes = [(16, 9, 8), (10, 15, 6.5), (22, 15, 6.5), (16, 18, 6.5)]
    canopy(body, lobes, LEAVES["pine"], 1400 + v)
    rng = random.Random(1450 + v)
    for cx, cy, r in lobes:  # snow caps resting on each leaf mass
        for _ in range(int(r * 1.6)):
            x, y = cx + rng.uniform(-r, r) * 0.7, cy - r * 0.55 + rng.uniform(-1.5, 2)
            disc(body, x, y + 0.8, 1.5, SNOW[1])
            disc(body, x - 0.3, y, 1.2, SNOW[2])
    shadow = new(BIG, BIG)
    ellipse(shadow, 16, 29, 12, 2.6, SHADOW)
    return composite(shadow, outline(body, hexc("182830")), body)


def big_boulder(v):
    stone = [ramp("4e4448", "776a66", "a2948a", "c6baa8", "e6dcc8"),
             ramp("3c4054", "5c6278", "838ba0", "adb6c6", "dce2ea")][v % 2]
    rng = random.Random(1500 + v)
    body = new(BIG, BIG)
    blocks = [
        [(16, 17, 8, 9), (9, 23, 5, 5), (22, 23, 6, 5), (15, 25, 5, 4)],
        [(12, 20, 7, 7), (22, 23, 6, 5), (15, 26, 4, 3)],
        [(17, 19, 9, 8), (8, 24, 4, 4), (23, 26, 4, 3)],
        [(15, 21, 9, 6), (22, 18, 5, 5), (9, 25, 4, 3)],
    ][v]
    for cx, cy, rx, ry in blocks:
        m = new(BIG, BIG)
        ellipse(m, cx, cy, rx, ry, stone[2])
        for y in range(BIG):
            for x in range(BIG):
                if m.getpixel((x, y))[3]:
                    nx, ny = (x - cx) / rx, (y - cy) / ry
                    i = 1 if ny > 0.45 or nx > 0.6 else 4 if ny < -0.55 and nx < 0.3 else 3 if ny < -0.1 else 2
                    put(m, x, y, stone[i])
        body.alpha_composite(outline(m, stone[0]))
        x, y = cx + rng.randrange(-2, 3), cy - ry + 2
        for _ in range(int(ry)):
            put(body, x, y, stone[1])
            put(body, x + 1, y, stone[3])
            x += rng.choice([-1, 0, 0, 1])
            y += 1
    if v >= 2:
        for _ in range(30):
            x, y = rng.randrange(8, 25), rng.randrange(11, 18)
            if body.getpixel((x, y))[3] == 255:
                put(body, x, y, rng.choice(MOSS))
    shadow = new(BIG, BIG)
    ellipse(shadow, 16, 28.5, 13, 3, SHADOW)
    return composite(shadow, outline(body, hexc("23232f")), body)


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


def build_title():
    """480x270 title scene: meadow, winding path and pond, framed by forest."""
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
    for y in range(-8, 270, 22):
        for x in range(-12, 480, 26):
            px, py = x + rng.randrange(-7, 8), y + rng.randrange(-5, 6)
            edge = px < 110 or px > 335 or py < 25
            pond = ((px + 16 - 400) / 82) ** 2 + ((py + 26 - 236) / 56) ** 2 < 1
            if edge and not pond and abs(px + 16 - path_at(py + 28)) > 34:
                spots.append((py, px))
    for py, px in sorted(spots):
        r = rng.random()
        art = big_boulder(rng.randrange(4)) if r < 0.08 else bush(rng.randrange(2), r < 0.14) if r < 0.22 else big_tree(rng.choice([0, 0, 0, 1, 2, 3]))
        img.alpha_composite(art, (max(0, px), max(0, py)))
    img.save(os.path.join(OUT, "title_bg.png"))


if __name__ == "__main__":
    build_terrain()
    build_shore()
    build_objects()
    build_player()
    build_enemy()
    build_animals()
    build_icons()
    build_ui()
    build_edges()
    build_large_objects()
    build_decor()
    build_title()
    print("Art written to", os.path.abspath(OUT))
