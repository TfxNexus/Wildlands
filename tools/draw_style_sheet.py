"""Makes docs/media/art_style.png: good examples of our art and the colours they use, next to
each other. New art belongs beside these. Run it again when a sheet changes a lot.

Usage (from the project folder):   python tools/draw_style_sheet.py      Requires Pillow."""
from PIL import Image, ImageDraw

P = "assets/art/pack/"
K = 3
# one row per material: name, pictures (sheet, box), colours from dark to light (docs/ART_GUIDE.md)
ROWS = [
    ("Leaves", [(P + "trees.png", (0, 0, 64, 64)), (P + "trees.png", (0, 192, 64, 256)), (P + "plants.png", (0, 0, 48, 48)), (P + "plants.png", (144, 48, 192, 96))],
     "193926 2d603d 357137 4d843b 68963d 87ab3e 97ba3a"),
    ("Wood", [(P + "walls.png", (120, 0, 168, 24)), (P + "furniture.png", (0, 0, 24, 24)), (P + "stations.png", (48, 0, 96, 48)), ("assets/art/climbs.png", (0, 48, 48, 96)),
              ("assets/art/climbs_tall.png", (0, 80, 80, 160))],
     "2e1a18 452c20 5d3731 82503f 94614a c8966c deb588"),
    ("Rock", [(P + "stones.png", (0, 0, 64, 32)), (P + "stones.png", (0, 64, 64, 96)), (P + "structures.png", (0, 0, 96, 96))],
     "2c252b 61535c 7c6c74 a8979a cabcb9 dccfca"),
    ("Snow", [(P + "trees.png", (0, 64, 64, 128)), (P + "trees.png", (64, 64, 128, 128))], "0f2d28 1b473e 368c47 748b97 acc2c8 d3e7e8 f2ffff"),
]


def main():
    high = 100 * K
    out = Image.new("RGB", (1240, high * len(ROWS)), (32, 28, 36))
    ground = Image.open("assets/art/ground.png").convert("RGBA")
    d = ImageDraw.Draw(out)
    for r, (name, pictures, colours) in enumerate(ROWS):
        back = Image.new("RGBA", (320, 96))
        for x in range(20):
            for y in range(6):
                row = 4 if x < 10 else 2          # half on grass, half on desert: shadows fit both
                column = 16 + (x * 5 + y * 3) % 8
                back.paste(ground.crop((column * 16, row * 16, column * 16 + 16, row * 16 + 16)), (x * 16, y * 16))
        x = 6
        for path, area in pictures:
            art = Image.open(path).convert("RGBA").crop(area)
            back.alpha_composite(art, (x, 92 - art.height))
            x += art.width + 6
        out.paste(back.resize((960, 96 * K), Image.NEAREST).convert("RGB"), (0, r * high))
        d.text((980, r * high + 10), name, fill=(240, 236, 226), font_size=22)
        for i, c in enumerate(colours.split()):
            d.rectangle((980, r * high + 44 + i * 33, 1050, r * high + 72 + i * 33), fill="#" + c)
            d.text((1064, r * high + 48 + i * 33), "#" + c, fill=(210, 204, 196), font_size=18)
    out.save("docs/media/art_style.png")


if __name__ == "__main__":
    main()
