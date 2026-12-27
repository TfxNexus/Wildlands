#!/usr/bin/env python3
"""
Roadmap 1.7: hand-typed pixel art for items on the owner's list (docs/ART_REPLACEMENTS.md):
campfire, torch, furnace, ladder, chests, armour, and (through draw_items.py and
draw_tiles.py) wood, fiber, tools, cave rock, ores and walls. All original.

Usage (from the repo root):   python tools/draw_gear.py      Requires Pillow. Safe to re-run.

Run it after generate_art.py, import_assets.py, generate_underground.py and
import_art_17.py. It only replaces the cells listed in main().
"""
import os
import sys

from PIL import Image

ART = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "art")
SHADOW = (20, 16, 30, 70)

COLOURS = {
    # wood: outline, shade, face, light
    "k": "3a2412", "d": "6b4220", "w": "8a5a2c", "n": "b8803f", "e": "dca964",
    # stone
    "o": "2b2e40", "s": "5a5e72", "m": "7b8096", "l": "b4b9cc",
    # fire: edge, orange, amber, yellow, core
    "r": "b8301a", "a": "ee5c1c", "y": "f89a1c", "z": "ffd23c", "p": "fff3b0",
    # hide: outline, shade, face, light; fur
    "H": "3a2412", "h": "7d4f28", "j": "a9733f", "J": "d3a06a", "f": "e8d2a8", "F": "b99a6c",
    # steel (matches the iron tools): outline, shade, face, light, shine
    "Q": "1f3244", "q": "4a768c", "t": "73a8bc", "T": "96d0dc", "U": "ecffff",
    # fittings: iron band, brass
    "i": "9aa0b4", "I": "565a6e", "g": "f2c23a", "G": "fff09a", "c": "a8761c",
    # leather, darkest to shine; fur white and shade
    "K": "2a160e", "1": "54290f", "2": "7a4120", "3": "a35d2c", "4": "c67f43", "5": "eab071",
    "W": "fff6e2", "B": "c9ab80",
    # lighter stone for the furnace
    "M": "989eb4",
    # ivory, dark inside
    "v": "f4eeda", "V": "c4b896", "x": "1d1626", "X": "2c1c14",
}


def art(rows):
    """One character per pixel, "." is empty. Rows may be any one width."""
    img = Image.new("RGBA", (len(rows[0]), len(rows)), (0, 0, 0, 0))
    for y, line in enumerate(rows):
        assert len(line) == len(rows[0]), "row %d is %d wide: %s" % (y, len(line), line)
        for x, key in enumerate(line):
            if key != ".":
                c = COLOURS[key]
                img.putpixel((x, y), tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) + (255,))
    return img


def shadowed(img, spans):
    """Puts a soft ground shadow (rows of (y, x0, x1)) behind a picture."""
    under = Image.new("RGBA", img.size, (0, 0, 0, 0))
    for y, x0, x1 in spans:
        for x in range(x0, x1 + 1):
            under.putpixel((x, y), SHADOW)
    under.alpha_composite(img)
    return under


# --- Campfire: two flicker frames ---------------------------------------------

FIRE_BASE = [
    "..kkrayzppyarkk.",
    ".keewkayzzakwwk.",
    ".kennwwkaakwwnk.",
    "..kkdnnwkkwnddk.",
    ".oolmokdkkdolmo.",
    "olmmsoolmmoolmso",
    ".ossoolmmssosso.",
    "..oo..ossso.oo..",
]
FIRE = [
    [
        "................",
        "........r.......",
        ".......rr.......",
        "......rar.......",
        "......raar..r...",
        "....r.rayar.....",
        "....rraayyarr...",
        "...raayyzyaar...",
    ],
    [
        "................",
        "......r.........",
        "......rr....r...",
        ".......rar......",
        "...r..raar......",
        ".....rayar.r....",
        "....rayyaarar...",
        "...raayzzyyaar..",
    ],
]


def campfire(frame):
    return shadowed(art(FIRE[frame] + FIRE_BASE), [(14, 1, 14), (15, 2, 13)])


# --- Torch --------------------------------------------------------------------

TORCH_FLAMES = [
    [
        "................",
        "........r.......",
        ".......rr.......",
        "......rar.......",
        ".....raayr......",
        ".....rayzar.....",
        ".....rayzpar....",
        "......ayppyr....",
    ],
    [
        "................",
        "......r.........",
        "......rr........",
        ".......rar......",
        "......raayr.....",
        ".....rayzar.....",
        "....raypzyr.....",
        ".....ryppya.....",
    ],
]
TORCH_STICK = [
    "......kyzyk.....",
    ".....kFffFk.....",
    ".....kFFFFk.....",
    "......knwk......",
    "......knwk......",
    "......knwk......",
    "......knwk......",
    "......kwdk......",
    "......kwdk......",
    ".......kk.......",
]


def torch_cell(frame):
    """A 24 px cave.png cell: the tile is the 16 px square at (4, 8)."""
    img = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    img.alpha_composite(shadowed(art(TORCH_FLAMES[frame] + TORCH_STICK), [(17, 4, 11)]), (4, 5))
    return img


def torch_icon():
    return art(TORCH_FLAMES[0][1:] + TORCH_STICK[:8] + [".......kk......."])


# --- Chests -------------------------------------------------------------------

# the one you build: plank lid, two iron straps, brass lock
CHEST = [
    "................",
    "................",
    "................",
    "...kkkkkkkkkk...",
    "..kiIeeeeeeiIk..",
    ".kiIeennnnnniIk.",
    ".kiInnnnnnnniIk.",
    ".kiIddddddddiIk.",
    ".kIIkkkGgkkkIIk.",
    ".kiInnkggknniIk.",
    ".kiIwwkcxkwwiIk.",
    ".kiIddnkknddiIk.",
    ".kiInnnnnnnwiIk.",
    ".kiIwwwwwwwdiIk.",
    ".kkkkkkkkkkkkkk.",
    "................",
]
# the one you find: rounded lid with gold bands
LOOT_SHUT = [
    "................",
    "................",
    "................",
    "....kkkkkkkk....",
    "..kkgeeeeeegkk..",
    ".kngGnnnnnnGgnk.",
    ".kwgcwwwwwwcgwk.",
    ".kcccccGGccccck.",
    ".kkkkkkggkkkkkk.",
    ".kngcnkccknngck.",
    ".kwgcwwkkwwwgck.",
    ".kdgcddddddwgck.",
    ".kcccccccccccck.",
    ".kkkkkkkkkkkkkk.",
    "................",
    "................",
]
LOOT_OPEN = [
    "................",
    "...kkkkkkkkkk...",
    "..kgwwwwwwwwgk..",
    ".kgXXXXXXXXXXgk.",
    ".kgXddddddddXgk.",
    ".kgccccccccccgk.",
    ".kkkkkkkkkkkkkk.",
    ".kxxxxxxxxxxxxk.",
    ".kxXXXXXXXXXXxk.",
    ".kngcnnnnnnngck.",
    ".kwgcwwwwwwwgck.",
    ".kdgcddddddwgck.",
    ".kcccccccccccck.",
    ".kkkkkkkkkkkkkk.",
    "................",
    "................",
]


def loot(rows):
    return shadowed(art(rows), [(14, 2, 14)])


# --- Armour icons -------------------------------------------------------------

HIDE_CAP = [
    "................",
    "......KKKK......",
    "....KK5544KK....",
    "...K554f4333K...",
    "..K5544K33332K..",
    "..K544f4f33322K.",
    ".K5443K3333322K.",
    ".K4333f3f333221K",
    ".KWfWfWfWfWfWfBK",
    ".KfWBfWBfWBfWBBK",
    ".KBKBKKKKKKBKBK.",
    ".K43K......K21K.",
    ".K432K....K221K.",
    "..K32K....K21K..",
    "...KfK....KfK...",
    "....K......K....",
]
HIDE_BOOTS = [
    "................",
    ".KKKKK...KKKKK..",
    "KWfWfBK.KWfWfBK.",
    "KfBfBBK.KfBfBBK.",
    ".KBKBK...KBKBK..",
    ".K5432K..K5432K.",
    ".K4f32K..K4f32K.",
    ".K43f2K..K43f2K.",
    ".K4f32K..K4f32K.",
    ".K11g1K..K11g1K.",
    ".K5432KK.K5432KK",
    "K554332KK554332K",
    "K443322KK443322K",
    "K111111KK111111K",
    "KKKKKKKKKKKKKKKK",
    "................",
]
IRON_HELMET = [
    "................",
    ".......QQ.......",
    "......QUTQ......",
    "....QQQUTQQQ....",
    "...QUUTUTttqQ...",
    "..QUTTTUTtttqQ..",
    "..QUTTTUTtttqQ..",
    "..QTTTTUTtttqQ..",
    "..QqqqqqqqqqqQ..",
    "..QTTQQUTQQtqQ..",
    "..QTtQxUTxQtqQ..",
    "..QTtQxqqxQtqQ..",
    "..QttQQ..QQqqQ..",
    "...QQ......QQ...",
    "................",
    "................",
]
IRON_CHEST = [
    "................",
    "..QQQQ....QQQQ..",
    ".QUUTtQQQQTTttQ.",
    ".QUTttQxxQTtqqQ.",
    ".QTttqUQQTqtqqQ.",
    ".QqqqQUUTtQqqqQ.",
    "..QQQUTUTttQQQ..",
    "....QUTUTttQ....",
    "....QTTUTtqQ....",
    "....QTtUTtqQ....",
    "....QttUTqqQ....",
    "....QggggggQ....",
    "...QUTQUTQttQ...",
    "...QQQQQQQQQQ...",
    "................",
    "................",
]
IRON_BOOTS = [
    "................",
    "................",
    ".QQQQQQ.QQQQQQ..",
    ".QUUTtQ.QUUTtQ..",
    ".QggggQ.QggggQ..",
    "..QUTqQ..QUTqQ..",
    "..QUTqQ..QUTqQ..",
    "..QqqqQ..QqqqQ..",
    "..QUTqQ..QUTqQ..",
    "..QUTtQQ.QUTtQQ.",
    ".QUTTttqQUTTttqQ",
    ".QUTqtqqQUTqtqqQ",
    ".QQQQQQQQQQQQQQQ",
    "..xxxxxx..xxxxx.",
    "................",
    "................",
]
TUSK_ARMOUR = [
    "W..............W",
    "vW............Wv",
    "vvKKK......KKKvv",
    "KvvW4KKKKKK4WvvK",
    "K5vvvK1111KvvV2K",
    "K44VvvK11Kvvv22K",
    "K433VK5ff2KV221K",
    "KKKKK54f322KKKKK",
    "...K544f3322K...",
    "...K443f3322K...",
    "...K11111111K...",
    "...K22gGGg22K...",
    "...K433cc322K...",
    "...K43K22K21K...",
    "...KKKK..KKKK...",
    "................",
]


# --- Cave: furnace (two fire frames) and ladder --------------------------------

# a domed stone kiln with a chimney; the mouth glows
FURNACE_TOP = [
    "......oooo......",
    ".....olMmso.....",
    ".....oMmsso.....",
    ".....oooooo.....",
    ".....oMmmso.....",
    "...oooooooooo...",
    "..olllMoMMMmso..",
    ".olMMMmomlMmsso.",
    ".oMmmmsomMmssso.",
    "oooooooooooooooo",
    "olMmoMMoooMoMmso",
    "oMmsomoxxxxosmso",
    "oooooxxxxxxxxooo",
]
FURNACE_MOUTHS = [
    [
        "olMooxxrxxxxolso",
        "oMmsoxrarxrxoMso",
        "ooooorayarayoooo",
        "olMmoayzyyzaoMso",
        "oMssoyzpzzpyosso",
    ],
    [
        "olMooxxxxrxxolso",
        "oMmsoxrxraxxoMso",
        "oooooraryayroooo",
        "olMmoaayzzyaoMso",
        "oMssoyzzppzyosso",
    ],
]
FURNACE_BASE = [
    "oooooooooooooooo",
    "olllllllllMMMmmo",
    "osssssssssssssso",
]


def furnace_cell(frame):
    img = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    body = art(FURNACE_TOP + FURNACE_MOUTHS[frame] + FURNACE_BASE)
    img.alpha_composite(body, (4, 24 - body.height - 1))
    return shadowed(img, [(23, 5, 18)])


# two round rails with lashed rungs, standing in a patch of light from above
LADDER = [
    "..kk........kk..",
    ".keek......keek.",
    ".kenk......kenk.",
    ".kenkkkkkkkkenk.",
    ".kFfeeeeeeeefFk.",
    ".kenddddddddenk.",
    ".kenkkkkkkkkenk.",
    ".kenk......kenk.",
    ".kenkkkkkkkkenk.",
    ".kFfeeeeeeeefFk.",
    ".kenddddddddenk.",
    ".kenkkkkkkkkenk.",
    ".kenk......kenk.",
    ".kenkkkkkkkkenk.",
    ".kFfnnnnnnnnfFk.",
    ".kwdddddddddwdk.",
    ".kwdkkkkkkkkwdk.",
    ".kwdk......kwdk.",
    ".kwdkkkkkkkkwdk.",
    ".kFfwwwwwwwwfFk.",
    ".kwddddddddddwk.",
    ".kwdkkkkkkkkwdk.",
    "..kk........kk..",
]


def ladder_cell():
    img = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    hole = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    for cx, cy, rx, ry, colour in ((12, 19, 9.5, 4.8, (16, 11, 22, 255)), (12, 19.5, 7, 3.2, (8, 5, 12, 255))):
        for y in range(24):
            for x in range(24):
                if ((x + .5 - cx) / rx) ** 2 + ((y + .5 - cy) / ry) ** 2 <= 1:
                    hole.putpixel((x, y), colour)
    img.alpha_composite(hole)
    img.alpha_composite(art(LADDER), (4, 0))
    return img


WOOD_SHIELD = [
    "................",
    "..kkkkkkkkkkkk..",
    "..keennnnnnwwk..",
    "..kIIiiiiiiIIk..",
    "..knnwdnnwdwwk..",
    "..knnwdnnwdwwk..",
    "..knnwdIIwdwwk..",
    "..knnwIiiIdwwk..",
    "..knnwdIIwdwwk..",
    "..knnwdnnwdwwk..",
    "...knwdnnwdwk...",
    "...kIIiiiiIIk...",
    "....knwdnwwk....",
    ".....knwdwk.....",
    "......kkkk......",
    "................",
]

IRON_SHIELD = [
    "................",
    "..QQQQQQQQQQQQ..",
    "..QUUTTTTTTttQ..",
    "..QUiiiiiiiiqQ..",
    "..QTiTTggtttqQ..",
    "..QTiTTggtttqQ..",
    "..QTiggGGggtqQ..",
    "..QTiggGGggtqQ..",
    "..QTiTTggtttqQ..",
    "..QTiTTggtttqQ..",
    "...QiTTggttqQ...",
    "...QqtTttttqQ...",
    "....QqttttqQ....",
    ".....QqttqQ.....",
    "......QQQQ......",
    "................",
]


BOW = [
    "................",
    "..kkkk..........",
    "..kennkk........",
    "...fkkwnk.......",
    "....f..kwnk.....",
    ".....f..kwnk....",
    "......f..kwk....",
    ".......f..kwk...",
    "........f.kIk...",
    ".........fkIk...",
    "..........fwk...",
    "..........kfwk..",
    "..........kwfk..",
    "..........knkf..",
    "...........kk...",
    "................",
]

ARROW = [
    "................",
    "..........QQQQ..",
    "..........QUTQ..",
    "...........UtQ..",
    "..........nQQQ..",
    ".........nd.....",
    "........nd......",
    ".......nd.......",
    "......nd........",
    ".....nd.........",
    "..W.nd..........",
    "..WWd...........",
    "..BWWWW.........",
    "...BBB..........",
    "................",
    "................",
]


SHOVEL = [
    "................",
    "...........kk...",
    "..........kwnk..",
    "...........knk..",
    "..........nd....",
    ".........nd.....",
    "........nd......",
    ".......nd.......",
    "...QQ.nd........",
    "..QUTQd.........",
    ".QUTTTQ.........",
    ".QTTTTtQ........",
    ".QTTTtQ.........",
    "..QttQ..........",
    "...QQ...........",
    "................",
]


def put_cell(sheet, img, col, row, size):
    sheet.paste(img, (col * size, row * size))  # replaces the cell, transparency and all


def patch(name, cells, size):
    path = os.path.join(ART, *name.split("/"))
    sheet = Image.open(path).convert("RGBA")
    wide = max(col + 1 for col, _ in cells) * size
    if wide > sheet.width:  # new columns go on the end
        grown = Image.new("RGBA", (wide, sheet.height), (0, 0, 0, 0))
        grown.paste(sheet, (0, 0))
        sheet = grown
    for (col, row), img in cells.items():
        put_cell(sheet, img, col, row, size)
    sheet.save(path)


def main():
    sys.dont_write_bytecode = True  # no __pycache__ in the repo
    import draw_items  # these two borrow helpers from this file
    import draw_tiles

    built = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    built.alpha_composite(shadowed(art(CHEST), [(15, 2, 14)]), (4, 8))
    icons = {11: campfire(0), 47: art(CHEST), 51: art(HIDE_CAP), 52: art(HIDE_BOOTS),
             53: art(IRON_HELMET), 54: art(IRON_CHEST), 55: art(IRON_BOOTS),
             60: art(TUSK_ARMOUR),
             72: furnace_cell(0).crop((4, 1, 20, 23)).resize((16, 16), Image.NEAREST), 73: torch_icon(),
             74: art(WOOD_SHIELD), 75: art(IRON_SHIELD),
             76: art(BOW), 77: art(ARROW),
             78: art(SHOVEL)}
    icons.update(draw_items.icons())
    patch("pack/icons.png", {(col, 0): img for col, img in icons.items()}, 16)
    patch("pack/cave.png", draw_tiles.cave_cells(), 24)
    patch("objects.png", {(0, 3): campfire(0), (1, 3): campfire(1)}, 16)
    patch("pack/cave.png", {(7, 0): ladder_cell(), (8, 0): furnace_cell(0), (9, 0): furnace_cell(1),
                          (10, 0): torch_cell(0), (11, 0): torch_cell(1)}, 24)
    patch("pack/furniture.png", {(5, 0): built}, 24)
    patch("pack/props.png", {(2, 0): loot(LOOT_SHUT), (3, 0): loot(LOOT_OPEN)}, 16)
    draw_tiles.add_floor_row()
    before = dict(COLOURS)  # the log ends borrow a few letters
    patch("pack/walls.png", draw_tiles.wall_cells(), 24)
    patch("pack/icons.png", {(43, 0): draw_tiles.wall_icon()}, 16)
    COLOURS.update(before)
    print("gear art written to", os.path.abspath(ART))


if __name__ == "__main__":
    main()
