#!/usr/bin/env python3
"""
Roadmap 1.7: swaps script-drawn art for art cut from more free CraftPix packs.

Usage (from the repo root):   python tools/import_art_17.py path/to/assets.zip
(or a folder that holds the pack zips). Requires Pillow. Safe to re-run.

Run it last: generate_art.py, import_assets.py, generate_underground.py, then this.
Everything it writes goes to assets/art/pack/ (CraftPix licence, see CREDITS.md). The
script-drawn sheets in assets/art/ are only read. icons.png and decor.png in pack/ are
patched in place; only the cells listed here change.
"""
import io
import os
import re
import sys
import zipfile

from PIL import Image

ART = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "art")
OUT = os.path.join(ART, "pack")

HUNT, ICONS, FARM, DUNGEON, HOME, CRYSTALS = "789196", "994534", "200380", "218281", "654184", "106469"
INK = (29, 22, 38, 255)


# --- Reading and small helpers ------------------------------------------------

def read_packs(source):
    """{(pack number, path inside the pack): image} for every PNG in every pack zip."""
    found = {}

    def scan(archive, pack):
        for path in archive.namelist():
            name = path.split("/")[-1]
            if "__MACOSX" in path or name.startswith("._"):
                continue
            number = re.search(r"craftpix-net-(\d+)", name)
            if name.lower().endswith(".zip"):
                scan(zipfile.ZipFile(io.BytesIO(archive.read(path))), number.group(1) if number else pack)
            elif name.lower().endswith(".png"):
                found[(pack, path)] = Image.open(io.BytesIO(archive.read(path))).convert("RGBA")

    if os.path.isdir(source):
        for name in sorted(os.listdir(source)):
            number = re.search(r"craftpix-net-(\d+).*\.zip$", name)
            if number:
                scan(zipfile.ZipFile(os.path.join(source, name)), number.group(1))
    else:
        scan(zipfile.ZipFile(source), "")
    return found


class Packs:
    def __init__(self, source):
        self.images = read_packs(source)

    def __call__(self, pack, ending):
        for (number, path), image in self.images.items():
            if number == pack and ("/" + path).endswith("/" + ending):
                return image
        raise KeyError("pack %s has no %s" % (pack, ending))

    def icon(self, number):
        return self(ICONS, "Separately/Icon%d_1.png" % number)


def new(w, h):
    return Image.new("RGBA", (w, h), (0, 0, 0, 0))


def trimmed(image):
    return image.crop(image.getbbox())


def cut(image, x, y, w, h):
    return image.crop((x, y, x + w, y + h))


def fit(art, w, h):
    """Trims, then shrinks only if needed, keeping hard pixel edges."""
    art = trimmed(art)
    scale = min(1.0, w / art.width, h / art.height)
    if scale < 1.0:
        art = art.resize((max(1, round(art.width * scale)), max(1, round(art.height * scale))), Image.NEAREST)
    return art


def place(dst, art, x, y, w, h, bottom=True):
    """Centres art in the box; its foot sits on the box's bottom edge unless bottom=False."""
    art = fit(art, w, h)
    dy = h - art.height if bottom else (h - art.height) // 2
    dst.alpha_composite(art, (x + (w - art.width) // 2, y + dy))


def rows(image, *spans):
    """Joins horizontal slices: shortens a tall picture without squashing its pixels."""
    out = new(image.width, sum(b - a for a, b in spans))
    y = 0
    for a, b in spans:
        out.paste(image.crop((0, a, image.width, b)), (0, y))
        y += b - a
    return out


def recolour(image, colour, pick=lambda r, g, b: True, keep_dark=55):
    """Repaints the picked pixels in one colour, keeping their light and shade and the outline."""
    out = image.copy()
    chosen = []
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = out.getpixel((x, y))
            light = 0.3 * r + 0.59 * g + 0.11 * b
            if a and light > keep_dark and pick(r, g, b):
                chosen.append((x, y, light, a))
    if chosen:
        middle = sorted(c[2] for c in chosen)[len(chosen) // 2]
        for x, y, light, a in chosen:
            k = light / middle
            out.putpixel((x, y), tuple(min(255, int(c * k)) for c in colour) + (a,))
    return out


def bluish(r, g, b):
    """The packs' metal is blue-grey; hafts and hilts are warm."""
    return b >= r


# --- Animals ------------------------------------------------------------------

def animal_sheet(idle, walk, cell=32):
    """One row, facing right: idle, idle (look), then six walk frames.
    All frames share one box, so the legs move and the body does not jitter."""
    frames = [idle.crop((x, 96, x + 32, 128)) for x in (0, 64)]
    count = walk.width // 32
    frames += [walk.crop((i * 32, 96, i * 32 + 32, 128)) for i in (j % count for j in range(6))]
    boxes = [f.getbbox() for f in frames]
    bottom = max(b[3] for b in boxes)
    sheet = new(cell * len(frames), cell)
    for i, frame in enumerate(frames):
        sheet.alpha_composite(frame.crop((0, 0, 32, bottom)), (i * cell, cell - bottom))
    return sheet


def build_animals(packs):
    def load(animal, action):
        return packs(HUNT, "With_Shadow/%s/%s_%s_with_shadow.png" % (animal, animal, action))

    animal_sheet(load("Boar", "Idle"), load("Boar", "Walk")).save(os.path.join(OUT, "boar.png"))
    animal_sheet(load("Hare", "Idle"), load("Hare", "Walk")).save(os.path.join(OUT, "hare.png"))
    # there is no wolf in the packs: the fox, repainted grey
    orange = lambda r, g, b: r > b + 20
    wolf = [recolour(load("Fox", a), (108, 116, 138), orange, keep_dark=40) for a in ("Idle", "walk")]
    animal_sheet(*wolf).save(os.path.join(OUT, "wolf.png"))


# --- Things on the ground -----------------------------------------------------

def red_mushroom(packs):
    return cut(packs(HOME, "PNG/exterior.png"), 56, 470, 15, 17)


def brown_mushroom(packs):
    return cut(packs(FARM, "Supplies.png"), 144, 208, 16, 16)


def build_props(packs):
    sheet = Image.open(os.path.join(ART, "props.png")).convert("RGBA")  # chests stay as they are
    sheet.paste(new(32, 16), (0, 0))
    place(sheet, red_mushroom(packs), 0, 0, 16, 16)
    supplies = packs(FARM, "Supplies.png")
    brown = new(16, 16)
    brown.alpha_composite(trimmed(cut(supplies, 160, 208, 16, 16)), (1, 4))
    brown.alpha_composite(trimmed(brown_mushroom(packs)), (5, 3))
    place(sheet, brown, 16, 0, 16, 16)
    sheet.save(os.path.join(OUT, "props.png"))


def flames(packs):
    """Two frames of the fire trap's flame, without its soft glow (which washes out in game)."""
    trap = packs(DUNGEON, "PNG/fire_trap.png")
    out = []
    for x in (340, 388):
        flame = cut(trap, x, 20, 24, 29)
        flame.putalpha(flame.getchannel("A").point(lambda a: 255 if a >= 200 else 0))
        out.append(trimmed(flame))
    return out


def build_structures(packs):
    """The cave mouth: the home pack's boulders heaped round its dark stone archway."""
    sheet = Image.open(os.path.join(ART, "structures.png")).convert("RGBA")  # the wreck stays
    exterior = packs(HOME, "PNG/exterior.png")
    big = trimmed(cut(exterior, 3, 653, 49, 56))
    small = trimmed(cut(exterior, 8, 724, 32, 34))
    mouth = cut(packs(HOME, "PNG/walls_floor.png"), 87, 99, 18, 26)
    for y in range(mouth.height):      # keep only the dark inside, not the brick frame
        for x in range(mouth.width):
            r, g, b, a = mouth.getpixel((x, y))
            if a and (b > r + 8 or r + g + b > 260):
                mouth.putpixel((x, y), (0, 0, 0, 0))
    cave = new(96, 96)
    cave.alpha_composite(big, (8, 96 - big.height - 4))
    cave.alpha_composite(big.transpose(Image.FLIP_LEFT_RIGHT), (96 - big.width - 8, 96 - big.height - 4))
    cave.alpha_composite(big, ((96 - big.width) // 2, 24))
    hole = trimmed(mouth)
    hole = hole.resize((hole.width * 3 // 2, hole.height * 5 // 4), Image.NEAREST)
    cave.alpha_composite(hole, ((96 - hole.width) // 2, 96 - hole.height - 4))
    cave.alpha_composite(small, (1, 96 - small.height - 1))
    cave.alpha_composite(small.transpose(Image.FLIP_LEFT_RIGHT), (96 - small.width - 1, 96 - small.height - 1))
    sheet.paste(new(96, 96), (0, 0))
    sheet.alpha_composite(cave, (0, 0))
    sheet.save(os.path.join(OUT, "structures.png"))


# --- Underground --------------------------------------------------------------

def rock_texture(packs):
    """16x16 of the big boulder's face, shaded for underground."""
    face = cut(packs(HOME, "PNG/exterior.png"), 20, 668, 16, 16).convert("RGB")
    out = new(16, 16)
    for y in range(16):
        for x in range(16):
            r, g, b = face.getpixel((x, y))
            light = (0.3 * r + 0.59 * g + 0.11 * b) / 255.0
            out.putpixel((x, y), (int(128 * light), int(108 * light), int(150 * light), 255))
    return out


def rock_wall(texture, seed):
    """Fills the 16px tile at (4, 2..23): a lit top face over a darker front face."""
    img = new(24, 24)
    top = texture
    if seed % 2:
        top = top.transpose(Image.FLIP_LEFT_RIGHT)
    if seed % 3 == 2:
        top = top.transpose(Image.FLIP_TOP_BOTTOM)
    img.paste(top, (4, 2))
    front = texture.crop((0, 8, 16, 14)).point(lambda v: int(v * 0.5))
    front.putalpha(255)
    img.paste(front, (4, 18))
    for x in range(4, 20):
        img.putpixel((x, 18), INK)
    return img


def furnace_frames(packs):
    """The furnace's shape, built in the home pack's stonework, with the fire trap's flame."""
    bricks = cut(packs(HOME, "PNG/walls_floor.png"), 8, 100, 16, 16)
    drawn = Image.open(os.path.join(ART, "cave.png")).convert("RGBA")
    frames = []
    for i, flame in enumerate(flames(packs)):
        img = drawn.crop((192 + i * 24, 0, 216 + i * 24, 24))
        for y in range(24):
            for x in range(24):
                r, g, b, a = img.getpixel((x, y))
                light = 0.3 * r + 0.59 * g + 0.11 * b
                if not a or light < 50 or (8 <= x <= 15 and 14 <= y <= 21):
                    continue  # empty, outline or the mouth
                br, bg, bb, _ = bricks.getpixel((x % 16, y % 16))
                k = max(0.7, min(1.4, light / 115.0))
                img.putpixel((x, y), (min(255, int(br * k)), min(255, int(bg * k)), min(255, int(bb * k)), a))
        fire = fit(flame, 6, 7)
        img.alpha_composite(fire, ((24 - fire.width) // 2, 21 - fire.height))
        frames.append(img)
    return frames


ORE_CRYSTALS = {3: "Red", 4: "Black", 5: "White", 6: "Yellow"}  # copper, coal, iron, gold


def build_cave(packs):
    sheet = Image.open(os.path.join(ART, "cave.png")).convert("RGBA")  # ladder and torch stay
    texture = rock_texture(packs)

    def put(col, img):
        sheet.paste(img, (col * 24, 0))

    for col in range(3):
        put(col, rock_wall(texture, col))
    for col, colour in ORE_CRYSTALS.items():
        img = rock_wall(texture, col)
        crystal = fit(packs(CRYSTALS, "PNG/Assets/%s_crystal4.png" % colour), 11, 11)
        small = fit(crystal, 8, 8)
        img.alpha_composite(small, (11, 2))
        img.alpha_composite(crystal, (4, 7))
        img.alpha_composite(small.transpose(Image.FLIP_LEFT_RIGHT), (12, 11))
        put(col, img)
    for i, frame in enumerate(furnace_frames(packs)):
        put(8 + i, frame)
    sheet.save(os.path.join(OUT, "cave.png"))


# --- Building pieces ----------------------------------------------------------

def plank_texture(packs):
    """A 16x16 patch of floor boards from the home pack's wooden platform."""
    return cut(packs(HOME, "PNG/Interior.png"), 10, 23, 16, 16)


def build_floor(packs):
    plank_texture(packs).save(os.path.join(OUT, "floor.png"))


def wood_ramp(packs):
    """The pack's wood colours, darkest first."""
    image = packs(HOME, "PNG/Interior.png")
    colours = set()
    for x, y, w, h in ((10, 23, 24, 32), (68, 84, 40, 48), (116, 176, 40, 24)):
        for r, g, b, a in cut(image, x, y, w, h).getdata():
            if a == 255 and r > g > b * 0.8 and r > 60:
                colours.add((r, g, b))
    return sorted(colours, key=lambda c: 0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2])


def woodgrain(sheet, ramp, box=None):
    """Repaints the script-drawn timber in the pack's wood colours, with a little grain.
    Shapes, plank seams and outlines stay."""
    left, top, right, bottom = box or (0, 0) + sheet.size
    for y in range(top, bottom):
        for x in range(left, right):
            r, g, b, a = sheet.getpixel((x, y))
            light = 0.3 * r + 0.59 * g + 0.11 * b
            if not a or light < 45 or (r > 200 and g > 150 and b < 110):
                continue  # empty, the outline or a brass knob
            grain = ((x * 7 + (y // 3) * 5) % 11 == 0) * -18 + ((x * 5 + (y // 2) * 3) % 13 == 0) * 14
            level = max(0.0, min(1.0, (light + grain - 55) / 120.0))
            sheet.putpixel((x, y), ramp[round(level * (len(ramp) - 1))] + (a,))
    return sheet


def build_walls(packs):
    sheet = Image.open(os.path.join(ART, "walls.png")).convert("RGBA")
    woodgrain(sheet, wood_ramp(packs)).save(os.path.join(OUT, "walls.png"))


def door_art(packs):
    """(shut, open): the arched wooden door and the dark doorway, 16 px wide."""
    walls = packs(HOME, "PNG/walls_floor.png")
    shut = rows(cut(walls, 119, 97, 16, 28), (0, 16), (22, 28))
    doors = packs(HOME, "Tiled_files/Doors_windows_animation.png")
    opened = rows(cut(doors, 8, 97, 16, 26), (0, 16), (22, 26))  # without the rubble below
    for y in range(opened.height):  # leave a doorway you can see the floor through
        for x in range(opened.width):
            r, g, b, a = opened.getpixel((x, y))
            if a and r < 60 and g < 55 and 3 <= x <= 12 and y >= 6:
                opened.putpixel((x, y), (0, 0, 0, 0))
    wooden = lambda door: recolour(door, (128, 82, 60), lambda r, g, b: b > r, keep_dark=45)
    return wooden(shut), wooden(opened)


def bed_art(packs):
    bed = trimmed(cut(packs(HOME, "PNG/Interior.png"), 52, 0, 24, 37))
    # headboard, pillow, blanket, footboard
    return rows(bed, (0, 4), (10, 17), (21, 28), (bed.height - 5, bed.height))


def build_furniture(packs):
    sheet = Image.open(os.path.join(ART, "furniture.png")).convert("RGBA")  # chest, side doors
    shut, opened = door_art(packs)
    for col, art in ((0, shut), (1, opened), (4, bed_art(packs))):
        sheet.paste(new(24, 24), (col * 24, 0))
        place(sheet, art, col * 24, 0, 24, 24)
    woodgrain(sheet, wood_ramp(packs), (48, 0, 96, 24))  # thin north-south doors match the walls
    sheet.save(os.path.join(OUT, "furniture.png"))


# --- Ground decoration --------------------------------------------------------

def build_decor(packs):
    decor = Image.open(os.path.join(OUT, "decor.png")).convert("RGBA")
    grass = packs(HOME, "PNG/ground_grass_details.png")
    tufts = [cut(grass, x, y, 14, 14) for x, y in ((60, 144), (216, 180), (64, 202), (192, 240))]
    stones = [cut(packs(HOME, "PNG/exterior.png"), x, y, w, h) for x, y, w, h in ((186, 408, 16, 14), (184, 438, 16, 12))]

    def put(col, row, art, box=14):
        decor.paste(new(16, 16), (col * 16, row * 16))
        place(decor, art, col * 16 + (16 - box) // 2, row * 16 + (16 - box) // 2, box, box, bottom=False)

    # rows: 0 sand, 1 stone, 2 desert, 3 forest, 4 grass, 5 snow, 6 swamp, 7 mountain
    tints = {2: (176, 134, 62), 4: None, 5: (150, 168, 190), 6: (78, 98, 46), 7: (128, 140, 96)}
    cells = {2: (1, 2, 4, 5, 7), 4: (0, 1, 2, 4), 5: (0, 2, 4, 6), 6: (2, 5, 7), 7: (0, 3, 6)}
    for row, cols in cells.items():
        for i, col in enumerate(cols):
            art = tufts[i % len(tufts)]
            if tints[row]:
                art = recolour(art, tints[row], keep_dark=0)
            put(col, row, art)
    for row, cols, tint in ((1, (1, 2, 3, 4, 5, 6, 7), (132, 132, 150)), (7, (1, 5, 7), (138, 128, 122))):
        for i, col in enumerate(cols):
            put(col, row, recolour(stones[i % 2], tint, keep_dark=40), box=7)
    for col, art in ((0, brown_mushroom(packs)), (1, red_mushroom(packs)), (2, brown_mushroom(packs))):
        put(col, 3, art, box=8)
    decor.save(os.path.join(OUT, "decor.png"))


# --- Item icons ---------------------------------------------------------------

STEEL, STONE, WOOD = (150, 208, 228), (158, 160, 180), (176, 124, 76)
COPPER, GOLD = (224, 122, 60), (242, 190, 52)


def sword(packs):
    return trimmed(cut(packs(DUNGEON, "PNG/supplies_objects.png"), 64, 512, 16, 24))


def axe(packs):
    """The rack's double-headed axe, with a shorter haft so it fits an icon."""
    art = trimmed(cut(packs(DUNGEON, "PNG/supplies_objects.png"), 63, 530, 17, 32))
    if art.height > 16:
        art = rows(art, (0, 12), (art.height - 4, art.height))
    return art


def icon_art(packs):
    """{icons.png column: picture}. Columns not listed keep what they have."""
    pick = packs.icon(53)
    blade, hatchet = sword(packs), axe(packs)

    def metal(art, colour):
        return recolour(art, colour, bluish, keep_dark=45)

    def crystal(name):
        return packs(CRYSTALS, "PNG/Assets/%s_crystal4.png" % name)

    shut, _ = door_art(packs)
    art = {
        9: metal(hatchet, STONE), 25: metal(hatchet, STEEL), 68: metal(hatchet, COPPER),
        10: metal(pick, STONE), 26: metal(pick, STEEL), 67: metal(pick, COPPER), 70: metal(pick, GOLD),
        48: recolour(blade, WOOD, keep_dark=45), 49: metal(blade, STONE), 50: metal(blade, STEEL),
        69: metal(blade, COPPER), 71: metal(blade, GOLD), 59: recolour(blade, GOLD, keep_dark=45),
        20: red_mushroom(packs), 21: packs.icon(119),
        24: packs(CRYSTALS, "PNG/Assets/White_crystal3.png"), 61: crystal("Red"), 62: crystal("Black"),
        63: crystal("Yellow"), 54: recolour(packs.icon(40), STEEL, keep_dark=45),
        56: recolour(packs.icon(105), (104, 200, 104), keep_dark=45), 58: packs.icon(91),
        43: Image.open(os.path.join(OUT, "walls.png")).crop((10 * 24 + 4, 8, 10 * 24 + 20, 24)),
        44: shut, 45: plank_texture(packs), 46: bed_art(packs), 72: furnace_frames(packs)[0],
    }
    return art


def build_icons(packs):
    icons = Image.open(os.path.join(OUT, "icons.png")).convert("RGBA")
    for col, art in icon_art(packs).items():
        icons.paste(new(16, 16), (col * 16, 0))
        place(icons, art, col * 16, 0, 16, 16, bottom=False)
    icons.save(os.path.join(OUT, "icons.png"))


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    packs = Packs(sys.argv[1])
    for build in (build_animals, build_props, build_structures, build_cave,
                  build_floor, build_walls, build_furniture, build_decor, build_icons):
        build(packs)
    print("1.7 art written to", os.path.abspath(OUT))


if __name__ == "__main__":
    main()
