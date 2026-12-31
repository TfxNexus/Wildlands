"""Draws what diving needs (3.1): the floor of the sea and the pictures of the gear. All original.
    python tools/draw_diving.py

Run it after draw_seabed.py, and before build_icons.py. Writes
assets/art/sea_floor.png   two pieces of ground of 128 x 128 px that repeat without a seam: pale sand, dark silt
tools/icons/               air, sponge, diving_mask, diving_helmet, flippers"""
import os

import numpy as np
from PIL import Image

from draw_greenhouse import icon_of
from draw_places import GOLD
from draw_seabed import ART, ICONS, SUN, _holes
from sculpt_big import Sculpture, grain, ramp, rings, spin

S = 128
SAND = ["7aa8a8", "8ebcb4", "a2ccbe", "b4d8c6", "c8e4d0"]
SILT = ["2c5470", "34607c", "3c6c88", "487a94", "588ca2"]
GLASS = ramp("204860 3478a0 58a8cc 8cd4ec c4f0fc ffffff")
RUBBER = ramp("5c2010 943818 cc5c28 ec8c4c fcb87c ffe0b8")
COPPER = ramp("4c2010 7c3c1c a85a2c d08048 eca870 fcd4a8")
DARK = ramp("0c1828 142438 1c344c 284860 345c78 487490")


def cloud(seed, wide, tall):
    """Soft noise that repeats, about `wide` x `tall` px to a lump."""
    rng = np.random.default_rng(seed)
    fy, fx = np.fft.fftfreq(S)[:, None] * tall, np.fft.fftfreq(S)[None, :] * wide
    out = np.fft.ifft2(np.fft.fft2(rng.standard_normal((S, S))) * np.exp(-(fx ** 2 + fy ** 2) * 3.0)).real
    return (out - out.mean()) / out.std()


def ground(colours, seed, ridges):
    rgb = np.array([[int(c[i:i + 2], 16) for i in (0, 2, 4)] for c in colours], float)
    y, x = np.mgrid[0:S, 0:S]
    bend = cloud(seed, 30, 22)
    waves = np.sin((y * 12 / S + 1.0 * bend * 0.35 + np.sin(x / S * 2 * np.pi) * 0.4) * 2 * np.pi)   # ridges made by the current
    there = np.clip(cloud(seed + 1, 34, 26) * 0.6 + 0.5, 0, 1)                                          # only here and there
    level = 2.0 + cloud(seed + 2, 26, 20) * 0.55 + cloud(seed + 3, 3, 3) * 0.16 + waves * there * ridges
    img = Image.fromarray(rgb[np.clip(np.rint(level), 0, 4).astype(int)].astype("uint8"))
    rng = np.random.default_rng(seed + 9)
    for _ in range(26):                                                                                  # small stones, lit from above
        px, py, wide = int(rng.integers(S)), int(rng.integers(S)), int(rng.integers(2, 4))
        for k in range(wide):
            img.putpixel(((px + k) % S, py), tuple(rgb[4].astype(int)))
            img.putpixel(((px + k) % S, (py + 1) % S), tuple(rgb[1].astype(int)))
            img.putpixel(((px + k) % S, (py + 2) % S), tuple(rgb[0].astype(int)))
    return img


def floor():
    sheet = Image.new("RGB", (S * 2, S))
    sheet.paste(ground(SAND, 5, 0.9), (0, 0))
    sheet.paste(ground(SILT, 17, 0.5), (S, 0))
    sheet.save(os.path.join(ART, "sea_floor.png"))


def icons():
    def make(name, draw):
        s = Sculpture(48, 48, (24, 40))
        draw(s)
        icon_of(s.print()).save(os.path.join(ICONS, name + ".png"))

    def air(s):
        s.ball((-4, 0, 14), 11.5, GLASS); s.ball((10, 0, 28), 6.4, GLASS); s.ball((11, 0, 5), 4.4, GLASS)
    make("air", air)

    def sponge(s):
        for x, y, h, r in ((-10, 1, 16, 6.4), (1, -1, 27, 8.0), (12, 2, 14, 6.0)):
            s.drum((x, y, 0), r * 0.75, r, h, SUN, lambda q: 0.2 * _holes(q * 0.6)); s.drum((x, y, h - 0.6), r * 0.6, r * 0.55, 1.4, ramp("3c1c14 4c2418 5c2c1c 70381c 884820 98501c"))
    make("sponge", sponge)

    def mask(s):
        s.box((-3, 0, 13), (30, 7, 17), RUBBER, soft=3.0)
        for x in (-10, 4):
            s.box((x, 3.6, 13.6), (11.4, 3, 10.4), GLASS, soft=2.0)
        s.ball((-3, 4, 7), (3.6, 3, 4), RUBBER)
        s.tube([(6, 1, 3), (15, 1, 4), (17, 0, 14), (17, 0, 35)], 2.6, 2.4, RUBBER)
    make("diving_mask", mask)

    def helmet(s):
        s.drum((0, 0, 0), 15, 13, 7, GOLD, rings(2, 2, 0.12)); s.ball((0, 0, 19), (14.5, 13, 14), COPPER, look=grain(0.05))
        s.ring((0, 11.4, 18), 8.2, 2.3, GOLD, spin(0, 0, 90)); s.ball((0, 11.2, 18), (7.2, 3, 7.2), DARK); s.ball((-3, 14.4, 21), (2.0, 1, 2.4), GLASS)
        s.ball((0, 0, 33), (3.6, 3.6, 2.2), GOLD)
        for x in (-14, 14):
            s.ball((x, 3, 18), (3, 3.4, 3.8), GOLD)
    make("diving_helmet", helmet)

    def flippers(s):
        for x, turn in ((-8, -9), (9, 9)):
            for k in range(3):
                s.tube([(x, 0, 24), (x + turn * 0.3 + (k - 1) * 3, 0.6, 12), (x + turn * 0.55 + (k - 1) * 5.6, 1, 2)], 3.6, 2.4, RUBBER)
            s.ball((x, 0, 28), (5, 5, 6), RUBBER); s.ball((x, 1, 32), (3.6, 3.6, 2.4), DARK)
    make("flippers", flippers)


if __name__ == "__main__":
    floor()
    icons()
    print("the floor of the sea and 5 icons")
