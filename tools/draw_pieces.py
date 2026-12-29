"""Windows, fences, gates and pillars for every wood, stone and brick, doors for stone and brick
houses, and stone floors, so each material is one matching set. All original.
Colours come from data/materials.json, shapes of the wall from draw_walls.py.

Usage (from the project folder):   python tools/draw_pieces.py      Requires Pillow.
Run it after draw_houses.py and draw_depth.py, and before build_icons.py.

24 px cells where the tile is the 16 px square at (4, 8); one row per material, in the order of
walls.png:
  windows.png   16 columns, the neighbour masks of walls.png (1 north, 2 east, 4 south, 8 west)
  fences.png    16 columns, the same masks
  halfwalls.png 16 columns, the same masks, cells of 24 x 34
  gates.png     east-west shut and open, north-south shut and open
  pillars.png   one column
  low_walls.png       walls and doors that are lowered while you are in the room behind them.
  doors.png and pack/floor.png get rows for stone below those for wood.
"""
import os

from PIL import Image

import draw_depth as depth
import draw_houses as houses
import draw_sets as sets
import draw_walls as walls
from draw_walls import E, FACE, FOOT, INK, LEFT, N, RIGHT, S, TOP, W

CELL = 24
ART = os.path.join(houses.ROOT, "assets", "art")
ICONS = os.path.join(houses.ROOT, "tools", "icons")
SETS = ["oak"] + houses.WOODS + houses.STONES + list(houses.BRICKS) + sets.MORE
GLASS = [walls.rgb(c) for c in ("1d3350", "2f5a86", "4c86b4", "7cb8d8", "b4e2f0", "f2fdff")]
IRON = [walls.rgb(c) for c in ("23242e", "4a5060", "8a92a4", "c4ccd8")]
BRASS = [walls.rgb(c) for c in ("8a5a1c", "f2c23a", "ffe9a0")]
SOFT = (18, 16, 30, 70)
LASH = [walls.rgb(c) for c in ("6b4c2a", "b08c50", "e0c688")]


def colours_of(name):
    if name == "oak":
        return list(houses.OAK)
    if name in sets.MORE:
        return list(sets.LIGHT_PARTS[name])
    if name in houses.WOODS:
        return houses.ramp("wood", name)
    if name in houses.BRICKS:
        return houses.ramp("fired", houses.BRICKS[name])
    return houses.ramp("stone", name)


def is_wood(name):
    return name == "oak" or name in houses.WOODS


def use(name):
    if name in sets.MORE:
        sets.use(name)
        return list(walls.WOOD)
    walls.WOOD[:] = colours_of(name)
    walls.face = houses.OAK_FACE if is_wood(name) else houses.brickwork if name in houses.BRICKS else houses.masonry
    walls.KIND = "wood" if is_wood(name) else "brick" if name in houses.BRICKS else "stone"
    return list(walls.WOOD)


class Cell:
    def __init__(self, picture=None, high=CELL):
        self.img = picture if picture else Image.new("RGBA", (CELL, high))
        self.high = self.img.height

    def dot(self, x, y, c):
        if 0 <= x < CELL and 0 <= y < self.high:
            self.img.putpixel((x, y), c)

    def box(self, x0, y0, x1, y1, c):
        for x in range(x0, x1 + 1):
            for y in range(y0, y1 + 1):
                self.dot(x, y, c)

    def solid(self, x, y):
        return 0 <= x < CELL and 0 <= y < self.high and self.img.getpixel((x, y))[3] > 200

    def outline(self, open_sides=0):
        """Ink all round, but not where the next tile carries on."""
        spots = [(x, y) for x in range(CELL) for y in range(self.high) if not self.solid(x, y)
                 and any(self.solid(x + a, y + b) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)))]
        for x, y in spots:
            if (x < 4 and open_sides & W) or (x > 19 and open_sides & E) or (y < 8 and open_sides & N):
                continue
            self.dot(x, y, INK)
        return self

    def shadow(self, x0, x1, y0=22, y1=23):
        """On the ground to the lower right."""
        for x in range(x0, x1 + 1):
            for y in range(y0, y1 + 1):
                if 0 <= x < CELL and 0 <= y < self.high and self.img.getpixel((x, y))[3] == 0:
                    self.dot(x, y, SOFT)
        return self


# --- Windows -----------------------------------------------------------------------------

def window(mask, c, wood, trim=None):
    trim = trim or c                  # shutters, sill and frame
    if mask & S:                      # you look down on a wall that runs towards you
        out = Cell(walls.wall(mask))
        for y in range(3, 14):        # lower than the wall, with the panes standing in the middle
            for x in range(LEFT, RIGHT + 1):
                out.dot(x, y, c[(5, 4, 3, 2, 2, 3, 3, 2)[x - LEFT]])
            out.dot(10, y, c[6]); out.dot(13, y, c[1])
            out.dot(11, y, GLASS[4 if y % 5 == 1 else 3]); out.dot(12, y, GLASS[2 if y % 5 == 1 else 1])
        for y in (3, 8, 13):
            for x in range(10, 14):
                out.dot(x, y, c[7 if x < 12 else 5])
        out.box(LEFT, 3, RIGHT, 3, c[1])
        out.box(LEFT, 14, RIGHT, 14, c[7])
        return out.img
    out = Cell(walls.wall(mask | E | W))
    for side, x0 in ((W, 4), (E, 16)):
        if not mask & side:           # the end of a wall has its post
            for y in range(FACE, FOOT + 1):
                for x in range(x0, x0 + 4):
                    out.dot(x, y, c[walls.post(x, y, x0)])
            out.box(3 if side == W else 20, TOP, 3 if side == W else 20, FOOT, INK)
    if wood:                          # shutters, open against the wall
        for x0 in (4, 17):
            for y in range(12, 25):
                for i in range(3):
                    edge = i == 0 or y in (12, 18, 24)
                    out.dot(x0 + i, y, trim[6 if edge else 5 if y % 2 else 2])
            out.box(x0, 25, x0 + 2, 25, trim[0])
        out.box(4, 11, 6, 11, trim[1]); out.box(17, 11, 19, 11, trim[1])
        out.dot(6, 18, IRON[2]); out.dot(17, 18, IRON[2])
    else:                             # cut stones round the opening
        for y in range(11, 26):
            for x, tone in ((6, 6), (17, 4)):
                out.dot(x, y, c[1 if y % 4 == 0 else tone])
        out.box(5, 9, 18, 11, c[5]); out.box(5, 9, 18, 9, c[7]); out.box(5, 11, 18, 11, c[2])
        for x in (8, 11, 14):
            out.box(x + (x > 11), 10, x + (x > 11), 11, c[2])
        out.box(10, 9, 13, 11, c[6]); out.box(10, 9, 13, 9, c[7])   # keystone
    frame = trim if wood else colours_of("oak")
    out.box(7, 11, 16, 25, INK)
    out.box(8, 12, 15, 24, frame[6])
    out.box(15, 13, 15, 24, frame[3]); out.box(8, 24, 15, 24, frame[3])
    for x in range(9, 15):
        for y in range(13, 24):
            tone = 3.4 - (y - 13) * 0.24
            glint = (x + y) in (23, 24, 33) or (x + y) == 34 and y > 18
            out.dot(x, y, GLASS[5 if (x + y) in (23, 33) else 4] if glint else GLASS[max(1, int(tone + 0.5))])
    out.box(9, 13, 14, 13, GLASS[0])  # the frame shades the panes
    out.box(11, 13, 11, 23, frame[6]); out.box(12, 13, 12, 23, frame[2])
    out.box(9, 18, 14, 18, frame[5]); out.dot(11, 18, frame[7])
    out.box(6, 25, 17, 25, trim[7]); out.box(6, 26, 17, 26, trim[4]); out.dot(17, 25, trim[5])   # sill
    out.box(7, 27, 17, 27, trim[0]); out.dot(5, 25, INK); out.dot(18, 25, INK); out.dot(5, 26, INK); out.dot(18, 26, INK)
    return out.img


# --- Fences ------------------------------------------------------------------------------

def stake(out, x, y0, y1, c, wide=4):
    """An upright post with a pointed, lit top."""
    tones = (6, 5, 4, 2) if wide == 4 else (6, 4, 2)
    for i in range(wide):
        out.box(x + i, y0 + (0 if 0 < i < wide - 1 else 1), x + i, y1, c[tones[i]])
    out.box(x + 1, y0, x + wide - 2, y0, c[7])
    out.dot(x + 1, y0 + 4, c[3]); out.dot(x + 1, y0 + 8, c[3]); out.dot(x + 2, y0 + 6, c[2])
    out.box(x, y1, x + wide - 1, y1, c[1])


def rail(out, x0, x1, y, c):
    """A round pole, 3 px thick."""
    for x in range(x0, x1 + 1):
        worn = walls.chance(x % 16 // 2, y) < 0.25
        out.dot(x, y, c[6 if worn else 7]); out.dot(x, y + 1, c[4 if worn else 5]); out.dot(x, y + 2, c[2])


def fence(mask, c, wood):
    out = Cell()
    if wood:
        if mask & N:
            out.box(10, 8, 12, 14, c[4]); out.box(10, 8, 10, 14, c[7]); out.box(12, 8, 12, 14, c[2])
        if mask & W:
            rail(out, 4, 10, 11, c); rail(out, 4, 10, 17, c)
        if mask & E:
            rail(out, 13, 19, 11, c); rail(out, 13, 19, 17, c)
        stake(out, 10, 9, 22, c)
        for y in (11, 17):
            if mask & (E | W):        # lashed with rope
                for x in range(10, 14):
                    out.dot(x, y + (x % 2), LASH[1 if x < 12 else 0]); out.dot(x, y + 2 - (x % 2), LASH[2 if x < 11 else 1 if x < 13 else 0])
        if mask & S:                  # towards you, over its front
            out.box(10, 14, 12, 23, c[4]); out.box(10, 14, 10, 23, c[7]); out.box(12, 14, 12, 23, c[2])
            out.box(10, 13, 12, 13, c[1]); out.dot(11, 17, c[3]); out.dot(11, 21, c[3])
        out.outline(mask)
        return out.shadow(14, 16, 22, 22).img if not mask & E else out.img
    x0, x1 = 4 if mask & W else LEFT, 19 if mask & E else RIGHT
    for x in range(x0, x1 + 1):       # a low wall with a cap
        for y in range(16, 24):
            course = walls.face(x, y - 16 + FACE) if y < 23 else 0
            out.dot(x, y, c[course])
        out.dot(x, 12, c[7]); out.dot(x, 13, c[6]); out.dot(x, 14, c[6 if (x * 3) % 7 else 5]); out.dot(x, 15, c[4])
        if x % 8 == 3:
            out.box(x, 13, x, 15, c[3])
    for part, y0, y1 in ((N, 8, 15), (S, 12, 23)):
        if mask & part:
            for y in range(y0, y1 + 1):
                for x in range(LEFT, RIGHT + 1):
                    tone = 7 if x == LEFT else 4 if x == RIGHT else 3 if y % 8 == 7 else 6 if (x * 3 + y * 5) % 11 else 5
                    out.dot(x, y, c[tone])
    if not mask & N:
        out.box(LEFT if mask & S else x0, 12, RIGHT if mask & S else x1, 12, c[7])
    return out.outline(mask).img


def leaf(out, x0, y0, x1, y1, c):
    """A gate of boards with a brace, seen from the front."""
    for x in range(x0, x1 + 1):
        tone = (6, 5, 3)[(x - x0) % 3]
        out.box(x, y0 + (x - x0) % 2, x, y1, c[tone])
    for y in (y0 + 2, y1 - 2):
        out.box(x0, y, x1, y, c[7]); out.box(x0, y + 1, x1, y + 1, c[2])
    steps = y1 - y0 - 6
    for i in range(steps + 1):
        x = x0 + 1 + round((x1 - x0 - 3) * i / max(1, steps))
        out.dot(x, y1 - 3 - i, c[7]); out.dot(x + 1, y1 - 3 - i, c[2])


def gate(column, c, wood, board=None):
    """The posts are of the material, the leaf of the wood, or of oak in stone."""
    out = Cell()
    board = board or (c if wood else colours_of("oak"))

    def post(x, y0, y1):
        if wood:
            stake(out, x, y0, y1, c, 3)
        else:
            for i, tone in enumerate((6, 5, 4, 2)):
                for y in range(y0 + 2, y1 + 1):
                    out.dot(x + i, y, c[1 if (y - y0) % 4 == 1 else tone])
            out.box(x - 1, y0, x + 4, y0, c[7]); out.box(x - 1, y0 + 1, x + 4, y0 + 1, c[4])
    wide = 3 if wood else 4
    if column < 2:                    # east-west
        if column == 0:
            leaf(out, 7, 11, 16, 21, board)
            out.dot(15, 15, BRASS[1]); out.dot(15, 16, BRASS[0]); out.box(7, 13, 8, 13, IRON[2]); out.box(7, 19, 8, 19, IRON[2])
        else:                         # swung towards you
            for y in range(13, 24):
                out.dot(7, y, board[7]); out.dot(8, y, board[5]); out.dot(9, y, board[2])
            out.box(7, 12, 9, 12, board[7]); out.dot(9, 17, BRASS[1])
        post(4, 8, 22); post(20 - wide, 8, 22)
    else:                             # north-south
        post(12 - wide // 2, 0, 7 if column == 2 else 9)
        if column == 2:
            out.box(10, 6, 13, 16, board[4]); out.box(10, 6, 10, 16, board[7]); out.box(13, 6, 13, 16, board[2])
            out.box(10, 9, 13, 9, IRON[2]); out.dot(12, 11, BRASS[1])
        else:
            leaf(out, 14, 3, 22, 13, board)
            out.dot(21, 8, BRASS[1])
        post(12 - wide // 2, 13 if column == 2 else 11, 22)
    out.outline(0)
    return out.img


# --- Pillars, doors, floors ------------------------------------------------------------------

def pillar(c, wood, brick):
    out = Cell(high=walls.HIGH)
    round_ = (4, 6, 7, 6, 5, 4, 2, 1)
    for x in range(8, 16):
        for y in range(5, 30):
            tone = round_[x - 8]
            if wood:
                if (x * 7 + y * 2) % 13 == 0 or (x == 12 and y % 6 < 3):
                    tone -= 1
                if y in (8, 9, 25, 26):    # carved rings
                    tone += 1 if y in (8, 25) else -2
            elif brick:
                if (y - 5) % 3 == 2 or (x + (y - 5) // 3 * 2) % 4 == 0:
                    tone = max(0, tone - 2)
            elif x in (10, 13):
                tone -= 2                  # flutes
            elif y in (13, 21):
                tone -= 1                  # where two drums meet
            out.dot(x, y, c[max(0, min(7, tone))])
    out.box(8, 5, 15, 5, c[1])             # shade under the capital
    for x0, x1, y, tone in ((5, 18, 1, 7), (5, 18, 2, 5), (6, 17, 3, 4), (7, 16, 4, 2), (7, 16, 29, 6), (6, 17, 30, 7), (6, 17, 31, 4), (6, 17, 32, 2)):
        out.box(x0, y, x1, y, c[tone])
        out.dot(x1, y, c[max(0, tone - 2)])
    for x in range(6, 18, 3):
        out.dot(x, 2, c[3])
    out.outline()
    return out.shadow(18, 21, 30, 33).img


def stone_door(column, c, oak_cell):
    """The oak door in a frame of stone."""
    stone = houses.in_wood(oak_cell, c)
    out = Cell(oak_cell.copy())
    for x in range(CELL):
        for y in range(out.high):
            if column < 2:
                frame = y <= 5 or x <= 6 or x >= 17
            else:
                frame = (y <= 6 or y >= 17) if column == 2 else (y <= 6 or y >= 17) and x <= 13
            if frame and oak_cell.getpixel((x, y))[3] > 200:
                tone = stone.getpixel((x, y))
                out.dot(x, y, tone)
                if column < 2 and y > 6 and x in (4, 5, 6, 17, 18, 19) and (y + (x > 12) * 2) % 4 == 0:
                    out.dot(x, y, c[1])
                elif column < 2 and 1 <= y <= 4 and x in (7, 10, 13, 16):
                    out.dot(x, y, c[2])
                elif column < 2 and 1 <= y <= 4 and x in (11, 12):
                    out.dot(x, y, c[7 if y < 3 else 6])       # keystone
    return out.img


def framed_door(column, frame, leaf, oak_cell):
    """The oak door with both in other colours."""
    out = houses.in_wood(oak_cell, leaf)
    around = houses.in_wood(oak_cell, frame)
    for x in range(CELL):
        for y in range(out.height):
            if (y <= 5 or x <= 6 or x >= 17) if column < 2 else (y <= 6 or y >= 17) and (column == 2 or x <= 13):
                out.putpixel((x, y), around.getpixel((x, y)))
    return out


def boards(c, seed):
    """64 px of floor boards that repeat every way: worn round at the edges, with grain, knots and nails."""
    out = Image.new("RGBA", (64, 64))
    r = walls.chance
    for row in range(8):
        cuts = sorted(((row * 23 + 5) % 64, (row * 23 + 5 + 26 + row * 5 % 13) % 64))
        for x in range(64):
            board = 0 if cuts[0] <= x < cuts[1] else 1
            start = cuts[0] if board == 0 else cuts[1]
            end = (cuts[1] if board == 0 else cuts[0]) - 1
            left, right = (x - start) % 64, (end - x) % 64
            base = 4.2 + (r(row, board, seed) - 0.5) * 1.5
            knot = (12 + int(r(row, board, 5) * 8), 3)
            for part in range(8):
                tone = base + (1.3, 0.4, 0, 0, 0, -0.2, -0.9, -3.4)[part]
                if left == 0:
                    tone = min(tone, base - 2.8)
                elif left == 1:
                    tone += 0.6
                elif right == 0:
                    tone -= 0.6
                if part not in (0, 7) and left > 1:
                    line = r(row, board, part, 11)
                    if line < 0.5 and r((x + int(line * 90)) % 64 // 6, row, part) < 0.42:
                        tone -= 0.8                          # grain
                    far = abs(left - knot[0]) / 1.6 + abs(part - knot[1])
                    if r(row, board, 8) < 0.45 and far <= 1.7:
                        tone = base - (2.2 if far < 0.8 else 1.1)
                if part in (2, 5) and (left == 3 or right == 2):
                    tone = 0.6                               # nails
                elif part in (1, 4) and (left == 3 or right == 2):
                    tone += 0.8
                out.putpixel((x, row * 8 + part), houses.between(c, max(0.3, min(6.8, tone))))
    return out


def slabs(c, seed):
    """64 px of cut slabs that repeat every way: rounded, with chips and a few cracks."""
    out = Image.new("RGBA", (64, 64))
    r = walls.chance
    rows = ((0, 16, (0, 24, 40)), (16, 12, (10, 30, 54)), (28, 20, (0, 20, 44)), (48, 16, (12, 28, 50)))
    for y0, tall, starts in rows:
        for i, start in enumerate(starts):
            end = starts[(i + 1) % len(starts)] + (64 if i == len(starts) - 1 else 0)
            base = 4.0 + (r(start, y0, seed) - 0.5) * 1.5
            wide = end - start
            for x in range(start, end):
                for y in range(y0, y0 + tall):
                    left, up, right, down = x - start, y - y0, end - 1 - x, y0 + tall - 1 - y
                    tone = base - 0.5 * ((left / wide - 0.5) + (up / tall - 0.5)) * 2
                    speck = r(x % 64, y, seed)
                    tone += 0.7 if speck > 0.94 else -0.8 if speck < 0.06 else 0
                    corner = sorted((min(left, right), min(up, down)))
                    if right == 0 or down == 0 or sum(corner) <= 1:
                        tone = 0.7
                    elif left == 0 or up == 0:
                        tone = base + 1.9
                    elif left == 1 or up == 1:
                        tone += 0.6
                    elif right == 1 or down == 1:
                        tone = base - 1.5
                    if r(start, y0, seed, 3) < 0.4 and up < tall - 4 and left == 6 + (up * 2 // 3) + int(r(up // 2, start) * 2):
                        tone = base - 2.0                    # a crack, with a lit edge
                    elif r(start, y0, seed, 3) < 0.4 and up < tall - 4 and left == 7 + (up * 2 // 3) + int(r(up // 2, start) * 2):
                        tone = base + 0.8
                    out.putpixel((x % 64, y), houses.between(c, max(0.3, min(6.9, tone))))
    return out


# --- Icons -------------------------------------------------------------------------------------

def small(img):
    """16 px of a cell, the part that shows the thing."""
    return img.crop((4, 5, 20, 21))


def fence_icon(c, wood):
    out = Image.new("RGBA", (16, 16))
    part = Cell()
    if wood:
        rail(part, 4, 19, 11, c); rail(part, 4, 19, 17, c)
        for x in (5, 15):
            stake(part, x, 7, 21, c)
    else:
        part = Cell(fence(E | W, c, False))
    out.paste(part.img.crop((4, 7, 20, 23)), (0, 0))
    return out


def grown(sheet, height):
    out = Image.new("RGBA", (sheet.width, height))
    out.paste(sheet, (0, 0))
    return out


def main():
    rows = len(SETS)
    high = walls.HIGH
    sheets = {name: Image.new("RGBA", (wide * CELL, rows * tall)) for name, wide, tall in (
        ("windows", 16, high), ("fences", 16, CELL), ("halfwalls", 16, high), ("gates", 4, CELL), ("pillars", 1, high), ("low_walls", 6, CELL))}
    pack = houses.PACK
    doors = Image.open(os.path.join(ART, "doors.png")).convert("RGBA").crop((0, 0, 96, 6 * high))
    doors = grown(doors, rows * high)
    floors = Image.open(os.path.join(pack, "floor.png")).convert("RGBA").crop((0, 0, 64, 6 * 64))
    floors = grown(floors, (6 + len(houses.STONES) + len(sets.MORE)) * 64)
    first_more = len(SETS) - len(sets.MORE)
    tall_walls = grown(Image.open(os.path.join(pack, "walls.png")).convert("RGBA").crop((0, 0, 16 * CELL, first_more * high)), rows * high)
    for row, name in enumerate(SETS):
        wood, brick = is_wood(name), name in houses.BRICKS
        whole = use(name)
        more = name in sets.MORE
        wood = wood or more and name not in sets.SOLID
        c = list(sets.LIGHT_PARTS[name]) if more else whole      # of fences, gates and pillars
        board = list(sets.LEAF[name]) if more else None
        if more:
            for mask in range(16):
                tall_walls.paste(walls.wall(mask), (mask * CELL, row * high))
            walls.wall(E | W).crop((4, 5, 20, 21)).save(os.path.join(ICONS, name + "_wall.png"))
        first = "" if name == "oak" else name + "_"
        for mask in range(16):
            sheets["windows"].paste(window(mask, whole, wood, sets.TRIM[name] if more else None), (mask * CELL, row * high))
            sheets["fences"].paste(fence(mask, whole if more and not wood else c, wood), (mask * CELL, row * CELL))
            sheets["halfwalls"].paste(walls.half_wall(mask), (mask * CELL, row * high))
        for column in range(4):
            sheets["gates"].paste(gate(column, c, wood, board), (column * CELL, row * CELL))
        sheets["pillars"].paste(pillar(c, wood, brick), (0, row * high))
        for column in range(4):       # 1 east, 2 west
            sheets["low_walls"].paste(walls.low_wall((column & 1) * E | (column >> 1) * W), (column * CELL, row * CELL))
        for column in range(2):
            sheets["low_walls"].paste(depth.door_low(whole, column == 1, board or (c if wood else colours_of("oak"))), ((4 + column) * CELL, row * CELL))
        window(E | W, whole, wood, sets.TRIM[name] if more else None).crop((4, 11, 20, 27)).save(os.path.join(ICONS, first + "window.png"))
        icon = Image.new("RGBA", (16, 16))         # one end of it, as low as it is
        for side, x in ((E, 7), (W, 9)):
            half = walls.half_wall(side)
            icon.paste(half.crop((x, 15, x + 8, 25)), (0 if side == E else 8, 3))
            icon.paste(half.crop((x, 32, x + 8, 33)), (0 if side == E else 8, 13))
        for i in range(16):                        # ink all round
            for at in ((i, 3), (i, 14)) + (((0, i), (15, i)) if 3 <= i <= 14 else ()):
                icon.putpixel(at, INK)
        icon.save(os.path.join(ICONS, first + "halfwall.png"))
        fence_icon(c, wood).save(os.path.join(ICONS, first + "fence.png"))
        gate(0, c, wood, board).crop((4, 7, 20, 23)).save(os.path.join(ICONS, first + "gate.png"))
        icon = Image.new("RGBA", (16, 16))
        column_ = pillar(c, wood, brick)
        icon.paste(column_.crop((4, 0, 20, 9)), (0, 0)); icon.paste(column_.crop((4, 27, 20, 34)), (0, 9))
        icon.putdata([p if p[3] > 200 else (0, 0, 0, 0) for p in icon.get_flattened_data()])
        icon.save(os.path.join(ICONS, first + "pillar.png"))
        if not wood or more:
            for column in range(4):
                oak = doors.crop((column * CELL, 0, column * CELL + CELL, high))
                doors.paste(framed_door(column, sets.OAK if wood else c, board, oak) if more and name != "cobble" else stone_door(column, c, oak), (column * CELL, row * high))
            icon = Image.new("RGBA", (16, 16))
            icon.paste(doors.crop((4, row * high, 20, row * high + 8)), (0, 0)); icon.paste(doors.crop((4, row * high + 19, 20, row * high + 24)), (0, 8)); icon.paste(doors.crop((4, row * high + 28, 20, row * high + 31)), (0, 13))
            icon.save(os.path.join(ICONS, name + "_door.png"))
        if more:
            draw, colours = sets.FLOORS[name]
            floor = Image.new("RGBA", (64, 64))
            for x in range(64):
                for y in range(64):
                    floor.putpixel((x, y), houses.between(colours, max(0.3, min(6.9, draw(x, y)))))
            floors.paste(floor, (0, (6 + len(houses.STONES) + sets.MORE.index(name)) * 64))
            floor.crop((0, 0, 16, 16)).save(os.path.join(ICONS, name + "_floor.png"))
        elif wood:
            floor = boards(c, row)
            floors.paste(floor, (0, row * 64))
            floor.crop((0, 0, 16, 16)).save(os.path.join(ICONS, first + "floor.png"))
        if name in houses.STONES:
            i = houses.STONES.index(name)
            floor = slabs(c, i)
            floors.paste(floor, (0, (6 + i) * 64))
            floor.crop((14, 18, 30, 34)).save(os.path.join(ICONS, name + "_floor.png"))
    tall_walls.save(os.path.join(pack, "walls.png"))
    for name, sheet in sheets.items():
        sheet.save(os.path.join(ART, name + ".png"))
    doors.save(os.path.join(ART, "doors.png"))
    floors.save(os.path.join(pack, "floor.png"))
    print("%d sets" % rows)


if __name__ == "__main__":
    main()
