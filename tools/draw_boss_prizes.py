"""Draws the calling stone and the icons of what bosses give (3.3, D-160). All original.
    python tools/draw_boss_prizes.py

Writes assets/art/calling_stone.png (one 48 x 64 cell) and tools/icons/<id>.png. Run it after
draw_surface_places.py, and before build_icons.py."""
import math
import os

from PIL import Image

from draw_accessories import drawn, COLOURS
from draw_greenhouse import icon_of
from draw_places import BONE, GOLD, ROCK, STONE, WEED
from draw_seabed import ICONS
from sculpt_big import Sculpture, grain, ramp

RUNE = ramp("3a1c6c 6a38b8 9a64ec c49cff e6d4ff ffffff")
WART = ramp("1c3a24 34602e 548238 7ca648 acc868 dcec9c")
EYE = ramp("5a3a08 b88414 e8b424 fcdc4c fff088 ffffd0")
SOOT = ramp("15121a 1a1620 201a28 2a2434 3a3246 4a4058")
ART = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "art")


def stone(s):
    """A standing stone with a bowl for what you lay down, and signs that shine."""
    for x, y, r in ((-10, 0, 3.0), (10, -1, 3.4), (-7, 2, 2.0), (12, -7, 2.4)):
        s.ball((x, y, 1), (r, r * 0.9, r * 0.8), ROCK, look=grain(0.1))
    s.box((0, -6, 2.5), (20, 13, 5), STONE, None, grain(0.1, 3), soft=1.4)
    s.box((0, -9, 22), (14, 7, 36), ROCK, None, grain(0.12, 4), soft=3); s.ball((0, -9, 40), (6.4, 3.4, 4), ROCK, look=grain(0.1, 3))
    s.ball((-4, -8, 42), (3.6, 3, 1.8), WEED, look=grain(0.2)); s.ball((6, -6, 13), (2, 2.6, 4), WEED, look=grain(0.2))
    s.tube([(-3.4, -5.3, 31), (0, -5.3, 35.4), (3.4, -5.3, 31), (0, -5.3, 26.6), (-3.4, -5.3, 31)], 0.9, 0.9, RUNE, glow=0.5)
    s.tube([(0, -5.3, 26), (0, -5.3, 19)], 0.9, 0.9, RUNE, glow=0.5)
    s.drum((0, -2, 5), 4.4, 6.2, 5, GOLD, flat=0.8); s.ball((0, -2, 10.4), (4.8, 3.8, 0.9), SOOT)


def toad_eye(s):
    s.ring((0, 0, 12), 10.0, 2.7, GOLD)
    s.ball((0, 0, 20), (14, 9, 12), WART, look=grain(0.16, 4)); s.ball((0, 5, 21), (9.4, 6, 8.4), EYE, glow=0.25); s.box((0, 11, 21), (3, 2, 12), SOOT, soft=1)


COLOURS.update({"1": "46587e", "2": "7a90b4", "3": "a8bcd6", "4": "dde7f2", "5": "ffffff", "6": "3c8cc8", "7": "7cc8f4",
                "q": "10283c", "e": "1f5a78", "a": "3a8ca4", "j": "6cc0c8", "i": "b8ece4", "v": "d4c4a8", "x": "9a2c40", "z": "f07c6c"})
COLOURS.update({"A": "4e5468", "B": "757c90", "D": "a4acbc", "E": "d4dae4", "F": "9a64ec", "H": "e6d4ff", "M": "6ea04a", "V": "34384a"})
DRAWN = {
    "calling_stone": """
.....kkkkkk.....
....kMMDDBBk....
...kMMMEDBBAk...
...kDEDDHBBAk...
...kDEDHFHBAk...
...kDDHFBFHAk...
...kDEDHFHBAk...
...kDDDDHBBAk...
...kDEDBFBAMk...
...kDkkkkkkMk...
..kkkyYYYygkkk..
.kBEkgyyygkDBAk.
kBDDDkkkkkBBBBAk
kADBBBBBBBBAAAVk
kVAAAAAAAAAVVVVk
.kkkkkkkkkkkkkk.""",
    "yeti_fur": """
.....kkkkkk.....
....k444555k....
..kkk455543kkk..
.k44k334433k43k.
k4544k3333k4332k
k5443k6776k3332k
k444kk3773kk322k
k4433k4664k3322k
k343k544433k322k
k433k454433k321k
.kkk4544433k221k
..k454443332kkk.
..k445443322k...
..k544433232k...
..k4k43k332kk...
...k.kk.kkk.k...""",
    "crab_shield": """
......qqqq......
...qqqjjjaqqq...
..qjjjiijjaaeq..
.qjiiqjjjaqaaeq.
.qjijjqjjqaaaeq.
qjijjjjqqjaaaaeq
qjjqqjjvvaaqqaeq
qjjjjqvvvvqaaaeq
qjjaaqvzzvqaaeeq
qjaaajvzxvaaaeeq
qaaqqaavvaaqqeeq
.qaaaaqaaqaaaeq.
.qeaaqaaaaqeeeq.
..qeeaaaaaeeeq..
...qqqeeeeqqq...
......qqqq......""",
}


if __name__ == "__main__":
    s = Sculpture(48, 64, (24, 58))
    stone(s)
    made = s.print()
    sheet = Image.new("RGBA", (48, 64))
    sheet.paste(made, (0, 0))
    sheet.save(os.path.join(ART, "calling_stone.png"))
    s = Sculpture(80, 80, (40, 56))
    toad_eye(s)
    icon_of(s.print()).save(os.path.join(ICONS, "toad_eye.png"))
    for name, rows in DRAWN.items():
        drawn(rows).save(os.path.join(ICONS, name + ".png"))
    print("prizes of bosses")
