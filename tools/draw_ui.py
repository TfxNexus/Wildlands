"""Draws assets/art/ui.png (original art): the frames, buttons, slots and bars of every menu.
One 24 px cell per piece, in the order of PIECES in ui_style.gd. The game stretches the middle
of a piece and keeps its edges, so only the edges may have detail.   python tools/draw_ui.py"""
import os

from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "art", "ui.png")
CELL, ACROSS = 24, 6
INK, SHADE, NONE = "1d1626", "120c14", ""
WOOD = ["3a2018", "5a3422", "7a4a26", "a86c34", "d29a50"]     # dark to light
GOLD = ["8a4a12", "c87a1c", "f0ac2c", "ffd95c", "fff2b0"]
INSIDE = "241821"


def rgb(text, alpha=255):
    return tuple(int(text[i:i + 2], 16) for i in (0, 2, 4)) + (alpha,)


def piece(rings, fill, alpha=255, corners=1):
    """Rings from the outside in: one colour, or (top, sides, bottom). `corners` cuts the corners."""
    img = Image.new("RGBA", (CELL, CELL), rgb(fill, alpha) if fill else (0, 0, 0, 0))
    for i, ring in enumerate(rings):
        top, side, low = ring if isinstance(ring, tuple) else (ring,) * 3
        far = CELL - 1 - i
        for n in range(i, far + 1):
            for spot, colour in (((i, n), side), ((far, n), side), ((n, far), low), ((n, i), top)):
                img.putpixel(spot, rgb(colour) if colour else (0, 0, 0, 0))
    if corners:
        for x in (0, CELL - 1):
            for y in (0, CELL - 1):
                img.putpixel((x, y), (0, 0, 0, 0))
                a, b = (1 if x == 0 else x - 1), (1 if y == 0 else y - 1)
                if rings and rings[0]:
                    img.putpixel((a, b), rgb(rings[0] if isinstance(rings[0], str) else rings[0][1]))
    return img


def studs(img):
    """Brass corners, as on a chest."""
    shape = [".###.", "#jji#", "#jih#", "#ihg#", ".###."]
    colours = {"#": INK, "j": GOLD[4], "i": GOLD[2], "h": GOLD[1], "g": GOLD[0]}
    for left in (0, CELL - 5):
        for top in (0, CELL - 5):
            for y, row in enumerate(shape):
                for x, key in enumerate(row):
                    img.putpixel((left + x, top + y), rgb(colours[key]) if key != "." else img.getpixel((left + x, top + y)))
    return img


def sunken(dark, light, fill):
    """A slot: dark above and left, light below and right, so slots that touch share their edges."""
    img = Image.new("RGBA", (CELL, CELL), rgb(fill))
    for n in range(CELL):
        for spot, colour in (((n, CELL - 1), light), ((CELL - 1, n), light), ((n, 0), dark), ((0, n), dark)):
            img.putpixel(spot, rgb(colour))
    for n in range(1, CELL - 1):
        img.putpixel((n, 1), rgb("2a1c25"))
    return img


def knob():
    img = Image.new("RGBA", (CELL, CELL))
    rows = [".#####.", "#jjjji#", "#jiiih#", "#jiiih#", "#jiiih#", "#jiiih#", "#ihhhg#", ".#####."]
    colours = {"#": INK, "j": GOLD[4], "i": GOLD[2], "h": GOLD[1], "g": GOLD[0]}
    for y, row in enumerate(rows):
        for x, key in enumerate(row):
            if key != ".":
                img.putpixel((x, y), rgb(colours[key]))
    return img


PIECES = {
    "panel": lambda: studs(piece([INK, (WOOD[4], WOOD[3], WOOD[2]), (WOOD[3], WOOD[2], WOOD[1]), INK, (SHADE, INSIDE, INSIDE)], INSIDE, 250)),
    "small": lambda: piece([INK, (WOOD[4], WOOD[3], WOOD[2]), INK], INSIDE, 245),
    "chip": lambda: piece([INK, (WOOD[2], WOOD[1], WOOD[1])], "1c121c", 235),
    "tip": lambda: piece([INK, ("a88af0", "7a5ac8", "5a3ea0")], "181024"),
    "button": lambda: piece([INK, (WOOD[3], WOOD[2], WOOD[0]), (WOOD[1], WOOD[1], WOOD[0])], WOOD[1]),
    "button_lit": lambda: piece([INK, (GOLD[3], GOLD[2], GOLD[0]), (WOOD[2], WOOD[2], WOOD[1])], WOOD[2]),
    "button_down": lambda: piece([INK, (WOOD[0], GOLD[1], GOLD[2]), (WOOD[0], WOOD[1], WOOD[1])], WOOD[1]),
    "button_off": lambda: piece([INK, ("4a3a40", "40323a", "2a2028")], "33282f"),
    "focus": lambda: piece([GOLD[3], (GOLD[4], GOLD[2], GOLD[1])], NONE),
    "slot": lambda: sunken(INK, "6e5560", "3a2832"),
    "slot_on": lambda: piece(["ffffff", ("ffffff", "ffffff", GOLD[4]), (INK, "4a3542", "5a4250")], "5a4250", corners=0),
    "tray": lambda: piece([INK, (WOOD[3], WOOD[2], WOOD[1])], INK),
    "tray_gold": lambda: piece([INK, (GOLD[4], GOLD[2], GOLD[1])], INK),
    "field": lambda: piece([INK, (SHADE, WOOD[1], WOOD[2])], "1a1218"),
    "row": lambda: piece([(GOLD[2], WOOD[2], WOOD[2])], "553526"),
    "bar": lambda: piece([INK], SHADE),
    "track": lambda: piece([INK, (SHADE, "2a1c25", WOOD[1])], "2a1c25"),
    "grabber": lambda: piece([INK, (WOOD[4], WOOD[3], WOOD[2])], WOOD[3]),
    "grabber_lit": lambda: piece([INK, (GOLD[4], GOLD[3], GOLD[1])], GOLD[2]),
    "knob": knob,
    "frame": lambda: piece([INK, (WOOD[4], WOOD[3], WOOD[2]), INK], NONE),
}


if __name__ == "__main__":
    sheet = Image.new("RGBA", (ACROSS * CELL, -(-len(PIECES) // ACROSS) * CELL))
    for n, make in enumerate(PIECES.values()):
        sheet.paste(make(), (n % ACROSS * CELL, n // ACROSS * CELL))
    sheet.save(OUT)
    print(len(PIECES), "pieces")
