"""Hand-typed 16 x 16 icons (original art), saved as tools/icons/<item id>.png.
    python tools/draw_item_icons.py       then   python tools/build_icons.py"""
import os

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
C = {"#": "1d1626",
     "a": "3a2112", "b": "5e3820", "c": "845230", "d": "ae7845", "e": "d8a66a", "f": "f3d4a0",   # wood, leather
     "g": "8a4a12", "h": "c87a1c", "i": "f0ac2c", "j": "ffd95c", "k": "fff6c0",                  # gold
     "l": "1c5a34", "m": "2f8c44", "n": "58c458", "o": "9cec7c", "p": "e0ffc4",                  # slime
     "q": "3e4660", "r": "68728e", "s": "9aa6bc", "t": "ced8e4", "u": "ffffff",                  # steel, glass
     "v": "1c3f7c", "w": "2f6cc0", "x": "52a0ea", "y": "a4dcff",                                 # water
     "z": "c23a3a", "Z": "7c1f2c", "W": "fbf6ea", "V": "d8d0c4",
     "R": "e2605a", "P": "f6a894"}                                                              # light red, pink
ICONS = {
    "iron_shield": [
        "....########....",
        ".###ttuuttss###.",
        "#tut#######rsrq#",
        "#tu#yxxjjwww#rq#",
        "#ts#xxxjiwwv#rq#",
        "#us#xxjkkiwv#qq#",
        "#ts#jjkuuihh#rq#",
        "#ts#iijuuihh#rq#",
        "#ts#wwjiihvv#rq#",
        "#us#wwwjhvvv#qq#",
        ".#ss#wwjhvv#rq#.",
        ".#sr#wwjhvv#qq#.",
        "..#sr#wihv#rq#..",
        "...#sr#ih#rq#...",
        "....##srrq##....",
        "......####......"],
    "bow": [
        "................",
        ".#####..........",
        "#fjeed###.......",
        "#W##eeedd##.....",
        ".#W.##deeddj#...",
        "..#W..##deehg#..",
        "...#W...#dzzZ#..",
        "....#W...#zfzZ#.",
        ".....#W..#Zzzc#.",
        "......#W..#Zdd#.",
        ".......#W..#eec#",
        "........#W.#ded#",
        ".........#W#edc#",
        "..........#W#dc#",
        "...........#Wjb#",
        "............###."],
    "slime_crown": [
        "................",
        ".......##.......",
        "..##..#ji#..##..",
        ".#kj#.#ih#.#ji#.",
        ".#ih##jiih##ih#.",
        ".#ji#jjiiih#ih#.",
        ".#jjijkjiiihih#.",
        ".#jkjjjiiiiihh#.",
        ".#jjiizziixxih#.",
        ".#iiizuziwyxhh#.",
        "#onniizZiiwwhnn#",
        "#npoonnnoonnnom#",
        "#nnnmnpnnnmnnnm#",
        ".#mm##nnm##mm##.",
        ".#nm#.#m#..#m#..",
        "..##...#....#..."],
    "coconut": [
        "................",
        "....#####.......",
        "...#ccddd##.....",
        "..#cddeeddc#....",
        ".#bcdeededcb#...",
        ".#bcddeddccb#...",
        ".#abcdcdc######.",
        ".#abbcc##WWWWW##",
        ".#aabb#dWWVVWWd#",
        "..#aa#cWWVyyVWWc",
        "...###cWVyuxyVWc",
        ".....#cWVyyxyVWc",
        ".....#bdWVVVVWdb",
        "......#bcddddcb#",
        ".......##bccb##.",
        ".........####..."],
    "shovel": [
        "...........####.",
        "..........#sttu#",
        ".........#sttus#",
        "........#sttusr#",
        ".......#tttusrr#",
        "........#ttsrr#.",
        ".......#edsrr#..",
        "......#edc#r#...",
        ".....#edc#.#....",
        "....#edc#.......",
        "..##edc#........",
        ".#eedc#.........",
        "#R##c#..........",
        "#zz#c#..........",
        ".#zZ#...........",
        "..##............"],
    "waterskin": [
        "................",
        ".........####...",
        "........#eddc#..",
        ".........#cb##..",
        "...###..#jih##..",
        "..#dcb##eccb#b#.",
        ".#db#.#deddcb#b#",
        ".#d#.#deeddccb#b",
        ".#d##dfeddddccb#",
        ".#dc#deeddddccb#",
        ".#cb#ddexxddccb#",
        "..##cddxywxdccb#",
        "...#cddxwwxccba#",
        "...#bcddxxccba#.",
        "....#bbccccba#..",
        ".....########..."],
    "water": [
        "................",
        "......####......",
        ".....#edcb#.....",
        ".....#dccb#.....",
        "....#tssssr#....",
        ".....#u..s#.....",
        ".....#u..s#.....",
        "....#u....s#....",
        "...#uyyyyyxs#...",
        "..#uyuyxxxxws#..",
        "..#tyuxxxxwwr#..",
        "..#tyxxxxwwwr#..",
        "..#txxxxwwwvr#..",
        "..#sxxwwwwvvr#..",
        "...#srrrrrrq#...",
        "....########...."],
}
for name, rows in ICONS.items():
    img = Image.new("RGBA", (16, 16))
    for y, row in enumerate(rows):
        assert len(row) == 16, (name, y, len(row))
        for x, key in enumerate(row):
            if key != ".":
                img.putpixel((x, y), tuple(int(C[key][i:i + 2], 16) for i in (0, 2, 4)) + (255,))
    if name == "water":     # the empty glass is faintly blue
        for x, y in ((7, 5), (8, 5), (7, 6), (8, 6), (6, 7), (7, 7), (8, 7), (9, 7)):
            img.putpixel((x, y), (206, 226, 240, 130))
    img.save(os.path.join(HERE, "icons", name + ".png"))

# --- The set of 2.2: digits 1 to 5 are the material, dark to light. Short rows are filled up. ---
COAT = ["....########", "...#WVWWVWVV#", "..#zz#WVVV#zZ#", ".#Rzzz#VV#zzzZ#", ".#Rzzzz##zzzzZ#", "#RzzZzzzjzzZzzZ#", "#RzZ#zzzZzz#ZzZ#",
        "#zzZ#zzzjzz#ZzZ#", "#zZ##zzzZzz##ZZ#", "#WV##zzzjzz##VW#", "#VV##zzzZzZ##VV#", ".##.#zzzZzZ#.##", "...#RzzzZzzZ#", "...#WVWWVWVV#",
        "...#VWVVVVWV#", "....########"]
HELMET = ["......####", "....##2zz2##", "..#4542zz2332#", ".#45442zz23332#", ".#45432zz23332#", ".#44432zz23322#", "#55555555555443#",
          "#22222222222221#", ".#443######332#", ".#43#......#32#", ".#43#......#32#", ".#43#......#32#", ".#433#....#322#", "..#32#....#21#", "...##......##"]
COALS = ["", "......####", ".....#43332##", "....#4543222#", "...#345433221#", "...#334332211#", "..##23322211##", ".#43#222211#43#",
         "#4543##11##4332#", "#34433###334322#", "#33432211433221#", "#2332211132211#", ".#22211#12211#", "..#####..####"]
BONE = ["", "........####", "......##ddcc#", ".....#deedccc#", "....#deeddccc#", "....#deddcccb#", "....#dddccccb#", "....#ddcccbb#",
        "....#cccbbb#", "...#V#bbb##", ".##W#####", "#WWVV#", "#VWW#", ".#VW#", "..##"]


def mirrored(*rows):
    """A 13 x 13 picture from its top left quarter; the outline is added by build_icons.py."""
    left = [r + r[-2::-1] for r in rows]
    return [""] + ["." + r for r in left + left[-2::-1]]


def swap(rows, **colours):
    return ["".join(colours.get(ch, ch) for ch in r) for r in rows]


PLANK, BAND = "..#c#dcbdcb#b#", "..#c#srqsrq#b#"
IRON = ("3f6076", "5f8ba0", "86b6c6", "b4dbe2", "eefafa")
FIRED = ("6a3020", "95482f", "ba6242", "d58560", "efb08c")
GOLD = ("7a3f10", "b8701a", "e8a428", "ffd352", "fff4b0")
C.update({"6": "3d3548", "7": "524860"})   # an empty symbol
SET = {   # item: rows, or (rows, material)
    "stone": ["", "", "......####", "....##ttss##", "...#tuttssss#", "..#tuttsssssr#", "..#ttttssssrr#", ".#ssttsssssrrr#", ".#sssssssrrrrq#",
              "#srrsssssrrrqq#", "#rrrrrrrrrrqqq#", ".#qrrrqqqqqqq#", "..###########"],
    "berries": ["", "......####", ".###.#onn#", "#onn##nm#", ".#nnm#m##", "..####m#####", ".#RRzz##RRzz#", "#RWzzzZ#RWzzzZ#", "#RzzzzZ#RzzzzZ#",
                "#zzzzZZ#zzzzZZ#", ".#zzZ####zzZZ#", "..##RWzzZ####", "...#RzzzzZ#", "...#zzzzZZ#", "....#zZZZ#", ".....####"],
    "hunger_full": BONE,
    "coal": (COALS, ("1f2433", "343c52", "4a556e", "6b7894", "9aa8c0")),
    "iron_helmet": (HELMET, IRON), "gold_helmet": (HELMET, GOLD),
    "gel": ["", "", "", "......####", "....##onnn##", "...#oponnnnm#", "..#oppnnnnnnm#", "..#opnnnnnnmm#", ".#onnnnnnnnnmm#", ".#nnnnonnnnmml#",
            ".#nnnnnnnnnmml#", ".#mnnnnnnmmmll#", "..#mmmmmmmmll#", "...##########"],
    "resin": [".......##", ".......#j#", "......#ji#", "......#jii#", ".....#jiih#", "....#jjiihh#", "...#jkjiiihh#", "..#jkjiiiihhg#", "..#jkiiiiihhg#",
              "..#jjiiiiihhg#", "..#iiiiiihhgg#", "..#hiiiihhhgg#", "...#hhhhhhgg#", "....##gggg##", "......####"],
    "mushroom": ["", ".....#####", "...##zzzzz##", "..#RWWzzzzzz#", ".#RRWWzzzWWzz#", ".#RzzzzzzWWzZ#", "#RzzzWWzzzzzzZ#", "#zzzzWWzzzWzZZ#", "#ZZzzzzzzzzZZZ#",
                 ".##ZZVVVVVZZ##", "...##WWVVV##", "....#WWVVV#", "....#WWWVV#", "...#WWWVVVV#", "...#VVVVVVV#", "....#######"],
    "herb": ["", "......###", ".....#onn#", ".....#onm#.###", ".###.#onm##onn#", "#onn##nm##onnm#", "#oonnm#m#onnm#", ".#nnmm#m#nmm#", "..####lm####",
             ".###..#m#.###", "#onn##lm##onn#", "#oonnm#m#onnm#", ".#nmmm#m#mmm#", "..####lm####", "......#l#", "......###"],
    "salve": ["", "....########", "...#WWVWWVWV#", "...#VWWVWVVV#", "....#zzzzzZ#", "...#VWVVVWVV#", "..#deeddddccb#", ".#deedddddcccb#", ".#dedWWWWWdccb#",
              ".#ddWWnnWWVccb#", ".#ddWnonnWVccb#", ".#ddWWnnWWVcbb#", ".#cddWWWWVccbb#", "..#cccccccbbb#", "...##########"],
    "stew": ["", "", "", "", "..############", ".#hihhzhihhohg#", "#dhzihhhihzhhgc#", "#ddghhohhhihgcb#", "#eddddddddddccb#"[:15] + "#",
             ".#eddddddddccb#", ".#ddddddddcccb#", "..#dddddcccbb#", "...#cccccbbb#", "....##bbbb##", "......####"],
    "tea": ["", "", "", "", "..##########", ".#onnnnnnnmm#", ".#tmmmmmmmms###", ".#utttsssssrsss#", ".#utttssssrr##s#", ".#uttsssssrr##s#",
            ".#tttssssrrrss#", "..#ttssssrr###", "..#sssssrrr#", "...########"],
    "coat": COAT, "sun_wrap": swap(COAT, z="W", R="u", Z="V", W="i", V="h", j="h"),
    "cold": mirrored("....yyu", ".x...yu", "..u...u", "...u..u", "y...u.u", "yy...uu", "uuuuuuu"),
    "hot": mirrored("......j", ".i....i", "..i.jjj", "...jkkj", "..jkkkj", "..jkkjj", "jijkjji"),
    "mild": ["", "", "......#####", ".....#jkjji#", "....#jkjjiih#", "....#kjjjiih#", "...###jjiihh#", "..#uuu###ihh#", ".#uuuuuu##hh#", ".#uuuuutt###",
             "##uuuuuutttt##", "#uuuuuutttttss#", "#tuuutttttsssr#", ".#tssssssssrr#", "..###########"],
    "boar_bait": ["..........##", ".........#WW##", ".....####WVWW#", "...##RRR#VWV#", "..#RPPRRzz###", "..#RPRRzzzZ#", "..#RRRzzzzZ#", "..#zRzzzzZZ#",
                  ".#o#zzzzZZ##m#", "#onn##zzz##nmm#", "#onnnn###nnnmm#", ".#nnnonnnnmmm#", ".#deeddeeddee#", "..#mnnnnmmml#", "...#########"],
    "arrow": ["...........####", ".........##uus#", "........#uutsr#", ".........##trr#", "........#ed#r#", ".......#ed#.#", "......#ed#", ".....#ed#", "....#ed#",
              ".###ed#", "#zzRd#", "#WzzR#", ".#WzzZ#", "..#WWZ#", "...###"],
    "jug": (["", ".....#####", "....#54443#", "....#21112#", ".....#543####", ".....#543#22#", "....##432##2#", "...#554433#2#", "..#55444333#2#", "..#54kkkk33#2#", "..#5kjjjjk3##",
             "..#544444332#", "..#444443322#", "...#4433322#", "....#33222#", ".....#####"], FIRED),
    "door": ["..############", "..#dccccccccb#", "..#c########b#", PLANK, PLANK, BAND, PLANK, PLANK, "..#c#dcbdjb#b#", "..#c#dcbdhb#b#", PLANK, BAND, PLANK, PLANK,
             PLANK, "..############"],
}
EMPTY = {"#": "#", "d": "6", "e": "7", "c": "6", "b": "6", "W": "7", "V": "7"}
SET["hunger_empty"] = swap(BONE, **EMPTY)
SET["hunger_half"] = [a[:8] + b[8:] for a, b in zip([r.ljust(16, ".") for r in BONE], [r.ljust(16, ".") for r in SET["hunger_empty"]])]

for name, art in SET.items():
    rows, ramp = art if isinstance(art, tuple) else (art, ())
    colours = {**C, **{str(i + 1): c for i, c in enumerate(ramp)}}
    img = Image.new("RGBA", (16, 16))
    assert len(rows) <= 16, name
    for y, row in enumerate(rows):
        assert len(row) <= 16, (name, y, len(row))
        for x, key in enumerate(row):
            if key != ".":
                img.putpixel((x, y), tuple(int(colours[key][i:i + 2], 16) for i in (0, 2, 4)) + (255,))
    img.save(os.path.join(HERE, "icons", name + ".png"))
