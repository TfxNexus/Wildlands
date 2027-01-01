"""Draws rails, mine carts and the lift (original art). Carts and lift are sculpted (sculpt_big.py).

    python tools/draw_mine_things.py       then draw_paths.py, build_icons.py and draw_held.py

- rails(mask): one tile of track for each way to join up (1 north, 2 east, 4 south, 8 west), for draw_paths.py
- assets/art/carts.png: 32 px cells. Rows: mine cart, chest cart. Columns: on a track across, up and down,
  then the same two with only the front wall, which goes over whoever sits in it
- assets/art/lift.png: 48 x 72 px, the tile at the bottom in the middle
- tools/icons/rails.png, mine_cart.png, chest_cart.png, lift.png"""
import math

from PIL import Image

from sculpt_big import Sculpture, grain, planks, ramp, rings, spin

T = 16
N, E, S, W = 1, 2, 4, 8
WOOD = ramp("24161a 4a2e26 6e4632 926242 b48458 d4ac7c")
IRON = ramp("1a1a26 343848 4e5466 6e7688 949cac c4ccd4")
RUST = ramp("22141a 4a2a28 6e4032 965a3c b87a4e d8a472")
GOLD = ramp("3e2216 7c4a1c b07a26 dcaa3a f6d468 fff4b4")
ROPE = ramp("2e2218 6e5836 96794a bc9c64 d8be88 f0dcb0")
DARK = ramp("0c0a14 14121e 1c1a28 262434 302e40 3c3a4e")
FIRE = ramp("5a1c14 b03a18 e06a20 f8a030 ffd464 fff8c8")
A, B = 4.0, 12.0       # the two rails, from the edge of the tile


# --- Rails ---------------------------------------------------------------------------------
def segments(mask):
    """The pieces of track of a tile: "h", "v", or a corner such as "ne"."""
    n, e, s, w = (bool(mask & side) for side in (N, E, S, W))
    out = []
    if n and s or mask in (N, S):
        out.append("v")
    if e and w or mask in (0, E, W):
        out.append("h")
    for name, one, other in (("ne", n, e), ("se", s, e), ("sw", s, w), ("nw", n, w)):
        straight = (n and s) or (e and w)
        if one and other and (not straight or mask in (N | S | E, N | S | W, N | E | W, S | E | W)):
            out.append(name)
    return out


def along(piece, x, y):
    """(how far across the track, 0 to 16; how far along it) of a point."""
    if piece == "h":
        return y, x
    if piece == "v":
        return x, y
    cx = 16 if "e" in piece else 0
    cy = 0 if "n" in piece else 16
    r = math.hypot(x - cx, y - cy)
    return r, math.atan2(abs(y - cy), abs(x - cx)) / (math.pi / 2) * 16


def rails(mask, live=None):
    """`live`: None for plain ones, else electric ones without (False) or with power (True)."""
    img = Image.new("RGBA", (T, T))
    parts = segments(mask)
    points = [(x, y) for y in range(T) for x in range(T)]
    for x, y in points:                                      # sleepers and their shadow
        for piece in parts:
            off, on = along(piece, x + 0.5, y + 0.5)
            step = on % 5.34
            if 1.4 <= off <= 14.6 and 1.0 <= step < 4.0:
                edge = off < 2.4 or step < 2.0
                worn = (x * 7 + y * 13) % 11 == 0
                img.putpixel((x, y), (WOOD[4] if edge else WOOD[2] if worn else WOOD[3]) + (255,))
            elif 1.4 <= off <= 15.4 and 4.0 <= step < 4.9 and not img.getpixel((x, y))[3]:
                img.putpixel((x, y), (20, 16, 28, 110))
    for x, y in points:                                      # iron on top: a dark foot, a bright head
        for piece in parts:
            off, _ = along(piece, x + 0.5, y + 0.5)
            for rail in (A, B):
                if rail + 0.5 <= off < rail + 1.7:
                    img.putpixel((x, y), IRON[1] + (255,))
    for x, y in points:
        for piece in parts:
            off, on = along(piece, x + 0.5, y + 0.5)
            for rail in (A, B):
                if rail - 1.0 <= off < rail + 0.5:
                    img.putpixel((x, y), (IRON[5] if off < rail - 0.1 else IRON[3]) + (255,))
    if live is not None:                                     # a copper rail in the middle, lit by its bolts
        for x, y in points:
            for piece in parts:
                off, on = along(piece, x + 0.5, y + 0.5)
                if 6.0 <= off < 10.0:
                    bolt = 1.0 <= on % 5.34 < 3.6
                    edge = off < 7.0 or off >= 9.0
                    if bolt and not edge:
                        c = ((255, 244, 168) if live else (84, 72, 92))
                    elif bolt:
                        c = ((240, 170, 56) if live else (52, 44, 62))
                    else:
                        c = (110, 54, 36) if off >= 9.0 else (236, 156, 100) if off < 7.0 else (192, 104, 62)
                    img.putpixel((x, y), c + (255,))
    if mask in (N, E, S, W):                                 # the track ends: a beam across it
        for i in range(2, 14):
            for d in range(4):
                x, y = {N: (i, 14 - d), S: (i, 1 + d), E: (1 + d, i), W: (14 - d, i)}[mask]
                low = d == 0 if mask in (N, W) else d == 3
                img.putpixel((x, y), (WOOD[1] if low or i in (2, 13) else WOOD[5] if (d == 3 if mask in (N, W) else d == 0) else RUST[3] if i in (4, 11) else WOOD[4]) + (255,))
    return img


# --- Carts ---------------------------------------------------------------------------------
def cart(across, chest, front):
    s = Sculpture(32, 32, (16, 25))
    long, wide = 16, 13
    dx, dy = (long, wide) if across else (wide + 1, long - 3)
    low = lambda p: 5.6 - p[2]
    cut = (lambda p: p[1] * -1 + dy / 2 - 1.8) if front else None        # keeps only what is towards you
    keep = {"cut": cut} if front else {}
    if not front:
        for x in (-1, 1):
            for y in (-1, 1):
                at = (x * dx * 0.3, y * dy / 2, 2.6) if across else (x * dx / 2, y * dy * 0.3, 2.6)
                s.drum((at[0], at[1] - (1 if across else 0), at[2]), 2.7, 2.7, 1.8, IRON, turn=spin(roll=90) if across else spin(yaw=90) @ spin(roll=90))
        s.box((0, 0, 4), (dx - 1, dy - 1, 2), IRON)
    from sculpt_big import np
    hollow = lambda p: _hollow(np, p, dx, dy, front)
    s.box((0, 0, 9.5), (dx, dy, 9.5), RUST, None, planks(3.3, 0 if across else 1, 2, 0.08), cut=hollow)
    rim = lambda p: _hollow(np, p, dx, dy, front, 1.2)
    s.box((0, 0, 14.4), (dx + 1.6, dy + 1.6, 2), IRON, cut=rim)
    for x in (-1, 1):
        for y in (-1, 1):
            if front and y < 0:
                continue
            s.box((x * (dx / 2 + 0.1), y * (dy / 2 + 0.1), 9.8), (2, 2, 10), IRON)
    if chest and not front:
        w, d = (12, 8.6) if across else (9.6, 10)
        s.box((0, 0, 14.5), (w, d, 8), WOOD, None, planks(2.8, 0, 2))
        s.box((0, 0, 19.2), (w + 0.8, d + 0.8, 3), WOOD, None, planks(3, 0, 1))
        for x in (-1, 1):
            s.box((x * w * 0.34, 0, 16.6), (1.6, d + 1.4, 9), IRON)
        s.box((0, d / 2 + 0.5, 17), (2.6, 1.4, 3), GOLD)
    return s.print()


def _hollow(np, p, dx, dy, front, thick=1.7):
    q = np.maximum(np.maximum(np.abs(p[0]) - (dx / 2 - thick), np.abs(p[1]) - (dy / 2 - thick)), 6.4 - p[2])
    return np.minimum(q, p[1] - (dy / 2 - thick - 0.3)) if front else q


# --- The lift ------------------------------------------------------------------------------
def lift():
    s = Sculpture(48, 72, (24, 68))
    s.box((0, -8, 0.6), (30, 21, 1.6), WOOD, None, planks(4, 0, 1))                 # the edge of the shaft
    s.box((0, -8, 1.0), (22, 14, 1.8), DARK)
    for x in (-1, 1):
        for y in (-16, 0):
            s.box((x * 12.5, y, 25), (3.4, 3.4, 50), WOOD, None, grain(0.1))
        s.tube([(x * 12.5, -16, 6), (x * 12.5, 0, 25)], 1.1, 1.1, WOOD)               # braces
        s.tube([(x * 12.5, 0, 25), (x * 12.5, -16, 44)], 1.1, 1.1, WOOD)
        s.box((x * 12.5, 0, 2.6), (5, 5, 3), IRON)
        s.box((x * 12.5, 0, 49), (4.6, 4.6, 2.6), IRON)
    s.box((0, 0, 50.6), (32, 4.6, 4), WOOD, None, planks(4, 0, 2))
    s.box((0, -16, 50.6), (32, 4.6, 4), WOOD, None, planks(4, 0, 2))
    s.box((0, -8, 54), (5, 21, 3), WOOD, None, planks(5, 1, 0))
    s.ring((0, -8, 61), 6.2, 1.5, IRON, spin(roll=90))                               # the wheel
    for a in range(0, 180, 45):
        c, z = math.cos(math.radians(a)) * 6, math.sin(math.radians(a)) * 6
        s.tube([(-c, -8, 61 - z), (c, -8, 61 + z)], 0.7, 0.7, IRON)
    s.ball((0, -8, 61), 1.9, GOLD)
    for x in (-1, 1):
        s.tube([(x * 3.4, -8, 55), (x * 2.2, -8, 61)], 1.0, 1.0, WOOD)
    s.box((0, -8, 3.4), (20, 13, 2.4), WOOD, None, planks(3.4, 0, 1))                 # the cage
    s.box((0, -15.2, 16), (18, 0.8, 26), DARK)                                       # the dark shaft behind it
    for x in (-1, 1):
        s.box((x * 9, -14, 16), (1.6, 1.6, 26), IRON)
        s.box((x * 9, -2.4, 16), (1.6, 1.6, 26), IRON)
        s.box((x * 9, -8, 12), (1.2, 12, 1.4), IRON)
    s.box((0, -14, 12), (18, 1.2, 1.4), IRON)
    s.box((0, -8, 30), (20.6, 13.6, 2.6), RUST, None, planks(4, 0, 1))
    s.tube([(0, -8, 31), (0, -8, 56)], 1.0, 1.0, ROPE, look=rings(2.4, 2, 0.5))
    s.box((5.6, -1.2, 25.6), (3.4, 3.2, 4.6), FIRE, glow=1.0)                          # its lantern
    s.box((5.6, -1.2, 28.4), (4.2, 4, 1.4), IRON)
    s.box((5.6, -1.2, 23), (4.2, 4, 1.2), IRON)
    return s.print()


# --- Icons ---------------------------------------------------------------------------------
def small(img, size=16):
    """Made smaller, with whole pixels that keep their colour."""
    img = img.crop(img.getbbox())
    k = max(img.width, img.height) / size
    out = Image.new("RGBA", (size, size))
    w, h = max(1, round(img.width / k)), max(1, round(img.height / k))
    for y in range(h):
        for x in range(w):
            c = img.getpixel((min(img.width - 1, int((x + 0.5) * k)), min(img.height - 1, int((y + 0.5) * k))))
            if c[3] > 120:
                out.putpixel(((size - w) // 2 + x, (size - h) // 2 + y), c)
    return out


def rails_icon(electric=False):
    """A piece of track, turned."""
    out = Image.new("RGBA", (16, 16))
    for y in range(16):
        for x in range(16):
            u, v = (x + y) / 2 + 0.5, (x - y) / 1.25 + 8
            if not (0.5 <= u < 15.5 and 1.2 <= v < 15.0):
                continue
            c = None
            if (u - 0.8) % 3.7 < 2.0:
                c = WOOD[4] if (u - 0.8) % 3.7 < 1 else WOOD[2]
            for rail in (4.2, 11.8):
                if abs(v - rail) < 1.0:
                    c = IRON[5] if v > rail else IRON[2]
            if electric and abs(v - 8) < 1.5:
                c = (255, 236, 140) if u % 3.7 < 1.7 else (204, 112, 64)
            if c:
                out.putpixel((x, y), c + (255,))
    return out


if __name__ == "__main__":
    carts = Image.new("RGBA", (4 * 32, 2 * 32))
    for row in range(2):
        for col in range(4):
            carts.paste(cart(col % 2 == 0, row == 1, col > 1), (col * 32, row * 32))
    carts.save("assets/art/carts.png")
    tower = lift()
    tower.save("assets/art/lift.png")
    rails_icon().save("tools/icons/rails.png")
    rails_icon(True).save("tools/icons/electric_rails.png")
    small(carts.crop((0, 0, 32, 32))).save("tools/icons/mine_cart.png")
    small(carts.crop((0, 32, 32, 64))).save("tools/icons/chest_cart.png")
    small(tower).save("tools/icons/lift.png")
    print("mine things")
