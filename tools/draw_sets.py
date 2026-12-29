"""How the four sets of 2.6 look that are not simply a wood, a stone or a brick: thatch, timber frame,
cobble and iron. draw_pieces.py, draw_steps.py and draw_roofs.py take it from here, so each set is
drawn from one palette. Nothing to run. All original."""
import draw_houses as houses
import draw_walls as walls

MORE = ["thatch", "timber", "cobble", "iron"]        # the rows below the bricks
SOLID = ("cobble", "iron")                            # drawn like stone: cut frames, thick posts
OAK = list(houses.OAK)


def _eight(*five):
    five = [walls.rgb(c) for c in five]
    return [houses.between(five, i * 4 / 7) for i in range(8)]


STRAW = _eight("4a3418", "7e5c26", "b48a3c", "dcb75c", "f8e29a")
PLASTER = _eight("6e5c50", "a8947e", "d8c8ac", "eee2c8", "fffaea")
CLAY = _eight("48241c", "743a2a", "9c553c", "bd7550", "dc9c72")      # roof and door of a timber house
COBBLE = _eight("2e2c30", "504e52", "78767a", "a3a19f", "d0cdc6")
IRON = _eight("1c212c", "363f50", "596578", "8592a6", "c6d2e0")
RAMPS = {"thatch": STRAW + OAK, "timber": OAK + PLASTER, "cobble": COBBLE, "iron": IRON}
LEAF = {"thatch": STRAW, "timber": CLAY, "cobble": OAK, "iron": IRON}           # doors and gates
TRIM = {"thatch": OAK, "timber": OAK, "cobble": COBBLE, "iron": IRON}           # round windows
LIGHT_PARTS = {"thatch": STRAW, "timber": PLASTER, "cobble": COBBLE, "iron": IRON}   # fences and pillars
P = 8            # where the second colour begins: plaster between beams, rope round straw


# --- Faces: `tile` across, `down` from the top ------------------------------------------------

def thatch(x, y):
    """Bundles of straw, standing up, held by two ropes."""
    if y in (walls.FACE, walls.FOOT):
        return 0
    tile, down = (x - 4) % 16, y - walls.FACE - 1
    if down in (5, 6, 16, 17):
        return P + (5, 3)[down in (6, 17)] - (1 if tile % 4 == 3 else 0) + (1 if (tile + down) % 3 == 0 else 0)
    bundle = tile % 4
    tone = (5, 6, 4, 2)[bundle] + (walls.chance(tile // 4, 7) - 0.5) * 1.2
    if walls.chance(tile, (down + tile * 3) // 5, 3) < 0.3:
        tone -= 1.4                                   # a darker stalk
    elif walls.chance(tile, (down + tile * 5) // 4, 4) < 0.18:
        tone += 1.2
    if down in (4, 15) or down < 1:
        tone -= 1                                     # drawn in by the rope
    if down in (7, 18):
        tone -= 1.6                                   # in its shade
    if down >= 22 and walls.chance(tile, 9) < 0.5:
        tone -= 2                                     # frayed at the foot
    return int(max(1, min(7, round(tone))))


def timber(x, y):
    """Oak beams with limed clay between them, and a brace in every upper corner."""
    if y in (walls.FACE, walls.FOOT):
        return 0
    tile, down = (x - 4) % 16, y - walls.FACE - 1
    if down < 4 or down > 20:                         # the beams above and below
        part = down if down < 4 else down - 21
        level = (6, 5, 4, 2)[part] if part < 4 else 2
        return level - (1 if walls.chance(tile // 3, part, 2) < 0.25 and level > 2 else 0)
    if tile in (0, 1, 14, 15):                        # half of a post on each side
        return {14: 6, 15: 5, 0: 4, 1: 2}[tile] - (1 if walls.chance(tile, down // 3, 6) < 0.2 else 0)
    side = min(tile - 2, 13 - tile)
    brace = 5 - (down - 4) - side
    if brace in (0, 1, -1):
        return (5, 6, 2)[brace] if tile < 8 else (4, 5, 2)[brace]
    if brace > 1:
        return P + 4                                  # the shaded corner behind it
    tone = 5.4
    if down == 4 or tile == 2:
        tone = 3
    elif down == 20:
        tone = 4
    tone += (walls.chance(tile // 2, down // 2, 8) - 0.5) * 1.6
    if walls.chance(tile, down, 5) < 0.05:
        tone -= 1.5
    return P + int(max(2, min(7, round(tone))))


STONES = [(2.4, 2.2, 3.0, 0.5), (8.1, 1.9, 2.8, -0.6), (13.4, 2.5, 2.8, 0.3), (5.0, 7.0, 2.9, -0.4), (10.8, 7.3, 3.1, 0.7), (0.1, 7.2, 2.7, -0.9),
          (2.8, 12.2, 3.0, 0.2), (8.2, 12.3, 2.8, 0.5), (13.5, 12.0, 2.9, -0.5)]


def cobble(x, y):
    """Round field stones in mortar, every one lit from the upper left."""
    if y in (walls.FACE, walls.FOOT):
        return 0
    tile, down = (x - 4) % 16, y - walls.FACE - 1
    best = None
    for a, b, r, tone in STONES + [(a + 8, b + 15, r, -t) for a, b, r, t in STONES]:
        dx, dy = (tile - a + 8) % 16 - 8, down - b
        far = ((dx / r) ** 2 + (dy / (r * 0.92)) ** 2) ** 0.5
        if best is None or far < best[0]:
            best = (far, dx / r, dy / r, tone)
    far, dx, dy, tone = best
    if far > 1.0:
        return 1                                      # mortar in the shade
    level = 4.4 + tone * 1.1 - 1.7 * dx - 2.2 * dy
    if far > 0.82 and dx + dy > 0.3:
        level -= 1
    if down < 2:
        level -= 1.5
    return int(max(2, min(7, round(level))))


def iron(x, y):
    """Plates with a bevelled edge, bolted on."""
    if y in (walls.FACE, walls.FOOT):
        return 0
    tile, down = (x - 4) % 16, y - walls.FACE - 1
    row, part = divmod(down, 12)
    if part == 11 or tile == 15:
        return 1                                      # the gap between two plates
    if part == 0 or tile == 0:
        return 6
    if part == 10 or tile == 14:
        return 2
    for a in (2, 12):
        for b in (2, 8):
            if (tile, part) == (a, b):
                return 7
            if (tile, part) in ((a + 1, b), (a, b + 1), (a + 1, b + 1)):
                return 1 if (tile, part) == (a + 1, b + 1) else 2
    level = 4 - (part - 5) * 0.12
    if (tile + part * 2 + row * 5) % 23 in (0, 1):
        level += 1                                    # a dull shine across it
    if walls.chance(tile, down, 12) < 0.08:
        level -= 1
    return int(max(2, min(6, round(level))))


# --- The end of a wall, 4 px wide, and its top ----------------------------------------------

def post(kind, i, y):
    down = y - walls.FACE - 1
    if kind == "thatch":
        if down in (5, 6, 16, 17):
            return P + (4, 5, 4, 2)[i] - (1 if down in (6, 17) else 0)
        return (4, 6, 5, 2)[i] - (1 if walls.chance(i, down // 4, 1) < 0.3 else 0)
    if kind == "timber":
        if down in (3, 20):
            return 1
        return (5, 6, 4, 2)[i] - (1 if walls.chance(i, down // 3, 1) < 0.2 else 0)
    return 1 if down % 12 == 11 else 7 if (i, down % 6) == (1, 2) else (6, 5, 4, 2)[i]   # iron


def top(kind, across, along, width):
    t = across / (width - 1)
    if kind == "thatch":                              # cut ends of straw
        spot = walls.chance(along % 16, across, 4)
        return 3 if spot < 0.22 else 7 if spot > 0.6 and t < 0.7 else 5 if t > 0.8 else 6
    if along % 16 == 9:
        return 2
    level = 7 if t < 0.2 else 5 if t < 0.8 else 3
    return 7 if along % 8 == 4 and 0.3 < t < 0.6 else level


# --- Roofs: `u` along the lower edge, `v` px up from it -----------------------------------------

def straw_roof(u, v, seed):
    """Thick layers of straw, each with a cut edge that throws a shadow."""
    row, part = divmod(v, 16)
    ragged = walls.chance(u // 2, row, seed) < 0.5
    if part == 0:
        return 3.0 if ragged else 5.6
    if part == 1:
        return 6.4 if ragged else 5.4
    if part == 15 or (part == 14 and ragged):
        return 0.9
    tone = 4.7 - part * 0.06
    lean = (u + part // 5) % 32
    tone += (walls.chance(lean, row, seed + 1) - 0.5) * 2.2
    if walls.chance(lean, part // 3 + row * 6, seed + 2) < 0.16:
        tone -= 1.6
    if part == 9:
        tone = 2.0 if u % 4 != 3 else 1.0             # the rod that holds it down
    elif part == 10:
        tone += 1.0
    return tone


def sheet_roof(u, v, seed):
    """Sheets of iron with a raised seam every 8 px."""
    x = u % 8
    if v % 32 == 0:
        return 1.0
    if v % 32 == 1:
        return 5.6
    if x < 3:
        return (6.6, 4.6, 1.2)[x]
    tone = 3.7 + (walls.chance(u // 8, v // 32, seed) - 0.5) * 0.8
    if walls.chance(u % 32, v % 32, seed + 3) < 0.06:
        tone -= 1
    return tone + (0.9 if (u + v) % 29 in (0, 1) else 0)


# --- Floors, 64 px that repeat every way ----------------------------------------------------------

def mat(x, y):
    """Woven straw: strands that go over and under."""
    a, b = x // 8, y // 8
    i, j = x % 8, y % 8
    along, across = (i, j) if (a + b) % 2 else (j, i)
    if along in (0, 7):
        return 1.6 if along == 7 else 2.6
    strand = across % 4
    return (5.8, 4.8, 3.8, 2.2)[strand] + (walls.chance(a, b, across // 4) - 0.5) - (0.7 if walls.chance(x, y, 2) < 0.12 else 0)


def herringbone(x, y):
    """Short oak boards, laid zigzag."""
    u, v = (x + y) % 64, (x - y) % 64
    if (x // 16) % 2:
        u, v = v, u
    board, part = divmod(v, 8)
    if x % 16 == 0 or part == 7:
        return 1.0
    tone = 4.3 + (walls.chance(board, x // 16, 3) - 0.5) * 1.8
    tone += 1.1 if part == 0 or x % 16 == 1 else -0.7 if part == 6 else 0
    return tone - (0.8 if walls.chance(u // 5, part, board) < 0.2 else 0)


def cobbled(x, y):
    """The stones of the wall, seen from above."""
    best = None
    for n in range(5):
        for m in range(-1, 5):
            for k, (a, b, r, tone) in enumerate(STONES):
                px, py = a + m * 16 + (n % 2) * 5, b + n * 15
                shift = walls.chance(m % 4, n % 4, k)
                dx, dy = (x - px + 32) % 64 - 32, (y * 60 / 64 - py + 30) % 60 - 30
                far = (dx / r) ** 2 + (dy / r) ** 2
                if best is None or far < best[0]:
                    best = (far, dx / r, dy / r, shift - 0.5)
    far, dx, dy, tone = best
    if far > 0.72:
        return 1.2
    return max(2.0, 4.4 + tone * 1.8 - 1.5 * dx - 1.8 * dy)


def plates(x, y):
    """Iron plates with raised lozenges, so you don't slip."""
    i, j = x % 32, y % 32
    if i == 31 or j == 31:
        return 0.8
    if i == 0 or j == 0:
        return 5.6
    if i == 30 or j == 30:
        return 2.0
    if (i in (3, 27) and j in (3, 27)):
        return 6.8
    if (i in (3, 4, 27, 28) and j in (3, 4, 27, 28)):
        return 1.6
    tone = 3.5 - (0.6 if walls.chance(x, y, 21) < 0.08 else 0)
    a, b = (i - 1) % 6 - 2, (j - 1) % 6 - 2
    if 0 < i < 31 and 0 < j < 31 and not (i in (1, 2, 3, 4, 5, 26, 27, 28, 29, 30) and j in (1, 2, 3, 4, 5, 26, 27, 28, 29, 30)):
        rising = ((i - 1) // 6 + (j - 1) // 6) % 2
        line = a + b if rising else a - b
        if abs(a) <= 2 and abs(b) <= 2 and line in (0, 1):
            tone = 5.6 if line == 0 else 1.9
    return tone


FACES = {"thatch": thatch, "timber": timber, "cobble": cobble, "iron": iron}
FLOORS = {"thatch": (mat, STRAW), "timber": (herringbone, OAK), "cobble": (cobbled, COBBLE), "iron": (plates, IRON)}
ROOFS = {"thatch": (straw_roof, STRAW), "timber": (None, CLAY), "cobble": (None, COBBLE), "iron": (sheet_roof, IRON)}


walls.POSTS.update({kind: (lambda i, y, kind=kind: post(kind, i, y)) for kind in ("thatch", "timber", "iron")})
walls.TOPS.update({kind: (lambda across, along, width, kind=kind: top(kind, across, along, width)) for kind in ("thatch", "iron")})


walls.SHORT["timber"] = lambda down, high: down if down < 4 else down + 25 - high if down >= high - 4 else down + 8   # beam, clay, beam


def use(name):
    walls.WOOD[:] = RAMPS[name]
    walls.face = FACES[name]
    walls.KIND = "stone" if name == "cobble" else name
