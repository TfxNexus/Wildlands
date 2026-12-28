"""The torch (original art): assets/art/pack/torch.png, four 24 px cells, one per step of the flame.
The game uses this one sheet for a placed torch and for the torch in your hand; the first step
is also the icon, tools/icons/torch.png. Run it before build_icons.py."""
import os

from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
CELL = 24            # the tile is the 16 px square at (4, 8)
C = {"q": "7a1c14", "r": "d8481a", "o": "f58a22", "y": "ffc93e", "w": "fff09a",
     "k": "2e1a18", "n": "ae7845", "m": "845230", "f": "e0c49a", "F": "a8845c"}
FLAMES = [
    ["........q", ".......qrq", "......qrrq.q", "....q.qrorqrq", "...qrqrroorrq", "...qrrooyyorq", "...qroyywyorq", "...qroywwyorq", "....qooyyooq"],
    [".......q", "......qrq", "....q.qrrq", "...qrqrorq.q", "...qrrroorqrq", "...qrooyyorrq", "...qroywyyorq", "...qroywwyorq", "....qooyyooq"],
    ["", ".........q", "....q...qrq", "...qrq.qrrq", "...qrrqrorrq", "...qrorooorrq", "...qroyywyorq", "...qroywwyorq", "....qooyyooq"],
    ["......q", ".....qrq..q", ".....qrrqqrq", "......qrorrq", "....qqrroorq", "...qrroyyoorq", "...qroyywyorq", "...qroywwyorq", "....qooyyooq"],
]
STICK = [".....kFffFk", ".....kFfFFk"] + ["......knmk"] * 6 + ["......kmmk", ".......kk"]


def art(rows):
    img = Image.new("RGBA", (16, len(rows)))
    for y, row in enumerate(rows):
        for x, key in enumerate(row):
            if key != ".":
                img.putpixel((x, y), tuple(int(C[key][i:i + 2], 16) for i in (0, 2, 4)) + (255,))
    return img


sheet = Image.new("RGBA", (CELL * len(FLAMES), CELL))
for step, flame in enumerate(FLAMES):
    sheet.paste(art(flame + STICK), (step * CELL + 4, 5))
sheet.save(os.path.join(ROOT, "assets", "art", "pack", "torch.png"))
art(FLAMES[0] + STICK[:6] + STICK[-1:]).save(os.path.join(ROOT, "tools", "icons", "torch.png"))
