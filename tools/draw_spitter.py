"""Makes assets/art/enemy_spitter.png: the slime sheet turned orange.
Run from the project folder: python3 tools/draw_spitter.py"""
from PIL import Image

sheet = Image.open("assets/art/enemy.png").convert("RGBA")
hue, sat, val = sheet.convert("RGB").convert("HSV").split()
# only strongly coloured pixels are slime body; eyes and outline stay
body = sat.point(lambda s: 255 if s > 90 else 0)
orange = Image.merge("HSV", (Image.new("L", sheet.size, 16), sat, val)).convert("RGB")
out = sheet.convert("RGB")
out.paste(orange, (0, 0), body)
out.putalpha(sheet.getchannel("A"))
out.save("assets/art/enemy_spitter.png")
