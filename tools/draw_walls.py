"""Draws the built walls and the side view of the door, in the colours of the door seen from
the front, so a house is one set. All original.

Usage (from the project folder):   python tools/draw_walls.py      Requires Pillow.
Run it after draw_gear.py and before build_icons.py.

Cells of 24 x 34 px where the tile is the 16 px square at (4, 18). A wall is taller than you are:
its top is a 5 px strip, its face of 26 px reaches the ground (D-105). `low_wall` is what is left
of a wall that stands between you and the room you are in: 24 px cells, the tile at (4, 8).
"""
import os

from PIL import Image

ART = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "art", "pack")
CELL = 24          # the width of every cell, and the height of low things
HIGH = 34          # the height of a cell with a wall, window, door or pillar
N, E, S, W = 1, 2, 4, 8


def rgb(text):
    return tuple(int(text[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


INK = rgb("2e1a18")
# the door's own browns, darkest to lightest, and two lights for the top
WOOD = [rgb(c) for c in ("452c20", "5d3731", "6c4036", "82503f", "94614a", "ab7757", "c8966c", "deb588")]
BRASS = (rgb("f2c23a"), rgb("8a5a1c"))
LEFT, RIGHT = 8, 15          # a wall running north-south
TOP, FACE, FOOT = 2, 7, 33   # first row of the top, of the face, and the last row


KIND = "wood"                # or "stone", "brick", or one of draw_sets.py: what `top` and `post` are made of
POSTS, TOPS = {}, {}         # kind -> how to draw them; draw_sets.py fills these in
SHORT = {}                   # kind -> which row of the face goes on row `down` of a wall `high` px low
END = ((1, 5, 4, 1), (5, 7, 6, 3), (6, 3, 5, 2), (4, 5, 3, 1), (0, 1, 1, 0))   # the sawn end of a log


def chance(*key):
    n = 1469598103
    for k in key:
        n = ((n ^ (int(k) & 0xffffffff)) * 16777619) & 0xffffffff
        n ^= n >> 13
    return ((n * 2654435761) & 0xffffffff) / 0xffffffff


def face(x, y):
    """Five round logs on top of each other, with bark cracks, grain and knots."""
    if y in (FACE, FOOT):
        return 0                                   # the shadow of the top, and of the ground
    row, part = divmod(y - FACE - 1, 5)
    row = min(row, 4)
    tile = (x - 4) % 16
    level = (6, 6, 5, 3, 1)[part]
    if row == 0:
        level -= (3, 1, 0, 0, 0)[part]             # in the shade of the top
    grain = chance(tile // 3 + row * 7, part + row * 5)
    if part in (1, 2, 3) and grain < 0.24:
        level -= 1
    elif part == 0 and grain > 0.72 and row:
        level += 1
    knot = {1: 3, 3: 10}.get(row, 99)              # two knots, drawn out along the grain
    if part in (1, 2) and knot <= tile <= knot + 3:
        level = 2 if tile - knot in (1, 2) and part == 2 else 3 if part == 2 or tile - knot in (1, 2) else level
    if tile == (6, 14, 2, 10, 5)[row] and part in (2, 3):
        level -= 2                                 # a crack
    return max(1, min(7, level))


def post(x, y, x0):
    """The end of a wall, 4 px wide: sawn log ends, or big corner blocks."""
    i = x - x0
    if y >= FOOT:
        return 0
    if KIND in POSTS and y > FACE:
        return POSTS[KIND](i, y)
    if KIND == "wood":
        if y <= FACE:
            return (0, 1, 1, 0)[i]
        return END[(y - FACE - 1) % 5][i] - (1 if y == FACE + 1 and END[0][i] > 1 else 0)
    if y <= FACE:
        return (1, 2, 1, 0)[i]
    part = (y - FACE - 1) % 5
    if part == 4:
        return (1, 1, 0, 0)[i]
    return ((7, 7, 6, 4), (7, 5, 5, 3), (6, 5, 4, 2), (4, 3, 3, 1))[part][i]


def top(across, along, width):
    """The top, seen from above: half a round log, or slabs with a worn edge."""
    if KIND in TOPS:
        return TOPS[KIND](across, along, width)
    if KIND in ("wood", "timber"):
        t = across / (width - 1)
        level = 7 if t < 0.2 else 6 if t < 0.62 else 5 if t < 0.9 else 3
        if chance(along % 16 // 4, across, 3) < 0.2:
            level -= 1
        if along % 16 == 9:
            level -= 2                             # where two logs meet
        elif along % 16 == 10:
            level += 1
        return max(1, min(7, level))
    size = 8 if KIND == "stone" else 4
    at = along % size
    if at == size - 1:
        return 3 if across else 5
    level = 7 if across == 0 or at == 0 else 4 if across == width - 1 else 6
    if chance(along % 16, across, 5) < 0.16:
        level -= 1
    return level if chance(along % 16 // size, 9) > 0.4 else max(3, level - 1)


def wall(mask):
    """Mask: which neighbours are a wall or door (1 north, 2 east, 4 south, 8 west)."""
    px = {}
    x0, x1 = 4 if mask & W else LEFT, 19 if mask & E else RIGHT
    for y in range(FACE, FOOT + 1):
        for x in range(x0, x1 + 1):
            px[x, y] = face(x, y)
    if not mask & W:
        px.update({(x, y): post(x, y, x0) for y in range(FACE, FOOT + 1) for x in range(x0, x0 + 4)})
    if not mask & E:
        px.update({(x, y): post(x, y, x1 - 3) for y in range(FACE, FOOT + 1) for x in range(x1 - 3, x1 + 1)})
    for y in range(TOP, FACE):
        for x in range(x0, x1 + 1):
            px[x, y] = top(y - TOP, x - 4, FACE - TOP)
    if mask & (N | S):  # the part running north-south covers the middle
        for y in range(TOP if not mask & N else TOP - 2, (FOOT if mask & S else FACE - 1) + 1):
            for x in range(LEFT, RIGHT + 1):
                px[x, y] = top(x - LEFT, y - 2, RIGHT - LEFT + 1)
    if not mask & N and mask & S:
        for x in range(LEFT, RIGHT + 1):
            px[x, TOP] = 7
    return outlined(px, mask, HIGH)


def short(down, high):
    """The row of the face that a lower wall shows."""
    return FACE + 1 + (SHORT[KIND](down, high) if KIND in SHORT and down >= 0 else down)


def low_wall(mask):
    """Knee high. It only joins up to the east and west."""
    px = {}
    x0, x1 = 4 if mask & W else LEFT, 19 if mask & E else RIGHT
    for x in range(x0, x1 + 1):
        for y in range(8, 13):
            px[x, y] = top(y - 8, x - 4, 5)
        for y in range(13, 24):
            end = x0 if not mask & W and x < x0 + 4 else x1 - 3 if not mask & E and x > x1 - 4 else None
            px[x, y] = 0 if y == 23 else face(x, short(y - 14, 9)) if end is None else post(x, y - 13 + FACE, end)
    return outlined(px, mask, CELL)


def half_wall(mask):
    """A wall you look over, 13 px high, with a flat cap that shades its face. It joins on all sides."""
    px = {}
    x0, x1 = 4 if mask & W else LEFT, 19 if mask & E else RIGHT
    up = 16                                        # first row of its top
    for x in range(x0, x1 + 1):
        for y in range(up, up + 5):
            px[x, y] = top(y - up, x - 4, 5)
        for y in range(up + 5, FOOT + 1):
            end = x0 if not mask & W and x < x0 + 4 else x1 - 3 if not mask & E and x > x1 - 4 else None
            level = 0 if y == FOOT else face(x, short(y - up - 6, 11)) if end is None else post(x, y - up - 5 + FACE, end)
            px[x, y] = 0 if y == up + 5 else max(0, level - 1) if y == up + 6 else level
    if mask & (N | S):                             # its top, going up or down the screen
        for y in range(up - 11 if mask & N else up, (FOOT if mask & S else up + 4) + 1):
            for x in range(LEFT, RIGHT + 1):
                px[x, y] = top(x - LEFT, y - 2, RIGHT - LEFT + 1)
    if not mask & N and mask & S:
        for x in range(LEFT, RIGHT + 1):
            px[x, up] = 7
    img = outlined(px, mask, HIGH)
    if mask & N:                                   # open where the next one goes on
        for x in range(LEFT, RIGHT + 1):
            img.putpixel((x, up - 12), (0, 0, 0, 0))
    return img


def outlined(px, mask, high):
    """The picture, with ink all round but not where the next tile carries on."""
    img = Image.new("RGBA", (CELL, high), (0, 0, 0, 0))
    for (x, y), level in px.items():
        img.putpixel((x, y), WOOD[level])
    for (x, y) in px:
        for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            at = (x + a, y + b)
            if at in px or not (0 <= at[0] < CELL and 0 <= at[1] < high):
                continue
            if (at[0] < 4 and mask & W) or (at[0] > 19 and mask & E) or (at[1] < TOP and mask & N and LEFT <= at[0] <= RIGHT):
                continue
            img.putpixel(at, INK)
    return img


def side_door(is_open):
    """A door in a wall running north-south: two wall ends and a thin leaf between them."""
    px = {}
    for x in range(LEFT, RIGHT + 1):
        for y in range(0, 6):
            px[x, y] = WOOD[top(x - LEFT, y - 8, 8)]
        for y in range(6, 11):  # the end of the northern wall
            px[x, y] = WOOD[0 if y in (6, 10) else (1, 4, 3, 3, 3, 3, 2, 1)[x - LEFT]]
        for y in range(20, 24):
            px[x, y] = WOOD[7 if y == 20 else top(x - LEFT, y - 8, 8)]
    if is_open:
        for x in range(RIGHT + 1, 23):
            for y, level in ((17, 5), (18, 3), (19, 2), (20, 2), (21, 0)):
                px[x, y] = WOOD[level]
        px[21, 19], px[21, 20] = BRASS
    else:
        for y in range(9, 20):
            for x, level in ((10, 5), (11, 4), (12, 3), (13, 1)):
                px[x, y] = WOOD[level if y > 9 else 1]
        px[11, 15], px[11, 16] = BRASS
    img = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    for at, colour in px.items():
        img.putpixel(at, colour)
    for (x, y) in px:
        for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            at = (x + a, y + b)
            if at not in px and 0 <= at[0] < CELL and 0 <= at[1] < CELL:
                img.putpixel(at, INK)
    return img


def patch(name, cells):
    path = os.path.join(ART, name)
    sheet = Image.open(path).convert("RGBA")
    for x, img in cells.items():
        sheet.paste(img, (x, 0))
    sheet.save(path)


if __name__ == "__main__":
    sheet = Image.new("RGBA", (16 * CELL, HIGH))      # draw_houses.py adds the other materials
    for mask in range(16):
        sheet.paste(wall(mask), (mask * CELL, 0))
    sheet.save(os.path.join(ART, "walls.png"))
    patch("furniture.png", {2 * CELL: side_door(False), 3 * CELL: side_door(True)})
    patch("icons.png", {43 * 16: wall(E | W).crop((4, 5, 20, 21))})
    print("walls written to", os.path.abspath(ART))
