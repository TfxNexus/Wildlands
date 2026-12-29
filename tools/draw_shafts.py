"""What stands over a way down (landmarks.gd): the mine head and the well, 112 px each, and the
steps down inside a hill (32 px). draw_ways.py puts them into its sheets. All original.

Everything is round or has a thickness: a log is lit along its upper left, each stone has a
bright and a dark edge, each part has its own outline and throws a shadow on what lies behind.
"""
import math

from PIL import Image

from draw_holes import N, hexed, mix, noise, pick, rnd

INK = (30, 18, 22)
VOID = (13, 10, 18)
OAK = hexed("2a1716", "472a21", "69402f", "8b583f", "ad7751", "cc9b6e", "e6c193")
STONE = hexed("25252e", "3c3c48", "575763", "747480", "93939c", "b4b3b8", "d6d4d2")
IRON = hexed("1c1d26", "323644", "505868", "78839a", "a6b1c2", "dbe4ec")
ROPE = hexed("4a3520", "856338", "b99658", "e2c88c")
MOSS = hexed("20402a", "35602e", "528038", "7ba444", "aaca62")
RUST = hexed("3a1c18", "6c3222", "a2502c", "d8843c", "f8c070")
SHADOW = (13, 10, 31, 84)


class Layer:
    """One part of the picture. `onto` draws its outline and its shadow when it is laid down."""

    def __init__(self, size=N):
        self.n = size
        self.img = Image.new("RGBA", (size, size))
        self.p = self.img.load()

    def put(self, x, y, c):
        if 0 <= x < self.n and 0 <= y < self.n:
            self.p[x, y] = tuple(c[:3]) + (255,)

    def box(self, x0, y0, x1, y1, c):
        for x in range(x0, x1 + 1):
            for y in range(y0, y1 + 1):
                self.put(x, y, c)

    def has(self, x, y):
        return 0 <= x < self.n and 0 <= y < self.n and self.p[x, y][3] > 0

    def log(self, x0, y0, x1, y1, r, seed=1, colours=OAK, shade=0.0):
        """A round beam between two points."""
        long = math.hypot(x1 - x0, y1 - y0)
        ux, uy = (x1 - x0) / long, (y1 - y0) / long
        nx, ny = uy, -ux
        if nx + ny * 1.4 > 0:          # the side towards the light
            nx, ny = -nx, -ny
        for x in range(int(min(x0, x1) - r - 1), int(max(x0, x1) + r + 2)):
            for y in range(int(min(y0, y1) - r - 1), int(max(y0, y1) + r + 2)):
                t = (x - x0) * ux + (y - y0) * uy
                s = ((x - x0) * nx + (y - y0) * ny) / r
                if not (-0.4 <= t <= long + 0.4) or abs(s) > 1.02:
                    continue
                tone = 5.7 - 2.3 * abs(s - 0.5) ** 1.15 - (1.1 if s < -0.6 else 0) - shade
                grain = noise(t / 7, s * r * 0.9 + 20, seed)
                tone += -1.1 if grain < 0.27 else 0.6 if grain > 0.76 else 0
                if rnd(int(t / 13), seed, 5) > 0.6 and math.hypot(t % 13 - 6, s * r) < 1.3:
                    tone -= 1.7        # a knot
                self.put(x, y, pick(colours, max(0, tone)))
        return self

    def end(self, cx, cy, r):
        """The sawn end of a log that points at you."""
        for x in range(int(cx - r - 1), int(cx + r + 2)):
            for y in range(int(cy - r - 1), int(cy + r + 2)):
                d = math.hypot(x - cx, y - cy)
                if d <= r + 0.2:
                    tone = 2.6 if d > r - 0.9 else 5.8 - 0.9 * (int(d * 1.25) % 2) - 0.12 * (x - cx + y - cy)
                    self.put(x, y, pick(OAK, tone if d > 0.6 else 3))
        return self

    def rope(self, x0, y0, x1, y1):
        steps = int(max(abs(x1 - x0), abs(y1 - y0)))
        for i in range(steps + 1):
            x, y = round(x0 + (x1 - x0) * i / steps), round(y0 + (y1 - y0) * i / steps)
            self.put(x, y, ROPE[3 if i % 3 else 2])
            self.put(x + 1, y, ROPE[1 if i % 3 else 2])
        return self

    def rock(self, cx, cy, rx, ry, seed, colours=STONE, shade=0.0):
        """A lump with flat faces."""
        for x in range(int(cx - rx - 1), int(cx + rx + 2)):
            for y in range(int(cy - ry - 1), int(cy + ry + 2)):
                a, b = (x - cx) / rx, (y - cy) / ry
                if abs(a) ** 2.4 + abs(b) ** 2.4 + 0.3 * (noise(x / 2.2, y / 2.2, seed) - 0.5) > 1:
                    continue
                tone = 5.6 if b < -0.35 - a * 0.2 else 4.0 if a < 0.15 else 2.4
                tone += 0.9 * (noise(x / 1.5, y / 1.5, seed + 3) - 0.5) - max(0, b - 0.45) * 2 - shade
                self.put(x, y, pick(colours, max(0, tone)))
        return self

    def onto(self, base, ink=INK, cast=(2, 3), dark=0.42):
        """Lays it over `base`: first the shadow on what is there, then the outline, then itself."""
        for x in range(self.n):
            for y in range(self.n):
                if self.p[x, y][3] or not base.has(x, y):
                    continue
                if cast != (0, 0) and any(self.has(x - round(cast[0] * i / 3), y - round(cast[1] * i / 3)) for i in (1, 2, 3)):
                    base.put(x, y, mix(base.p[x, y], VOID, dark))
        for x in range(self.n):
            for y in range(self.n):
                if self.p[x, y][3]:
                    base.put(x, y, self.p[x, y])
                elif any(self.has(x + a, y + b) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    base.put(x, y, ink)
        return base


def grounded(base, spots):
    out = Image.new("RGBA", base.img.size)
    for cx, cy, rx, ry in spots:
        for x in range(out.width):
            for y in range(out.height):
                if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 + 0.12 * (noise(x / 3, y / 3, 4) - 0.5) <= 1:
                    out.putpixel((x, y), SHADOW)
    out.alpha_composite(base.img)
    return out


def plate(base, cx, cy, wide=3, tall=2):
    """An iron plate with two bolts, over a joint."""
    p = Layer()
    p.box(cx - wide, cy - tall, cx + wide, cy + tall, IRON[2])
    p.box(cx - wide, cy - tall, cx + wide, cy - tall, IRON[4])
    p.box(cx - wide, cy - tall, cx - wide, cy + tall, IRON[3])
    for x in (cx - wide + 1, cx + wide - 1):
        p.put(x, cy, IRON[5]); p.put(x, cy + 1, IRON[0])
    p.onto(base, cast=(1, 1))


# --- Mine head ---------------------------------------------------------------------------------

def rails(base):
    ties = Layer()
    for i, x in enumerate(range(85, 110, 6)):
        ties.log(x, 85, x, 101, 1.9, 30 + i, shade=0.9)
    ties.onto(base, cast=(0, 0))
    for y in (88, 97):
        rail = Layer()
        rail.box(82, y, 107, y, IRON[5]); rail.box(82, y + 1, 107, y + 1, IRON[3])
        for x in range(85, 107, 6):
            rail.put(x, y - 1, IRON[4]); rail.put(x + 1, y + 2, IRON[1])
        rail.onto(base, cast=(0, 2))
    stop = Layer().log(107, 83, 107, 102, 2.6, 8)      # the end of the track
    stop.onto(base)
    plate(base, 107, 88, 2, 1); plate(base, 107, 97, 2, 1)


def cart(base):
    def wheel(cx, cy):
        w = Layer()
        for x in range(cx - 5, cx + 6):
            for y in range(cy - 5, cy + 6):
                d = math.hypot(x - cx, y - cy)
                if d <= 4.2:
                    spoke = abs(x - cx) < 0.6 or abs(y - cy) < 0.6
                    tone = 4 - 0.22 * (x - cx + y - cy) if d > 2.7 else 5 if d < 1.1 else 3 if spoke else 0
                    w.put(x, y, pick(IRON, tone))
        w.onto(base, cast=(0, 0))
    lumps = Layer()
    for i, (x, y, r, kind) in enumerate(((92, 71, 4, 0), (101, 71, 4, 0), (96, 68, 4.4, 1), (88, 75, 3.6, 1), (105, 75, 3.4, 1), (98, 74, 4, 0), (93, 75, 3.6, 1), (101, 76, 3, 1))):
        Layer().rock(x, y, r, r * 0.8, 50 + i, RUST[0:1] + RUST if kind else STONE).onto(lumps, cast=(1, 1))
    lumps.onto(base, cast=(0, 0))
    tub = Layer()                       # wider at the top, rounded below
    for y in range(77, 94):
        t = (y - 77) / 16
        half = 11.5 - 2.6 * t - (3.4 * ((t - 0.74) / 0.26) ** 2 if t > 0.74 else 0)
        for x in range(int(96.5 - half), int(96.5 + half) + 1):
            across = (x - 96.5) / half
            tone = 3.5 - 1.5 * across - 1.1 * t - (1.0 if abs(across) > 0.86 and across > 0 else 0)
            tone += 0.8 * (noise(x / 3, y / 2, 12) - 0.5)
            tub.put(x, y, pick(IRON, max(0.2, tone)))
            if noise(x / 2.6, y / 2.2, 77) > 0.71 and t > 0.3:
                tub.put(x, y, RUST[2 if across < 0 else 1])
    for x in (90, 102):                 # straps with rivets
        for y in range(79, 92):
            tub.put(x, y, IRON[4 if x < 96 else 3]); tub.put(x + 1, y, IRON[0])
        for y in (81, 86, 90):
            tub.put(x, y, IRON[5])
    tub.onto(base)
    rim = Layer()
    rim.box(84, 76, 109, 76, IRON[5]); rim.box(84, 77, 109, 77, IRON[3]); rim.box(84, 78, 109, 78, IRON[1])
    rim.put(84, 76, IRON[4]); rim.put(109, 76, IRON[3])
    rim.onto(base, cast=(0, 2))
    wheel(90, 95); wheel(103, 95)


def big_wheel(base, cx, cy, r):
    def ring(dx, shade):
        w = Layer()
        for x in range(cx - r - 2, cx + r + 6):
            for y in range(cy - r - 2, cy + r + 3):
                a, b = x - cx - dx, y - cy
                d, way = math.hypot(a, b), math.atan2(b, a)
                light = -(a * 0.7 + b) / r
                if r - 3.4 <= d <= r + 0.3:
                    tone = 3.1 + 1.5 * light + (0.9 if d > r - 1 else -1.4 if d > r - 2 else 0.2)
                    if int((way + math.pi) / math.pi * 8) != int((way + math.pi + 1.4 / r) / math.pi * 8):
                        tone -= 1.4                 # the pieces it is made of
                    w.put(x, y, pick(IRON, max(0, tone - shade)))
                elif d < r and shade == 0:
                    if min(abs(a), abs(b), abs(a - b) / 1.4, abs(a + b) / 1.4) < 0.7:   # eight spokes
                        w.put(x, y, IRON[4 if a + b < 0 else 2])
        return w
    ring(3, 2).onto(base, cast=(0, 0))
    ring(0, 0).onto(base, cast=(2, 1))
    hub = Layer()
    for x in range(cx - 4, cx + 5):
        for y in range(cy - 4, cy + 5):
            d = math.hypot(x - cx, y - cy)
            if d <= 3.2:
                hub.put(x, y, pick(IRON, 5.4 if d < 1 else 1.4 if d < 2 else 3.6 - 0.35 * (x - cx + y - cy)))
    hub.onto(base)


def mine_head():
    base = Layer()
    rails(base)
    # looking down into the shaft: the far wall of planks, its sides, and the dark
    pit = Layer()
    for x in range(36, 77):
        for y in range(77, 101):
            left, right = 36 + (y - 77) * 0.22, 76 - (y - 77) * 0.22
            down = (y - 77) / 21
            if x < left + 3 or x > right - 3:
                tone = (1.8 if x < 56 else 3.4) - down * 3.4 - ((y + (x > 56)) % 6 == 0)
            else:
                tone = 4.6 - 5.4 * down + (rnd((x - 36) // 5, 3) - 0.5) * 1.1
                tone += -2 if (x - 36) % 5 == 0 else 0.7 if (x - 36) % 5 == 1 else 0
                tone += 0.8 * (noise(x * 1.2, y / 6, 9) - 0.5)
            pit.put(x, y, VOID if tone < -0.1 else mix(VOID, OAK[0], 0.55) if tone < 0.5 else pick(OAK, tone))
    pit.onto(base, cast=(0, 0))
    Layer().log(39, 85, 73, 85, 1.6, 41, shade=1.6).onto(base, cast=(0, 3), dark=0.6)
    ladder = Layer()
    for x in (42, 50):
        for y in range(74, 101):
            fade = max(0, (y - 80) / 8)
            ladder.put(x, y, pick(OAK, max(0, 5.6 - fade * 1.8))); ladder.put(x + 1, y, pick(OAK, max(0, 3 - fade)))
    for y in range(77, 100, 4):
        fade = max(0, (y - 80) / 8)
        ladder.box(43, y, 50, y, pick(OAK, max(0, 5.6 - fade * 1.8))); ladder.box(43, y + 1, 50, y + 1, pick(OAK, max(0, 2.4 - fade)))
    ladder.onto(base, cast=(1, 1))
    # behind: far legs and the rim of logs
    for a, b, s in (((40, 76), (48, 33), 11), ((72, 76), (64, 33), 12)):
        Layer().log(*a, *b, 2.0, s, shade=1.2).onto(base)
    Layer().log(30, 74, 82, 74, 3.2, 21, shade=0.3).onto(base, cast=(0, 4), dark=0.55)
    for x, s in ((33, 22), (79, 23)):
        Layer().log(x, 74, x, 102, 3.2, s).onto(base)
    # rope and bucket
    Layer().rope(59, 24, 59, 73).onto(base, cast=(0, 0))
    bucket = Layer()
    for y in range(80, 93):
        half = 7.2 - (y - 80) * 0.14 - (1.6 if y > 91 else 0)
        for x in range(int(59.5 - half), int(59.5 + half) + 1):
            across = (x - 59.5) / half
            tone = 4.9 - 2.2 * abs(across + 0.35) ** 1.2 - (1.3 if (x - 52) % 4 == 0 else 0)
            hoop = y in (83, 84, 89, 90)
            bucket.put(x, y, pick(IRON, 4.4 - 2.4 * abs(across + 0.35) - (y in (84, 90))) if hoop else pick(OAK, max(0, tone)))
    for x in range(53, 67):
        for y in range(77, 83):
            d = ((x - 59.5) / 7.2) ** 2 + ((y - 80) / 2.6) ** 2
            if d <= 1.05:
                bucket.put(x, y, OAK[6] if d > 0.62 and y <= 80 else OAK[5] if d > 0.62 else VOID)
    bucket.onto(base)
    bail = Layer()
    for i in range(33):                 # the handle
        a = math.pi * i / 32
        bail.put(round(59.5 - 6 * math.cos(a)), round(80 - 7 * math.sin(a)), IRON[4 if i < 18 else 2])
    bail.onto(base, cast=(0, 0))
    # the near rim: two logs on each other, the side logs show their ends
    Layer().log(27, 105, 85, 105, 2.9, 25, shade=0.7).onto(base)
    Layer().log(27, 99, 85, 99, 3.2, 24).onto(base, cast=(0, 3))
    for x in (33, 79):
        Layer().end(x, 102, 4).onto(base)
    # near legs with cross braces
    for a, b, s in (((36, 70), (67, 43), 31), ((76, 70), (45, 43), 32)):
        Layer().log(*a, *b, 1.5, s, shade=0.5).onto(base)
    Layer().log(35, 69, 77, 69, 2.2, 33).onto(base)
    for a, b, s in (((29, 104), (45, 31), 13), ((83, 104), (67, 31), 14)):
        Layer().log(*a, *b, 2.7, s).onto(base)
    Layer().log(39, 43, 73, 43, 2.2, 34).onto(base)
    for x, y in ((37, 69), (75, 69), (43, 43), (69, 43)):
        plate(base, x, y, 2, 2)
    # the platform on top, a wheel on it
    deck = Layer()
    for x in range(35, 78):
        for y in range(24, 31):
            deck.put(x, y, pick(OAK, 5.4 - (x - 35) * 0.02 + (rnd((x - 35) // 6, 7) - 0.5) * 1.4 - (2.4 if (x - 35) % 6 == 5 else 0) - (0.8 if noise(x, y / 5, 6) < 0.3 else 0)))
    deck.onto(base)
    big_wheel(base, 50, 15, 13)
    for x in (39, 62):                  # the blocks that hold the axle
        block = Layer()
        for y in range(18, 29):
            half = 1 + (y - 18) // 4
            for i in range(-half, half + 1):
                block.put(x + i, y, pick(OAK, 5.5 - (i + half) * 0.8))
        block.onto(base, cast=(1, 1))
    Layer().log(32, 32, 80, 32, 2.8, 35).onto(base, cast=(0, 4), dark=0.5)
    for x in (45, 67):
        plate(base, x, 32, 3, 2)
    # a lantern
    lamp = Layer()
    lamp.box(83, 47, 88, 47, IRON[3])
    lamp.box(87, 48, 87, 50, IRON[2])
    lamp.box(85, 51, 90, 51, IRON[4]); lamp.box(84, 52, 91, 52, IRON[2])
    lamp.box(85, 53, 90, 58, RUST[3]); lamp.box(86, 54, 88, 57, RUST[4]); lamp.box(87, 54, 87, 56, (255, 246, 206))
    lamp.box(85, 53, 85, 58, IRON[2]); lamp.box(90, 53, 90, 58, IRON[1])
    lamp.box(84, 59, 91, 59, IRON[3]); lamp.box(85, 60, 90, 60, IRON[1])
    Layer().log(72, 47, 85, 47, 1.3, 36).onto(base)
    lamp.onto(base, cast=(0, 0))
    cart(base)
    for i, (x, y, rx, ry) in enumerate(((13, 97, 5, 4), (20, 102, 4.4, 3.4), (7, 103, 4, 3), (14, 106, 3, 2.2), (89, 106, 3, 2.2))):
        Layer().rock(x, y, rx, ry, 60 + i).onto(base, cast=(1, 1))
    return grounded(base, [(60, 105, 34, 5), (98, 100, 13, 4), (14, 105, 13, 4)])


# --- Well ------------------------------------------------------------------------------------------

def well():
    base = Layer()
    cx = 55.5
    ring = Layer()
    rx, ry, top, tall = 20.0, 8.0, 80, 18
    for x in range(int(cx - rx), int(cx + rx) + 2):
        a = (x - cx) / rx
        if abs(a) > 1:
            continue
        bend, turn = math.sqrt(1 - a * a) * ry, math.asin(a)
        for y in range(top, int(top + bend + tall) + 1):
            down = y - (top + bend)
            if down < 0:
                continue
            row = int(down // 6)
            along = (turn / math.pi + 0.5) * 7 + 0.5 * (row % 2) + 0.12 * rnd(row, 4)
            part, inner = along % 1, down % 6
            edge = max(0.05, 0.13 / max(0.35, math.cos(turn)))
            tone = 4.1 - 1.9 * max(0, a) - 0.7 * max(0, -a - 0.55) + (rnd(int(along), row, 9) - 0.5) * 1.5 - down * 0.05
            tone += 0.9 * (noise(x / 1.7, y / 1.7, 14) - 0.5)
            if part < edge or inner < 1:
                tone = 0.6
            elif part < edge * 2.1 or inner < 2:
                tone += 1.1
            elif part > 1 - edge or inner >= 5:
                tone -= 1.3
            ring.put(x, y, pick(STONE, max(0, tone)))
    ring.onto(base, cast=(0, 0))
    lip = Layer()                          # its top: wedges with a thickness
    ox, oy, ix, iy = 22.0, 9.6, 14.0, 5.4
    for x in range(32, 80):
        for y in range(68, 95):
            for thick in (3, 2, 1, 0):
                d = ((x - cx) / ox) ** 2 + ((y - thick - 79) / oy) ** 2
                if d > 1:
                    continue
                way = (math.atan2((y - thick - 79) / oy, (x - cx) / ox) / math.tau * 13) % 1
                block = rnd(int(math.atan2((y - thick - 79) / oy, (x - cx) / ox) / math.tau * 13 + 20), 6)
                tone = 5.2 + (block - 0.5) * 1.4 - 0.05 * (x - cx) + 0.8 * (noise(x / 1.6, y / 1.6, 23) - 0.5) if thick == 0 else 3.3 - thick * 0.5 - 0.05 * (x - cx)
                if way < 0.09:
                    tone -= 2.6
                elif way < 0.18:
                    tone += 0.7
                lip.put(x, y, pick(STONE, max(0, tone)))
    for x in range(32, 80):                # into it: the far wall, then the dark
        for y in range(68, 95):
            d = ((x - cx) / ix) ** 2 + ((y - 79) / iy) ** 2
            if d <= 1:
                rim = 79 - iy * math.sqrt(max(0, 1 - ((x - cx) / ix) ** 2))
                down = y - rim
                tone = 3.2 - down * 0.62 + (x - cx) * 0.05 - (1.2 if (x + int(down // 3) * 3) % 6 == 0 or int(down) % 3 == 2 else 0)
                lip.put(x, y, VOID if tone < 0.2 else pick(STONE, tone))
    lip.onto(base, cast=(0, 3))
    for x, s in ((36, 3), (76, 4)):
        Layer().log(x, 57, x, 90, 2.6, s).onto(base)
        plate(base, x, 86, 2, 1)
    drum = Layer().log(38, 65, 74, 65, 2.4, 6)
    drum.onto(base)
    coil = Layer()
    for x in range(48, 63):
        for y in range(61, 70):
            s = (y - 65) / 4
            if abs(s) <= 1:
                coil.put(x, y, pick(ROPE, 3.4 - 1.7 * abs(s + 0.4) - (1.2 if (x + (y - 61) // 4) % 3 == 0 else 0)))
    coil.onto(base)
    Layer().rope(55, 69, 55, 83).onto(base, cast=(0, 0))
    crank = Layer()
    for x, y in ((79, 65), (80, 65), (81, 66), (82, 67), (82, 68), (82, 69), (82, 70), (83, 71)):
        crank.box(x, y, x + 1, y + 1, IRON[3]); crank.put(x, y, IRON[5])
    crank.box(83, 72, 88, 74, OAK[4]); crank.box(83, 72, 88, 72, OAK[6]); crank.box(83, 74, 88, 74, OAK[2])
    crank.onto(base, cast=(0, 0))
    pail = Layer()                         # on the rim
    for y in range(77, 88):
        half = 5.4 - (y - 77) * 0.12
        for x in range(int(66 - half), int(66 + half) + 1):
            across = (x - 66) / half
            tone = 5 - 2.3 * abs(across + 0.35) ** 1.2 - (1.2 if (x - 61) % 3 == 0 else 0)
            pail.put(x, y, pick(IRON, 4.3 - 2.2 * abs(across + 0.35)) if y in (80, 85) else pick(OAK, max(0, tone)))
    for x in range(60, 73):
        for y in range(74, 80):
            d = ((x - 66) / 5.4) ** 2 + ((y - 77) / 2.2) ** 2
            if d <= 1.05:
                pail.put(x, y, OAK[6] if d > 0.5 else (70, 140, 196) if y < 78 else (124, 190, 226))
    pail.onto(base)
    # the roof: a bent ridge and five rows of round shingles
    sag = lambda x: 2.4 * (1 - ((x - cx) / 30) ** 2)
    for x, s in ((39, 1), (73, 2)):        # rafters under it
        Layer().log(x, 60, x + (3 if x < 55 else -3), 54, 1.6, 50 + s, shade=1.5).onto(base)
    roof = Layer()
    for row in range(4, -1, -1):
        y0 = 36 + row * 5
        half = 23.5 + row * 1.7
        shingles = Layer()
        for x in range(int(cx - half), int(cx + half) + 2):
            col = (x - cx + 40 + row * 3.2) / 6.4
            part, which = col % 1, int(col)
            hang = 1.8 * math.sqrt(max(0, 1 - (part * 2 - 1) ** 2)) + (rnd(which, row, 31) - 0.5) * 1.6
            for y in range(int(y0 + sag(x)), int(y0 + sag(x) + 6.2 + hang) + 1):
                down = y - y0 - sag(x)
                tone = 4.9 + (rnd(which, row, 17) - 0.5) * 2.0 - (x - cx) * 0.026 - row * 0.12
                tone += -1.5 if part < 0.12 else 0.7 if part < 0.3 else -0.6 if part > 0.86 else 0
                tone += (0.8 if down < 3 else 0) - (1.4 if down > 5.2 + hang else 0) - (0.9 if noise(x * 1.3, y / 4, 3) < 0.28 else 0)
                shingles.put(x, y, pick(OAK, max(1, tone)))
                if noise(x / 4.5, y / 3, 61) > 0.70 + 0.03 * (4 - row):
                    shingles.put(x, y, pick(MOSS, 3.4 + (rnd(x, y) - 0.4) * 2 - (part > 0.8) - (x > 66)))
        shingles.onto(roof, ink=OAK[0], cast=(0, 2), dark=0.4)
    roof.onto(base, cast=(1, 5), dark=0.5)
    ridge = Layer()
    for a, b in ((31, 44), (44, 56), (56, 68), (68, 80)):
        ridge.log(a, 35 + sag(a), b, 35 + sag(b), 2.3, 71)
    ridge.onto(base, cast=(0, 2))
    Layer().end(31, 36, 2.6).onto(base)
    for i in range(30):                    # ivy up the left post
        y = 91 - i
        x = 36 + round(2.6 * math.sin(i * 0.55))
        for a, b in ((0, 0), (1, 0), (0, 1), (-1, 0)) if i % 3 == 0 else ((0, 0),):
            base.put(x + a, y + b, MOSS[4 if (a, b) == (0, 0) and i % 2 == 0 else 2 if a > 0 or b > 0 else 3])
        if i % 3 == 0:
            base.put(x + 2, y + 1, MOSS[0])
    for i in range(18):                    # grass at its foot
        a = math.pi * i / 17
        x, y = round(cx + 21 * math.cos(a)), round(97 + 9 * math.sin(a))
        if rnd(i, 3) > 0.35:
            for k in range(2 + int(rnd(i, 8) * 4)):
                base.put(x + (k > 2) * (1 if i % 2 else -1), y - k, MOSS[min(4, 1 + k)])
                base.put(x + 2, y - k // 2, MOSS[min(3, 1 + k // 2)])
    return grounded(base, [(61, 102, 28, 8)])


# --- Steps down inside a hill -------------------------------------------------------------------------

def cave_stairs():
    """A stone arch over worn steps that go down into the dark, away from you. Drawn in the greys
    of cave_rock.png: interior.gd gives them the colours of the hill. The tile is the 16 px
    square at (8, 16)."""
    grey = [(14, 13, 21), (27, 28, 39), (42, 44, 57), (77, 83, 98), (101, 109, 123), (123, 133, 145), (152, 163, 170)]
    out = Layer(32)
    cx, spring = 15.5, 15          # where the arch starts to bend
    def half(y, r):                # half the width of an arch with radius r, or -1
        return r if y >= spring else math.sqrt(r * r - (spring - y) ** 2 * 1.12) if (spring - y) ** 2 * 1.12 < r * r else -1
    # the arch stones
    for x in range(32):
        for y in range(1, 31):
            a, b = x - cx, min(0, y - spring)
            if abs(a) > half(y, 11.6):
                continue
            turn = math.degrees(math.atan2(-b * 1.06, a)) if b < 0 else (0 if a > 0 else 180)
            if b < 0:
                along = ((turn - 2) / 25.1) % 1
                which = int((turn - 2) // 25.1)
            else:
                along, which = ((y - spring) / 5.2) % 1, 20 + int((y - spring) // 5.2) + (9 if a > 0 else 0)
                along = 1 - along if a > 0 else along
            deep = math.hypot(a, b * 1.06)      # 7.6 inside, 11.6 outside
            tone = 4.3 - 0.075 * a - 0.10 * b + (rnd(which, 5) - 0.5) * 1.3 - 1.0 * (y > 24)
            tone += 1.0 if deep > 10.4 and a < 4 else -1.0 if deep > 10.4 else 0
            tone += -1.9 if along < 0.16 else 0.7 if along > 0.82 else 0
            tone += 0.9 * (noise(x / 1.6, y / 1.6, 8) - 0.5)
            out.put(x, y, pick(grey, max(1, min(6, tone))))
    # inside: from the bottom up a tread, its bright edge and the shadow below it, four times
    rows = {}
    for lit, y0, tall in ((5, 31, 3), (4, 26, 2), (3, 22, 2), (2, 18, 1), (1, 15, 1)):
        for y in range(y0 - tall + 1, y0 + 1):
            rows[y] = (lit, 0)
        rows[y0 - tall] = (min(6, lit + 1), 0)
        rows[y0 - tall - 1] = (0, 1)
    for x in range(32):
        for y in range(6, 32):
            a = x - cx
            if abs(a) > half(y, 7.6) or (y > 30 and abs(a) > 6.6):
                continue
            tone = 0
            rim = half(y, 7.6) - abs(a)
            at = y + round(1.7 * (a / 7.6) ** 2)     # worn: they bend towards you
            side = 7.8 - (31 - y) * 0.15              # narrower further down
            if abs(a) > side:
                tone = max(0, (3.4 if a > 0 else 1.6) - (31 - y) * 0.14)
            elif at in rows:
                tone, dark = rows[at]
                tone -= 0 if dark else (1 if a > side - 1 or a < -side + 1 else 0)
            elif at > 31:
                tone = 5
            if y < 14 and rim < 1.4:
                tone = 2 if a > 0 else 1
            out.put(x, y, pick(grey, max(0, min(6, tone))))
    done = Layer(32)
    out.onto(done, ink=grey[0], cast=(0, 0))
    for y in range(8, 31):              # its shadow, on the floor to the right
        for x in range(27, 30):
            if not done.p[x, y][3] and done.has(x - 2, y):
                done.p[x, y] = SHADOW
    return done.img
