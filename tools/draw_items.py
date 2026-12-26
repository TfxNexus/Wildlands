"""Wood, fiber, swords, axes and pickaxes for draw_gear.py. All original, hand typed.

Letters: O outline, D shade, M face, L light (the metal); k n w are the handle,
r the grip wrap, g G c the guard.
"""
from draw_gear import COLOURS, art

# outline, shade, face, light
METALS = {
    "wood": ("3a2412", "8a5a2c", "b8803f", "e6b878"),
    "stone": ("2b2e40", "6a6e86", "9aa0b4", "d8dce8"),
    "iron": ("1f3244", "4a768c", "84bccc", "ecffff"),
    "copper": ("4a1f10", "9a4420", "d0682e", "ffb47c"),
    "gold": ("5a3a08", "b87c10", "f0b822", "fff09a"),
}

SWORD = [
    "................",
    "............OOO.",
    "...........OLLO.",
    "..........OLMDO.",
    ".........OLMDO..",
    "........OLMDO...",
    ".......OLMDO....",
    "..kk..OLMDO.....",
    "..kGkOLMDO......",
    "...kgcMDO.......",
    "....kgck........",
    "...krwkcgk......",
    "..krwk.kcgk.....",
    ".kgck...kk......",
    ".kcck...........",
    "..kk............",
]
KINGS_BLADE = [
    ".............OOO",
    "...........OOLLO",
    "..........OLLMDO",
    ".........OLLMDO.",
    "........OLLMDO..",
    ".......OLLMDO...",
    ".kk...OLLMDO....",
    "kGGk.OLLMDO.....",
    "kgGgkLLMDO......",
    ".kggcrRMDk......",
    "..kgcRxcgk......",
    "...krwkcGgk.....",
    "..krwk.kgGgk....",
    ".kgGck..kcgk....",
    ".kcgck...kk.....",
    "..kkk...........",
]
AXE = [
    "................",
    ".....OO.........",
    "....OLMO....kk..",
    "...OLMMO...knk..",
    "...OLMMMOOOnwk..",
    "...OLMMMMMMnwO..",
    "...OLMMMMMnwDDO.",
    "...OLMMOOnwkODO.",
    "....OLOknwk..O..",
    ".....Oknwk......",
    ".....knwk.......",
    "....knwk........",
    "...knwk.........",
    "..krrk..........",
    ".krrk...........",
    ".kkk............",
]
PICKAXE = [
    "................",
    "....OOOOOOO.....",
    "...OLLLLLMMOO...",
    "....OOOOMMMMDkk.",
    "........OOMMnwk.",
    ".........knwMMO.",
    "........knwkOMDO",
    ".......knwk.OMDO",
    "......knwk..OMDO",
    ".....knwk...ODDO",
    "....knwk.....OO.",
    "...knwk.........",
    "..knwk..........",
    ".krrk...........",
    ".krk............",
    "..k.............",
]
WOOD_LOGS = [
    "................",
    "................",
    "....kkkkkkkkkk..",
    "...kenneennnnek.",
    "..kewewnnwwnnnk.",
    "..kwekwwwwwddwk.",
    "..kewewddwwwwdk.",
    "...kekkkkkkkkkk.",
    ".kkkkkkkkkkkk...",
    "kenneennnneek...",
    "ewewnnwwnnnnk...",
    "wekwwwwwddwwk...",
    "ewewddwwwwddk...",
    ".kekkkkkkkkkk...",
    "................",
    "................",
]
FIBER = [
    "................",
    "..a......a...a..",
    "..ba....ab..ab..",
    "...ba...b..ab...",
    "...abaa.ba.ba...",
    "....bbbaabbb....",
    ".....bbabbb.....",
    "....ettttttt....",
    "....tdddddde....",
    ".....bbabba.....",
    "....bbabbbab....",
    "....ab.bab.ba...",
    "...ab..ba..ab...",
    "...b...a....b...",
    "................",
    "................",
]
EXTRA = {"R": "d8283c", "a": "a8d858", "b": "4f9a34", "t": "d6bd7e"}


def outlined(img, colour=(30, 52, 24, 255)):
    out = img.copy()
    for y in range(16):
        for x in range(16):
            if not img.getpixel((x, y))[3] and any(
                    0 <= x + a < 16 and 0 <= y + b < 16 and img.getpixel((x + a, y + b))[3]
                    for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                out.putpixel((x, y), colour)
    return out


def metal(rows, name):
    COLOURS.update(zip("ODML", METALS[name]))
    return art(rows)


def icons():
    """{icons.png column: picture}"""
    COLOURS.update(EXTRA)
    out = {0: art(WOOD_LOGS), 15: outlined(art(FIBER)), 59: metal(KINGS_BLADE, "gold")}
    for name, col in (("wood", 48), ("stone", 49), ("iron", 50), ("copper", 69), ("gold", 71)):
        out[col] = metal(SWORD, name)
    for name, col in (("stone", 9), ("iron", 25), ("copper", 68)):
        out[col] = metal(AXE, name)
    for name, col in (("stone", 10), ("iron", 26), ("copper", 67), ("gold", 70)):
        out[col] = metal(PICKAXE, name)
    return out
