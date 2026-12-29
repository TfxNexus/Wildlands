"""Draws the grounds you only get by digging and laying (original art): rows 10 to 16 of
assets/art/ground.png (dirt, clay, mud, gravel, ice, white clay, blue clay), with the same ragged edges as the others,
and the icons of the natural grounds as blocks in tools/icons/.
Run it after import_pixel_crawler.py and before build_icons.py:   python tools/draw_soils.py"""
import json
import os
import random

from PIL import Image

from generate_art import OUT, T, terrain_rows
from recolour import MASTERS, ROOT, paint

FIRST = 9            # rows above ours: the eight natural grounds and the cave floor
with open(os.path.join(ROOT, "data", "materials.json"), encoding="utf-8") as f:
    SOILS = [m for m in json.load(f)["families"] if m["id"] == "soil"][0]["materials"]


def rgb(text):
    return tuple(int(text[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


def mix(a, b, share):
    return tuple(round(a[i] * (1 - share) + b[i] * share) for i in range(3)) + (255,)


class Tile:
    """A 16 px picture that joins up with itself on all sides."""
    def __init__(self, colour, seed):
        self.img = Image.new("RGBA", (T, T), colour)
        self.rng = random.Random(seed)

    def put(self, x, y, colour):
        self.img.putpixel((x % T, y % T), colour)

    def spot(self):
        return self.rng.randrange(T), self.rng.randrange(T)


def dirt(v):
    dark, shade, base, light, bright = (rgb(c) for c in SOILS["dirt"])
    t = Tile(base, 3000 + v)
    for _ in range(13):                         # crumbs: light above, shade below
        x, y = t.spot()
        t.put(x, y, mix(base, light, 0.55))
        t.put(x + 1, y, mix(base, light, 0.35))
        t.put(x + t.rng.randrange(2), y + 1, mix(base, shade, 0.7))
    for _ in range(v % 3):                      # a small stone
        x, y = t.spot()
        for dx, dy, c in ((0, 0, bright), (1, 0, light), (0, 1, light), (1, 1, shade), (0, 2, shade)):
            t.put(x + dx, y + dy, c)
    return t.img


def clay(v, kind="clay", seed=3100):
    dark, shade, base, light, bright = (rgb(c) for c in SOILS[kind])
    t = Tile(mix(base, light, 0.35), seed + v)
    for _ in range(4):                          # smooth smears
        x, y = t.spot()
        for k in range(t.rng.randrange(3, 7)):
            t.put(x + k, y, mix(base, light, 0.7))
            t.put(x + k, y + 1, mix(base, light, 0.1))
    if v % 2:                                   # a drying crack
        x, y = t.spot()
        for k in range(6):
            t.put(x, y, mix(base, shade, 0.75))
            t.put(x, y + 1, mix(base, light, 0.65))
            x += 1
            y += t.rng.choice((-1, 0, 0, 1))
    return t.img


def mud(v):
    dark, shade, base, light, bright = (rgb(c) for c in SOILS["mud"])
    t = Tile(base, 3200 + v)
    for _ in range(5):
        x, y = t.spot()
        for k in range(t.rng.randrange(2, 6)):
            t.put(x + k, y, mix(base, shade, 0.8))
    for _ in range(2 + v % 2):                  # wet spots that catch the light
        x, y = t.spot()
        for k in range(4):
            t.put(x + k, y, mix(shade, dark, 0.3))
            t.put(x + k, y + 1, shade)
        t.put(x + 1, y, bright)
        t.put(x + 2, y, light)
    return t.img


def gravel(v):
    dark, shade, base, light, bright = (rgb(c) for c in SOILS["gravel"])
    t = Tile(mix(shade, base, 0.45), 3300 + v)
    taken = set()
    for _ in range(60):                         # rounded pebbles, never on top of each other
        x, y = t.spot()
        wide = t.rng.choice((2, 2, 3))
        area = {((x + i) % T, (y + j) % T) for i in range(-1, wide + 1) for j in range(-1, 3)}
        if area & taken:
            continue
        taken |= {((x + i) % T, (y + j) % T) for i in range(wide) for j in range(2)}
        tone = t.rng.choice((base, light, mix(base, light, 0.5), mix(base, rgb("8a7868"), 0.6)))
        for k in range(wide):
            t.put(x + k, y, mix(tone, bright, 0.35 if k < wide - 1 else 0.0))
            t.put(x + k, y + 1, tone)
            t.put(x + k, y + 2, mix(shade, dark, 0.45))
    return t.img


def ice(v):
    dark, shade, base, light, bright = (rgb(c) for c in SOILS["ice"])
    t = Tile(mix(base, light, 0.55), 3400 + v)
    for _ in range(2):                          # slanting shine
        x, y = t.spot()
        for k in range(t.rng.randrange(4, 8)):
            t.put(x + k, y - k, light)
            t.put(x + k + 1, y - k, bright if k % 5 else light)
    if v % 2 == 0:                              # a hair crack
        x, y = t.spot()
        for k in range(5):
            t.put(x, y, mix(base, shade, 0.35))
            x += t.rng.choice((0, 1))
            y += 1
    return t.img


def white_clay(v):
    return clay(v, "white_clay", 3500)


def blue_clay(v):
    return clay(v, "blue_clay", 3600)


# natural grounds as blocks: the colours of the top, and of the sides if they differ
BLOCKS = {"grass": (["567c30", "74963c", "8aab48", "a6c456", "c4dc74"], "dirt"),
          "forest": (["385a28", "4b7032", "5c843a", "759c42", "90b454"], "dirt"),
          "swamp": (["363c24", "4a5234", "5a6440", "6e7a4c", "88945e"], "mud"),
          "desert": (["8c5c2a", "b07e3c", "dcae62", "eec880", "fae2ac"], None),
          "rock": (["4a4440", "665e58", "8c8478", "a39b8e", "c4bcae"], None),
          "stone": (["3a3d4e", "565a6c", "767a8c", "9095a8", "b8bccc"], None)}


# their rows in ground.png, counted from 1: "terrain" in data/tiles.json
TERRAIN = {"sand": 1, "stone": 2, "desert": 3, "forest": 4, "grass": 5, "snow": 6, "swamp": 7, "rock": 8,
           "dirt": 10, "clay": 11, "mud": 12, "gravel": 13, "ice": 14, "white_clay": 15, "blue_clay": 16}


def block(top, sides):
    plain = Image.open(os.path.join(MASTERS, "block_sand.png" if sides is None and top[2] == "dcae62" else "block.png")).convert("RGBA")
    if sides is None:
        return paint(plain, top)
    img = paint(plain, SOILS[sides])
    rng = random.Random(top[0])
    greens = [rgb(c) for c in top]
    for x in range(1, 15):
        edge = 4 + min(x, 15 - x) // 2          # where the top ends
        hang = edge + rng.choice((1, 2, 2, 3))  # blades hang over the side
        for y in range(16):
            r, g, b, a = plain.getpixel((x, y))
            if a and r == g == b and y <= hang:
                img.putpixel((x, y), greens[(3 if (x * 3 + y * 5) % 7 < 2 else 2) if y < edge else 1 if x < 8 else 0])
    return img


def like_ground(img, terrain, sheet):
    """The top of a block gets the brightness and tint of the ground it becomes; the sides follow halfway."""
    x, y = 16 * T, (terrain - 1) * T
    tile = [p for p in sheet.crop((x, y, x + T, y + T)).get_flattened_data()]
    face = [p for p in img.crop((5, 3, 11, 7)).get_flattened_data() if p[3] > 200]
    ratio = [sum(p[i] for p in tile) / len(tile) / (sum(p[i] for p in face) / len(face)) for i in range(3)]
    out = img.copy()
    for x in range(16):
        edge = 4 + min(x, 15 - x) // 2
        for y in range(16):
            p = img.getpixel((x, y))
            if p[3]:
                out.putpixel((x, y), tuple(min(255, round(p[i] * ratio[i] ** (1 if y < edge else 0.5))) for i in range(3)) + (p[3],))
    return out


if __name__ == "__main__":
    path = os.path.join(OUT, "ground.png")
    old = Image.open(path).convert("RGBA").crop((0, 0, 56 * T, FIRST * T))
    plain = Image.open(os.path.join(MASTERS, "cave_floor.png")).convert("RGBA")   # free Pixel Crawler pack
    old.paste(terrain_rows([[plain.crop((v * T, 0, v * T + T, T)) for v in range(8)]], FIRST - 1), (0, (FIRST - 1) * T))
    ours = terrain_rows([[make(v) for v in range(8)] for make in (dirt, clay, mud, gravel, ice, white_clay, blue_clay)], FIRST)
    done = Image.new("RGBA", (old.width, old.height + ours.height))
    done.paste(old, (0, 0))
    done.paste(ours, (0, old.height))
    done.save(path)
    for name, (top, sides) in BLOCKS.items():
        like_ground(block(top, sides), TERRAIN[name], done).save(os.path.join(ROOT, "tools", "icons", name + "_block.png"))
    for name in ("dirt", "clay", "mud", "gravel", "ice", "snow", "sand", "white_clay", "blue_clay"):
        own = os.path.join(MASTERS, "block_%s.png" % name.split("_")[-1])
        plain = Image.open(own if os.path.exists(own) else os.path.join(MASTERS, "block.png")).convert("RGBA")
        like_ground(paint(plain, SOILS[name]), TERRAIN[name], done).save(os.path.join(ROOT, "tools", "icons", name + "_block.png"))
    print("7 grounds and %d blocks" % len(TERRAIN))
