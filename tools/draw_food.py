"""Raw and cooked food (original art): one kind of meat per animal and every fish, as tools/icons/.
Only the raw picture is drawn. cook() browns that same picture, so both always have the same shape.
    python tools/draw_food.py       then   python tools/build_icons.py

Digits are the flesh, dark to light. W V fat, X Y bone, n o m l green skin, s r q grey skin."""
import os

from PIL import Image

from sculpt import INK, Solid, draw, inked

HERE = os.path.dirname(os.path.abspath(__file__))
C = {"#": "1d1626", "W": "fdeee2", "V": "e8c4b4", "X": "f4ead0", "Y": "c8b894", "l": "24452c", "m": "3c6e3a", "n": "62994a", "o": "9cc46a",
     "q": "3e4660", "r": "68728e", "s": "9aa6bc", "w": "ffffff", "e": "1d1626"}
KEPT = "#XYwe"        # bone, eyes and outline don't brown
CRUST = [(0.0, "2e140a"), (0.25, "62300f"), (0.5, "a05a22"), (0.75, "d8943f"), (1.0, "fbdc94")]
SHELL = [(0.0, "3a0e0a"), (0.25, "7c1f12"), (0.5, "c4431c"), (0.75, "ee7f34"), (1.0, "ffd49a")]
RED = ["8e1f30", "bc3240", "de5a56", "f6a090"]
RAW = {   # name: (rows, flesh)
    "meat": (["", "....######", "..##WWWWWW##", ".#WW444444WW##", ".#W3334333VWW#", "#W433XX333433VW#", "#W43XYYX333433V#", "#W43XYYX343332V#",
              "#W433XX3334321V#", "#WW43334333322V#", ".#WW433343322V#", "..#VW222222VV#", "...##VVVVVV##", ".....######"], RED),
    "boar_meat": (["", "..####", ".#XXY#######", ".#YX#WWWWWWW##", "..##WW444444WW#", "...#W433343333W#", "...#W333333333V#", "..#XW334333433V#",
                   "..#YW333343332V#", "..#XW233333322V#", "...#W22343322V#", "...#VW2222221V#", "....#VWW111VV#", ".....########"],
                  ["8a2a3a", "c04a54", "e67a76", "fbb8a8"]),
    "goat_meat": (["..##..##..##", ".#XY##XY##XY#", ".#XY##XY##XY#", ".#XY##XY##XY#", "##XY##XY##XY##", "#WWXWWWXWWWXWW#", "#W443444344433V#", "#4333433343332#"[:14] + "1#",
                   "#433343334332 1#".replace(" ", "")[:14] + "1#", "#33233323332211#", "#32223222322211#", "#22222222222111#", ".#111111111111#", "..############"],
                  ["7a1a26", "a82c36", "cc4c48", "ec8c78"]),
    "wolf_meat": (["", "", "....#######", "..##3332222###", ".#343223222222#", "#34322342222222#", "#33222223222321#", "#V2232222223211#", "#WV222232222111#",
                   "#WWVV222221111V#", ".#WWWVVVVVVVVV#", "..##VVVVVVVV##", "....########"], ["5a1424", "842034", "ac3844", "d87068"]),
    "venison": (["", "", "...#######", ".##444W433W##", "#3444W433W33V#", "#3443W333W3VWV#", "#3433W333WVW3WV#", "#3333W332WW343W#", "#2333W322WW333W#",
                 "#2332W222WVW3WV#", "#1222W221W1VWV#", ".##111W111W#V#", "...########"], ["5e1220", "8a2030", "b83a44", "dc6a64"]),
    "rabbit_meat": (["", ".......#####", ".....##44433#", "....#44444332#", "...#4443333322#", "...#4433333322#", "...#4333343322#", "...#333333322#", "...#23333222#",
                     "...#1222221#", "..#XX#1111#", "##XY#.####", "#XXX#", "#YXXY#", ".#YY#", "..##"], ["b04e58", "d47a78", "f0a698", "ffd4c4"]),
    "poultry": (["", ".....#####", "...##44433##", "..#4444433332#", ".#444433333322#", ".#444333333322#", ".#443333333222#", ".#433333332221#", "..#3333322221#", "...#33222211#",
                 "....##22111#", "......#XX##", "......#XXY#", ".....#XXYX#", ".....#YY#Y#", "......##.#"], ["c0705c", "e09c84", "f6c4a8", "ffe6d0"]),
    "snake_meat": (["", "", "......#########", "....##onnononnm#", "...#33#nmnnnmnm#", "..#3443#onnonmm#", "..#4334#nonnnml#", ".#34XX43#nnonml#",
                    ".#34XY43#onnmml#", "..#4334#nnnmml#", "..#3443#nmmmll#", "...#33#mmlllm#", "....##mlllll#", "......######"], ["a85a5e", "cc807a", "eeb0a0", "ffdccc"]),
    "turtle_meat": (["", "", "....######", "..##nonnnm###", ".#nonnmnnnmmm##", "#onnnnnnmnnmmml#", "#nmWWnnnnWWmmll#", "#W444W3WW33322l#", "#44343333332221#",
                     "#43333433322221#", "#33334333322211#", ".#333333222211#", "..##22221111##", "....########"], ["6e3040", "98505a", "c0787a", "e4aca4"]),
    "shark_meat": (["", "....#######", "..##ssrrrrq###", ".#ssWWWWWWWrrq#", "#srWW4443444WVq#", "#sW44434443444q#", "#rW44344X443443#", "#rW4434XXY43443#",
                    "#rW3434XYY34343#", "#qW33434434433 2#".replace(" ", ""), ".#qW3333333322#", "..#qqV222222##", "....########"], ["9a5a6e", "c48c98", "e6bcc0", "fbe4e0"]),
    "fish": (["", "", "", "......###", "....##343#", "...#333333##..##", "..#33333333##34#", ".#33w#332333334#", ".#44e#423233232#", "#444444243333#2#", "#5545554444##32#",
              ".#55555554#..##", "..##55##5#", "....##..#"], ["123f4a", "1b6070", "2b8d94", "7fd0c4", "e0f6ea"]),
    "sardine": (["", "", "", "", "", ".......##", "....###33##...##", "..##323232###23#", ".#3w#332323233#", "#44e#434343443#", "#5555555554##43#", ".##55555###..##",
                 "...#####"], ["2a4468", "3f6592", "6a9cc6", "a8d0e6", "f0f8fc"]),
    "trout": (["", "", "", "......###", ".....#223#", "...###22222#..##", ".##2221222122#2#", "#2w#22212221223#", "#22e23333333332#", "#44555555555433#",
               ".##4444444444#3#", "...####44##..##", "......###"], ["2c3c1a", "76963c", "b4c060", "f6ecc4", "f0826e"]),
    "catfish": (["", "", "", "......####", ".....#3332#", "..###333322##", ".#3323332322###", "#33w#33233222#3#", "#33e#4333232223#", "#44444443332222#",
                 "##45555443322#2#", "#.#555554332##3#", "...#####44##..#", "........##"], ["33261f", "4e3a2e", "71584a", "97796a", "d8c4a4"]),
    "cave_fish": (["", "", "", "......##", ".....#34#", "...###443#...##", ".##44444433##3#", "#4445444443333#", "#44444454443#32#", "#54444444433##2#",
                   ".##555544433#.#", "..#3###33##", "..#3#.#3#", "...#...#"], ["6a4664", "a878a0", "d4a8c8", "f4dcec", "8af0e4"]),
    "tuna": (["", "", ".......##.....##", "......#2#....#2#", "....###22###.#2#", "..##22122122##2#", ".#222222122122#", "#22w#212222222#", "#44e#4433331#22#",
              ".#55545444#..#2#", "..##5555##....##", "....#22#", ".....##"], ["142a58", "24488e", "3a6cb8", "9cbede", "eef4fa"]),
}


def rgb(code):
    return tuple(int(code[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


BONES = {rgb(C[k]) for k in KEPT} | {INK}


def raw(rows, flesh):
    colours = {**C, **{str(i + 1): c for i, c in enumerate(flesh)}}
    img = Image.new("RGBA", (16, 16))
    for y, row in enumerate(rows):
        assert len(row) <= 16, (y, row, len(row))
        for x, key in enumerate(row):
            if key != ".":
                img.putpixel((x, y), rgb(colours[key]))
    return inked(img)      # closed before cooking, so both get the same outline


def cook(img, crust=CRUST, bars=True):
    """The same picture, browned: each colour becomes a brown just as light, with a little of its own
    colour left, and the fire has drawn two dark bars across it."""
    out = img.copy()
    for y in range(16):
        for x in range(16):
            c = img.getpixel((x, y))
            if c[3] == 0 or c in BONES:
                continue
            light = (c[0] * 0.3 + c[1] * 0.6 + c[2] * 0.1) / 255 * 0.95
            if bars and (x + y) % 6 == 0:
                light *= 0.55
            low, high = next((a, b) for a, b in zip(crust, crust[1:]) if light <= b[0])
            t = (light - low[0]) / (high[0] - low[0])
            brown = [a + (b - a) * t for a, b in zip(rgb(low[1])[:3], rgb(high[1])[:3])]
            out.putpixel((x, y), tuple(round(b * 0.86 + o * 0.14) for b, o in zip(brown, c)) + (255,))
    return out


def ball(x, y, z, a, b, c, ramp, roll=0):
    return Solid(at=(x, y, z), ball=(a, b, c), turn=(0, 0, roll), ramp=ramp)


def crab():
    """A crab's claw, with the white meat showing where it broke off."""
    shell, meat = ["5c1c2c", "8c3038", "b84c44", "dc7c5c", "f8b890"], ["b08c8c", "d4b4ac", "f0d8cc", "fff0e8", "fff8f2"]
    return draw([ball(-0.4, -1.4, 0, 4.9, 3.9, 3.6, shell, 35), ball(1.2, 3.6, 0.6, 1.9, 4.0, 1.9, shell, 8), ball(4.4, 1.4, 1.4, 1.5, 3.2, 1.6, shell, -28),
                 ball(-4.8, -4.6, 1.4, 1.9, 1.9, 1.9, meat)], (0, 0, 0))


def scorpion():
    """A scorpion's tail, curled up, with its sting."""
    shell, meat = ["4a2410", "7e4418", "b87024", "e4a444", "fcdc88"], ["a88c70", "ccb494", "ecdcc0", "fcf4e0", "fffaf0"]
    joints = [(-3.0, -4.6, 2.9), (1.4, -4.2, 2.8), (4.2, -1.2, 2.6), (3.6, 2.6, 2.3), (0.4, 4.4, 2.0)]
    parts = [ball(x, y, i * 0.3, r, r, r, shell) for i, (x, y, r) in enumerate(joints)]
    return draw(parts + [ball(-2.6, 3.4, 1.8, 1.7, 1.7, 1.7, shell), ball(-4.0, 1.4, 2.2, 0.9, 1.9, 0.9, ["1d1626", "3a2112", "5e3820", "845230", "ae7845"], -20),
                         ball(-5.4, -4.8, 1.6, 1.6, 2.0, 1.6, meat)], (0, 0, 0))


if __name__ == "__main__":
    pictures = {name: raw(rows, flesh) for name, (rows, flesh) in RAW.items()}
    done = {"cooked_" + name: cook(picture) for name, picture in pictures.items()}
    for name, make in {"crab_meat": crab, "scorpion_meat": scorpion}.items():
        pictures[name] = inked(make())
        done["cooked_" + name] = cook(pictures[name], SHELL, False)
    for name, picture in {**pictures, **done}.items():
        picture.save(os.path.join(HERE, "icons", name + ".png"))
