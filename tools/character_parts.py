"""Hand-drawn parts of the character: faces, hair, helmets, shirt details (original art).
Used by draw_character.py. Letters: # outline, d b l dark/middle/light of the part's colour,
r the accent colour (hair band, trim), e E iris and pupil, w white of the eye,
t T skin and skin in shadow, p blush, m mouth. A dot is see-through.

A head picture is 21 x 26; the skull is in columns 4 to 15, rows 4 to 17. `pic` takes
{row: text} so only the used rows are typed.
"""


def pic(rows, w=21, h=26):
    out = []
    for y in range(h):
        line = rows.get(y, "")
        assert len(line) <= w, (y, line)
        out.append(line.ljust(w, "."))
    return out


NONE = pic({})
SKULL_DOWN = {4: ".......######", 5: "......#TttttT#", 6: ".....#TttttttT#", 7: "....#TttttttttT#",
              8: "....#TttttttttT#", 9: "....#TttttttttT#", 10: "....#TTTTTTTTTT#", 11: "....#tddttttddt#",
              12: "....#tEEttttEEt#", 13: "....#tweTttTwet#", 14: "....#teetttteet#", 15: ".....#pttmmttp#",
              16: "......#TttttT#", 17: "......########"}
SKULL_SIDE = {4: "......#######", 5: ".....#ttttttt#", 6: "....#ttttttttt#", 7: "...#Ttttttttttt#",
              8: "...#TTtttttttTt#", 9: "...#TTTttttttTt#", 10: "...#TTTtttTTTTT#", 11: "...#TTTTTttttdd#",
              12: "...#TTTTttttEEt#", 13: "....#TTTttttwet#", 14: ".....#TTttttee#", 15: "......#TTtpttm#",
              16: ".......#TTtttt#", 17: "........######"}
SKULL_UP = {4: ".......######", 5: "......#tttttt#", 6: ".....#tttttttt#", 7: "....#TttttttttT#", 8: "....#TttttttttT#",
            9: "....#TttttttttT#", 10: "....#TTttttttTT#", 11: "....#TTTTTTTTTT#", 12: "....#TTTTTTTTTT#",
            13: "....#TTTTTTTTTT#", 14: "....#TTTTTTTTTT#", 15: ".....#TTTTTTTT#", 16: "......#TTTTTT#", 17: "......########"}
LASHES_DOWN = dict(SKULL_DOWN)
LASHES_DOWN.update({11: "....#tttttttttt#", 12: "....#EEEttttEEE#", 13: "....#tweTttTwet#", 15: ".....#pttmmttp#"})
LASHES_SIDE = dict(SKULL_SIDE)
LASHES_SIDE.update({11: "...#TTTTttttttt#", 12: "...#TTTTtttEEEt#", 15: "......#TTtpttm#"})

SHORT_DOWN = pic({2: ".......######", 3: ".....##bllbbb##", 4: "....#bblllbbbbb#", 5: "...#bbllbbbbbbbd#",
                  6: "...#bllbbbbbbbbd#", 7: "...#blbbbbbbbbbd#", 8: "...#bbbbbdbbbbbd#", 9: "...#bbdbbdbbdbdd#",
                  10: "...#bd.dd.bd.ddd#", 11: "...#dd....d...dd#", 12: "...#d..........d#", 13: "....#..........#"})
SHORT_SIDE = pic({2: "......######", 3: "....##bbllbb###", 4: "...#bbllllbbbbb#", 5: "..#bbllbbbbbbbbb#",
                  6: "..#blbbbbbbbbbbd#", 7: "..#blbbbbbbbbbbd#", 8: "..#bbbbbbbbbdbdd#", 9: "..#bbbbbbbbd.ddd#",
                  10: "..#bbbbbbbd...d#", 11: "..#dbbbbd", 12: "..#dbbd", 13: "...#ddd", 14: "....#dd", 15: ".....##"})
SHORT_UP = pic({2: ".......######", 3: ".....##bbllbb##", 4: "....#bbbllllbbb#", 5: "...#bbbbbllbbbbd#",
                6: "...#bbbbbbbbbbbd#", 7: "...#bbbbbbbbbbbd#", 8: "...#bbbbbbbbbbbd#", 9: "...#bbbbbbbbbbbd#",
                10: "...#bbbbbbbbbbdd#", 11: "...#dbbbdbbbdbbd#", 12: "...#dbbbdbbbdbdd#", 13: "...#ddbddbbddbdd#",
                14: "....#ddddbdddddd#"[:15] + "#", 15: ".....#dd#dd#dd#", 16: "......#..#..#"})

LONG_DOWN = pic({2: ".......######", 3: ".....##bbdbbb##", 4: "....#blllbdlllb#", 5: "...#blllbbdblllb#",
                 6: "...#bllbbbdbbllb#", 7: "..#bblbbbddbbbbbb#", 8: "..#bbbbbbddbbbbbb#", 9: "..#bbbbbd.dbbbdbb#",
                 10: "..#bbbdd...dbd.db#", 11: "..#bbd.........db#", 12: "..#bbd.........db#",
                 13: "..#bbd........dbb#", 14: "..#bbd........dbb#", 15: "..#bbbd......dbbb#", 16: "..#bbbd......dbbb#",
                 17: "..#dbbd......dbbd#", 18: "...#bbd......dbb#", 19: "...#dbd......dbd#", 20: "....#d#......#d#",
                 21: ".....#........#"})
LONG_DOWN_BACK = pic({15: "..#dddddddddddddd#", 16: "..#dddddddddddddd#", 17: "..#dddddddddddddd#",
                      18: "...#dddddddddddd#", 19: "...#dddddddddddd#", 20: "....#dddddddddd#", 21: ".....##########"})
LONG_SIDE = pic({2: "......######", 3: "....##bbllbb###", 4: "...#bblllllbbbb#", 5: "..#bblllbbbbbbbb#",
                 6: "..#blllbbbbbbbbd#", 7: ".#bbllbbbbbbbbdd#", 8: ".#bblbbbbbbbbd.d#", 9: ".#bbbbbbbbbbd", 10: ".#bbbbbbbbbd",
                 11: ".#bbbbbbbbd", 12: ".#bbbbbbbd", 13: ".#bbbbbbbd", 14: ".#dbbbbbbd", 15: ".#dbbbbbdd", 16: ".#dbbbbbd#",
                 17: ".#ddbbbbd#", 18: "..#dbbbbd#", 19: "..#dbbbd#", 20: "..#ddbbd#", 21: "...#dbd#", 22: "....###"})
LONG_UP = pic({2: ".......######", 3: ".....##bbllbb##", 4: "....#bblllllbbb#", 5: "...#bbblllllbbbb#",
               6: "...#bbbbllbbbbbb#", 7: "..#bbbbbbbbbbbbbb#", 8: "..#bbbbbbbbbbbbbb#", 9: "..#bbbbbbbbbbbbbd#",
               10: "..#bbbbbbbbbbbbbd#", 11: "..#bbbdbbbbbbdbbd#", 12: "..#bbbdbbbbbbdbbd#", 13: "..#bbbdbbbdbbdbbd#",
               14: "..#bbbdbbbdbbdbbd#", 15: "..#bbbdbbbdbbdbdd#", 16: "..#dbbbbbbdbbbbdd#", 17: "..#dbbbbdbbbbbbdd#",
               18: "...#bbbbdbbbdbbd#", 19: "...#dbbbdbbbdbdd#", 20: "....#dbbbbbbddd#", 21: ".....#dbdbbddd#", 22: "......##d##d##"})


def band(art, rows):
    """A hair band in the accent colour."""
    out = list(art)
    for y, x0, x1 in rows:
        out[y] = "".join("r" if x0 <= x <= x1 and ch in "dbl" else ch for x, ch in enumerate(out[y]))
    return out


# caps and helmets leave the eyes free: columns 6 to 13 below the brim stay empty
CAP_DOWN = pic({2: "......########", 3: "....##bbllbbbb##", 4: "...#bbllllbbbbbd#", 5: "...#bbllbbbbbbbd#",
                6: "...#bbbbbbbbbbdd#", 7: "..#rrrrrrrrrrrrrr#", 8: "..#rrrrrrrrrrrrrr#", 9: "...#bdddddddddbd#",
                10: "...#bd........bd#", 11: "...#bd........bd#", 12: "...#bd........bd#", 13: "...#rr........rr#", 14: "....##........##"})
CAP_SIDE = pic({2: ".....#######", 3: "...##bbllbbb##", 4: "..#bbllllbbbbb#", 5: "..#bbllbbbbbbbd#", 6: "..#bbbbbbbbbbbd#",
                7: "..#rrrrrrrrrrrrr#", 8: "..#rrrrrrrrrrrrr#", 9: "..#dbbbbd#######", 10: "..#dbbbbd#", 11: "...#dbbd#",
                12: "...#rrrr#", 13: "...#rrrr#", 14: "....####"})
CAP_UP = pic({2: "......########", 3: "....##bbllbbbb##", 4: "...#bbllllbbbbbd#", 5: "...#bbllbbbbbbbd#", 6: "...#bbbbbbbbbbdd#",
              7: "..#rrrrrrrrrrrrrr#", 8: "..#rrrrrrrrrrrrrr#", 9: "...#bbbbbbbbbbdd#", 10: "...#bbbbbbbbbbdd#",
              11: "...#bbbbbbbbbbdd#", 12: "...#dbbbbbbbbddd#", 13: "...#rrrrrrrrrrrr#", 14: "....############"})
HELM_DOWN = pic({0: ".........##", 1: "........#rr#", 2: "......###rr###", 3: "....##lbdrrdbb##", 4: "...#llbbdrrdbbbd#",
                 5: "...#llbbdrrdbbbd#", 6: "...#lbbbdrrdbbdd#", 7: "..#llllllllllllbb#", 8: "..#dddddddddddddd#",
                 9: "...#lb........bd#", 10: "...#lb...ld...bd#", 11: "...#lb........bd#", 12: "...#lb........bd#",
                 13: "...#bb........dd#", 14: "...#bbd......ddd#", 15: "....#bd......dd#", 16: ".....##......##"})
HELM_SIDE = pic({0: ".....######", 1: "...##rrrrrr##", 2: "..#rrrrrrrrrr#", 3: ".#rrr##bbbb####", 4: ".#rr#lllbbbbbbd#",
                 5: ".#r#blllbbbbbbd#", 6: ".#r#bllbbbbbbdd#", 7: "..#lllllllllllbb#", 8: "..#ddddddddddddd#",
                 9: "...#bbbbbd....d#", 10: "...#blbbbd", 11: "...#blbbd", 12: "...#bbbbd", 13: "...#bbbbd", 14: "....#bbbd",
                 15: ".....#bbd#", 16: "......###"})
HELM_UP = pic({0: "........####", 1: "........#rr#", 2: "......###rr###", 3: "....##bblrrbbd##", 4: "...#bbllbrrbbbdd#",
               5: "...#bllbbrrbbbdd#", 6: "...#blbbbrrbbbdd#", 7: "...#bbbbbrrbbbdd#", 8: "..#llllllllllllbd#", 9: "..#dddddddddddddd#",
               10: "...#bbbbbbbbbddd#", 11: "...#bbbbbbbbbddd#", 12: "...#bbbbbbbbbddd#", 13: "...#bbbbbbbbbddd#", 14: "...#dbbbbbbbdddd#",
               15: "....#dddddddddd#", 16: ".....##########"})

# diving (3.1): a mask with a snorkel, and a round helmet with a window
MASK_DOWN = pic({4: "................#r#", 5: "................#r#", 6: "................#r#", 7: "................#r#", 8: "................#r#",
                 9: "................#r#", 10: "....#rrrrrrrrrr##r#", 11: "...#rl..brrb..lr#r#", 12: "...#rb..brrb..br#r#", 13: "...#rb..brrb..br#r#",
                 14: "...#rb..brrb..brrr#", 15: "....#rrrr##rrrr###"})
MASK_SIDE = pic({2: ".....#r#", 3: ".....#r#", 4: ".....#r#", 5: ".....#r#", 6: ".....#r#", 7: ".....#r#", 8: ".....#r#", 9: ".....#r#",
                 10: ".....#r#..#rrrrr#", 11: "...####r####bbllr#", 12: "...#rrrrrrrb..lr#", 13: "....####r#rb..br#", 14: ".........##rrrrr#", 15: "...........#####"})
MASK_UP = pic({4: "..#r#", 5: "..#r#", 6: "..#r#", 7: "..#r#", 8: "..#r#", 9: "..#r#", 10: "..#r############", 11: "..#rrrrrrrrrrrrr#", 12: "...##############"})
DIVER_DOWN = pic({2: "......########", 3: "....##bblllbbb##", 4: "...#bblllbbbbbbd#", 5: "..#bbllbbbbbbbbdd#", 6: "..#bblbrrrrrrbbdd#",
                  7: "..#bbbrrrrrrrrbbd#", 8: "..#bbr........rbd#", 9: "..#br........w.rd#", 10: "..#br.......w..rd#", 11: "..#br..........rd#",
                  12: "..#br..........rd#", 13: "..#br..........rd#", 14: "..#br..........rd#", 15: "..#bbr........rbd#", 16: "...#bdrrrrrrrrdd#",
                  17: "...#rrrrrrrrrrrr#", 18: "....############"})
DIVER_SIDE = pic({2: ".....########", 3: "...##bblllbbb##", 4: "..#bblllbbbbbbd#", 5: ".#bbllbbbbbbbbdd#", 6: ".#bblbbbbbbbbbdd#",
                  7: ".#bbbbbbbbrrrrrd#", 8: ".#bbbbbbbbr..w.r#", 9: ".#bbbrrrbbr.w..r#", 10: ".#bbbrdrbbr....r#", 11: ".#bbbrrrbbr....r#",
                  12: ".#bbbbbbbbr....r#", 13: ".#dbbbbbbbr....r#", 14: ".#dbbbbbbbrrrrrd#", 15: ".#ddbbbbbbbbbbdd#", 16: "..#dddddddddddd#",
                  17: "..#rrrrrrrrrrrr#", 18: "...############"})
DIVER_UP = pic({2: "......########", 3: "....##bblllbbb##", 4: "...#bblllbbbbbbd#", 5: "..#bbllbbbbbbbbdd#", 6: "..#bblbbbbbbbbbdd#",
                7: "..#bblbbbbbbbbbdd#", 8: "..#bbbbbrrrrbbbdd#", 9: "..#bbbbrrddrrbbdd#", 10: "..#bbbbrdlbdrbbdd#", 11: "..#bbbbrdbbdrbbdd#",
                12: "..#bbbbrrddrrbbdd#", 13: "..#bbbbbrrrrbbbdd#", 14: "..#dbbbbbbbbbbddd#", 15: "..#ddbbbbbbbbdddd#", 16: "...#dddddddddddd#",
                17: "...#rrrrrrrrrrrr#", 18: "....############"})

# name: (in front: down, side, up), (behind the body: down, side, up)
HEADS = {
    "face": ((pic(SKULL_DOWN), pic(SKULL_SIDE), pic(SKULL_UP)), (NONE, NONE, NONE)),
    "face_lashes": ((pic(LASHES_DOWN), pic(LASHES_SIDE), pic(SKULL_UP)), (NONE, NONE, NONE)),
    "short": ((SHORT_DOWN, SHORT_SIDE, SHORT_UP), (NONE, NONE, NONE)),
    "long": ((band(LONG_DOWN, [(6, 4, 15)]), band(LONG_SIDE, [(6, 3, 15)]),
              band(LONG_UP, [(6, 4, 15)])), (LONG_DOWN_BACK, NONE, NONE)),
    "cap": ((CAP_DOWN, CAP_SIDE, CAP_UP), (NONE, NONE, NONE)),
    "helmet": ((HELM_DOWN, HELM_SIDE, HELM_UP), (NONE, NONE, NONE)),
}


def chest(*lines):
    return pic(dict(enumerate(lines)), 8, 9)


PLAIN = chest()
CHESTS = {   # 8 x 9, from the neck down; the belt is row 6
    "plain": (chest("..tttt", "...tt", "...l"), chest("....tt"), PLAIN),
    "laced": (chest("..rttr", "...rr", "...rr", "", "", "", "...rr"), chest("....rr", ".....r"), chest("..rrrr")),
    "coat": (chest("rrrrrrrr", ".rrrrrr", "...dr", "...d", "...dr", "...d", "rrrrrrrr"),
             chest("rrrrrrrr", ".rrrrrr", "......d", "......r", "......d", "", "rrrrrrrr"), chest("rrrrrrrr", ".rrrrrr", "", "", "", "", "rrrrrrrr")),
    "sash": (chest("rr", ".rrr", "..rrr", "...rrr", "....rrr", ".....rrr", "dddddddd"),
             chest("rr", ".rrr", "..rrr", "...rrr", "....rrr", ".....rrr", "dddddddd"), chest("......rr", "....rrr", "...rrr", "..rrr", ".rrr", "rrr", "dddddddd")),
    "plate": (chest("rrrrrrrr", ".lll.dd", ".lbbbbd", ".bbdbbd", "..bdbb", ".dddddd", "rrrrrrrr"),
              chest("rrrrrrrr", "..lll", "..lbbb", "", "", ".dddddd", "rrrrrrrr"), chest("rrrrrrrr", "...dd", "...dd", "...dd", "...dd", ".dddddd", "rrrrrrrr")),
    "tusks": (chest("d......d", "rr....rr", ".rr..rr", "..r..r", "...rr", "", "dddddddd"),
              chest("d......d", "....rrr", "...rr", "...r", "", "", "dddddddd"), chest("d......d", "", "..dddd", "", "..dddd", "", "dddddddd")),
}

# --- People (2.8): hats sit on "under" hair, which is only what shows below them ---------------

def only(art, first):
    """The rows of a picture from `first` on."""
    return ["." * 21 if y < first else line for y, line in enumerate(art)]


BRIM = {8: ".#bblllllbbbbbbbbd#", 9: "#bblllbbbbbbbbbbbdd#", 10: ".##dddddddddddddd##"}
HAT_DOWN = pic({2: "......########", 3: ".....#bbllbbbb#", 4: "....#bblllbbbbd#", 5: "....#bbllbbbbbd#", 6: "....#rrrrrrrrrr#",
                7: "..###rrrrrrrrrr###", **BRIM})
HAT_SIDE = pic({2: ".....########", 3: "....#bbllbbbb#", 4: "...#bblllbbbbd#", 5: "...#bbllbbbbbd#", 6: "...#rrrrrrrrrr#",
                7: ".###rrrrrrrrrr###", 8: "#bblllllbbbbbbbbd#", 9: "#bblllbbbbbbbbbbdd#", 10: ".##ddddddddddddd##"})

HOOD_DOWN = pic({2: ".......######", 3: ".....##bbllbb##", 4: "....#bbbllbbbbb#", 5: "...#bbllbbbbbbbd#", 6: "...#bblbbbbbbbbd#",
                 7: "..#bblbddddddbbbd#", 8: "..#bbbd......dbbd#", 9: "..#bbd........dbd#", 10: "..#bbd........dbd#",
                 11: "..#bbd........dbd#", 12: "..#bbd........dbd#", 13: "..#bbd........dbd#", 14: "..#bbd........dbd#",
                 15: "..#bbbd......dbbd#", 16: "..#dbbbd....dbbbd#", 17: "...#dbbbddddbbbd#", 18: "....#ddbbbbbbdd#", 19: ".....##########"})
HOOD_SIDE = pic({2: "......#####", 3: "....##bbllb##", 4: "...#bblllbbbb#", 5: "..#bbllbbbbbbb#", 6: "..#bblbbbbbbbbd#",
                 7: ".#bblbbbbbbbbbd#", 8: ".#bblbbbbbbd", 9: ".#bbbbbbbbd", 10: ".#bbbbbbbbd", 11: ".#bbbbbbbd", 12: ".#bbbbbbbd",
                 13: ".#bbbbbbbd", 14: ".#dbbbbbbd", 15: ".#dbbbbbbbd", 16: "..#dbbbbbbbd#", 17: "..#ddbbbbbbdd#", 18: "...#dddddddd#",
                 19: "....########"})
HOOD_UP = pic({2: ".......######", 3: ".....##bbllbb##", 4: "....#bbblllbbbb#", 5: "...#bbbllbbbbbbd#", 6: "...#bblbbbbbbbbd#",
               **{y: "..#bblbbbbbbbbbdd#" if y < 11 else "..#bbbbbbbbbbbbdd#" for y in range(7, 16)}, 16: "..#dbbbbbbbbbbddd#",
               17: "...#dbbbbbbbbddd#", 18: "....#dddddddddd#", 19: ".....##########"})

BUN_DOWN = pic({0: "........####", 1: ".......#bllb#", 2: ".......#dbbd##", 3: ".....##ddddbb##", 4: "....#bllbbbblbb#", 5: "...#bllbbdbbblbb#",
                6: "...#blbbbdbbbbbb#", 7: "...#bbbbddbbbbbd#", 8: "...#bbbbd.dbbbbd#", 9: "...#bbdd...ddbbd#", 10: "...#bd.......dbd#",
                11: "...#d..........d#", 12: "...#d..........d#", 13: "....#..........#"})
BUN_SIDE = pic({0: "..####", 1: ".#bllb#", 2: ".#bbbd#####", 3: "..#ddbbllbb###", 4: "...#bbllllbbbbb#", 5: "..#bbllbbbbbbbbb#",
                6: "..#blbbbbbbbbbbd#", 7: "..#bbbbbbbbbbbbd#", 8: "..#bbbbbbbbbbd.d#", 9: "..#dbbbbbbbbd", 10: "...#dbbbbbdd",
                11: "...#ddbbdd", 12: "....#dddd", 13: ".....##d"})
BUN_UP = pic({0: "........####", 1: ".......#bllb#", 2: "......##dbbd##", 3: ".....#bbddddbb#", 4: "....#bbllbblllb#", 5: "...#bbllbbbbbllb#",
              6: "...#bblbbbbbbblb#", 7: "...#bbbbbbbbbbbd#", 8: "...#bbbbbbbbbbbd#", 9: "...#bbbbbbbbbbbd#", 10: "...#dbbbbbbbbbdd#",
              11: "...#ddbbbbbbbddd#", 12: "....#ddbbbbbddd#", 13: ".....#ddbbbddd#", 14: "......#ddddd#", 15: ".......#####"})

CURLY_DOWN = pic({1: "......##.##.##", 2: "....##bb#bb#bb##", 3: "...#bllbdbllbdbb#", 4: "..#bllbbbbllbbbbd#", 5: "..#blbdbbblbdbbbd#",
                  6: "..#bbbbbdbbbbbdbd#", 7: "..#bdbbbbbbdbbbbd#", 8: "..#bbbdbbdbbbdbdd#", 9: "..#bbdd.dd.dd.dbd#", 10: "..#dbd........dbd#",
                  11: "..#dbd........dd#", 12: "...#dd........d#", 13: "....#..........#"})
CURLY_SIDE = pic({1: ".....##.##.##", 2: "...##bb#bb#bb##", 3: "..#bllbdbllbdbb#", 4: ".#bllbbbbllbbbbd#", 5: ".#blbdbbblbdbbbd#",
                  6: ".#bbbbbdbbbbbdbd#", 7: ".#bdbbbbbbdbbbbd#", 8: ".#bbbdbbdbbd.dbd#", 9: ".#bbbbbbbdd...d#", 10: ".#bdbbdbbd", 11: ".#dbbbbbd",
                  12: "..#dbbdbd", 13: "..#dddbd", 14: "...##dd", 15: ".....#"})
CURLY_UP = pic({1: "......##.##.##", 2: "....##bb#bb#bb##", 3: "...#bllbdbllbdbb#", 4: "..#bllbbbbllbbbbd#", 5: "..#blbdbbblbdbbbd#",
                6: "..#bbbbbdbbbbbdbd#", 7: "..#bdbbbbbbdbbbbd#", 8: "..#bbbdbbdbbbdbbd#", 9: "..#bbbbbbbbdbbbbd#", 10: "..#dbbdbbbbbbdbdd#",
                11: "..#dbbbbbdbbbbbdd#", 12: "...#dbdbbbbdbbdd#", 13: "...#ddbbbdbbbddd#", 14: "....#dddbbbddd##", 15: ".....##dd##dd#", 16: ".......##..##"})

BEARD_DOWN = pic({13: "....#d........d#", 14: "....#bd......db#", 15: "....#bbbdmmdbbd#", 16: "....#bblbbbbbbd#", 17: ".....#bllbbbbd#",
                  18: "......#dbbbdd#", 19: ".......######"})
BEARD_SIDE = pic({13: ".......dd", 14: ".......#bbd", 15: ".......#dbbbdd#", 16: "........#bblbbb#", 17: "........#dblbbd#", 18: ".........#dbdd#",
                  19: "..........####"})

SCARF_DOWN = pic({2: "......########", 3: "....##bbllbbbb##", 4: "...#bbllllbbbbbd#", 5: "...#blbrbblrbbrd#", 6: "...#bbbbbbbbbbdd#",
                  7: "...#ddbbbbbbdddd#", 8: "....############"})
SCARF_SIDE = pic({2: ".....#######", 3: "...##bbllbbb##", 4: "..#bbllllbbbbb#", 5: "..#blbrbblrbbrd#", 6: ".##bbbbbbbbbbdd#", 7: "#bddbbbbbbddddd#",
                  8: "#bbd############", 9: ".#bd#", 10: "..#d#", 11: "...#"})
SCARF_UP = pic({2: "......########", 3: "....##bbllbbbb##", 4: "...#bbllllbbbbbd#", 5: "...#blbrbblrbbrd#", 6: "...#bbbbbbbbbbdd#",
                7: "...#ddddbbbddddd#", 8: "....####dbbd####", 9: ".......#bddb#", 10: "......#bd##db#", 11: "......#d#..#d#", 12: ".......#....#"})

HEADS.update({
    "short_under": ((only(SHORT_DOWN, 9), only(SHORT_SIDE, 9), only(SHORT_UP, 9)), (NONE, NONE, NONE)),
    "long_under": ((only(LONG_DOWN, 9), only(LONG_SIDE, 9), only(LONG_UP, 9)), (LONG_DOWN_BACK, NONE, NONE)),
    "hat": ((HAT_DOWN, HAT_SIDE, HAT_DOWN), (NONE, NONE, NONE)),
    "hood": ((HOOD_DOWN, HOOD_SIDE, HOOD_UP), (NONE, NONE, NONE)),
    "bun": ((BUN_DOWN, BUN_SIDE, BUN_UP), (NONE, NONE, NONE)),
    "curly": ((CURLY_DOWN, CURLY_SIDE, CURLY_UP), (NONE, NONE, NONE)),
    "beard": ((BEARD_DOWN, BEARD_SIDE, NONE), (NONE, NONE, NONE)),
    "scarf": ((SCARF_DOWN, SCARF_SIDE, SCARF_UP), (NONE, NONE, NONE)),
    "mask": ((MASK_DOWN, MASK_SIDE, MASK_UP), (NONE, NONE, NONE)),
    "diver": ((DIVER_DOWN, DIVER_SIDE, DIVER_UP), (NONE, NONE, NONE)),
})
CHESTS["apron"] = (chest(".r....r", ".rrrrrr", ".rrrrrr", ".rrrrrr", ".rrrrrr", ".rrrrrr", "dddddddd", ".rrrrrr", ".rrrrrr"),
                   chest(".....r", "....rrrr", "....rrrr", "....rrrr", "....rrrr", "....rrrr", "dddddddd", "....rrrr", "....rrrr"),
                   chest(".r....r", "..r..r", "...rr", "..r..r", ".r....r", "", "dddrrddd"))
