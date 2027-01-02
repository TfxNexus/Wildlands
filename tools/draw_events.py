"""Draws what the world events need (3.4, D-164). All original.
    python tools/draw_events.py

- assets/art/fallen_star.png   two 48 x 64 cells, laid out like deep_things.png: a fallen star in its crater
- assets/art/events.png        13 px pictures for the clock: star, northern lights, herds, slimes
- tools/icons/star_iron.png, star_pendant.png
Run it after draw_seasons.py and draw_boss_prizes.py, and before build_icons.py."""
import math
import os
import random

from PIL import Image

from draw_accessories import COLOURS, drawn
from draw_seabed import ICONS
from draw_weather import INK, rgb
from sculpt_big import Sculpture, grain, ramp, spin

ART = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "art")
EARTH = ramp("2a1a18 46301f 6a4a2e 8c6840 ac8858 ccac7c")
BURNT = ramp("120e14 1c161c 2a2026 3a2c30 4c3a3a 604a46")
CRUST = ramp("1a1a30 2a2c4c 40446c 5c648c 8490b0 b8c4d8")
STAR = ramp("2c60b0 4c98e0 84ccfa b8ecff e4fcff ffffff")


def star(turn):
    """A lump of star iron, half in the ground, in a ring of thrown-up earth."""
    s = Sculpture(48, 64, (24, 52))
    rng = random.Random(turn + 3)
    s.ball((0, 0, 0), (17, 12, 0.7), BURNT, look=grain(0.2, 3))
    for a in range(20):
        t = a / 20 * math.tau + rng.uniform(-0.1, 0.1)
        r = rng.uniform(2.0, 3.3)
        s.ball((math.cos(t) * 18, math.sin(t) * 12.5, 0.4), (r, r * 0.9, r * 0.8), EARTH, look=grain(0.18, 2))
    for a in range(5):
        t = rng.uniform(0, math.pi)
        s.ball((math.cos(t) * 13.5, math.sin(t) * 9, 0.6), (1.5, 1.5, 1.3), CRUST)
    m = 1 if turn else -1
    s.ball((0, -1, 7), (10, 8, 9.5), CRUST, None, grain(0.14, 4))
    s.ball((6 * m, 0, 4.5), (6, 6, 6), CRUST, None, grain(0.14, 3))
    s.ball((-4 * m, -2, 13), (5.6, 5, 4.6), CRUST, None, grain(0.14, 3))
    front = lambda x, z: 7.6 * math.sqrt(max(0.05, 1 - (x / 10.5) ** 2 - ((z - 7) / 10.2) ** 2)) - 0.4
    for path in ([(-7, 14), (-3, 11), (-2, 6), (-5, 1)], [(-3, 11), (2, 12), (4, 15)], [(-2, 6), (4, 7), (7, 4)]):
        s.tube([(x * m, front(x, z), z) for x, z in path], 0.95, 0.75, STAR, glow=0.8)
    return s.print()


COLOURS.update({"n": "1a1a30", "N": "2a2c4c", "m": "40446c", "M": "5c648c", "e": "8490b0", "E": "c4d0e0", "a": "4c98e0", "A": "84ccfa", "i": "d4f6ff", "I": "ffffff",
                "g": "a86a1c", "y": "e8a82e", "Y": "fce48a"})
DRAWN = {
    "star_iron": """
................
......nnnn......
....nnMeeMnn....
...nMeEEeAMmn...
..nMeEEeMAmmn...
..nMeEeMAiAmNn..
.nMMeeMAImAmmNn.
.nMMMMAiAMMAmNn.
.nmMAAIAmMMmANn.
.nmAmMAiAmmmNNn.
.nNmMMmAmAmmNn..
..nNmmmAmmAmNn..
..nNNmmaNmmNNn..
...nnNNaNNNnn...
.....nnnnnn.....
................""",
    "star_pendant": """
..gyy......yyg..
.gy..........yg.
.g............g.
.g............g.
.gy..........yg.
..gy........yg..
...gyy.nn.yyg...
.....gnIin......
.....naiAn......
.nnnnnAIiAnnnn..
.naAAiiIIiiAAan.
..nnaAiIIiAann..
....naAiiAan....
....naAAAAan....
...naAannaAan...
...nnn....nnn...""",
}
# The clock: "." is empty, an outline is added round the rest
LETTERS = {"o": "f08a28", "O": "ffd45c", "w": "ffffff", "b": "84ccfa", "g": "3cc88c", "G": "9cf4c0", "v": "a068e0", "V": "d8a8ff", "n": "8a5830", "N": "c08850", "d": "5a3820",
           "s": "f0862a", "S": "ffb85c", "e": "3a1a10", "q": "bc5418"}
CLOCK = {
    "meteor": ".........oO. .......ooO.. .....oooO... ....ooOO.... ..wbbOOo.... .wwwbbO..... .wwwwbo..... .bwwbb...... ..bbb....... ............ ...........",
    "aurora": "..G.....V... .GG..G.VV..V gG..GG.Vv.VV g..gG.Vv.VVv g.gg.Gv.Vv.v ..g.gg..v..v .g..g..vv.v. ....g..v..v. ...g..v...v. ......v..... ...........",
    "migration": "...........  n.n........ nNn.n.n.... .NN.nNn.... .NNNNNN..n.n NNNNNN..nNNn NNNNN...NNNN .n.n.NNNNNN. .d.d.NNNNN.. .....n..n... .....d..d...",
    "slimes": "...........  ...SSS..... ..SSsss.... .SSsssss... .Ssssssss.. .sessesss.. .sessessSS. .sssssSSsss .qsssSssess .qqqqsssessq ..qqqqqqqqq",
}


def clock(rows, sheet, at):
    cells = {(x, y): key for y, row in enumerate(rows.split()) for x, key in enumerate(row[:11]) if key != "."}
    for (x, y) in cells:
        for a, b in ((0, 1), (1, 0), (-1, 0), (0, -1)):
            if (x + a, y + b) not in cells:
                sheet.putpixel((at + 1 + x + a, 1 + y + b), rgb(INK))
    for (x, y), key in cells.items():
        sheet.putpixel((at + 1 + x, 1 + y), rgb(LETTERS[key]))


if __name__ == "__main__":
    sheet = Image.new("RGBA", (96, 64))
    for n in (0, 1):
        sheet.paste(star(n), (n * 48, 0))
    sheet.save(os.path.join(ART, "fallen_star.png"))
    small = Image.new("RGBA", (13 * 4, 13))
    for n, name in enumerate(CLOCK):
        clock(CLOCK[name], small, n * 13)
    small.save(os.path.join(ART, "events.png"))
    for name, rows in DRAWN.items():
        drawn(rows).save(os.path.join(ICONS, name + ".png"))
    print("events")
