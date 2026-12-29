"""Takes the painted patch of grass, sand, snow or mud from under trees, plants, ruins and the
cave mouth and puts a see-through shadow there, so they fit any ground (D-093).

Usage (from the project folder):   python tools/clear_ground.py      Requires Pillow.
Run it after every script that writes trees.png, plants.png, landmarks.png or structures.png.
Running it twice changes nothing: the colours of the patches are gone after the first time.
"""
import os

from PIL import Image

PACK = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "art", "pack")
RIM, CORE = (13, 10, 31, 41), (13, 10, 31, 84)      # the two steps of contact_shadow.gd
# the patch itself, then its darker parts and specks
GROUNDS = [("72934f", ["557142"]), ("a3b1b6", ["818c92", "cadcde"]), ("9bacb2", ["7f8e97"]),
           ("ab8758", ["8e6a4b", "c2a162"]), ("55423e", ["433332", "614d47"])]
GRASS = {(0x53, 0x88, 0x4d), (0x21, 0x45, 0x2c), (0x3a, 0x6b, 0x42), (0x6a, 0x9e, 0x4f), (0x87, 0xb7, 0x58)}  # round the cave mouth
ROCK = [(74, 64, 66, 255), (52, 43, 46, 255)]
DEEP = 17      # px from the bottom of a cell where the ground of a tree or plant can be


def rgb(text):
    return tuple(int(text[i:i + 2], 16) for i in (0, 2, 4))


def patch_of(cell, top):
    """The pixels of the patch: from its main colour on through its other colours."""
    size = cell.width
    found = {}
    for main, others in GROUNDS:
        colours = {rgb(c) for c in [main] + others}
        seeds = [(x, y) for y in range(top, size) for x in range(size)
                 if cell.getpixel((x, y))[3] > 200 and cell.getpixel((x, y))[:3] == rgb(main)]
        if len(seeds) < 12:
            continue
        todo = list(seeds)
        seen = set(seeds)
        while todo:
            x, y = todo.pop()
            found[x, y] = cell.getpixel((x, y))[:3] == rgb(others[0])
            for n in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if n not in seen and top <= n[1] < size and 0 <= n[0] < size and cell.getpixel(n)[3] > 200 and cell.getpixel(n)[:3] in colours:
                    seen.add(n)
                    todo.append(n)
    return found


def island(cell, start):
    """The pixels joined to this one, up to four."""
    found = [start]
    for x, y in found:
        for n in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if len(found) < 4 and n not in found and 0 <= n[0] < cell.width and 0 <= n[1] < cell.width and cell.getpixel(n)[3]:
                found.append(n)
    return found


def standing(cell):
    """A tree or plant: one oval shadow as wide as the patch was."""
    patch = patch_of(cell, cell.width - DEEP)
    if not patch:
        return False
    xs, ys = [p[0] for p in patch], [p[1] for p in patch]
    for p in patch:
        cell.putpixel(p, (0, 0, 0, 0))
    for y in range(cell.width - DEEP - 6, cell.width):   # specks that lay beside it
        for x in range(cell.width):
            r, g, b, a = cell.getpixel((x, y))
            if a and (len(island(cell, (x, y))) < 4 or (cell.width == 48 and r > 120 and r > g + 10 > b)):
                for p in island(cell, (x, y)) if len(island(cell, (x, y))) < 4 else [(x, y)]:
                    cell.putpixel(p, (0, 0, 0, 0))
    left, right, top, low = min(xs) + 1, max(xs) + 1, min(ys) + 2, max(ys)
    for x in range(left, right + 1):
        for y in range(top, low + 1):
            far = ((x + 0.5 - (left + right + 1) / 2) / ((right - left + 1) / 2)) ** 2 + ((y + 0.5 - (top + low + 1) / 2) / ((low - top + 1) / 2)) ** 2
            if far <= 1 and x < cell.width and cell.getpixel((x, y))[3] == 0:
                cell.putpixel((x, y), CORE if far <= 0.55 else RIM)
    return True


def lying(cell):
    """Ruins: only what was in the shade stays dark."""
    patch = patch_of(cell, 0)
    for p, dark in patch.items():
        cell.putpixel(p, CORE if dark else (0, 0, 0, 0))
    # a thin rim around the stones, where the grass met them
    size = cell.width
    for (x, y), dark in patch.items():
        if not dark and any(0 <= n[0] < size and 0 <= n[1] < size and cell.getpixel(n)[3] > 200 for n in ((x, y - 1), (x - 1, y))):
            cell.putpixel((x, y), RIM)
    return bool(patch)


def mouth(cell):
    """The cave mouth: rock goes on down to one level where grass hid its foot."""
    size = cell.width
    grass = {(x, y) for x in range(size) for y in range(size) if cell.getpixel((x, y))[3] and cell.getpixel((x, y))[:3] in GRASS}
    if len(grass) < 50:
        return False
    for p in grass:
        cell.putpixel(p, (0, 0, 0, 0))
    stone = {(x, y) for x in range(size) for y in range(size) if cell.getpixel((x, y))[3]}
    for x, y in sorted(grass):
        left = any((x - i, y) in stone for i in range(1, 7))
        right = any((x + i, y) in stone for i in range(1, 7))
        above = any((x, y - i) in stone for i in range(1, 5))
        if y < size - 3 and above and (left or right) or (left and right):
            cell.putpixel((x, y), ROCK[1] if y >= size - 5 else ROCK[0])
    solid = {(x, y) for x in range(size) for y in range(size) if cell.getpixel((x, y))[3]}
    for x, y in solid:                               # single teeth at the bottom go
        if y > size - 14 and (x - 1, y) not in solid and (x + 1, y) not in solid:
            cell.putpixel((x, y), (0, 0, 0, 0))
    for x in range(size):
        for y in range(size - 14, size):
            far = ((x + 0.5 - 49) / 47) ** 2 + ((y + 0.5 - (size - 7)) / 7) ** 2
            if far <= 1 and cell.getpixel((x, y))[3] == 0:
                cell.putpixel((x, y), CORE if far <= 0.8 else RIM)
    return True


def main():
    for name, size, way in (("trees", 64, standing), ("plants", 48, standing), ("landmarks", 112, lying), ("structures", 96, mouth)):
        path = os.path.join(PACK, name + ".png")
        sheet = Image.open(path).convert("RGBA")
        changed = 0
        for y in range(0, sheet.height, size):
            for x in range(0, sheet.width, size):
                cell = sheet.crop((x, y, x + size, y + size))
                if way(cell):
                    sheet.paste(cell, (x, y))
                    changed += 1
        if changed:
            sheet.save(path)
        print(name, changed, "changed")


if __name__ == "__main__":
    main()
