"""Prints small 3D shapes as 16 x 16 pixel icons, so they get real depth (original art).
A shape is a list of solids. A solid is made of flat sides (a box, a prism, a cut stone) or is a
ball. Each has a material: 0 to 4 (dark to light) picks a colour from its five shades.
Light comes from the top left. x is right, y is up, z is towards you; sizes are pixels."""
import math

from PIL import Image

INK = (29, 22, 38, 255)
LIGHT = (-0.52, 0.72, 0.46)
FINE = 3             # samples per pixel, each way
WOOD = ["3a2112", "5e3820", "845230", "ae7845", "d8a66a"]
ROCK = ["33384e", "4e566e", "6c758e", "959fb4", "c4ccd8"]


def rgb(code):
    return tuple(int(code[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


def unit(v):
    size = math.sqrt(sum(c * c for c in v)) or 1.0
    return tuple(c / size for c in v)


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def spin(v, yaw=0.0, pitch=0.0, roll=0.0):
    """Turns a point: around the upright axis, then towards you, then in the picture (degrees)."""
    x, y, z = v
    a, b, c = (math.radians(d) for d in (yaw, pitch, roll))
    x, z = x * math.cos(a) + z * math.sin(a), -x * math.sin(a) + z * math.cos(a)
    y, z = y * math.cos(b) - z * math.sin(b), y * math.sin(b) + z * math.cos(b)
    return x * math.cos(c) - y * math.sin(c), x * math.sin(c) + y * math.cos(c), z


class Solid:
    """sides: [(outward normal, distance from the middle)]. grain(point, normal) adds to the shade.
    round_axis: "x" or "y" shades a prism as a smooth cylinder. ball: radii of an egg."""

    def __init__(self, sides=(), at=(0, 0, 0), turn=(0, 0, 0), ramp=None, grain=None, round_axis="", ball=None, edge=0.8):
        self.at, self.turn, self.ramp, self.grain, self.round_axis, self.ball, self.edge = at, turn, ramp, grain, round_axis, ball, edge
        self.sides = [(unit(n), d) for n, d in sides]

    def view(self, camera):
        turned = lambda v: spin(spin(v, *self.turn), *camera)
        self.axes = [turned(v) for v in ((1, 0, 0), (0, 1, 0), (0, 0, 1))]
        self.middle = spin(self.at, *camera)
        return self

    def local(self, v):
        return tuple(dot(v, axis) for axis in self.axes)

    def hit(self, x, y):
        """(depth, shade) where the line of sight through (x, y) meets this solid, or None."""
        start = self.local((x - self.middle[0], y - self.middle[1], 60 - self.middle[2]))
        way = self.local((0, 0, -1))
        if self.ball:
            s = [start[i] / self.ball[i] for i in range(3)]
            w = [way[i] / self.ball[i] for i in range(3)]
            a, b, c = dot(w, w), dot(s, w), dot(s, s) - 1
            if b * b - a * c < 0:
                return None
            t = (-b - math.sqrt(b * b - a * c)) / a
            point = tuple(start[i] + way[i] * t for i in range(3))
            normal, rim = unit(tuple(point[i] / self.ball[i] ** 2 for i in range(3))), False
        else:
            near, far, normal = -1e9, 1e9, None
            for n, d in self.sides:
                speed, gap = dot(n, way), d - dot(n, start)
                if abs(speed) < 1e-9:
                    if gap < 0:
                        return None
                elif speed < 0:
                    if gap / speed > near:
                        near, normal = gap / speed, n
                else:
                    far = min(far, gap / speed)
            if normal is None or near > far:
                return None
            t = near
            point = tuple(start[i] + way[i] * t for i in range(3))
            # the light catches an edge that faces up
            rim = any(n != normal and d - dot(n, point) < self.edge and dot(self.world(n), LIGHT) > dot(self.world(normal), LIGHT) + 0.2
                      and dot(n, way) < 0 for n, d in self.sides)
            if self.round_axis == "x" and abs(normal[0]) < 0.9:
                normal, rim = unit((0, point[1], point[2])), False
            elif self.round_axis == "y" and abs(normal[1]) < 0.9:
                normal, rim = unit((point[0], 0, point[2])), False
        shade = 4.7 * (dot(self.world(normal), LIGHT) * 0.5 + 0.5) ** 1.9 + 0.95 * rim
        if self.grain:
            shade += self.grain(point, normal)
        return 60 - t, shade

    def world(self, v):
        return tuple(sum(v[k] * self.axes[k][i] for k in range(3)) for i in range(3))


def box(w, h, d, **more):
    return Solid([((1, 0, 0), w / 2), ((-1, 0, 0), w / 2), ((0, 1, 0), h / 2), ((0, -1, 0), h / 2), ((0, 0, 1), d / 2), ((0, 0, -1), d / 2)], **more)


def cylinder(length, radius, axis="x", **more):
    ring = [(math.cos(k * math.pi / 8), math.sin(k * math.pi / 8)) for k in range(16)]
    if axis == "x":
        sides = [((0, a, b), radius) for a, b in ring] + [((1, 0, 0), length / 2), ((-1, 0, 0), length / 2)]
    else:
        sides = [((a, 0, b), radius) for a, b in ring] + [((0, 1, 0), length / 2), ((0, -1, 0), length / 2)]
    return Solid(sides, round_axis=axis, **more)


def draw(solids, camera=(-38, 30, 0), ramp=None, shift=(0, 0), seam=1.8):
    """The picture. ramp: the five colours of solids that have none of their own."""
    for s in solids:
        s.view(camera)
    cells = {}
    for px in range(16):
        for py in range(16):
            found = []
            for sx in range(FINE):
                for sy in range(FINE):
                    x = px + (sx + 0.5) / FINE - 8 - shift[0]
                    y = 8 - py - (sy + 0.5) / FINE - shift[1]
                    best = None
                    for i, s in enumerate(solids):
                        h = s.hit(x, y)
                        if h and (best is None or h[0] > best[0]):
                            best = (h[0], h[1], i)
                    if best:
                        found.append(best)
            if len(found) * 2 > FINE * FINE:
                owners = [f[2] for f in found]
                owner = max(set(owners), key=owners.count)
                mine = [f for f in found if f[2] == owner]
                cells[px, py] = (sum(f[0] for f in mine) / len(mine), sum(f[1] for f in mine) / len(mine), owner)
    img = Image.new("RGBA", (16, 16))
    for (x, y), (depth, shade, owner) in cells.items():
        for step in ((1, 0), (-1, 0), (0, 1), (0, -1)):   # a dark seam where one piece lies behind another
            other = cells.get((x + step[0], y + step[1]))
            if other and other[2] != owner and other[0] > depth + 0.2:
                shade -= seam
                break
        colours = solids[owner].ramp or ramp
        img.putpixel((x, y), rgb(colours[max(0, min(4, int(shade + 0.5)))]))
    return img


def inked(img):
    """The outline, around the picture."""
    out = img.copy()
    for x in range(16):
        for y in range(16):
            if img.getpixel((x, y))[3] == 0 and any(0 <= x + a < 16 and 0 <= y + b < 16 and img.getpixel((x + a, y + b))[3]
                                                   for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                out.putpixel((x, y), INK)
    return out
