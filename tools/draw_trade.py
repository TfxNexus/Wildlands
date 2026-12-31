"""Draws what trade between towns needs (3.0): the trading post, the boat landing and the cargo boat.
All original, sculpted with sculpt_big.py.

Usage (from the project folder):   python tools/draw_trade.py      Requires Pillow and numpy.
Run it after draw_defence.py, and before build_icons.py. It writes:
  assets/art/trade.png        48 x 64 px cells, the tile at the bottom in the middle: trading post, landing
  assets/art/cargo_boat.png   96 x 88 px cells: the whole boat, and the part in front of who steers it
  tools/icons/                trading_post, boat_landing
"""
import os

from PIL import Image

from draw_greenhouse import icon_of
from draw_places import BRONZE, DARK, GOLD, IRON, PALE, RED, ROCK, WOOD
from sculpt_big import Sculpture, grain, planks, ramp, rings, spin

ART, ICONS = os.path.join("assets", "art"), os.path.join("tools", "icons")
LINEN = ramp("4a3a44 8a7668 b8a488 d8c8a4 efe4c4 fffaea")
BLUE = ramp("1c2244 2c3c70 40589a 5c7cc0 88a8dc c0d8f4")
SACK = ramp("3a2826 6a4a36 94704a b89464 d4b888 ecdcb4")
GREEN = ramp("1e3024 34563a 4e7c46 70a054 9cc470 d0e8a0")
LAMP = ramp("5a2c14 a85a1c e09430 ffc858 ffe898 fffbe0")
ROPE = ramp("4a3626 7c6040 a88a5c ccb080 e6d2a4 f8ecca")


def crate(s, at, size, colours=PALE, turn=0):
    """Boards with a frame around the front."""
    x, y, z = at
    a, b, c = size
    t = spin(turn)
    s.box((x, y, z + c / 2), size, colours, t, planks(2.6, 0, 2, 0.12), soft=0.4)
    for side in (-1, 1):
        s.box((x + side * (a / 2 - 0.7), y + b / 2, z + c / 2), (1.4, 0.9, c), WOOD, t)
        s.box((x, y + b / 2, z + c / 2 + side * (c / 2 - 0.7)), (a, 0.9, 1.4), WOOD, t)


def sack(s, at, r, colours=SACK):
    x, y, z = at
    s.ball((x, y, z + r), (r, r * 0.9, r * 1.12), colours, None, grain(0.07))
    s.ball((x, y, z + r * 2.2), (r * 0.42, r * 0.4, r * 0.42), colours)
    s.ring((x, y, z + r * 1.95), r * 0.34, 0.45, RED)


def post():
    """A stall: a counter with scales, a striped awning on posts, crates, sacks and a painted sign."""
    s = Sculpture(48, 64, (24, 59))
    s.box((0, -8, 0.8), (33, 17, 1.8), DARK, None, planks(3.4, 1, 0, 0.14), soft=0.4)
    for x in (-14.4, 14.4):
        s.tube([(x, -14.6, 1), (x, -14.6, 38)], 1.25, 1.1, WOOD)
        s.tube([(x, -1.4, 1), (x, -1.4, 31)], 1.25, 1.1, WOOD)
    s.box((0, -15, 12), (28, 1.4, 21), DARK, None, planks(3.6, 0, 2, 0.12))                # back wall with a shelf
    s.box((0, -13, 18.6), (27, 4, 1.4), PALE)
    for x, colours in ((-9.6, RED), (-5.4, GREEN), (-1.0, BLUE), (4.0, SACK), (8.6, RED)):
        s.drum((x, -12.6, 19.2), 1.9, 1.5, 4.2, colours); s.drum((x, -12.6, 23.2), 1.0, 0.8, 1.2, PALE)
    s.box((2.4, -2.6, 6.0), (20, 6, 10.4), WOOD, None, planks(3.4, 2, 0, 0.14))            # the counter
    s.box((2.4, -2.4, 11.8), (23, 8, 1.8), PALE, None, planks(9, 0, 1, 0.08))
    s.box((2.4, 0.9, 6.2), (9, 0.9, 6.4), BLUE); s.ball((2.4, 1.4, 6.2), (2.0, 0.8, 2.0), GOLD)   # a coin on its front
    s.drum((6.4, -2.4, 12.7), 1.8, 1.4, 1.0, BRONZE); s.tube([(6.4, -2.4, 13), (6.4, -2.4, 20.2)], 0.65, 0.55, BRONZE)   # scales
    s.tube([(1.8, -2.2, 18.8), (6.4, -2.2, 20.2), (11.0, -2.2, 19.4)], 0.55, 0.55, GOLD)
    for x, z in ((1.8, 15.0), (11.0, 15.6)):
        s.tube([(x, -2.2, z), (x, -2.2, z + 4)], 0.28, 0.28, GOLD); s.ball((x, -2.2, z), (2.1, 1.8, 0.9), GOLD)
    sack(s, (-4.2, -2.2, 12.6), 2.3)
    crate(s, (-12.6, 1.6, 0.6), (9, 7, 8)); crate(s, (-12.2, 0.8, 8.6), (6.6, 6, 5.6), WOOD, 10)
    for x, y in ((-13.6, 1.6), (-11.2, 2.2), (-12.4, -0.6)):
        s.ball((x, y, 14.6), 1.35, RED)
    sack(s, (14.6, 2.6, 0.4), 3.0); sack(s, (11.2, 4.2, 0.4), 2.3, LINEN)
    for i in range(7):                                                                  # the awning, stripe by stripe
        x = -15.6 + i * 5.2
        s.box((x, -7.6, 35.4), (5.3, 20, 1.8), RED if i % 2 == 0 else LINEN, spin(0, 0, -20), grain(0.05), soft=0.5)
        s.ball((x, 1.7, 30.9), (2.6, 1.0, 2.5), RED if i % 2 == 0 else LINEN)
    return s.print()


def landing():
    """A platform of planks on piles with mooring posts, a rope, a lantern and what waits for the boat."""
    s = Sculpture(48, 64, (24, 59))
    for x in (-13, 0, 13):
        for y in (-13.6, 0.4):
            s.tube([(x, y, 0), (x, y, 4)], 1.5, 1.5, DARK)
    s.box((0, -6.6, 4.4), (31, 17, 2.2), PALE, None, planks(5.2, 1, 0, 0.05), soft=0.5)
    s.box((0, 1.6, 3.2), (31, 1.4, 2.2), WOOD, None, planks(15, 0, 2, 0.1))
    for x in (-13.4, 13.4):                                                              # mooring posts, bound with rope
        s.tube([(x, 0.6, 0), (x, 0.6, 15)], 2.2, 2.0, DARK); s.ball((x, 0.6, 15.4), (2.3, 2.3, 1.3), WOOD)
        s.box((x, 0.6, 10.4), (4.9, 4.9, 3.4), ROPE, None, rings(1.7, 2, 0.4))
    s.tube([(-9, -13, 5), (-9, -13, 39)], 1.5, 1.3, WOOD)                                # a crane with a crate on its hook
    s.tube([(-10.4, -13, 37.4), (9.4, -9, 40)], 1.3, 1.1, WOOD); s.tube([(-9, -13, 28), (-1.6, -11.6, 37.4)], 1.0, 1.0, DARK)
    s.tube([(7.0, -9.4, 39), (7.0, -9.4, 27)], 0.75, 0.75, ROPE)
    crate(s, (7.0, -9.4, 15.0), (9.4, 7, 8.4))
    for x in (3.0, 11.0):
        s.tube([(x, -8.6, 23.2), (7, -9.4, 27.4)], 0.7, 0.7, ROPE)
    s.tube([(-9, -13, 32), (-14.4, -11.6, 32)], 0.6, 0.6, IRON)                          # the lantern
    s.box((-14.2, -11.4, 27.4), (3.4, 3.4, 4.6), LAMP, None, None, soft=0.6, glow=0.75); s.box((-14.2, -11.4, 30.4), (4.4, 4.4, 1.2), IRON); s.box((-14.2, -11.4, 24.8), (4.2, 4.2, 1.0), IRON)
    s.drum((-4.6, -5.6, 5.4), 3.1, 3.1, 7.4, WOOD, planks(1.9, 2, 0, 0.12)); s.ring((-4.6, -5.6, 7.2), 3.1, 0.5, IRON); s.ring((-4.6, -5.6, 11.0), 3.1, 0.5, IRON)
    s.ring((3.6, -3.0, 6.4), 2.6, 1.0, ROPE); s.ring((3.6, -3.0, 7.8), 2.2, 0.9, ROPE)
    return s.print()


def boat():
    """Bow to the right: a wide hull full of goods under one striped sail."""
    s = Sculpture(96, 88, (48, 76))
    ribs = 15
    for i in range(ribs):                                                                # the hull, wider in the middle
        u = i / (ribs - 1) * 2 - 1
        x = u * 33
        half = 9.4 * (1 - abs(u) ** 3.2) ** 0.6 + 0.8
        rise = 1.4 + 6.0 * abs(u) ** 3.0 + (1.6 if u > 0.85 else 0)
        wide = 66 / (ribs - 1) + 0.8
        s.box((x, 0, 1.4 + rise * 0.5), (wide, half * 1.55, 4.4), DARK, None, planks(3, 0, 2, 0.08), soft=0.5)
        s.box((x, 0, 3.4 + rise * 0.75), (wide, half * 1.7, 1.2), DARK)
        for side in (-1, 1):
            s.box((x, side * half, 4.0 + rise), (wide, 1.9, 6.6), WOOD, None, planks(2.6, 0, 2, 0.12), soft=0.5)
            s.box((x, side * half, 7.6 + rise), (wide, 2.6, 1.3), PALE, None, grain(0.05), soft=0.4)
            s.box((x, side * (half + 0.4), 5.4 + rise), (wide, 1.8, 1.2), BLUE, soft=0.3)
    s.tube([(33, 0, 6), (38, 0, 16), (36.6, 0, 19)], 1.7, 1.2, WOOD); s.ball((36.4, 0, 19.4), 1.7, GOLD)
    s.tube([(-33, 0, 6), (-36, 0, 17)], 1.6, 1.2, WOOD)
    crate(s, (17, -2, 5), (9, 8, 8)); crate(s, (17.6, -2, 13), (7, 6, 5.6), WOOD, 8); sack(s, (24.6, 0, 6.5), 3.0)
    crate(s, (-6.6, 1.0, 5), (8, 7, 7)); sack(s, (-0.6, 3.0, 5), 2.9, LINEN); sack(s, (9.0, 3.4, 5), 2.9)
    s.drum((-12.6, 0, 5), 3.2, 3.2, 8, WOOD, planks(2, 2, 0, 0.12)); s.ring((-12.6, 0, 7.4), 3.2, 0.5, IRON); s.ring((-12.6, 0, 11), 3.2, 0.5, IRON)
    s.tube([(3, -2, 4), (3, -2, 71)], 1.5, 1.0, WOOD); s.ball((3, -2, 71.6), 1.4, GOLD)
    s.tube([(-17, -1.2, 62), (23, -1.2, 62)], 1.1, 1.1, WOOD); s.tube([(-15, 0.4, 25.4), (21, 0.4, 25.4)], 0.9, 0.9, WOOD)
    for i in range(6):                                                                   # the sail, filled by the wind
        for j in range(7):
            z = 28.2 + j * 5.2
            swell = 5.2 * (1 - ((j - 3) / 3.7) ** 2) * (1 - ((i - 2.5) / 3.6) ** 2)
            s.box((-12.2 + i * 6.1, 0.4 + swell, z), (6.6, 1.5, 8.2), LINEN if i % 2 == 0 else BLUE, spin(0, 0, (j - 3) * 6), grain(0.03, 3), soft=0.7)
    s.ball((3.1, 7.0, 44), (5.0, 1.2, 5.0), GOLD); s.ball((3.1, 7.7, 44), (3.0, 1.1, 3.0), RED)
    s.box((3.0 - 5, -2, 74.0), (10, 0.9, 4.0), RED, spin(0, -8), rings(3, 0, 0.12))
    for x in (-31, 34):
        s.tube([(x, 0, 14), (3, -2, 69)], 0.32, 0.32, ROPE)
    return s.print()


def main():
    sheet = Image.new("RGBA", (96, 64))
    one, two = post(), landing()
    sheet.paste(one, (0, 0)); sheet.paste(two, (48, 0))
    sheet.save(os.path.join(ART, "trade.png"))
    whole = boat()
    front = whole.copy()
    front.paste((0, 0, 0, 0), (0, 0, 96, GUNWALE))
    ship = Image.new("RGBA", (192, 88))
    ship.paste(whole, (0, 0)); ship.paste(front, (96, 0))
    ship.save(os.path.join(ART, "cargo_boat.png"))
    icon_of(one).save(os.path.join(ICONS, "trading_post.png"))
    icon_of(two).save(os.path.join(ICONS, "boat_landing.png"))
    print("trading post, landing and cargo boat")


GUNWALE = 71           # row of the boat's picture: from here on it hides the feet of who steers

if __name__ == "__main__":
    main()
