"""The little pictures of the weather beside the clock (weather.gd, D-161): assets/art/weather.png,
13 px cells in the order of data/weather.json. Original. Run: python tools/draw_weather.py"""
import json
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
S = 13
INK = "1d1626"
COLOURS = {"y": "f6c244", "Y": "fff0a0", "o": "dc8a30", "w": "f6fafe", "l": "ccd8ea", "m": "9cacca", "d": "66769c", "D": "465274", "b": "5cb0ee", "B": "a8dcff",
           "r": "e0603c", "R": "ffa466", "s": "d8a45c", "S": "f4d494", "t": "a06c3c"}
ICONS = {
    "clear": ".....y..... .y..y..y.. ..y...y... ...YYyy.... y.YYyyyo.yy ..Yyyyyo... yy.yyyoo.y. ...yooo.... ..y...y... .y..y..y.. .....y.....",
    "cloudy": "....y...... .y.Yyy..... ..YYyyo.... ..Yywwl.... y.ywwwll... ..wwwwlllm. .wwwwlllllm .wwlllllmmm ..llmmmmmm. ........... ...........",
    "rain": "....ww..... ..wwwwll... .wwwwlllmm. wwlllllmmmm .lmmmmmmmd. ........... .B..B..B... .b..b..b..B B..B..B...b b..b..b..B. ...........",
    "storm": "....ml..... ..mlllmm... .mllmmmddm. mmmmmdddddd .dddddddDD. ....Yy..... ...Yy...B.. .B.YYyy..b. .b...y..B.. ....y...b.. ...........",
    "fog": "........... ..wwwwww... wwwwwwwwll. ........... .llwwwwwwww ..lllllll.. ........... wwwwwllll.. ...mmmllll. ........... ...........",
    "snow": "....ww..... ..wwwwll... .wwwwlllmm. wwlllllmmmm .lmmmmmmmd. ........... .w...w...w. ...w...w... .w...w...w. ...w...w... ...........",
    "blizzard": "..mmmm..... .mlllmmm..w mllmmmmddd. .dddddddd.. w..w....w.. .wwwwww..w. .......ww.. www.wwww... ...w....w.. .w..wwwwww. ...........",
    "sandstorm": "..SSSSSSS.. SSSsssssss. ..ssssstt.. .SSSSSss... ..SSsssst.. ....sst.... ..SSsst.... ...Sst..... ....sst.... .....s..... ...........",
    "heat": "...ll...y.. ..lwml.yYy. ..lwml..y.. ..lrml..... ..lrml.r... ..lrml..r.. ..lrml.r... .lrrrml..r. .lRrrml.r.. .lrrrml.... ..llll.....",
}


def rgb(text):
    return tuple(int(text[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


if __name__ == "__main__":
    order = list(json.loads((ROOT / "data/weather.json").read_text(encoding="utf8"))["kinds"])
    sheet = Image.new("RGBA", (S * len(order), S))
    for n, name in enumerate(order):
        rows = [row.ljust(11, ".") for row in ICONS[name].split()]
        assert len(rows) == 11 and all(len(row) == 11 for row in rows), (name, [len(r) for r in rows])
        solid = {(x + 1, y + 1): key for y, row in enumerate(rows) for x, key in enumerate(row) if key != "."}
        for x in range(S):
            for y in range(S):
                if (x, y) in solid:
                    sheet.putpixel((n * S + x, y), rgb(COLOURS[solid[x, y]]))
                elif any((x + a, y + b) in solid for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    sheet.putpixel((n * S + x, y), rgb(INK))
    sheet.save(ROOT / "assets/art/weather.png")
    print(len(order), "kinds of weather")
