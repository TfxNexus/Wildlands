"""Draws the accessories of 3.3 (D-158): tools/icons/<id>.png. All original.
    python tools/draw_accessories.py

Run it after draw_seabed.py, and before build_icons.py."""
import math
import os

from PIL import Image

from draw_greenhouse import icon_of
from draw_places import GOLD
from draw_seabed import ICONS
from sculpt_big import Sculpture, ramp, spin

STEEL = ramp("242a3c 444e68 687490 8c98b2 b4bed0 e4eaf2")
RED = ramp("48101c 801c28 b43034 dc5048 f4846c ffc4ac")
ICE = ramp("183a70 2c68ac 4c9cd8 84ccf4 c0ecfc ffffff")
THORN = ramp("14281c 24502c 387438 58984a 86bc58 c0e080")
WHITE = ramp("54586c 8c90a4 b4b8c8 d4d8e0 eceef2 ffffff")
TEAL = ramp("0c2830 145058 1c7478 309c94 60c4ac b0ecc8")
INK = (26, 14, 24)


def magnet_ring(s):
    s.ring((0, 0, 11), 10.0, 2.6, STEEL, spin(roll=90))
    s.tube([(-6.4, 0, 34), (-6.6, 0, 26), (0, 0, 20.5), (6.6, 0, 26), (6.4, 0, 34)], 3.4, 3.4, RED)
    for x in (-6.4, 6.4):
        s.box((x, 0, 33), (7, 7, 5), WHITE, soft=0.8)


def pendant(s, hang):
    s.tube([(-6, 0, 24), (-13, 0, 33), (-11, 0, 42), (0, 0, 46), (11, 0, 42), (13, 0, 33), (6, 0, 24)], 1.5, 1.5, GOLD)
    s.ball((0, 0, 25), (6.6, 4, 3.4), GOLD)
    hang(s)


def ice(s):
    for a in range(6):
        t = a / 6 * math.tau
        s.tube([(0, 0, 12), (math.cos(t) * 12, 0, 12 + math.sin(t) * 12)], 3.4, 1.9, ICE, glow=0.15)
    s.ball((0, 2, 12), 5.2, ICE, glow=0.3)


def thorn(s):
    s.ring((0, 0, 12), 8.6, 2.7, THORN, spin(roll=90))
    for a in range(8):
        t = a / 8 * math.tau + 0.2
        s.tube([(math.cos(t) * 9, 0, 12 + math.sin(t) * 9), (math.cos(t + 0.25) * 15.5, 0, 12 + math.sin(t + 0.25) * 15.5)], 2.3, 0.7, THORN)
    s.ball((0, 1, 12), 4.6, RED)


def lucky_scarab(s):
    for side in (-1, 1):
        for k, (out, z) in enumerate(((15, 30), (17, 17), (14, 5))):
            s.tube([(side * 7, 0, 17 + (k - 1) * -6), (side * out, 0, z)], 1.7, 1.2, GOLD)
    s.ball((0, 0, 15), (11.5, 8, 15), TEAL)
    s.box((0, 8, 14), (1.8, 2, 25), GOLD, soft=0.6)
    s.ball((0, 1, 30), (8.6, 6, 5), GOLD); s.ball((0, 1, 36), (5, 4, 3.6), TEAL)
    for x in (-5, 5):
        s.ball((x, 7, 19), (2.4, 1.4, 3), ramp("60c4ac 8cdcc4 b0ecd4 d4f8e8 f0fff8 ffffff"))


# These read better drawn pixel by pixel. Letters are the colours below; "." is empty.
COLOURS = {"k": "1d1626", "d": "52301f", "b": "784a2c", "l": "a8703f", "h": "d09a5c", "g": "a86a1c", "y": "e8a82e", "Y": "fce48a", "w": "ffffff", "s": "c4ccdc",
           "S": "8c98b2", "c": "7c3c1c", "C": "c87840", "P": "f0b078", "o": "f09028", "G": "ffd24c", "W": "fff8d0", "r": "a02830", "R": "dc5048", "q": "f4907c",
           "t": "145058", "T": "1c7478", "u": "309c94", "U": "7cd4bc"}
DRAWN = {
    "miners_lamp": """
......kkkk......
.....kSssSk.....
....kSkkkkSk....
....kSk..kSk....
....kkkkkkkk....
...kcCCPPCCck...
..kcCCPPPPCCck..
..kkkkkkkkkkkk..
..kCkoGGGGokCk..
..kCkGWWWWGkPk..
..kCkGWwwWGkPk..
..kCkGWWWWGkCk..
..kCkoGGGGokCk..
..kkkkkkkkkkkk..
..kcCCPPPPCCck..
..kkkkkkkkkkkk..""",
    "quiver": """
.........kk.kk..
.....kk.kRkkwsk.
....kwskRqRkwsSk
....kwsSkRRkwSk.
.....kSkkRkkSk..
.....klklkklk...
....kkkkkkkkkkk.
....kgyYYyyyggk.
.kkkkkkkkkkkkkk.
kbk.kblhhlllbk..
kbk.kbyhlllybk..
kbk.kblyllyldk..
.kbkkblhyylbdk..
..kbkblyllybk...
...kkbyllldyk...
.....kkkkkkk....""",
    "runners_belt": """
................
....kkkkkkkk....
..kkbbddddbbkk..
.kbdkkkkkkkkdbk.
kbdk........kdbk
kbk..........kbk
kllk........kllk
khlhkkkkkkkkhllk
.kllkyYYYyykllk.
..kkkykkkkgkkk..
..kwkykllkgkwk..
.kwskykllkgkswk.
kwsSkyYyygkkSswk
.kkskkkkkkk.kskk
...kk........k..
................""",
    "work_gloves": """
................
..kk.kk.........
.kllkhlkkk......
.khlkhlkhlk.kk..
.khlkhlkhlkkhlk.
.khlkhlkhlkkhlk.
.khllhllhlkkhlk.
.khllllllllkhlk.
.khlllllllllhlk.
.kbhllllllllllk.
.kbllllllllllk..
..kbblllllllk...
..kkkkkkkkkk....
..krRqqRRRRrk...
..krRRRRRRrrk...
..kkkkkkkkkkk...""",
    "swift_boots": """
.......kkkkkkk..
.......kgyYyygk.
.......kkkkkkkk.
.kkk...kTuUuTk..
kwwskk.kTuUuTk..
.kkwwskkTuUuTk..
.kwwwwskTuUuTk..
..kkkwwsTuUuTk..
..kwwwwsTuUuTk..
...kkkwsTuUuuTkk
....kwwsTuuUuuTk
.....kkkTTuuuUuk
......ktTTTuuuTk
......kkkkkkkkkk
......kbdddddddk
......kkkkkkkkkk""",
}


def drawn(rows):
    out = Image.new("RGBA", (16, 16))
    for y, row in enumerate(rows.strip().splitlines()):
        assert len(row) == 16, row
        for x, letter in enumerate(row):
            if letter != ".":
                c = COLOURS[letter]
                out.putpixel((x, y), tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) + (255,))
    return out


if __name__ == "__main__":
    for name, make in {"magnet_ring": magnet_ring, "ice_pendant": lambda s: pendant(s, ice), "thorn_pendant": lambda s: pendant(s, thorn),
                       "lucky_scarab": lucky_scarab}.items():
        s = Sculpture(80, 80, (40, 62))
        make(s)
        icon_of(s.print()).save(os.path.join(ICONS, name + ".png"))
    for name, rows in DRAWN.items():
        drawn(rows).save(os.path.join(ICONS, name + ".png"))
    print("9 accessories")
