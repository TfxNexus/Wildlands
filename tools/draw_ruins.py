"""Works the ruins over: assets/art/pack/landmarks.png, six pictures of 112 px, from the plain ones
in tools/masters/ruins.png (free CraftPix pack, see CREDITS.md).

Usage (from the project folder):   python tools/draw_ruins.py      Requires Pillow.

Joints, chips and cracks are cut into the stone, each with a lit lower edge, so that you see
single blocks; light and dark sides are set further apart, and every part gets a dark line
around it, like the well and the mine head. The shapes stay as they are (data/places.json).
"""
import math
import os

from PIL import Image

from draw_holes import mix, noise, rnd

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SIZE = 112
INK = (30, 20, 26)
WHITE, DARK = (255, 250, 232), (30, 18, 30)
# for each ruin: size of its blocks (0: it has joints already), how much more contrast, joint strength
KINDS = [((9, 6), 1.35, 0.42), ((0, 0), 1.2, 0), ((0, 0), 2.0, 0), ((0, 0), 1.25, 0), ((7, 5), 1.25, 0.35), ((0, 0), 1.35, 0)]


def light(c):
    return c[0] * 0.3 + c[1] * 0.59 + c[2] * 0.11


def is_plant(c):
    return c[1] > c[0] + 8 and c[1] > c[2] + 8


def joint(x, y, wide, high, seed):
    """0 on a joint between two blocks, 1 right below or right of it, 2 elsewhere."""
    row = math.floor((y + 1.2 * (noise(x / 7, y / 9, seed) - 0.5) * 2) / high)
    part = (y + 1.2 * (noise(x / 7, y / 9, seed) - 0.5) * 2) / high - row
    along = (x + (row % 2) * wide / 2 + rnd(row, seed) * 4) / wide
    beside = along - math.floor(along)
    if rnd(math.floor(along), row, seed) > 0.80:        # some blocks have no joint
        return 2
    if part * high < 1 or beside * wide < 1:
        return 0
    return 1 if part * high < 2 or beside * wide < 2 else 2


def work(img, kind, seed):
    (wide, high), contrast, strength = KINDS[kind]
    p = img.load()
    solid = {(x, y) for x in range(SIZE) for y in range(SIZE) if p[x, y][3] > 200}
    stone = {q for q in solid if not is_plant(p[q])}
    if not stone:
        return img
    middle = sum(light(p[q]) for q in stone) / len(stone)
    out = img.copy()
    o = out.load()
    for x, y in stone:
        c = p[x, y][:3]
        b = light(c)
        much = (b - middle) / 255 * (contrast - 1) * 2.4
        c = mix(c, WHITE if much > 0 else DARK, min(0.4, abs(much)))
        inside = all((x + a, y + b_) in solid for a, b_ in ((1, 0), (-1, 0), (0, 1), (0, -1)))
        if wide and inside and b > 60:
            at = joint(x, y, wide, high, seed)
            c = mix(c, DARK, strength) if at == 0 else mix(c, WHITE, strength * 0.42) if at == 1 else c
        grain = noise(x / 2.1, y / 1.7, seed + 9)       # weathered
        if inside:
            c = mix(c, DARK, 0.16) if grain < 0.24 else mix(c, WHITE, 0.14) if grain > 0.79 else c
        above, below = (x, y - 1) in solid, (x, y + 1) in solid
        if inside and (x, y - 2) not in solid or (inside and (x - 2, y) not in solid):
            c = mix(c, WHITE, 0.26)
        elif inside and ((x, y + 2) not in solid or (x + 2, y) not in solid):
            c = mix(c, DARK, 0.24)
        if not inside:
            c = mix(c, INK, 0.82)
        o[x, y] = tuple(c) + (255,)
    for x, y in solid - stone:                           # leaves throw a little shade on the stone
        if (x + 1, y + 1) in stone:
            o[x + 1, y + 1] = mix(o[x + 1, y + 1], DARK, 0.4) + (255,)
    return out


def main():
    sheet = Image.open(os.path.join(ROOT, "tools", "masters", "ruins.png")).convert("RGBA")
    for kind in range(6):
        box = (kind * SIZE, 0, kind * SIZE + SIZE, SIZE)
        sheet.paste(work(sheet.crop(box), kind, 40 + kind), box)
    sheet.save(os.path.join(ROOT, "assets", "art", "pack", "landmarks.png"))
    print("ruins", sheet.size)


if __name__ == "__main__":
    main()
