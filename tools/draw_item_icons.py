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
     "z": "c23a3a", "Z": "7c1f2c", "W": "fbf6ea", "V": "d8d0c4"}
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
        "..........####..",
        ".........#uuts#.",
        "........#uttssr#",
        ".......#uttssrr#",
        "......#uttrssrr#",
        "......#ttrssrrq#",
        "......#tsssrrq#.",
        ".......#srrrq#..",
        "......#ed#qq#...",
        ".....#edb###....",
        "....#edb#.......",
        "...#edb#........",
        ".##edb#.........",
        "#zz#b#..........",
        "#Zzz#...........",
        ".###............"],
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
