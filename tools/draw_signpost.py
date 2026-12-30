"""Draws the signpost (original art, sculpted with sculpt_big.py): assets/art/signpost.png, one
picture of 32 x 40 px, and tools/icons/signpost.png. Run build_icons.py and draw_held.py afterwards.

    python tools/draw_signpost.py"""
from sculpt_big import Sculpture, grain, planks, ramp, spin
from draw_mine_things import small

WOOD = ramp("24161a 4a2e26 6e4632 926242 b48458 d4ac7c")
BOARD = ramp("2e1c1c 6a4430 946444 b8865a d6ac78 f0d0a0")
STONE = ramp("1c1a28 3c3c4c 5c5e6e 7e8292 a2a6b2 c8ccd2")
INK = ramp("24161a 3a2420 4a2e26 5a3a2c 6a4632 7a543c")
IRON = ramp("1a1a26 343848 4e5466 6e7688 949cac c4ccd4")


def board(s, z, way, wide):
    """A plank with a point at one end, in front of the post."""
    x = way * 1.5
    s.box((x, 2.6, z), (wide, 1.8, 6.4), BOARD, None, planks(3.2, 0, 2, 0.10))
    s.box((x + way * wide / 2, 2.6, z), (4.6, 1.8, 4.6), BOARD, spin(pitch=45), grain(0.08))
    for i, long in enumerate((5.0, 3.4)):                       # writing, too small to read
        s.box((x - way * 1.2 + (i - 0.5) * 0.8, 3.7, z + 1.2 - i * 2.4), (wide * 0.12 * long, 0.5, 0.9), INK, soft=0.2)
    s.ball((0, 3.9, z + 2.2), 0.7, IRON)


s = Sculpture(32, 40, (16, 35))
s.box((0, 0, 15), (3.6, 3.6, 30), WOOD, None, grain(0.12))
s.box((0, 0, 30.6), (5, 5, 1.8), WOOD, None, grain(0.08))
s.ball((0, 0, 32), (1.8, 1.8, 1.6), WOOD)
board(s, 25, 1, 17)
board(s, 16.5, -1, 15)
for x, y, r in ((-3.2, 1.6, 2.4), (2.9, 2.2, 2.7), (0, 3.4, 2.0), (3.6, -1.6, 2.0), (-3.4, -1.6, 2.1)):   # stones that hold it
    s.ball((x, y, 0.9), (r, r, r * 0.8), STONE, look=grain(0.08))
img = s.print()
img.save("assets/art/signpost.png")
small(img).save("tools/icons/signpost.png")
print("signpost", img.size, img.getbbox())
