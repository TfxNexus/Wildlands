"""The hammer, and the house the upper floor and the cellar on its bar (2.6): hammer.png, build_house.png,
build_storey.png and build_cellar.png in tools/icons.
All original. Run it before build_icons.py:   python tools/draw_hammer.py      Requires Pillow."""
import os

from PIL import Image

ICONS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "icons")
COLOURS = {"#": "1d1626", "c": "845230", "d": "ae7845", "e": "d8a66a", "b": "5e3820",
           "p": "2a2f40", "q": "3e4660", "r": "68728e", "s": "9aa6bc", "t": "ced8e4", "u": "f4f8fc",
           "A": "7c1f2c", "B": "a8383a", "C": "cf5a4a", "D": "e88a6a", "w": "4c86b4", "W": "b4e2f0", "j": "ffd95c"}
PICTURES = {
    "hammer": [
        "................",
        ".......###......",
        "......#tts#.....",
        ".....#tusr##....",
        "....#tussrqs#...",
        ".....#srrqsstt#.",
        "......#qp#sttr#.",
        ".....#ed##strq#.",
        "....#edc#.#rq#..",
        "...#edc#...##...",
        "..#edc#.........",
        ".#edc#..........",
        "#ebc#...........",
        "#bc#............",
        ".##.............",
        "................"],
    "build_house": [
        "................",
        ".......##.......",
        "......#DC#......",
        ".....#DCCB#.....",
        "....#DCCCCB#....",
        "...#DCBCCBCB#...",
        "..#DCCCCCCCCB#..",
        ".#DCCBCCBCCBCB#.",
        "#AAAAAAAAAAAAAA#",
        ".#edddddddddcb#.",
        ".#e#W#dbb#W#cb#.",
        ".#d#w#dcb#w#cb#.",
        ".#edddjcbddddb#.",
        ".#dcccdcbccccb#.",
        ".#bbbbbbbbbbbb#.",
        "..############.."],
    "build_storey": [
        "..........##....",
        "..#######.#j#...",
        ".#edddddc#jjj#..",
        ".#dW#dW#djjjjj#.",
        ".#dw#dw#d##j##..",
        ".#ddddddcb#j#...",
        ".#bbbbbbbb#j#...",
        "#AAAAAAAAAA#A#..",
        "#ttttttttttttt#.",
        ".#############..",
        ".#e#W#dbb#W#c#..",
        ".#d#w#dcb#w#c#..",
        ".#edddjcbdddb#..",
        ".#dcccdcbcccb#..",
        ".#bbbbbbbbbbb#..",
        "..###########..."],
    "build_cellar": [
        "................",
        ".......##.......",
        ".....##DC##.....",
        "...##DCCCCB##...",
        ".##DCCCCCCCCB##.",
        "#AAAAAAAAAAAAAA#",
        ".#ed#W#dc#W#cb#.",
        ".#dd#w#dc#w#cb#.",
        "################",
        "qr#dbbbbbbbbb#rq",
        "rq#cdcbbbbbbb#qr",
        "qr#bbdcbbjbbb#rq",
        "rq#bbbdcbbbbb#qr",
        "qr#ccccdccccc#rq",
        "rq############qr",
        "qrqrqrqrqrqrqrqr"]}

for name, rows in PICTURES.items():
    icon = Image.new("RGBA", (16, 16))
    for y, row in enumerate(rows):
        assert len(row) == 16, (name, y, len(row))
        for x, c in enumerate(row):
            if c != ".":
                icon.putpixel((x, y), tuple(int(COLOURS[c][i:i + 2], 16) for i in (0, 2, 4)) + (255,))
    icon.save(os.path.join(ICONS, name + ".png"))
print("hammer, house, storey and cellar")
