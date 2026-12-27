"""Draws the cave creatures and the pieces of the underground places (1.9).
Run after draw_forge.py, from the project folder: python3 tools/draw_caves.py"""
from PIL import Image

C = {"k": (24, 16, 28, 255), "p": (92, 72, 122, 255), "P": (140, 112, 176, 255), "r": (255, 84, 102, 255),
     "b": (108, 68, 40, 255), "B": (164, 110, 60, 255), "y": (244, 196, 68, 255), "g": (150, 154, 174, 255),
     "c": (80, 188, 224, 255), "C": (196, 244, 255, 255), "d": (40, 96, 150, 255)}
# two poses each: bat (wings up, wings down), spider (legs in, legs out)
BAT = [["................"] * 4 + [
    ".kk..........kk.", ".kppk......kppk.", ".kpppk.kk.kpppk.", "..kpppkPPkpppk..",
    "...kkpPrrPpkk...", ".....kPPPPk.....", "......kkkk......"] + ["................"] * 5,
    ["................"] * 6 + [
    "......k..k......", "......kkkk......", "...kkkPrrPkkk...", "..kpppPPPPpppk..",
    ".kpppkkPPkkpppk.", ".kppk..kk..kppk.", ".kk..........kk."] + ["................"] * 3]
SPIDER = [["................"] * 6 + [
    "....k......k....", "..k..k.kk.k..k..", "...kk.kppk.kk...", ".....kprrpk.....",
    "..kkkkppppkkkk..", ".k...kkppkk...k.", "....k..kk..k....", "...k........k..."] + ["................"] * 2,
    ["................"] * 6 + [
    "...k........k...", "....k..kk..k....", "..kk.kkppkk.kk..", ".k...kprrpk...k.",
    "...kkkppppkkk...", "..k..kkppkk..k..", "..k..k.kk.k..k..", "................"] + ["................"] * 2]
CHEST = [
    "................", "................", "................", "................",
    "...kkkkkkkkkk...", "..kBBBBBBBBBBk..", "..kbbbbbbbbbbk..", "..kkkkkyykkkkk..",
    "..kBBBByyBBBBk..", "..kBBBBBBBBBBk..", "..kbbbbbbbbbbk..", "..kkkkkkkkkkkk..",
    "................", "................", "................", "................"]
OPEN = [
    "................", "...kkkkkkkkkk...", "..kbbbbbbbbbbk..", "..kbBBBBBBBBbk..",
    "..kkkkkkkkkkkk..", "..kkkkkkkkkkkk..", "..kkkkkkkkkkkk..", "..kkkkkyykkkkk..",
    "..kBBBByyBBBBk..", "..kBBBBBBBBBBk..", "..kbbbbbbbbbbk..", "..kkkkkkkkkkkk..",
    "................", "................", "................", "................"]
SUPPORT = [
    "kkkkkkkkkkkkkkkk", "kBBBBBBBBBBBBBBk", "kbbbbbbbbbbbbbbk", "kkkkkBBbkkkkkkkk",
    "....kBbk........", "....kBbk........", "....kBbk........", "....kBbk........",
    "....kBbk........", "....kBbk........", "....kBbk........", "....kBbk........",
    "....kBbk........", "...kkBbkk.......", "..kbbbbbbk......", "..kkkkkkkk......"]
CRYSTAL = [
    "................", ".......kk.......", "......kCck......", "......kCcdk.....",
    "..kk..kCcdk.....", ".kCck.kCcdk.kk..", ".kCcdkkCcdkkCck.", "..kCcdkCcdkCcdk.",
    "..kCcdkCcdkCcdk.", "...kCcdCcdCcdk..", "...kCcdCcdccdk..", "..kkkccdccdckk..",
    "..kgggkkkkkggk..", "...kkkkkkkkkk...", "................", "................"]


def art(rows):
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    for y, row in enumerate(rows):
        for x, key in enumerate(row):
            if key in C:
                img.putpixel((x, y), C[key])
    return img


def widened(path, width):
    sheet = Image.open(path).convert("RGBA")
    if sheet.width >= width:
        return sheet
    grown = Image.new("RGBA", (width, sheet.height), (0, 0, 0, 0))
    grown.paste(sheet, (0, 0))
    return grown


# creatures: columns rest, twitch, step, step; one row each
beasts = Image.new("RGBA", (64, 32), (0, 0, 0, 0))
for row, (a, b) in enumerate([BAT, SPIDER]):
    for col, pose in enumerate([a, a, b, a]):
        beasts.paste(art(pose), (col * 16, row * 16))
beasts.save("assets/art/cave_creatures.png")

cave = widened("assets/art/pack/cave.png", 17 * 24)
for col, rows in enumerate([CHEST, OPEN, SUPPORT, CRYSTAL], 13):
    cell = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    cell.paste(art(rows), (4, 8))
    cave.paste(cell, (col * 24, 0))
cave.save("assets/art/pack/cave.png")

icons = widened("assets/art/pack/icons.png", 84 * 16)
icons.paste(art(CRYSTAL), (83 * 16, 0))
icons.save("assets/art/pack/icons.png")
