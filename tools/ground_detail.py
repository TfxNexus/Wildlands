"""Small things pressed into the ground so that it isn't flat: tufts, ripples, slabs, cracks, clods.
Used by terrain_rows() in generate_art.py for every ground, so for draw_soils.py too. All original.

Each stamp is light on its upper left and dark on its lower right, like everything else (D-103).
In a stamp 1 2 3 make the ground darker, a b c lighter, and a dot leaves it.
None of them crosses the border of its tile, so any two pictures join up.
"""
import random

T = 16
DARK = {"1": 0.16, "2": 0.32, "3": 0.5}
LIGHT = {"a": 0.14, "b": 0.3, "c": 0.5}

TUFT = [["c...b", "a.c.a", "2a2a2", ".323."], ["..c", "b.a", "2a2", ".3."], ["b..c", "a2.a", "2a2a", ".332"]]
BLADES = [["b.", "a2", ".3"], ["c", "a", "3"]]
LEAF = [["bc.", "2ab", ".32"], [".cb", "ba2", "32."], ["cb", "a3", "3."]]
TWIG = [["c......", "2bb....", ".32bbb.", "...3322"], ["....bc", "..bb23", "bb233.", "33...."]]
RIPPLE = [["..bbcc..", "bb1112bb", "12....21"], [".bccb...", "b1112bb.", "2....12b"]]
DUNE = [["..bbccbb..", "bb11112bbb", "112....211"], ["...bccb..", ".bb1122bb", "b12....21"]]
PEBBLE = [["cb", "a2", "33"], ["bcb", "aa2", "333"], ["cb.", "ba2", ".33"]]
PIT = [["232.", "3112", ".bcb"]]
CRACK = [["3....", "b33..", "..b33", "....b"], ["..3..", "..b3.", "333b3", "bbb.b"], ["....3.", "..33b.", "33bb..", "bb...."]]
DRIFT = [["..bccb..", ".cc..ab.", "1......1", ".122221."], ["...bcc..", "bcc...b.", ".1....11", "..12221."]]
MOSS = [[".bcb.", "bcaa1", "aa122", "1233."], [".cb.", "bab2", "a123", ".33."]]
PUDDLE = [[".2333.", "23b133", "331cb3", ".b33b."]]
SLAB = [[".bccccb.", "bcaaaa12", "ba.a..12", "a....123", "1211223.", ".333333."],
        [".bcccb.", "caaa..2", "ba...13", "1a.1123", ".33333."],
        ["bcccccb..", "caa...a2.", "a....a.23", "12111..13", ".33332223", ".....333."]]
CLOD = [[".bb.", "ba12", "1223", ".33."], ["bcb.", "aa12", ".233"]]
SMEAR = [["bccccb.", "1aaaab.", ".22222."]]
SHINE = [["....cb", "..cb1.", "cb1...", "1....."], ["c....", "bc...", ".1cc.", "..1bc", "....1"]]

# dark colour, light colour, then what lies there: (stamps, least, most)
KINDS = [
    ((150, 104, 58), (255, 250, 220), [(RIPPLE, 1, 3), (PEBBLE, 0, 1), (PIT, 0, 1)]),            # sand
    ((34, 34, 52), (226, 226, 236), [(SLAB, 0, 2), (CRACK, 0, 1), (PEBBLE, 0, 2)]),          # stone
    ((140, 82, 36), (255, 244, 206), [(DUNE, 1, 3), (CRACK, 0, 1), (PEBBLE, 0, 1)]),              # desert
    ((24, 40, 24), (190, 210, 110), [(LEAF, 1, 3), (TWIG, 0, 1), (TUFT, 1, 1)]),                  # forest
    ((34, 72, 30), (224, 242, 136), [(TUFT, 1, 3), (BLADES, 1, 4)]),                              # grass
    ((96, 132, 186), (255, 255, 255), [(DRIFT, 1, 3), (PIT, 0, 1)]),                             # snow
    ((22, 32, 24), (184, 200, 112), [(MOSS, 1, 2), (PUDDLE, 0, 1), (BLADES, 1, 2)]),              # swamp
    ((46, 40, 46), (240, 232, 214), [(SLAB, 0, 2), (PEBBLE, 1, 3), (CRACK, 0, 1)]),          # mountain
    ((14, 12, 24), (166, 164, 186), [(SLAB, 0, 2), (CRACK, 0, 1), (PEBBLE, 1, 2)]),          # cave
    ((42, 24, 18), (226, 178, 126), [(CLOD, 2, 3), (PEBBLE, 0, 1), (CRACK, 0, 1)]),               # dirt
    ((92, 40, 26), (246, 196, 160), [(SMEAR, 0, 2), (CRACK, 0, 2)]),                             # clay
    ((22, 14, 14), (178, 150, 122), [(PUDDLE, 1, 1), (CLOD, 1, 2)]),                              # mud
    ((34, 34, 42), (224, 222, 222), [(PEBBLE, 1, 3)]),                                          # gravel
    ((74, 128, 184), (255, 255, 255), [(SHINE, 1, 3)]),                                          # ice
    ((132, 122, 122), (255, 255, 255), [(SMEAR, 0, 2), (CRACK, 0, 2)]),                          # white clay
    ((34, 48, 74), (182, 204, 226), [(SMEAR, 0, 2), (CRACK, 0, 2)]),                             # blue clay
    ((20, 14, 34), (150, 134, 188), [(SLAB, 0, 2), (CRACK, 0, 1), (PIT, 0, 1)]),                # the Deeps
    ((24, 14, 10), (176, 134, 90), [(TWIG, 1, 2), (CLOD, 0, 2), (PEBBLE, 0, 1)]),                # root caves (draw_regions.py)
    ((58, 100, 152), (238, 252, 255), [(SHINE, 1, 2), (CRACK, 0, 2)]),                           # ice caves
    ((110, 62, 30), (248, 220, 160), [(RIPPLE, 1, 2), (SLAB, 0, 1), (PEBBLE, 0, 1)]),             # sandstone halls
    ((16, 22, 12), (150, 168, 92), [(MOSS, 1, 2), (PUDDLE, 0, 1)]),                              # fungus bogs
    ((26, 44, 54), (196, 220, 210), [(PUDDLE, 0, 1), (PEBBLE, 1, 3), (RIPPLE, 0, 1)]),            # sea caves
    ((36, 30, 78), (206, 206, 246), [(SHINE, 1, 2), (CRACK, 0, 1)]),                             # crystal fields
    ((28, 38, 50), (166, 186, 194), [(RIPPLE, 1, 2), (PEBBLE, 0, 2), (PUDDLE, 0, 1)]),           # sunless sea
    ((36, 30, 40), (170, 158, 158), [(CRACK, 0, 2), (PIT, 0, 1)]),                               # buried city
]


def mix(a, b, share):
    return tuple(round(a[i] * (1 - share) + b[i] * share) for i in range(3)) + (255,)


def detailed(level, version, picture):
    """The same 16 px picture with things on it. `version` 0 is also used where grounds meet."""
    dark, light, inside = KINDS[level]
    out = picture.copy()
    taken = set()

    def lay(stamp, x, y):
        spots = {((x + i) % T, (y + j) % T): k for j, row in enumerate(stamp) for i, k in enumerate(row) if k != "."}
        around = {((a + i) % T, (b + j) % T) for a, b in spots for i in (-1, 0, 1) for j in (-1, 0, 1)}
        if around & taken:
            return False
        taken.update(spots)
        for at, k in spots.items():
            c = out.getpixel(at)
            out.putpixel(at, mix(c, dark, DARK[k]) if k in DARK else mix(c, light, LIGHT[k]))
        return True

    rng = random.Random(5100 + level * 20 + version)
    for stamps, least, most in inside:
        for _ in range(rng.randint(least, most)):
            for _ in range(30):
                stamp = rng.choice(stamps)
                if lay(stamp, rng.randrange(0, T + 1 - len(stamp[0])), rng.randrange(0, T + 1 - len(stamp))):
                    break
    return out
