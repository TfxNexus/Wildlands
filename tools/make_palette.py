"""Makes the shared palette (D-060) from the art that sets the standard: the CraftPix scenery,
our creatures, the cave rock, our ground and water. Near-equal colours are merged. Writes tools/palette.gpl, which
Pixelorama and LibreSprite can open, and tools/check_art.py compares art with it.
Only run it again if the scenery changes: python tools/make_palette.py"""
import collections
import colorsys
import math

from PIL import Image

from check_art import CLOSE, PALETTE, lab

SOURCES = ["pack/trees", "pack/rocks", "pack/plants", "pack/landmarks", "pack/cave_rock", "pack/stations", "pack/floor", "ground", "water"] + \
    ["creatures/" + name for name in ("boar", "wolf", "goat", "rabbit", "slime", "spitter", "slime_king", "great_boar", "scorpion", "snake",
                                      "crab", "bat", "spider", "shark", "turtle", "jellyfish", "shoal")]

counts = collections.Counter()
for name in SOURCES:
    image = Image.open("assets/art/%s.png" % name).convert("RGBA")
    counts.update(p[:3] for p in image.getdata() if p[3] > 200)
palette = []
for colour, _ in counts.most_common():
    if all(math.dist(lab(colour), lab(other)) >= CLOSE for other in palette):
        palette.append(colour)


def order(colour):  # greys first, then round the colour wheel, dark to light
    hue, light, strength = colorsys.rgb_to_hls(*(v / 255 for v in colour))
    return (-1 if strength < 0.1 else int(hue * 12), light)


palette.sort(key=order)
with open(PALETTE, "w", newline="\n") as f:
    f.write("GIMP Palette\nName: Wildlands\nColumns: 12\n#\n")
    for colour in palette:
        f.write("%3d %3d %3d\t%02x%02x%02x\n" % (*colour, *colour))
print("%d colours from %d" % (len(palette), len(counts)))
