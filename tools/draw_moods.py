"""Faces that show how a settler feels (moods.gd, D-141): assets/art/moods.png, 4 frames of 11x11:
happy, content, unhappy, about to leave. Run: python tools/draw_moods.py"""
from pathlib import Path
from PIL import Image

OUT = Path(__file__).resolve().parent.parent / "assets/art/moods.png"
S = 11
# rim, shade, base, light, shine
SKINS = {
    "happy": ["3f6b34", "6fa24a", "9ccb5c", "bfe078", "e6f5ac"],
    "fine": ["7d5426", "c98f38", "eebb4e", "f8d673", "fff0b4"],
    "sad": ["7a3427", "b85a37", "de8147", "f0a162", "fbcb97"],
    "leave": ["39476f", "5b74a3", "819dc6", "a5bfdd", "d3e3f1"],
}
INK = "3a2030"
# e eye, m mouth, w tear, b blush
MARKS = {
    "happy": ["", "", "", "...e...e...", "...e...e...", "", "..m.....m..", "...mmmmm...", "....mmm....", "", ""],
    "fine": ["", "", "", "...e...e...", "...e...e...", "", "", "...m...m...", "....mmm....", "", ""],
    "sad": ["", "", "", "...e...e...", "...e...e...", "", "", "....mmm....", "...m...m...", "", ""],
    "leave": ["", "", "", "..ee...ee..", "...e...e...", ".......w...", "....mmm.w..", "...m...m...", "", "", ""],
}


def rgb(code):
    return tuple(int(code[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


sheet = Image.new("RGBA", (S * len(SKINS), S))
for n, (name, skin) in enumerate(SKINS.items()):
    for y in range(S):
        for x in range(S):
            dx, dy = x - 5, y - 5
            far = dx * dx + dy * dy
            if far > 29:
                continue
            lit = -dx * 0.6 - dy                      # light from the upper left
            tone = 0 if far > 19 else 1 if lit < -3 else 3 if lit > 2.4 else 2
            if (x, y) in ((3, 2), (4, 2)):
                tone = 4
            colour = rgb(skin[tone])
            row = MARKS[name][y].ljust(S, ".")
            if row[x] in "em":
                colour = rgb(INK)
            elif row[x] == "w":
                colour = rgb("e8f6ff")
            sheet.putpixel((n * S + x, y), colour)
sheet.save(OUT)
print(OUT)
