"""Big things sculpted from 3D shapes and printed as pixels: boxes, tubes, balls and rings, with light
from the top left, shadows, dark seams and a bright edge where a top meets its front. For what stands
still; creatures have a printer of their own (draw_creatures.py), icons too (sculpt.py).

x goes right, y towards you, z up, all in pixels; (0, 0, 0) is the middle of the front foot."""
import math

import numpy as np
from PIL import Image

DEEP, HIGH = 0.70, 0.85            # how long a pixel of depth and of height is on the screen
LIGHT = np.array([-0.50, 0.42, 0.76])
LIGHT = LIGHT / np.linalg.norm(LIGHT)
STEPS = (0.10, 0.36, 0.62, 0.86)   # where one shade ends and the next begins


def ramp(text):
    """Outline, then dark to light."""
    return [tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) for c in text.split()]


def spin(yaw=0.0, pitch=0.0, roll=0.0):
    """Degrees. yaw turns on the ground, pitch lifts the right end, roll leans it towards you."""
    a, b, c = (math.radians(v) for v in (yaw, pitch, roll))
    z = np.array([[math.cos(a), -math.sin(a), 0], [math.sin(a), math.cos(a), 0], [0, 0, 1]])
    y = np.array([[math.cos(b), 0, -math.sin(b)], [0, 1, 0], [math.sin(b), 0, math.cos(b)]])
    x = np.array([[1, 0, 0], [0, math.cos(c), -math.sin(c)], [0, math.sin(c), math.cos(c)]])
    return z @ y @ x


def noise(*k):
    v = np.sin(sum(np.floor(a) * m for a, m in zip(k, (12.9898, 78.233, 37.719)))) * 43758.5453
    return v - np.floor(v)


# --- Surfaces: how much lighter or darker, from the place on the part (its own x, y, z) --------
def grain(much=0.10, size=2.0):
    return lambda q: (noise(q[0] / size, q[1] / size, q[2] / size) - 0.5) * 2 * much


def planks(wide=4.0, along=0, across=2, much=0.12):
    """Boards: `along` is the axis they run, `across` the one they lie side by side on."""
    def look(q):
        board = np.floor(q[across] / wide)
        seam = (q[across] / wide - board) * wide < 0.95
        joint = np.abs((q[along] + board * 7.3) % 19) < 0.9
        return (noise(board, board * 3) - 0.5) * 0.30 - 0.42 * (seam | joint) + (noise(q[along] / 5, q[across], board) - 0.5) * 2 * much
    return look


def bricks(long=7.0, tall=4.0, much=0.10):
    def look(q):
        side = q[0] + q[1]
        row = np.floor(q[2] / tall)
        at = side + (row % 2) * long / 2
        seam = ((q[2] / tall - row) * tall < 0.9) | (at % long < 0.9)
        return (noise(np.floor(at / long), row) - 0.5) * 0.4 - 0.40 * seam + (noise(q[0] / 2, q[1] / 2, q[2] / 2) - 0.5) * 2 * much
    return look


def rings(wide=3.0, axis=2, much=0.35):
    return lambda q: -much * ((q[axis] % wide) < 1.0) + (noise(q[0] / 2, q[1] / 2, q[2] / 2) - 0.5) * 0.12


class Sculpture:
    def __init__(self, wide=96, high=96, foot=None):
        self.wide, self.high = wide, high
        self.foot = foot or (wide / 2, high - 4)
        self.parts = []            # [distance, own place, colours, surface, glows, cuts]
        self.dots = []             # [(x, y, z), {(i, j): colour}]

    def _add(self, distance, own, colours, look, glow, cut):
        self.parts.append([distance, own, colours, look, glow, cut])

    def box(self, at, size, colours, turn=None, look=None, soft=0.6, glow=0.0, cut=None):
        at, half = np.array(at, float)[:, None], np.array(size, float)[:, None] / 2 - soft
        back = (turn if turn is not None else np.eye(3)).T
        own = lambda p: back @ (p - at)

        def distance(p):
            q = np.abs(own(p)) - half
            return np.linalg.norm(np.maximum(q, 0), axis=0) + np.minimum(q.max(axis=0), 0) - soft
        self._add(distance, own, colours, look, glow, cut)

    def ball(self, at, size, colours, turn=None, look=None, glow=0.0, cut=None):
        at = np.array(at, float)[:, None]
        r = np.array(size if hasattr(size, "__len__") else (size,) * 3, float)[:, None]
        back = (turn if turn is not None else np.eye(3)).T
        own = lambda p: back @ (p - at)

        def distance(p):
            q = own(p)
            a, b = np.linalg.norm(q / r, axis=0), np.linalg.norm(q / (r * r), axis=0)
            return a * (a - 1) / np.maximum(b, 1e-6)
        self._add(distance, own, colours, look, glow, cut)

    def tube(self, points, r0, r1, colours, look=None, glow=0.0, cut=None):
        """Round, through all the points, from one thickness to the other."""
        points = [np.array(p, float) for p in points]
        n = len(points) - 1
        for i, (a, b) in enumerate(zip(points, points[1:])):
            ra, rb = r0 + (r1 - r0) * i / n, r0 + (r1 - r0) * (i + 1) / n
            self._add(self._rod(a, b, ra, rb), lambda p, a=a: p - a[:, None], colours, look, glow, cut)

    @staticmethod
    def _rod(a, b, ra, rb):
        way = b - a

        def distance(p):
            q = p - a[:, None]
            t = np.clip(way @ q / max(way @ way, 1e-9), 0, 1)
            return (np.linalg.norm(q - way[:, None] * t, axis=0) - (ra + (rb - ra) * t)) * 0.95
        return distance

    def drum(self, at, r0, r1, tall, colours, look=None, soft=0.6, glow=0.0, cut=None, turn=None, flat=1.0):
        """A cylinder or cone standing on `at`. `flat` below 1 is less deep than wide."""
        at = np.array(at, float)[:, None]
        back = (turn if turn is not None else np.eye(3)).T
        own = lambda p: back @ (p - at)
        lean = math.cos(math.atan2(abs(r1 - r0), tall))

        def distance(p):
            q = own(p)
            r = r0 + (r1 - r0) * np.clip(q[2] / tall, 0, 1)
            side = (np.hypot(q[0], q[1] / flat) - r) * lean * min(1.0, flat + 0.15) + soft
            up = np.abs(q[2] - tall / 2) - tall / 2 + soft
            return np.hypot(np.maximum(side, 0), np.maximum(up, 0)) + np.minimum(np.maximum(side, up), 0) - soft
        self._add(distance, own, colours, look, glow, cut)

    def ring(self, at, big, small, colours, turn=None, look=None, glow=0.0, cut=None):
        at = np.array(at, float)[:, None]
        back = (turn if turn is not None else np.eye(3)).T
        own = lambda p: back @ (p - at)

        def distance(p):
            q = own(p)
            return np.hypot(np.hypot(q[0], q[1]) - big, q[2]) - small
        self._add(distance, own, colours, look, glow, cut)

    def shard(self, foot, tip, r, colours, glow=0.25):
        """A six-sided crystal with a pointed tip."""
        foot, tip = np.array(foot, float), np.array(tip, float)
        way = tip - foot
        long = np.linalg.norm(way)
        way = way / long
        side = np.cross(way, (0.0, 1.0, 0.0))
        side = side / np.linalg.norm(side)
        other = np.cross(way, side)

        def distance(p):
            q = p - foot[:, None]
            up, a, b = way @ q, side @ q, other @ q
            face = np.max([np.abs(a * math.cos(t) + b * math.sin(t)) for t in (0.3, 0.3 + math.pi / 3, 0.3 + 2 * math.pi / 3)], axis=0)
            return np.maximum(np.maximum(face - r, (face * 1.7 + up - long) * 0.5), -up)
        self._add(distance, lambda p: p - foot[:, None], colours, None, glow, None)

    def dot(self, at, pixels):
        self.dots.append((at, pixels))

    def _field(self, p):
        best = np.full(p.shape[1], 1e9)
        which = np.full(p.shape[1], -1)
        for number, part in enumerate(self.parts):
            d = part[0](p)
            if part[5] is not None:
                d = np.maximum(d, -part[5](p))
            near = d < best
            best, which = np.where(near, d, best), np.where(near, number, which)
        return best, which

    def print(self):
        w, h = self.wide, self.high
        xs, ys = np.meshgrid(np.arange(w) + 0.5, np.arange(h) + 0.5)
        top = 130.0
        down = np.array([0.0, -HIGH, -DEEP]) / math.hypot(HIGH, DEEP)
        start = np.stack([xs.ravel() - self.foot[0], (ys.ravel() - self.foot[1] + top * HIGH) / DEEP, np.full(w * h, top)])
        far = np.zeros(w * h)
        end = (top + 2) / DEEP * math.hypot(HIGH, DEEP)
        live = np.arange(w * h)
        for _ in range(110):
            d, _w = self._field(start[:, live] + down[:, None] * far[live])
            far[live] += np.maximum(d, 0.02) * 0.9
            live = live[(d > 0.05) & (far[live] < end)]
            if not len(live):
                break
        p = start + down[:, None] * far
        d, which = self._field(p)
        hit = (d < 0.4) & (p[2] > -0.8)
        n = np.zeros_like(p)
        for axis in range(3):
            step = np.zeros((3, 1)); step[axis] = 0.25
            n[axis] = self._field(p + step)[0] - self._field(p - step)[0]
        n /= np.linalg.norm(n, axis=0) + 1e-9
        tone = 0.52 * np.maximum(LIGHT @ n, -0.2) + 0.30 * n[2] + 0.12
        shade = np.ones(w * h)                             # its own shadow
        t = np.full(w * h, 1.5)
        for _ in range(22):
            d, _w = self._field(p + n * 0.5 + LIGHT[:, None] * t)
            shade = np.minimum(shade, np.clip(d / t * 5, 0, 1))
            t += np.clip(d, 1.0, 5.0)
        tone -= 0.26 * (1 - shade)
        for reach in (2.0, 5.0):                           # darker in corners
            tone -= 0.16 * np.clip(1 - self._field(p + n * reach)[0] / reach, 0, 1)
        tone -= 0.14 * np.clip(1 - p[2] / 3.0, 0, 1) * (n[2] < 0.6)
        for number, part in enumerate(self.parts):
            mine = hit & (which == number)
            if mine.any():
                if part[3] is not None:
                    tone[mine] += part[3](part[1](p[:, mine]))
                tone[mine] += part[4] * (1.15 - tone[mine])
        hit, which, far, up, tone = (a.reshape(h, w) for a in (hit, which, far, n[2], tone))
        out = np.zeros((h, w, 4), np.uint8)
        for y in range(h):
            for x in range(w):
                around = [(y + j, x + i) for i, j in ((0, 1), (0, -1), (1, 0), (-1, 0)) if 0 <= y + j < h and 0 <= x + i < w]
                if not hit[y, x]:
                    beside = [c for c in around if hit[c]]
                    if beside:
                        out[y, x] = self.parts[which[min(beside, key=lambda c: far[c])]][2][0] + (255,)
                    continue
                level = 1 + sum(tone[y, x] > s for s in STEPS)
                shines = self.parts[which[y, x]][4] > 0.5
                if not shines and any(hit[c] and far[c] < far[y, x] - 4.5 for c in around):
                    level = max(1, level - 1) if level > 2 else 0                      # behind something
                elif y + 1 < h and hit[y + 1, x] and up[y, x] > 0.75 and up[y + 1, x] < 0.45 and abs(far[y, x] - far[y + 1, x]) < 3:
                    level = min(5, level + 1)                                       # the edge of a top
                out[y, x] = self.parts[which[y, x]][2][level] + (255,)
        for at, pixels in self.dots:
            x = int(math.floor(self.foot[0] + at[0]))
            y = int(math.floor(self.foot[1] + at[1] * DEEP - at[2] * HIGH))
            for (i, j), colour in pixels.items():
                if 0 <= x + i < w and 0 <= y + j < h and hit[y + j, x + i]:
                    out[y + j, x + i] = colour + (255,)
        return Image.fromarray(out, "RGBA")
