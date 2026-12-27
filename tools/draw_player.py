"""The character and the armour layers worn over it (original art).

    python tools/draw_player.py

player.png is the character in plain clothes; player_<item id>.png holds only what
that item adds, in the same layout, and the game stacks them (player_look.gd).
Frames are 16 x 20: columns are the poses, rows are down, up and side (facing right).
"""
import os

from generate_art import (OUT, OUTLINE, SHADOW, PLAYER_POSES, ellipse, hexc, new, outline,
                          put, rect, composite)

W, H = 16, 20


def c(*codes):
    return [hexc(x) for x in codes]


# base, light, dark
SKIN = c("f2c393", "ffd9ae", "cf9168")
HAIR = c("6e4326", "98643a", "4a2b1a")
TUNIC = c("38a39b", "6fd0c2", "247078")
PANTS = c("3d3f7a", "55589c", "2b2c58")
BOOT = c("5a3822", "80542f", "38200f")
BELT = c("4a2e18", "f4c542", "8a5a2c")
EYE, WHITE = c("2a1c33", "ffffff")

# what each worn item is made of: base, light, dark, trim
LOOKS = {
    "coat": c("8a5c34", "b07c48", "603c20", "eadcc0"),
    "sun_wrap": c("e8dcb4", "fff6d8", "b8a878", "c4503c"),
    "iron_chestplate": c("9aa4b8", "d8deea", "626a82", "454a60"),
    "tusk_armor": c("7a4a34", "a06848", "52301f", "f4ecd4"),
    "hide_cap": c("a87444", "cc9860", "74492a", "eadcc0"),
    "iron_helmet": c("9aa4b8", "d8deea", "626a82", "c4503c"),
    "hide_boots": c("a87444", "cc9860", "74492a", "eadcc0"),
    "iron_boots": c("9aa4b8", "e4e9f4", "626a82", "454a60"),
    "gold_helmet": c("e4a428", "ffd048", "b8761c", "c4503c"),
    "gold_chestplate": c("e4a428", "ffd048", "b8761c", "563410"),
    "gold_boots": c("e4a428", "fff6c4", "b8761c", "563410"),
    "wood_shield": c("8a5a2c", "b8803f", "3a2412", "9aa0b4"),
    "iron_shield": c("73a8bc", "96d0dc", "1f3244", "f2c23a"),
}
SLOT = {"coat": "body", "sun_wrap": "body", "iron_chestplate": "body", "tusk_armor": "body",
        "hide_cap": "head", "iron_helmet": "head", "hide_boots": "feet", "iron_boots": "feet",
        "gold_helmet": "head", "gold_chestplate": "body", "gold_boots": "feet",
        "wood_shield": "off", "iron_shield": "off"}


def block(img, x0, y0, x1, y1, col):
    """A filled box with a lit top left corner and a shaded right and bottom edge."""
    base, light, dark = col[:3]
    rect(img, x0, y0, x1, y1, base)
    if x1 > x0 + 1:
        rect(img, x1, y0, x1, y1, dark)
    if y1 > y0 + 1:
        rect(img, x0, y1, x1, y1, dark)
    put(img, x0, y0, light)


def legs(img, direction, step, item):
    """Trousers and boots, or only the boots of `item`."""
    lf, rf = int(step == -1), int(step == 1)
    if direction == "side":
        spans = [(5 + step, 7 + step, lf, 8 + step), (8 - step, 10 - step, rf, 11 - step)]
    else:
        spans = [(5, 7, lf, 7), (8, 10, rf, 10)]
    for x0, x1, up, toe in spans:
        if item is None:
            block(img, x0, 15, x1, 17 - up, PANTS)
            rect(img, x0, 17 - up, toe, 18 - up, BOOT[0])
            put(img, x0, 17 - up, BOOT[1])
            put(img, toe, 18 - up, BOOT[2])
        else:
            col = LOOKS[item]
            rect(img, x0, 16 - up, toe, 18 - up, col[0])
            rect(img, x0, 16 - up, x1, 16 - up, col[3] if item == "hide_boots" else col[1])
            rect(img, x0, 18 - up, toe, 18 - up, col[2])


def arm(img, x, y, col, hand=True):
    rect(img, x, y, x, y + 2, col[0])
    put(img, x, y, col[1])
    if hand:
        put(img, x, y + 3, SKIN[0])


def torso(img, direction, top, swing, extra, item):
    """The shirt and arms, or the body armour that goes over them."""
    col = TUNIC if item is None else LOOKS[item]
    y = top + 8
    block(img, 5, y, 10, y + 4, col)
    if direction == "side":
        if not extra:
            rect(img, 7 - swing, y, 8 - swing, y + 2, col[2])
            put(img, 7 - swing, y, col[1])
            put(img, 8 - swing, y + 3, SKIN[0])
    else:
        arms = {4: max(0, swing), 11: max(0, -swing)}
        swinging = 11 if direction == "down" else 4
        for x, drop in arms.items():
            if not (extra and x == swinging):
                arm(img, x, y + drop, col)
        if extra:  # up over the shoulder, then down in front
            out = 1 if swinging == 11 else -1
            if extra == "raise":
                rect(img, swinging + out, top + 5, swinging + out, y, col[0])
                put(img, swinging + out, top + 4, SKIN[0])
            else:
                rect(img, swinging, y, swinging + out, y + 1, col[0])
                rect(img, swinging + out, y + 2, swinging + out, y + 4, SKIN[0])

    if item is None:
        if direction == "down":
            rect(img, 7, y, 8, y, SKIN[2])            # open collar
            put(img, 6, y, TUNIC[1]); put(img, 9, y, TUNIC[1])
            put(img, 6, y + 2, TUNIC[2])              # seam
        rect(img, 5, y + 4, 10, y + 4, BELT[0])
        if direction != "up":
            bx = 9 if direction == "side" else 7
            put(img, bx, y + 4, BELT[1])
            rect(img, 5, y + 3, 5, y + 4, BELT[2])    # pouch
        else:  # a small pack on the back
            block(img, 6, y, 9, y + 3, c("8a5a2c", "b8803f", "5c3a1c"))
            rect(img, 6, y + 1, 9, y + 1, hexc("5c3a1c"))
    elif item == "coat":
        rect(img, 5, y, 10, y, col[3])                # fur collar
        rect(img, 5, y + 4, 10, y + 4, col[3])        # fur hem
        if direction == "down":
            rect(img, 7, y + 1, 7, y + 3, col[2])
            put(img, 8, y + 1, col[3]); put(img, 8, y + 3, col[3])
    elif item == "sun_wrap":
        for i in range(4):                            # a red sash across the chest
            put(img, 6 + i if direction != "up" else 9 - i, y + i, col[3])
        rect(img, 5, y + 4, 10, y + 4, col[2])
    elif item in ("iron_chestplate", "gold_chestplate"):
        rect(img, 5, y + 4, 10, y + 4, col[3])
        if direction == "down":
            rect(img, 7, y + 1, 7, y + 3, col[1])
            rect(img, 8, y + 1, 8, y + 3, col[2])
        for x in ((4, 11) if direction != "side" else (7 - swing, 8 - swing)):
            put(img, x, y, col[1])                    # shoulder plates
    elif item == "tusk_armor":
        rect(img, 5, y + 4, 10, y + 4, col[2])
        if direction == "down":
            for x, dy in ((6, 1), (9, 1), (7, 2), (8, 2)):
                put(img, x, y + dy, col[3])
        for x in ((4, 11) if direction != "side" else (6 - swing, 9 - swing)):
            put(img, x, y, col[3]); put(img, x, y - 1, col[3])   # tusks on the shoulders


def head(img, direction, top, blink):
    if direction == "up":
        block(img, 4, top + 1, 11, top + 7, HAIR)
        rect(img, 5, top, 10, top, HAIR[0])
        for x, y in ((5, 1), (6, 1), (6, 0), (5, 2), (7, 3), (8, 4)):
            put(img, x, top + y, HAIR[1])
        rect(img, 5, top + 7, 10, top + 7, HAIR[2])
        return
    rect(img, 5, top + 3, 10, top + 7, SKIN[0])
    rect(img, 6, top + 7, 10, top + 7, SKIN[2])
    rect(img, 4, top + 1, 11 if direction == "down" else 10, top + 2, HAIR[0])
    rect(img, 5, top, 10 if direction == "down" else 9, top, HAIR[0])
    for x, y in ((5, 1), (6, 1), (6, 0), (7, 0)):
        put(img, x, top + y, HAIR[1])
    if direction == "down":
        for x in (4, 11):
            rect(img, x, top + 3, x, top + 5, HAIR[0])
        for x in (5, 6, 9, 10):                       # fringe
            put(img, x, top + 3, HAIR[0])
        put(img, 7, top + 3, HAIR[2])
        for x, side in ((6, 5), (9, 10)):
            put(img, x, top + 5, SKIN[2] if blink else EYE)
            if not blink:
                put(img, side, top + 5, WHITE)
        put(img, 5, top + 6, hexc("eb9a80")); put(img, 10, top + 6, hexc("eb9a80"))
        rect(img, 7, top + 7, 8, top + 7, hexc("a85c50"))
    else:
        put(img, 11, top + 6, SKIN[0])                # nose
        rect(img, 4, top + 3, 6, top + 5, HAIR[0])
        put(img, 4, top + 6, HAIR[2])
        put(img, 6, top + 5, SKIN[2])                 # ear
        rect(img, 8, top + 3, 10, top + 3, HAIR[0])
        put(img, 9, top + 5, SKIN[2] if blink else EYE)
        if not blink:
            put(img, 8, top + 5, WHITE)
        put(img, 10, top + 7, hexc("a85c50"))


def helmet(img, direction, top, item):
    col = LOOKS[item]
    base, light, dark, trim = col
    right = 10 if direction == "side" else 11
    rect(img, 4, top, right, top + 2, base)
    rect(img, 5, top - 1, right - 1, top - 1, base)
    rect(img, 5, top, 6, top, light)
    rect(img, right, top, right, top + 2, dark)
    if item == "hide_cap":
        rect(img, 4, top + 3 - 1, right, top + 2, trim)         # fur band
        flaps = [4] if direction == "side" else [4, 11]
        for x in flaps:
            rect(img, x, top + 3, x, top + 5, base)
            put(img, x, top + 5, trim)
    else:
        rect(img, 4, top + 2, right, top + 2, dark)             # brim
        rect(img, 7, top - 1, 8, top - 1, trim)                 # crest
        if direction == "down":
            rect(img, 4, top + 3, 4, top + 6, base); rect(img, 11, top + 3, 11, top + 6, dark)
            rect(img, 7, top + 3, 8, top + 3, base)             # nose guard
        elif direction == "side":
            rect(img, 4, top + 3, 6, top + 6, base); rect(img, 4, top + 6, 6, top + 6, dark)
        else:
            rect(img, 4, top + 3, 11, top + 6, base)
            rect(img, 11, top + 3, 11, top + 6, dark); rect(img, 4, top + 6, 11, top + 6, dark)


def shield(img, direction, top, item):
    """Carried on the other arm from the held item."""
    base, light, rim, boss = LOOKS[item]
    x = {"down": 2, "up": 10, "side": 5}[direction]
    y = top + 9
    rect(img, x, y, x + 3, y + 3, rim)
    rect(img, x + 1, y + 4, x + 2, y + 4, rim)
    rect(img, x + 1, y + 1, x + 2, y + 3, base)
    put(img, x + 1, y + 1, light)
    if direction != "up":
        put(img, x + 2, y + 2, boss)


def figure(direction, pose, item=None):
    """The whole character, or only what `item` adds; no outline or shadow."""
    step, bob, swing, pose_extra = PLAYER_POSES[pose]
    extra = pose_extra if pose_extra in ("raise", "strike") else ""   # the arm
    top = 2 + bob
    img = new(W, H)
    slot = SLOT.get(item)
    if slot in (None, "feet"):
        legs(img, direction, step, item)
    if slot in (None, "body"):
        torso(img, direction, top, swing, extra, item)
    if slot is None:
        head(img, direction, top, pose_extra == "blink")
    if slot == "off":
        shield(img, direction, top, item)
    if slot == "head":
        helmet(img, direction, top, item)
    # an arm reaching up or forward stays in front of the head
    if direction == "side" and extra and slot in (None, "body"):
        col = TUNIC if item is None else LOOKS[item]
        if extra == "raise":
            rect(img, 4, top + 6, 5, top + 9, col[0])
            rect(img, 4, top + 5, 5, top + 5, SKIN[0])
        else:
            rect(img, 8, top + 8, 12, top + 9, col[0])
            rect(img, 13, top + 8, 13, top + 9, SKIN[0])
    return img


def frame(direction, pose, item=None):
    body = figure(direction, pose)
    if item is None:
        shadow = new(W, H)
        ellipse(shadow, 8, 18.4, 5.2, 1.4, SHADOW)
        return composite(shadow, outline(body), body)
    # outline only where the item sticks out past the character, so nothing gets a
    # dark ring across the middle
    part = figure(direction, pose, item)
    under = outline(body)
    edged = outline(part)
    for y in range(H):
        for x in range(W):
            if part.getpixel((x, y))[3] == 0 and under.getpixel((x, y))[3] > 200:
                edged.putpixel((x, y), (0, 0, 0, 0))
    return edged


def build():
    rows = ["down", "up", "side"]
    for item in [None] + list(LOOKS):
        sheet = new(W * len(PLAYER_POSES), H * len(rows))
        for row, direction in enumerate(rows):
            for pose in range(len(PLAYER_POSES)):
                sheet.alpha_composite(frame(direction, pose, item), (pose * W, row * H))
        name = "player.png" if item is None else "player_%s.png" % item
        sheet.save(os.path.join(OUT, name))


if __name__ == "__main__":
    build()
