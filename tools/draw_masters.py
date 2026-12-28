"""Draws the grey master icons in tools/masters/ (original art) that tools/recolour.py paints.
Digits 1 to 5 are the material, dark to light; letters are fixed colours. The weapons, tools and
armour come from the finished icons instead: what differs between two metals is the metal.
Only needed again when a shape changes:   python tools/draw_masters.py"""
import json
import os

from PIL import Image

from recolour import GREYS, MASTERS, ROOT

FIXED = {"#": "1d1626", "c": "845230", "d": "ae7845", "e": "d8a66a", "b": "5e3820", "z": "c23a3a", "Z": "7c1f2c", "R": "e2605a", "W": "fbf6ea",
         "g": "8a4a12", "h": "c87a1c", "i": "f0ac2c", "j": "ffd95c", "q": "3e4660", "r": "68728e", "s": "9aa6bc", "t": "ced8e4"}
BOARD = ["...############", "..#5555555555##", ".#4444344444#3#", "#44334444433#2#", "############22#", "#3332333323#2##"]
MASTERPIECES = {
    "log": ["", "", "", "..############", ".#4554#4444443#", "#453345#4433344#", "#531135#3344333#", "#531135#3333322#", "#453345#3322333#",
            "#345543#2233222#", ".#3443#2222221#", "..############"],
    "plank": ["", ""] + BOARD + BOARD[1:] + ["############"],
    "stick": ["", "............###", "..........##54#", ".........#544#", "....##..#543#", "...#54##543#", "....#43543#", ".....#543#", ".....#43##",
              "....#43#43#", "...#543##3#", "..#543#..#", ".#543#", "#432#", "#32#", ".##"],
    "beam": ["", "", "", "..##############", ".#5555555555554#", "################", "#44#44344443443#", "#43#33344433333#", "#33#33333333322#",
             "#32#22332222332#", "#22#22222222221#", "################"],
    "chunk": ["", "", "......####", "....##5544##", "...#45544443#", "..#4554443332#", "..#4444333322#", ".#334443333222#", ".#333333322221#",
              "#2233333222111#", "#2222222222111#", ".#122211111111#"[:14] + "#", "..############"],
    "brick": ["", "", "", "..#############", ".#55555555554##", "#44444444444#3#", "############33#", "#3333433333#32#", "#3343333323#22#", "#3333333233#2#",
              "#2222322222##", "############"],
    "slab": ["", "", "", "", "", "...###########", "..#5554555554##", ".#44544444443#2#", "#444444344443#2#", "##############2#", "#3322332233221#",
             "##############"],
    "block": ["", "", "..############", ".#555455555545#", "#55445555544555#", "#54455554455554#", "#44444444444444#", "#33233333323333#", "#33332333333323#",
              "#23333333233332#", "#33323333333233#", "#32333332333322#", "#22322223222222#", ".#222122222122#", "..############"],
    "plate": ["", "", ".#############", "#5555555444443#", "#5155554444413#", "#5555544444433#", "#5555444444333#", "#5554444443333#", "#5544444433333#",
              "#4444444333332#", "#4144443333312#", "#3333333222222#", "#2222222221111#", ".#############"],
    "nails": ["", "..####", ".#5443#", ".######", "..#43#...####", "..#43#..#5443#", "..#43#..######", "..#43#...#43#", "..#43#...#43#", "..#43#...#43#",
              "..#42#...#43#", "...##....#43#", ".........#43#", ".........#42#", "..........##"],
    "shovel": ["..........####", ".........#554#.", "........#54433#", ".......#5443322#"[:15] + "#", "......#54423322#"[:15] + "#", "......#44233221#"[:15] + "#",
               "......#4333221#", ".......#32221#", "......#ed#11#", ".....#edb###", "....#edb#", "...#edb#", ".##edb#", "#zz#b#", "#Zzz#", ".###"],
    "arrow": ["...........####", ".........##554#", "........#55432#", ".........##432#", "........#ed#3#", ".......#ed#.#", "......#ed#", ".....#ed#", "....#ed#",
              ".###ed#", "#zzRd#", "#WzzR#", ".#WzzZ#", "..#WWZ#", "...###"],
    "ore": ["", "......#####", "....##srr43##", "...#ts5443rr#", "..#tss4433rrq#", "..#ss5rr32rrq#", ".#tssrrrrrr54q#", ".#s54rrrrr5443#",
            "#ts5443rrr4332#", "#s54433rqqr22q#", "#s44332rqqrrqq#", "#rr322rrrqqqqq#", ".#qrrrqqq54qq#", "..#qqqqqq33q#", "...#########"],
    "thread": ["", "...##########", "..#eddddddddc#", "...##########", "...#44544543#", "...#55445443#", "...#44543432#", "...#54434433#", "...#44543432#",
               "...#54434322#", "...#43343222#", "...##########", "..#dccccccccb#", "...##########"],
    "cloth": ["", "", "", "..###########", ".#55555555544#", "#5555555554443#", "#5544444444433#", "#2222222222222#", "#5555444444433#", "#2222222222222#",
              "#5554444444333#", "#3333333332222#", ".#############"],
    "gem": ["", "", "....########", "...#55443332#", "..#5544443322#", ".#554444433222#", "#44444333322221#", ".#444433332221#", "..#4443332221#", "...#44333221#",
            "....#433322#", ".....#4332#", "......#32#", ".......##"],
    "rough": ["", ".......##", "......#53#", ".....#5432#.##", "..##.#5432##42#", ".#53##5432#432#", ".#543#5432#432#", ".#543#5432#432#", "#r#43#5432#43##",
              "#sr#3#4432#3#rq#", "#ssr##4432##rrq#", "#srrrr####rrrqq#", ".#rrrrrrrrrqqq#", "..############"],
    "ring": ["", "......####", ".....#5432#", ".....#4432#", "....##4321##", "...#jj#32#ih#", "..#ji#.##.#ih#", ".#ji#......#ih#", ".#ji#......#ih#",
             ".#ii#......#hh#", ".#ii#......#hg#", "..#ih#....#hg#", "...#ihhhhhhg#", "....########"],
}
FROM_ICONS = {"sword": ("iron_sword", "copper_sword"), "axe": ("iron_axe", "copper_axe"), "pickaxe": ("iron_pickaxe", "gold_pickaxe"),
              "helmet": ("iron_helmet", "gold_helmet"), "chestplate": ("iron_chestplate", "gold_chestplate"), "boots": ("iron_boots", "gold_boots"),
              "ingot": ("gold_ingot", "copper_ingot"), "hide": ("hide", None)}


def light(c):
    return c[0] * 0.3 + c[1] * 0.6 + c[2] * 0.1


def grey(level):
    return (GREYS[level],) * 3 + (255,)


def from_rows(rows):
    img = Image.new("RGBA", (16, 16))
    for y, row in enumerate(rows):
        assert len(row) <= 16, row
        for x, key in enumerate(row):
            if key != ".":
                img.putpixel((x, y), grey(int(key) - 1) if key.isdigit() else tuple(int(FIXED[key][i:i + 2], 16) for i in (0, 2, 4)) + (255,))
    return img


def from_icons(one, other):
    """Grey where two icons of the same shape differ, from their lightest to their darkest colour."""
    out = one.copy()
    spots = [(x, y) for x in range(16) for y in range(16) if one.getpixel((x, y))[3] and (
        one.getpixel((x, y)) != other.getpixel((x, y)) if other else light(one.getpixel((x, y))) > 45)]
    shades = [light(one.getpixel(p)) for p in spots]
    low, high = min(shades), max(shades)
    for p, shade in zip(spots, shades):
        out.putpixel(p, grey(round((shade - low) / (high - low) * 4)))
    return out


if __name__ == "__main__":
    os.makedirs(MASTERS, exist_ok=True)
    for name, rows in MASTERPIECES.items():
        from_rows(rows).save(os.path.join(MASTERS, name + ".png"))
    with open(os.path.join(ROOT, "data", "icons.json"), encoding="utf-8") as f:
        names = json.load(f)
    grid = Image.open(os.path.join(ROOT, "assets", "art", "pack", "icon_grid.png")).convert("RGBA")

    def icon(name):
        x, y = names.index(name) % 16 * 16, names.index(name) // 16 * 16
        return grid.crop((x, y, x + 16, y + 16))
    for name, (one, other) in FROM_ICONS.items():
        from_icons(icon(one), icon(other) if other else None).save(os.path.join(MASTERS, name + ".png"))
