"""Draws the fish icons and the iron rod (2.0).
Run after draw_caves.py, from the project folder: python3 tools/draw_fish.py"""
from PIL import Image

FISH = [
    "................", "................", "................", "................",
    "......kkkk......", "....kklllldk.kk.", "...klwkbbbbbkbk.", "..kbkkbbbbbbbbk.",
    "..kbbbbbsbsbbdk.", "...kbssssssbkbk.", "....kksssskk.kk.", "......kkkk......",
    "................", "................", "................", "................"]
# back, light, belly and dark for each kind, in icon order from 84
KINDS = [("7aa6c4", "c8e4f4", "e8f4fa", "4a6a88"),   # sardine
         ("7e9a4a", "c4d878", "f0b48c", "4e6230"),   # trout
         ("6e5a4a", "a48c74", "d8c4a4", "43352c"),   # catfish
         ("d8b4c8", "f6dce8", "fff0f6", "a47c98"),   # cave fish
         ("2e5a9a", "5a90d0", "d4dcec", "1c3660")]   # tuna
ICONS = "assets/art/pack/icons.png"


def colour(code):
    return tuple(int(code[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


sheet = Image.open(ICONS).convert("RGBA")
if sheet.width < 90 * 16:
    grown = Image.new("RGBA", (90 * 16, 16), (0, 0, 0, 0))
    grown.paste(sheet, (0, 0))
    sheet = grown
for n, (back, light, belly, dark) in enumerate(KINDS):
    keys = {"k": (24, 18, 30, 255), "w": (255, 255, 255, 255), "b": colour(back),
            "l": colour(light), "s": colour(belly), "d": colour(dark)}
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    for y, row in enumerate(FISH):
        for x, key in enumerate(row):
            if key in keys:
                img.putpixel((x, y), keys[key])
    sheet.paste(img, ((84 + n) * 16, 0))
# iron rod: the plain rod with its wood turned to steel
rod = sheet.crop((14 * 16, 0, 15 * 16, 16))
rod.putdata([(int(sum(p[:3]) * 0.34), int(sum(p[:3]) * 0.38), min(255, int(sum(p[:3]) * 0.46)), p[3])
             if p[0] > p[2] + 30 else p for p in rod.getdata()])
sheet.paste(rod, (89 * 16, 0))
sheet.save(ICONS)
