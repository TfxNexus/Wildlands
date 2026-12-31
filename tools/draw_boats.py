"""Draws the boats you can build (3.1): canoe, sailing boat and cargo ship. All original, sculpted
with sculpt_big.py, each seen from five sides; the game mirrors them for the other three.

Usage (from the project folder):   python tools/draw_boats.py      Requires Pillow and numpy.
Run it after draw_trade.py, and before build_icons.py. It writes:
  assets/art/boat_<kind>.png   columns: going right, down right, down, up right, up
                               rows: foam, hull, the part in front of who steers, both again
                               with copper plates, the sail up, the sail rolled up
  assets/art/sea_rocks.png     48 x 56 px cells: four rocks in the sea, two pictures of the foam each
  tools/icons/                 canoe, sailing_boat, cargo_ship
The middle of the water line is SEAT px above the lower edge of a cell, as in data/boats.json.
"""
import math
import os
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image

from draw_greenhouse import icon_of
from draw_places import DARK, GOLD, IRON, PALE, RED, WOOD
from draw_trade import BLUE, LAMP, LINEN, ROPE, sack
from sculpt_big import DEEP, Sculpture, grain, planks, ramp, rings, spin

ART, ICONS = os.path.join("assets", "art"), os.path.join("tools", "icons")
WAYS = [0, 42, 90, -42, -90]       # degrees
COPPER = ramp("3c1c22 7c3a2c b0603c d88a54 f0b880 fde4b8")
BARK = ramp("3a2428 6e4632 9c6c44 c49460 e0bc88 f4e0b8")
WHITE = ramp("3c3848 7c7888 b0acb4 d8d4d0 f2eee4 fffdf4")
#            cell  seat  length half  person stands (along the boat)
KINDS = {"canoe": (56, 20, 21, 4.6, -3), "sailing_boat": (88, 26, 27, 7.6, -14), "cargo_ship": (120, 34, 40, 11.5, -25)}


class Turned(Sculpture):
    """Everything put in is turned with the boat. `keep` picks parts by how near to you they are."""
    def __init__(self, size, seat, yaw, keep=None):
        super().__init__(size, size, (size / 2, size - seat))
        self.r = spin(yaw)
        self.keep = keep

    def at(self, p):
        return tuple(self.r @ np.array(p, float))

    def _near(self, p):
        return self.keep is None or self.at(p)[1] > self.keep

    def _turn(self, turn):
        return self.r if turn is None else self.r @ turn

    def box(self, at, size, colours, turn=None, look=None, **more):
        if self._near(at):
            super().box(self.at(at), size, colours, self._turn(turn), look, **more)

    def ball(self, at, size, colours, turn=None, look=None, **more):
        if self._near(at):
            super().ball(self.at(at), size, colours, self._turn(turn), look, **more)

    def drum(self, at, r0, r1, tall, colours, look=None, turn=None, **more):
        if self._near(at):
            super().drum(self.at(at), r0, r1, tall, colours, look, turn=self._turn(turn), **more)

    def ring(self, at, big, small, colours, turn=None, look=None, **more):
        if self._near(at):
            super().ring(self.at(at), big, small, colours, self._turn(turn), look, **more)

    def tube(self, points, r0, r1, colours, look=None, **more):
        if self._near(points[0]):
            super().tube([self.at(p) for p in points], r0, r1, colours, look, **more)

    def cloth(self, corners, colours, swell=4.0, look=None, cut=None):
        """A sail between corners (already turned) that lie in one upright plane, filled by the wind."""
        c = [np.array(p, float) for p in corners]
        u = c[1] - c[0]; u[2] = 0; u /= np.linalg.norm(u)
        n = np.cross(u, (0, 0, 1.0))
        if n[1] < 0:
            n = -n
        flat = [((p - c[0]) @ u, p[2] - c[0][2]) for p in c]
        area = sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(flat, flat[1:] + flat[:1]))
        if area < 0:
            flat.reverse()
        edges = []
        for a, b in zip(flat, flat[1:] + flat[:1]):
            dx, dy = b[0] - a[0], b[1] - a[1]
            long = math.hypot(dx, dy)
            edges.append((dy / long, -dx / long, a))
        reach = min(max(max(-(f[0] - e[2][0]) * e[0] - (f[1] - e[2][1]) * e[1] for f in flat) for e in edges), 40) / 2

        def parts(p):
            q = p - c[0][:, None]
            a, b, w = u @ q, q[2], n @ q
            out = np.max([(a - e[2][0]) * e[0] + (b - e[2][1]) * e[1] for e in edges], axis=0)
            return a, b, w - swell * np.sqrt(np.clip(-out / reach, 0, 1)), out

        def distance(p):
            a, b, w, out = parts(p)
            return np.maximum(out, np.abs(w) - 0.75) * 0.6
        self._add(distance, lambda p: np.stack([parts(p)[i] for i in (0, 2, 1)]), colours, look, 0.32, cut)


def seams(wide):
    return lambda q: -0.16 * ((q[2] % wide) < 0.9) + (np.sin(q[2] / wide * 6.28) * 0.03)


def wide_at(u, half, blunt):
    """Half the width of the hull, u from -1 (stern) to 1 (bow)."""
    end = blunt if u < 0 else 2.2
    return half * max(0.0, 1 - abs(u) ** end) ** 0.62 + 0.7


def hull(s, kind, plated):
    _cell, _seat, long, half, _stand = KINDS[kind]
    blunt = {"canoe": 2.2, "sailing_boat": 4.5, "cargo_ship": 5.0}[kind]
    side = {"canoe": BARK, "sailing_boat": WHITE, "cargo_ship": WOOD}[kind]
    tall = {"canoe": 4.4, "sailing_boat": 6.4, "cargo_ship": 9.4}[kind]
    up = {"canoe": 5.5, "sailing_boat": 4.0, "cargo_ship": 7.0}[kind]
    n = int(long * 0.75) | 1
    step = 2 * long / (n - 1)
    for i in range(n):
        u = i / (n - 1) * 2 - 1
        x, w = u * long, wide_at(u, half, blunt)
        rise = up * abs(u) ** 3.0 * (0.55 if u < 0 and kind != "canoe" else 1.0)
        wide = step + 0.9
        s.box((x, 0, 1.0), (wide, w * 1.6, 3.0), DARK)
        if w > 2.2:
            s.box((x, 0, tall * 0.42 + rise * 0.6), (wide, w * 1.72, 1.2), DARK if kind == "canoe" else WOOD, None, planks(3, 0, 1, 0.10), soft=0.3)
        slope = 0.0
        for way in (-1, 1):
            y = way * w
            s.box((x, y, tall / 2 + rise * 0.8), (wide, 1.8, tall + rise * 0.4), side, None, planks(2.6, 0, 2, 0.10) if kind != "canoe" else grain(0.10, 3), soft=0.5)
            s.box((x, y, tall + rise), (wide, 2.4, 1.4), PALE if kind != "sailing_boat" else WOOD, None, grain(0.05), soft=0.4)
            if kind == "sailing_boat":
                s.box((x, way * (w + 0.4), tall - 2.0 + rise), (wide, 1.8, 1.5), BLUE, soft=0.3)
            if kind == "cargo_ship":
                s.box((x, way * (w + 0.4), tall - 2.2 + rise), (wide, 1.9, 1.7), RED, soft=0.3)
            if kind == "canoe" and i % 3 == 1:
                s.box((x, way * (w + 0.3), tall * 0.6 + rise * 0.8), (0.9, 1.9, tall * 0.7), DARK, soft=0.2)
            if plated:
                s.box((x, way * (w + 0.7), tall * 0.22 + rise * 0.55), (wide, 1.9, tall * 0.44 + 1.0), COPPER, None, rings(4.4, 0, 0.3), soft=0.4)
    if kind == "canoe":
        for way in (-1, 1):
            s.tube([(way * long, 0, 3), (way * (long + 1.6), 0, tall + up + 0.6)], 1.5, 1.0, PALE if not plated else COPPER)
        for x in (-10, 6):
            s.box((x, 0, tall - 0.6), (3.0, half * 1.7, 1.1), PALE, None, grain(0.08))
        return
    s.tube([(long, 0, 3), (long + 3.6, 0, tall + up + 3)], 1.7, 1.2, WOOD if not plated else COPPER)
    s.ball((long + 3.8, 0, tall + up + 3.6), 1.6, GOLD)
    s.tube([(-long, 0, 3), (-long - 2.0, 0, tall + 5.5)], 1.4, 1.1, WOOD)
    if kind == "sailing_boat":
        s.box((-20, 0, 6.6), (3.6, half * 1.8, 1.4), PALE, None, grain(0.08))
        s.box((14, 0, 7.4), (3.0, half * 1.6, 1.4), PALE, None, grain(0.08))
        s.box((17, 0, 9.0), (7, 7.4, 1.6), WOOD, None, planks(2.4, 0, 1, 0.12))
        s.ring((-6, 3.4, 5.0), 2.1, 0.75, ROPE); s.ring((-6, 3.4, 6.2), 1.7, 0.7, ROPE)
        s.drum((9, -2.6, 4), 2.1, 2.1, 4.8, WOOD, planks(2, 2, 0, 0.12)); s.ring((9, -2.6, 7.2), 2.1, 0.45, IRON)
        return
    def chest(x, y, z, size, colours, turn=0):
        s.box((x, y, z + size[2] / 2), size, colours, spin(turn), planks(2.6, 0, 2, 0.12), soft=0.4)
        for way in (-1, 1):
            s.box((x, y, z + size[2] / 2 + way * (size[2] / 2 - 0.6)), (size[0] + 0.7, size[1] + 0.7, 1.3), WOOD if colours is PALE else DARK, spin(turn), soft=0.3)
    chest(16, -3.4, 5, (8, 8, 8), PALE); chest(16.6, 4.6, 5, (7, 6.4, 6), WOOD, 8); chest(16, -3, 13, (6, 6, 5), WOOD, 12)
    chest(-8, 4.0, 5, (7, 7, 6.6), PALE, -6)
    for x, y, r in ((24.5, 0, 2.9), (24, 5.0, 2.3), (-1.6, 6.0, 2.6)):
        s.ball((x, y, 5 + r), (r, r * 0.9, r * 1.1), LINEN, None, grain(0.07)); s.ball((x, y, 5 + r * 2.15), r * 0.42, LINEN)
    for x, y in ((-8.6, -5.0), (-2.6, -6.0)):
        s.drum((x, y, 5), 2.9, 2.9, 7.4, WOOD, planks(2, 2, 0, 0.12)); s.ring((x, y, 7), 2.9, 0.5, IRON); s.ring((x, y, 10.6), 2.9, 0.5, IRON)
    s.box((-34, 0, 9.4), (8, half * 1.3, 1.4), PALE, None, planks(2.6, 1, 0, 0.12))
    s.tube([(-38, 0, 9), (-38, 0, 19)], 0.8, 0.7, IRON); s.ball((-38, 0, 20.4), (1.8, 1.8, 2.3), LAMP, glow=0.5); s.ball((-38, 0, 23.0), (1.5, 1.5, 0.8), IRON)


def rig(s, kind, yaw, up):
    """Masts and sails. The sails turn less than the boat does, so you see them from every side."""
    face = {0: 0, 42: 24, 90: 28, -42: -24, -90: -28}[yaw]
    swing = np.array([math.cos(math.radians(face)), math.sin(math.radians(face)), 0])
    if kind == "sailing_boat":
        foot = np.array(s.at((4, 0, 0)))
        s.tube([(4, 0, 5), (4, 0, 63)], 1.3, 0.8, WOOD); s.ball((4, 0, 63.6), 1.3, GOLD)
        bow = np.array(s.at((28, 0, 13)))
        back = -swing if yaw != -90 else swing
        at = lambda out, z: foot + back * out + (0, 0, z)
        if up:
            for colours, cut in ((LINEN, lambda p: np.abs(p[2] - 29) - 4.5), (BLUE, lambda p: 4.5 - np.abs(p[2] - 29))):   # with a blue band
                s.cloth([at(1.6, 17), at(23, 18.4), at(1.4, 60)], colours, 3.4, seams(7), cut)
            Sculpture.tube(s, [at(0, 15.6), at(25, 17.0)], 0.95, 0.8, WOOD)
            jib = [foot + (0, 0, 57), foot + (bow - foot) * 0.18 + (0, 0, 14 - (bow - foot)[2] * 0.18), bow + (0, 0, 1.4)]
            if yaw in (0, 42, -42):
                s.cloth(jib, WHITE, 2.4, seams(7))
        else:
            Sculpture.tube(s, [at(0, 15.6), at(25, 17.0)], 0.95, 0.8, WOOD)
            Sculpture.tube(s, [at(1, 17.6), at(12, 18.6), at(23, 18.6)], 2.0, 1.2, LINEN, rings(4, 0, 0.3))
        for x in (-27, 30):
            s.tube([(x, 0, 11), (4, 0, 62)], 0.3, 0.3, ROPE)
        s.box((4 - 3.4, 0, 65), (7, 0.8, 3.0), RED, None, grain(0.05))
        return
    flat = {0: 14, 42: 10, 90: 0, -42: -10, -90: 0}[yaw]
    across = np.array([math.cos(math.radians(flat)), math.sin(math.radians(flat)), 0])
    for x, high, wide, low in ((6, 82, 21, 31), (29, 62, 13, 31)):
        foot = np.array(s.at((x, 0, 0)))
        s.tube([(x, 0, 5), (x, 0, high)], 1.7, 1.0, WOOD); s.ball((x, 0, high + 0.8), 1.5, GOLD)
        top = high - 9
        at = lambda a, z, out=0.0: foot + across * a + (0, out, z)
        Sculpture.tube(s, [at(-wide - 2, top + 1.4, 1), at(wide + 2, top + 1.4, 1)], 1.2, 1.2, WOOD)
        if up:
            n = 5 if wide > 15 else 3
            for i in range(n):
                a0, a1 = -wide + 2 * wide * i / n, -wide + 2 * wide * (i + 1) / n
                s.cloth([at(a0, low, 1.6), at(a1, low, 1.6), at(a1 * 0.94, top, 1.6), at(a0 * 0.94, top, 1.6)], LINEN if i % 2 == 0 else RED, 2.2 + 2.4 * (1 - abs(i - (n - 1) / 2) / n * 1.4), seams(9))
            Sculpture.tube(s, [at(-wide - 1, low - 1, 1), at(wide + 1, low - 1, 1)], 0.9, 0.9, WOOD)
        else:
            Sculpture.tube(s, [at(-wide, top - 1.6, 1.6), at(wide, top - 1.6, 1.6)], 2.4, 2.4, LINEN, rings(6, 0, 0.35))
        s.box((x - 4, 0, high + 3), (8, 0.8, 3.4), RED, None, grain(0.05))
    for x, to in ((-40, 6), (43, 29)):
        s.tube([(x, 0, 14), (to, 0, 80 if to == 6 else 60)], 0.35, 0.35, ROPE)


def foam(kind, yaw):
    """A broken line of white where the hull meets the water, and its shadow."""
    cell, seat, long, half, _stand = KINDS[kind]
    blunt = {"canoe": 2.2, "sailing_boat": 4.5, "cargo_ship": 5.0}[kind]
    out = np.zeros((cell, cell, 4), np.uint8)
    r = spin(yaw)
    us = np.linspace(-1, 1, 500)
    for grow, colour in ((2.4, (24, 58, 108, 90)), (0.0, (24, 58, 108, 150))):
        for u in us:
            w = wide_at(u, half, blunt) + 0.8 + grow
            for y in np.arange(-w, w + 0.1, 0.5):
                p = r @ np.array((u * (long + grow), y, 0.0))
                j, i = int(cell - seat + p[1] * DEEP + 1.5), int(cell / 2 + p[0])
                if 0 <= j < cell and 0 <= i < cell:
                    out[j, i] = colour
    for u in us:
        for way in (-1, 1):
            if int((u + 1) * long / 3.4 + (1 if way > 0 else 0)) % 4 == 3:
                continue
            p = r @ np.array((u * (long + 1.2), way * (wide_at(u, half, blunt) + 1.7), 0.0))
            j, i = int(cell - seat + p[1] * DEEP + 1.5), int(cell / 2 + p[0])
            if 0 <= j < cell and 0 <= i < cell:
                out[j, i] = (226, 244, 252, 235)
    return Image.fromarray(out)


def job(what):
    kind, column, row = what
    cell, seat, long, half, stand = KINDS[kind]
    yaw = WAYS[column]
    s = Turned(cell, seat, yaw)
    if row in (0, 2):
        hull(s, kind, row == 2)
    elif row == 1:
        s.keep = s.at((stand, 0, 0))[1] + 1.5
        hull(s, kind, False)
        if not s.parts:
            return what, Image.new("RGBA", (cell, cell))
    elif kind == "canoe":
        return what, Image.new("RGBA", (cell, cell))
    else:
        rig(s, kind, yaw, row == 4)
    return what, s.print()


ROCKS = 4
STONE = ramp("2a2436 4c4658 6e6878 948e98 bab4b4 e0dcd2")
WEED = ramp("16302c 22504a 2f7058 4c9466 7cba78 b8dc9c")


def sea_rock(number):
    """Rocks that stick out of the sea, wet and dark at the foot, with weed on them. 48 x 56 px."""
    s = Sculpture(48, 56, (24, 42))
    shapes = [[(-3, -1, 9, 8, 13, 20), (8, 2, 6.5, 6, 7, -25), (-12, 3, 5, 4.6, 5, 40)],
              [(4, -2, 8, 7, 18, -14), (-6, 1, 8, 7, 9, 30), (12, 4, 4.6, 4.4, 4, 10)],
              [(0, 0, 13, 8, 7, 8), (-7, -2, 6, 6, 12, -30), (10, 3, 6, 5, 5, 35)],
              [(-6, 0, 6.4, 6, 15, 12), (6, 1, 7.4, 6.4, 11, -34), (0, 5, 6, 4.6, 5, 20)]][number]
    for x, y, a, b, tall, turn in shapes:
        s.box((x, y, tall * 0.32), (a * 1.8, b * 1.8, tall * 1.1), STONE, spin(turn, 7, -5), grain(0.13, 2.4), soft=2.2)
        s.box((x + 0.6, y - 0.4, tall * 0.72), (a * 1.16, b * 1.16, tall * 0.78), STONE, spin(turn + 28, -9, 8), grain(0.13, 2.4), soft=2.0)
        s.box((x, y, 0.8), (a * 1.86, b * 1.86, 3.0), WEED, spin(turn, 0, 0), grain(0.16, 1.6), soft=1.2)
        s.ball((x - a * 0.4, y + b * 0.62, tall * 0.42), (2.4, 1.5, 2.0), WEED, None, grain(0.16, 1.4))
    rock = s.print()
    frames = []
    for step in range(2):
        under = Image.new("RGBA", rock.size)
        for x, y, a, b, _tall, turn in shapes:
            for i in range(220):
                t = i / 220 * 2 * math.pi
                for grow, colour in ((1.5, (24, 58, 108, 120)), (3.2 + step * 1.4, (226, 244, 252, 235 - step * 90))):
                    if grow > 2 and int(t * (a + b) / 5 + number + step * 0.5) % 3 == 0:
                        continue
                    p = spin(turn) @ np.array((math.copysign(abs(math.cos(t)) ** 0.7, math.cos(t)) * (a * 0.93 + grow), math.copysign(abs(math.sin(t)) ** 0.7, math.sin(t)) * (b * 0.93 + grow), 0))
                    under.putpixel((int(24 + x + p[0]), min(55, int(42 + (y + p[1]) * DEEP + 1))), colour)
        frames.append(Image.alpha_composite(under, rock))
    return frames


def main():
    jobs = [(kind, column, row) for kind in KINDS for column in range(5) for row in (0, 1, 2, 4, 5)]
    with ProcessPoolExecutor(6) as pool:
        rocks = pool.map(sea_rock, range(ROCKS))
        made = dict(pool.map(job, jobs))
        sheet = Image.new("RGBA", (48 * ROCKS, 112))
        for i, frames in enumerate(rocks):
            for step in range(2):
                sheet.paste(frames[step], (48 * i, 56 * step))
        sheet.save(os.path.join(ART, "sea_rocks.png"))
    for kind, (cell, *_rest) in KINDS.items():
        sheet = Image.new("RGBA", (cell * 5, cell * 7))
        for column in range(5):
            mask = made[kind, column, 1].getchannel("A").point(lambda a: 255 if a else 0)
            sheet.paste(foam(kind, WAYS[column]), (column * cell, 0))
            for row in (0, 2):
                boat = made[kind, column, row]
                front = Image.new("RGBA", (cell, cell)); front.paste(boat, (0, 0), mask)
                sheet.paste(boat, (column * cell, (row + 1) * cell))
                sheet.paste(front, (column * cell, (row + 2) * cell))
            for row in (4, 5):
                sheet.paste(made[kind, column, row], (column * cell, (row + 1) * cell))
        sheet.save(os.path.join(ART, "boat_%s.png" % kind))
        side = 3 if kind == "canoe" else 0
        whole = Image.alpha_composite(made[kind, side, 0], made[kind, side, 4])
        icon_of(whole).save(os.path.join(ICONS, "%s.png" % kind))
    print("canoe, sailing boat and cargo ship")


if __name__ == "__main__":
    main()
