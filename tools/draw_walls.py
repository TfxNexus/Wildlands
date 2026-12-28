"""Draws the built walls and the side view of the door, in the colours of the door seen from
the front, so a house is one set. All original.

Usage (from the project folder):   python tools/draw_walls.py      Requires Pillow.
Run it after draw_gear.py and before build_icons.py.

24 px cells where the tile is the 16 px square at (4, 8). A wall is as high as the door:
its top is a 5 px strip, its face reaches the ground.
"""
import os

from PIL import Image

ART = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "art", "pack")
CELL = 24
N, E, S, W = 1, 2, 4, 8


def rgb(text):
    return tuple(int(text[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


INK = rgb("2e1a18")
# the door's own browns, darkest to lightest, and two lights for the top
WOOD = [rgb(c) for c in ("452c20", "5d3731", "6c4036", "82503f", "94614a", "ab7757", "c8966c", "deb588")]
BRASS = (rgb("f2c23a"), rgb("8a5a1c"))
LEFT, RIGHT = 8, 15          # a wall running north-south
TOP, FACE, FOOT = 2, 7, 23   # first row of the top, of the face, and the last row


def face(x, y):
    """Boards lying on each other, 4 px high, with joints, grain and a knot."""
    row, part = divmod(y - FACE - 1, 4)
    if y == FACE:
        return 0  # shadow of the top
    if y == FOOT:
        return 0
    if part == 3:
        return 1
    tile = (x - 4) % 16
    if tile == (5, None, 12, None)[row % 4]:  # few joints: long boards, not bricks
        return 1
    level = (5, 4, 3)[part]
    if part == 1 and (tile + row * 6) % 16 in (1, 2, 3, 4, 9, 10):
        level = 3  # long grain
    if row == 1 and (tile - 8) % 16 in (0, 1, 2) and part in (0, 1):
        level = 2 if tile != 9 else 1  # knot
    return level


def post(x, y, x0):
    """An upright beam, 4 px wide, at the end of a wall."""
    if y == FOOT:
        return 0
    return (1, 5, 4, 2)[x - x0] if y > FACE else (0, 2, 1, 0)[x - x0]


def top(across, along, width):
    """The flat top, seen from above."""
    if across == 0:
        return 7
    if across == width - 1:
        return 4
    if along % 16 == 9:
        return 4
    return 5 if (along * 3 + across * 5) % 11 < 2 else 6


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
                px[x, y] = top(x - LEFT, y - 8, RIGHT - LEFT + 1)
    if not mask & N and mask & S:
        for x in range(LEFT, RIGHT + 1):
            px[x, TOP] = 7
    img = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    for (x, y), level in px.items():
        img.putpixel((x, y), WOOD[level])
    for (x, y) in px:  # outline, but not where the next tile carries on
        for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            at = (x + a, y + b)
            if at in px or not (0 <= at[0] < CELL and 0 <= at[1] < CELL):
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
    patch("walls.png", {mask * CELL: wall(mask) for mask in range(16)})
    patch("furniture.png", {2 * CELL: side_door(False), 3 * CELL: side_door(True)})
    patch("icons.png", {43 * 16: wall(E | W).crop((4, 5, 20, 21))})
    print("walls written to", os.path.abspath(ART))
