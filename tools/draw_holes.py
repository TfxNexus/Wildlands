"""The holes in the ground you can climb into (landmarks.gd), 112 px each: a sinkhole in grass,
one in the desert and a crevasse in the snow. draw_ways.py puts them into ways.png.

You look in from the south: the far wall shows with its soil, stones and roots, below it the
floor of the cave where the daylight falls, and the near wall is hidden by its own edge.
All original. Light comes from the north-west, as everywhere.
"""
import math
import random

from PIL import Image

N = 112
VOID = (16, 12, 22)


def hexed(*codes):
    return [tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) for c in codes]


FLOOR = hexed("130f1c", "1c1628", "282033", "372d44", "4a3e56", "625468", "80707c", "a39386")   # dark to daylight
SOIL = hexed("1f1417", "2e1d1b", "422a22", "5a3a2a", "744d34", "8f6442")
LEAF = hexed("16301f", "24502a", "3a7030", "5b9238", "86b544", "b9d867")
DRY = hexed("3c2a1c", "5e4326", "856233", "ab8444", "cfa95c", "ecd08a")
WOOD = hexed("22120f", "40241a", "633a26", "8a5836", "b27c4c", "d9ab72")
ROPE = hexed("3d2a1c", "7a5a34", "b08c50", "d9bd80", "f3e2b4")
ICE = hexed("0c1730", "13284c", "1c4070", "2a5f9a", "4585c0", "6fb0dc", "a4d8f0", "dcf4fc")
SNOW = hexed("6f8fb4", "9cb8d4", "c4d8e8", "e4eef4", "fbfdfd")
CAP = hexed("2a4a6a", "3f8fa8", "7fe0dc", "dcfff4")


def mix(a, b, t):
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))


def rnd(*key):
    n = 1469598103
    for k in key:
        n = ((n ^ (int(k) & 0xffffffff)) * 16777619) & 0xffffffff
        n ^= n >> 13
    return ((n * 2654435761) & 0xffffffff) / 0xffffffff


def noise(x, y, seed):
    i, j = math.floor(x), math.floor(y)
    u, v = x - i, y - j
    u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
    a = rnd(i, j, seed) * (1 - u) + rnd(i + 1, j, seed) * u
    b = rnd(i, j + 1, seed) * (1 - u) + rnd(i + 1, j + 1, seed) * u
    return a * (1 - v) + b * v


def pick(colours, tone):
    return colours[max(0, min(len(colours) - 1, int(math.floor(tone))))]


class Canvas:
    def __init__(self):
        self.img = Image.new("RGBA", (N, N))
        self.p = self.img.load()

    def put(self, x, y, colour, alpha=255):
        if not (0 <= x < N and 0 <= y < N):
            return
        if alpha < 255 and self.p[x, y][3]:
            colour, alpha = mix(self.p[x, y], colour, alpha / 255), max(alpha, self.p[x, y][3])
        self.p[x, y] = tuple(colour[:3]) + (alpha,)

    def boulder(self, cx, cy, rx, ry, colours, seed, shade=0.0, shadow=FLOOR[0]):
        """A round stone: lit from the upper left, with a crack, grain and a shadow."""
        for x in range(int(cx - rx - 2), int(cx + rx + 5)):
            for y in range(int(cy), int(cy + ry + 3)):
                if ((x - cx - 2) / (rx + 1)) ** 2 + ((y - cy - ry * 0.45) / (ry * 0.75 + 0.5)) ** 2 <= 1:
                    self.put(x, y, shadow, 150)
        for x in range(int(cx - rx - 1), int(cx + rx + 2)):
            for y in range(int(cy - ry - 1), int(cy + ry + 2)):
                bump = 0.16 * (noise(x / 2.5, y / 2.5, seed) - 0.5)
                a, b = (x - cx) / rx, (y - cy) / ry
                d = a * a + b * b + bump
                if d > 1.05:
                    continue
                light = 3.1 - 1.7 * a * 0.8 - 1.9 * b + 0.9 * (noise(x / 1.6, y / 1.6, seed + 5) - 0.5) - shade
                if abs(a * 0.7 + b - 0.25 + 0.5 * (noise(x / 3, y / 3, seed + 9) - 0.5)) < 0.11 and rx > 3:
                    light -= 1.6
                if d > 0.8 and a + b > 0.1:
                    light -= 1.2
                self.put(x, y, pick(colours, max(0.0, light)))


class Hole:
    """`top(x)`, `low(x)`: the far and the near edge. `deep`: px of wall that show."""

    def __init__(self, canvas, top, low, x0, x1, deep, seed):
        self.c, self.x0, self.x1, self.deep, self.seed = canvas, x0, x1, deep, seed
        self.tops = {x: round(top(x)) for x in range(x0, x1 + 1)}
        self.lows = {x: round(low(x)) for x in range(x0, x1 + 1)}
        self.middle, self.half = (x0 + x1) / 2, (x1 - x0) / 2

    def inside(self, x, y):
        return x in self.tops and self.tops[x] <= y <= self.lows[x]

    def side(self, x):
        return (x - self.middle) / self.half

    def wall(self, x):         # the last row of the wall
        uneven = 3.4 * (noise(x / 6, 3, self.seed) - 0.5) + 1.6 * (noise(x / 2.4, 8, self.seed) - 0.5)
        return self.tops[x] + round(self.deep * (1 - 0.42 * abs(self.side(x)) ** 2.6) + uneven)

    def out(self, x, y, reach=8):
        """How far outside of the hole, in px."""
        best = 99.0
        for i in range(-reach, reach + 1):
            if x + i in self.tops:
                t, l = self.tops[x + i], self.lows[x + i]
                j = 0 if t <= y <= l else (t - y if y < t else y - l)
                best = min(best, math.hypot(i, j * 1.25))
        return best

    def stones(self, wide, tall):
        points = []
        for row in range(-1, int(self.deep / tall) + 3):
            for col in range(-1, int((self.x1 - self.x0) / wide) + 3):
                points.append((self.x0 + (col + 0.5 * (row % 2) + 0.75 * rnd(col, row, self.seed)) * wide,
                               (row + 0.7 * rnd(row, col, self.seed + 3)) * tall, rnd(col, row, self.seed + 7)))
        return points


def rock_wall(h, tones, soil, topsoil):
    """Soil at the top, stones below it, each one rounded, darker the deeper they are."""
    points = h.stones(9.5, 6.6)
    dark = [mix(tones[0], VOID, 0.75), mix(tones[0], VOID, 0.4)] + list(tones[:6])
    for x in range(h.x0, h.x1 + 1):
        s = h.side(x)
        for y in range(h.tops[x], min(h.wall(x), h.lows[x]) + 1):
            down = y - h.tops[x]
            near = sorted((math.hypot((x - px) / 1.35, down - py), px, py, r) for px, py, r in points if abs(px - x) < 20)[:2]
            (d1, px, py, r), d2 = near[0], near[1][0]
            depth = down / h.deep
            tone = 5.9 + (r - 0.5) * 1.5 - 5.0 * depth ** 1.15
            tone += -(x - px) * 0.10 - (down - py) * 0.27              # each stone is round
            tone += 1.1 * max(0.0, s - 0.25) - 1.5 * max(0.0, -s - 0.35)   # the east wall is lit, the west in shade
            tone += (noise(x / 1.7, y / 1.7, h.seed + 11) - 0.5) * 1.1
            if d2 - d1 < 0.95:
                tone -= 2.3
            elif d2 - d1 < 1.9 and down < py:
                tone += 0.8                                            # the lit upper edge of a stone
            colour = pick(dark, tone)
            band = topsoil + 2.2 * (noise(x / 5, 1, h.seed + 2) - 0.5) * 2
            if down < band:
                grain = 3.6 - 2.0 * down / band + (noise(x / 1.5, y / 1.3, h.seed + 4) - 0.5) * 2.2 + 0.6 * s
                if rnd(x // 2, y // 2, h.seed + 6) > 0.93:
                    grain += 1.7                                       # little stones in it
                colour = pick(soil, grain)
            elif down < band + 1:
                colour = mix(colour, soil[0], 0.65)
            h.c.put(x, y, colour)


def ice_wall(h):
    """Tall facets of blue ice, with white edges and trapped bubbles."""
    for x in range(h.x0, h.x1 + 1):
        for y in range(h.tops[x], h.lows[x] + 1):
            down = y - h.tops[x]
            lean = x + down * 0.32 + 2.5 * (noise(x / 9, y / 7, h.seed) - 0.5)
            facet = math.floor(lean / 5.5)
            into = lean / 5.5 - facet
            tone = 7.0 - 6.4 * (down / h.deep) ** 0.8 + (rnd(facet, 1, h.seed) - 0.5) * 2.0 - into * 0.9
            layer = math.sin((down + 1.5 * noise(x / 8, 2, h.seed)) * 0.95) > 0.8
            if into < 0.17:
                tone += 1.5
            elif into > 0.86:
                tone -= 1.1
            tone += -0.7 if layer else 0
            tone += (noise(x / 1.6, y / 2.2, h.seed + 4) - 0.5) * 0.9
            if rnd(x, y, h.seed + 9) > 0.985 and tone > 2:
                tone += 1.6
            h.c.put(x, y, pick(ICE, tone))


def cave_floor(h, lit, tint):
    """Flagstones and gravel, bright where the light comes down, black under the walls."""
    cx, cy, rx, ry = lit
    points = [(cx + (c + 0.5 * (r % 2) + 0.7 * rnd(c, r, 21)) * 7.5, cy + (r + 0.6 * rnd(r, c, 22)) * 4.6, rnd(c, r, 23))
              for c in range(-9, 9) for r in range(-8, 8)]
    for x in range(h.x0, h.x1 + 1):
        for y in range(h.wall(x) + 1, h.lows[x] + 1):
            far = math.sqrt(((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2) + 0.35 * (noise(x / 6, y / 4, h.seed + 31) - 0.5)
            light = 7.6 - 4.6 * far
            d = sorted((math.hypot(x - px, (y - py) * 1.6), py, r) for px, py, r in points if abs(px - x) < 14 and abs(py - y) < 9)[:2]
            if len(d) == 2:
                light += (d[0][2] - 0.5) * 1.2 - (y - d[0][1]) * 0.12
                light -= 1.4 if d[1][0] - d[0][0] < 0.9 else 0
            light += (noise(x / 1.4, y / 1.4, h.seed + 33) - 0.5) * 0.9
            under = y - h.wall(x)
            light -= max(0.0, 2.4 - under * 0.6)          # the wall keeps the sky away
            colour = pick(FLOOR, light)
            if light > 4:
                colour = mix(colour, tint, 0.16)
            h.c.put(x, y, colour)


def trodden(h, tones, reach, seed, bare):
    """Broken ground round the edge that fades into whatever lies there, with cracks."""
    for x in range(h.x0 - 9, h.x1 + 10):
        for y in range(N):
            if h.inside(x, y):
                continue
            d = h.out(x, y)
            if d > reach + 2.5:
                continue
            n = noise(x / 3.2, y / 2.4, seed) + 0.35 * (noise(x / 1.4, y / 1.4, seed + 1) - 0.5)
            if d < 1.6 or d < reach * (0.25 + n):
                south = y > h.tops.get(x, 60) + 10
                tone = 4.4 - 0.32 * d + (n - 0.5) * 2.4 + (0.5 if south else -0.2)
                a = math.atan2(y - 66, x - h.middle)
                if abs(((a * 7.0 + 0.8 * noise(x / 5, y / 5, seed + 3)) % 1.7) - 0.5) < 0.07 and d > 1:
                    tone = 1.2                                     # cracks run outwards
                h.c.put(x, y, pick(tones, max(0.0, tone)), 255 if d < bare else 205 if d < bare + 1.6 else 120)


def near_edge(h, tones, seed):
    """The lip on your side: a lit crust, its thickness, and a dark line where you look down."""
    for x in range(h.x0, h.x1 + 1):
        y = h.lows[x]
        h.c.put(x, y, mix(tones[0], VOID, 0.5))
        h.c.put(x, y - 1, VOID, 170)
        h.c.put(x, y + 1, pick(tones, 4.6 + (rnd(x // 2, seed) - 0.5) * 1.8))
        h.c.put(x, y + 2, pick(tones, 3.4 + (rnd(x // 3, seed + 1) - 0.5) * 2))


def blade(c, x, y, long, lean, colours, tone, down=1):
    for i in range(long):
        c.put(x + round(lean * i * i / max(1, long)), y + down * i, pick(colours, tone + (1.2 if i >= long - 2 else 0) * -down + (0.8 if i == 0 and down > 0 else 0)))


def turf(h, colours, seed):
    """Grass that hangs over the far edge and stands up along the near one."""
    for x in range(h.x0 + 1, h.x1):
        clump = noise(x / 4.5, 5, seed)
        top = h.tops[x]
        for y in range(top - 3, top + 1):
            h.c.put(x, y, pick(colours, 3.2 + 1.6 * (noise(x / 1.5, y / 1.5, seed) - 0.3) + (0.8 if y < top - 1 else 0)))
        blade(h.c, x, top, 2 + int(clump * 7) + (rnd(x, seed) > 0.7) * 2, (rnd(x, seed + 2) - 0.5) * 1.6, colours, 2.3 + 2.0 * rnd(x, seed + 1))
        if rnd(x, seed + 3) > 0.45:
            blade(h.c, x, top - 2, 2 + int(3 * rnd(x, seed + 4)), (rnd(x, seed + 5) - 0.5) * 2, colours, 3 + rnd(x, seed + 6) * 1.6, -1)
    for x in range(h.x0 - 1, h.x1 + 2):
        low = h.lows.get(x, h.lows.get(x + 1, h.lows.get(x - 1)))
        if noise(x / 4, 9, seed) > 0.36:
            blade(h.c, x, low + 2, 3 + int(5 * noise(x / 3, 11, seed)), (rnd(x, seed + 8) - 0.5) * 2.2, colours, 1.9 + 2.2 * rnd(x, seed + 7), -1)
        if rnd(x, seed + 12) > 0.5:
            h.c.put(x, low + 2, pick(colours, 2 + 2 * rnd(x, seed + 13)))


def roots(h, colours, seed, many):
    for i in range(many):
        x = h.x0 + 8 + int((h.x1 - h.x0 - 16) * (i + 0.6 * rnd(i, seed)) / many)
        y = h.tops[x] + 2
        long = 7 + int(13 * rnd(i, seed + 1) * (1 - 0.5 * abs(h.side(x))))
        fx = float(x)
        for step in range(long):
            fx += (noise(step / 3, i * 7, seed) - 0.5) * 1.5
            h.c.put(round(fx) + 1, y + step, VOID, 110)
            h.c.put(round(fx), y + step, pick(colours, 4.4 - 2.6 * step / long))
            if step < 3:
                h.c.put(round(fx) + 1, y + step, pick(colours, 2.2))
            if step == long // 2:                      # it forks
                way = 1 if rnd(i, seed + 2) > 0.5 else -1
                for k in range(1, 5):
                    h.c.put(round(fx) + way * ((k + 1) // 2), y + step + k, pick(colours, 2.6 - k * 0.3))


def vine(h, x, long, seed):
    y = h.tops[x]
    for step in range(long):
        at = x + round(1.3 * math.sin(step * 0.45 + seed))
        h.c.put(at + 1, y + step, VOID, 100)
        h.c.put(at, y + step, LEAF[1])
        if step % 3 == 1:
            way = 1 if (step // 3 + seed) % 2 else -1
            tone = 4.6 - 2.3 * step / long
            h.c.put(at + way, y + step, pick(LEAF, tone))
            h.c.put(at + 2 * way, y + step, pick(LEAF, tone + 0.8))
            h.c.put(at + way, y + step + 1, pick(LEAF, tone - 1.4))
            h.c.put(at + 2 * way, y + step + 1, pick(LEAF, tone - 0.6))


def tuft(c, x, y, tall, colours, seed, many=7):
    """Ferns and grass, seen from the side."""
    for i in range(many):
        lean = (i - (many - 1) / 2) / many * 2
        for step in range(int(tall * (1 - 0.35 * abs(lean)))):
            c.put(round(x + lean * step * 0.95), round(y - step + abs(lean) * step * 0.35),
                  pick(colours, 1.6 + 2.6 * step / tall + (0.8 if lean < 0 else -0.2) + rnd(i, step, seed) * 0.6))


def mushroom(c, x, y, big):
    c.put(x, y, FLOOR[7]); c.put(x, y - 1, FLOOR[6])
    if big:
        for i, tone in ((-2, 1), (-1, 2), (0, 3), (1, 2), (2, 1)):
            c.put(x + i, y - 2, CAP[tone if abs(i) < 2 else 0])
        for i, tone in ((-1, 3), (0, 3), (1, 2)):
            c.put(x + i, y - 3, CAP[tone])
    else:
        for i in (-1, 0, 1):
            c.put(x + i, y - 2, CAP[2 if i < 1 else 1])


def shaft(h, x, wide, lean, strong, tint):
    """A pale ray that comes down from the upper left."""
    for y in range(N):
        for i in range(wide):
            at = round(x + y * lean) + i
            if h.inside(at, y) and y > h.tops[at] + 5:
                fade = min(1.0, (y - h.tops[at] - 5) / 9)
                h.c.put(at, y, tint, int(strong * fade * (1 if 0 < i < wide - 1 else 0.5)))


def rope_down(c, x, top, bottom, edge):
    """A stout post in the ground, its rope over the edge, knotted, with a tail on the floor."""
    for i in range(-3, 9):                               # earth stamped down round it
        for j in range(-1, 3):
            if (i - 2.5) ** 2 / 30 + (j - 0.5) ** 2 / 3 <= 1:
                c.put(x + i, top + 10 + j, SOIL[3 if j < 1 else 2], 230)
    for j in range(12):
        for i in range(6):
            edge_px = i in (0, 5) or j in (0,)
            tone = 0 if edge_px else (5 if i == 1 else 4 if i == 2 else 3 if i == 3 else 2)
            if not edge_px and rnd(i, j // 3, 77) > 0.72:
                tone -= 1
            c.put(x + i, top + j, WOOD[max(0, tone)])
    for i in range(1, 5):                                # its cut top
        c.put(x + i, top + 1, WOOD[5]); c.put(x + i, top, WOOD[1])
    c.put(x + 2, top + 1, WOOD[3])
    for j in range(5, 9):                                # the rope goes round it
        for i in range(-1, 7):
            c.put(x + i, top + j, ROPE[0] if i in (-1, 6) else ROPE[4 if (i + j) % 3 == 0 and i < 4 else 3 if (i + j) % 3 else 2])
    for y in range(top + 9, bottom + 1):
        sway = round(0.7 * math.sin((y - edge) * 0.14)) if y > edge else 0
        dim = max(0.0, (y - edge) / max(1, bottom - edge)) * 0.32
        knot = y > edge + 3 and (y - edge) % 8 < 3
        for i in range(-1 if knot else 0, 3 if knot else 2):
            twist = (y + i) % 4
            tone = 4 if twist == 0 else 3 if twist in (1, 2) else 2
            if i == (2 if knot else 1):
                tone = 1
            if knot and (y - edge) % 8 == 2:
                tone = max(1, tone - 1)
            c.put(x + 2 + i + sway, y, mix(ROPE[tone], VOID, dim))
        c.put(x + 4 + sway + (1 if knot else 0), y, VOID, 120)
    for k in range(9):                                   # the end lies on the ground
        c.put(x + 4 + k, bottom + 1 + round(1.2 * math.sin(k * 0.9)), mix(ROPE[3 if k % 3 else 4], VOID, 0.25))
        c.put(x + 4 + k, bottom + 2 + round(1.2 * math.sin(k * 0.9)), FLOOR[1], 200)


def shape(seed, x0, x1, middle, up, down):
    cx, half = (x0 + x1) / 2, (x1 - x0) / 2 + 0.6
    arc = lambda x: max(0.0, 1 - ((x - cx) / half) ** 2) ** 0.44
    rough = lambda x, s: 4.4 * (noise(x / 13, s, seed) - 0.5) + 2.0 * (noise(x / 5, s + 5, seed) - 0.5)
    return (lambda x: middle - up * arc(x) + rough(x, 1) * min(1, arc(x) * 1.6),
            lambda x: middle + 1 + down * arc(x) + rough(x, 20) * min(1, arc(x) * 1.6))


def sinkhole(tones, green, seed):
    c = Canvas()
    top, low = shape(seed, 8, 103, 68, 34, 31)
    h = Hole(c, top, low, 8, 103, 36, seed)
    ground = list(tones[:6])
    soil = SOIL if green else [mix(s, t, 0.55) for s, t in zip(SOIL, tones[:6])]
    grass = LEAF if green else DRY
    trodden(h, ground, 6.5 if green else 7.5, seed + 1, 2.2 if green else 3.4)
    rock_wall(h, tones, soil, 7.5)
    tint = (255, 240, 200)
    cave_floor(h, (60, 85, 36, 15), tint)
    # a ledge that is left of the ground that fell
    for x in range(72, 93):
        y = h.tops[x] + 15 + round(1.6 * noise(x / 3, 2, seed))
        for j in range(4):
            if h.inside(x, y + j) and 72 + j < x < 93 - j:
                c.put(x, y + j, tones[5] if j == 0 else tones[4] if j == 1 else tones[2] if j == 2 else tones[0])
        if h.inside(x, y + 4):
            c.put(x, y + 4, VOID, 150)
        if green and rnd(x, 41) > 0.35:
            blade(c, x, y, 1 + int(3 * rnd(x, 42)), 0, LEAF, 3, -1)
            c.put(x, y, LEAF[3 if rnd(x, 43) > 0.5 else 4])
    roots(h, SOIL if green else DRY, seed + 5, 9 if green else 6)
    for i in range(26):                                  # rubble along the foot of the wall
        x = h.x0 + 9 + int((h.x1 - h.x0 - 18) * rnd(i, seed + 61))
        y = h.wall(x) + 1 + int(4 * rnd(i, seed + 62))
        r = 1.4 + 2.0 * rnd(i, seed + 63)
        if h.inside(x, y + 4) and h.inside(x + 4, y + 3):
            c.boulder(x, y, r * 1.3, r, ground, seed + i, 2.2)
    for x, y, rx, ry, s in ((70, 84, 7.5, 5.2, 0.2), (61, 87, 5.6, 4.0, 0), (79, 88, 4.6, 3.4, 0.5), (53, 89, 3.4, 2.5, 0.5), (70, 91, 3.2, 2.3, 0.3)):
        c.boulder(x, y, rx, ry, ground, seed + int(x), s)
    if green:                                            # turf that came down with them
        for x in range(64, 77):
            y = 84 - round(4.8 * math.sqrt(max(0, 1 - ((x - 70) / 7.5) ** 2)))
            c.put(x, y, LEAF[4]); c.put(x, y + 1, LEAF[3 if x % 3 else 2])
            if x % 2:
                blade(c, x, y, 2 + x % 3, (x - 70) * 0.12, LEAF, 4, -1)
        tuft(c, 46, 87, 8, LEAF, seed + 3)
        tuft(c, 86, 86, 7, LEAF, seed + 4, 6)
        for x, y, big in ((28, 82, True), (32, 84, False), (24, 85, False), (90, 78, True), (94, 80, False)):
            mushroom(c, x, y, big)
        for x, long in ((22, 19), (56, 13), (68, 21), (95, 14)):
            vine(h, x, long, seed + x)
    else:
        for x in range(34, 52):                          # sand that runs in
            for y in range(h.tops[x] + 4, 82):
                spread = 1.2 + (y - h.tops[x]) * 0.16
                if abs(x - 43 + 0.6 * math.sin(y * 0.4)) < spread:
                    c.put(x, y, pick(ground, 5.6 - (y - h.tops[x]) * 0.035 + (rnd(x, y, 5) - 0.6) * 1.5))
        for x in range(28, 60):
            for y in range(74, 91):
                foot = 87 - 3.4 * ((x - 43) / 15) ** 2 + 2 * (noise(x / 3, 4, 12) - 0.5)      # round at the front too
                heap = ((x - 43) / 15) ** 2 + ((y - foot) / 12) ** 2
                if heap <= 1 and y <= foot and h.inside(x, y):
                    c.put(x, y, pick(ground, 5.8 - 2.4 * max(0, (x - 40) / 15) - 1.5 * max(0, 1 - (foot - y) / 3.5) + (noise(x / 2, y / 1.2, 9) - 0.5) * 1.6))
                elif 0 < y - foot < 2 and abs(x - 43) < 14 and h.inside(x, y):
                    c.put(x, y, FLOOR[0], 170)
        for x, y in ((83, 82), (84, 81), (85, 81), (86, 82), (84, 83), (85, 83)):   # an old skull
            c.put(x, y, (232, 220, 190) if y < 83 else (170, 150, 120))
        c.put(84, 82, VOID); c.put(86, 82, VOID); c.put(85, 82, (232, 220, 190))
    shaft(h, 12, 7, 0.42, 26, tint); shaft(h, 24, 11, 0.42, 34, tint); shaft(h, 41, 4, 0.42, 24, tint)
    near_edge(h, ground, seed)
    if green:
        turf(h, LEAF, seed + 8)
    else:
        for x in range(h.x0 + 1, h.x1):                  # a crust of baked sand sticks out
            y = h.tops[x]
            c.put(x, y - 1, tones[5]); c.put(x, y, tones[4]); c.put(x, y + 1, tones[3])
            c.put(x, y + 2, tones[1] if rnd(x // 2, 3) > 0.4 else tones[2]); c.put(x, y + 3, VOID, 90)
        for x, y in ((18, 47), (90, 45), (99, 90)):
            tuft(c, x, y, 7, DRY, x, 7)
    for x, y, r in ((14, 92, 3.0), (20, 97, 2.0), (97, 45, 2.8), (92, 41, 1.8), (100, 86, 2.4)):   # stones on the grass
        c.boulder(x, y, r * 1.3, r, ground, x, 0, (20, 22, 30))
        if green:
            for i in range(-3, 4):
                if rnd(x, i, 4) > 0.4:
                    c.put(x + i, y + round(r), LEAF[2 + (i + x) % 3])
    if green:
        for x, y, colour in ((30, 100, (255, 214, 92)), (77, 101, (240, 244, 255)), (103, 60, (255, 214, 92)), (15, 44, (214, 150, 230))):
            for i, j in ((0, -1), (-1, 0), (1, 0), (0, 1)):
                c.put(x + i, y + j, colour)
            c.put(x, y, (250, 160, 60)); c.put(x, y + 2, LEAF[2]); c.put(x + 1, y + 3, LEAF[3])
    at = 40
    rope_down(c, at, h.tops[at + 2] - 12, 85, h.tops[at + 2] + 1)
    return c.img


def crevasse():
    seed = 17
    c = Canvas()
    bend = lambda x: 88 - (x - 56) * 0.17 + 5.5 * math.sin(x * 0.085) + 3 * (noise(x / 7, 1, seed) - 0.5)
    wide = lambda x: max(0.0, min(1.0, (x - 4) / 30, (108 - x) / 34)) ** 0.8
    chip = lambda x, s: 3.6 * (noise(x / 4.5, s, seed) - 0.5) * min(1, wide(x) * 2)
    h = Hole(c, lambda x: bend(x) - 19 * wide(x) + chip(x, 3), lambda x: bend(x) + 9 * wide(x) + chip(x, 9) + 0.6, 5, 107, 27, seed)
    for x in range(0, N):                                # drifts and cracks round it
        for y in range(40, N):
            if h.inside(x, y):
                continue
            d = h.out(x, y)
            n = noise(x / 3.5, y / 2.4, seed + 1)
            if d < 1.5 or d < 7.5 * n + 1:
                tone = 4.6 - 0.25 * d + (n - 0.5) * 2 - (0.9 if y > bend(x) else 0)
                c.put(x, y, pick(SNOW, max(0.6, tone)), 255 if d < 3 else 170 if d < 5 else 90)
    ice_wall(h)
    for x in range(h.x0 + 3, h.x1 - 2):                  # snow lies thick on the far edge
        y = h.tops[x]
        thick = 2 + int(3.2 * noise(x / 5, 4, seed))
        for j in range(-2, thick):
            c.put(x, y + j, pick(SNOW, 4.9 - 0.7 * max(0, j) + (rnd(x, j, 5) - 0.5)))
        c.put(x, y + thick, ICE[3], 190)
        if h.lows[x] - y > 14 and rnd(x, 31) > 0.72:     # icicles
            long = 4 + int(8 * rnd(x, 32))
            for j in range(long):
                c.put(x, y + thick + j, ICE[7] if j < long * 0.6 else ICE[6])
                if j < long * 0.45:
                    c.put(x + 1, y + thick + j, ICE[5])
    for x in range(h.x0 + 1, h.x1):                      # the near edge
        y = h.lows[x]
        c.put(x, y, ICE[1]); c.put(x, y + 1, SNOW[4]); c.put(x, y + 2, SNOW[3 if rnd(x // 2, 8) > 0.3 else 2]); c.put(x, y + 3, SNOW[1], 150)
    for x0, y0, way, long in ((22, 101, 1, 12), (70, 97, 1, 15), (84, 63, -1, 12), (38, 73, -1, 10)):   # finer cracks run off
        x, y = float(x0), float(y0)
        for i in range(long):
            c.put(round(x), round(y), ICE[3 if i < long * 0.6 else 5], 230)
            c.put(round(x), round(y) + 1, SNOW[4], 200)
            x += 0.9; y += way * (0.35 + 0.6 * (rnd(i // 2, x0) - 0.3))
    for x, y, r in ((14, 80, 3.2), (20, 84, 2.0), (99, 92, 3.0), (92, 95, 1.9), (47, 106, 2.2)):   # blocks of ice
        c.boulder(x, y, r * 1.35, r, ICE[2:], x, -0.6, SNOW[0])
    at = 58
    rope_down(c, at, h.tops[at + 2] - 12, h.lows[at + 2] - 4, h.tops[at + 2] + 1)
    return c.img
