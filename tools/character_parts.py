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


CAP_DOWN = pic({2: "......########", 3: "....##bbllbbbb##", 4: "...#bbllllbbbbbd#", 5: "...#bbllbbbbbbbd#",
                6: "...#bbbbbbbbbbdd#", 7: "..#rrrrrrrrrrrrrr#", 8: "..#rrrrrrrrrrrrrr#", 9: "...#bd#......#bd#",
                10: "...#bd#......#bd#", 11: "...#bd#......#bd#", 12: "...#rr#......#rr#", 13: "...#rr#......#rr#", 14: "....##........##"})
CAP_SIDE = pic({2: ".....#######", 3: "...##bbllbbb##", 4: "..#bbllllbbbbb#", 5: "..#bbllbbbbbbbd#", 6: "..#bbbbbbbbbbbd#",
                7: "..#rrrrrrrrrrrrr#", 8: "..#rrrrrrrrrrrrr#", 9: "..#dbbbbd#######", 10: "..#dbbbbd#", 11: "...#dbbd#",
                12: "...#rrrr#", 13: "...#rrrr#", 14: "....####"})
CAP_UP = pic({2: "......########", 3: "....##bbllbbbb##", 4: "...#bbllllbbbbbd#", 5: "...#bbllbbbbbbbd#", 6: "...#bbbbbbbbbbdd#",
              7: "..#rrrrrrrrrrrrrr#", 8: "..#rrrrrrrrrrrrrr#", 9: "...#bbbbbbbbbbdd#", 10: "...#bbbbbbbbbbdd#",
              11: "...#bbbbbbbbbbdd#", 12: "...#dbbbbbbbbddd#", 13: "...#rrrrrrrrrrrr#", 14: "....############"})
HELM_DOWN = pic({0: "........####", 1: "........#rr#", 2: "......###rr###", 3: "....##bblrrbbd##", 4: "...#bbllbrrbbbdd#",
                 5: "...#bllbbrrbbbdd#", 6: "...#blbbbrrbbbdd#", 7: "...#bbbbbbbbbbdd#", 8: "..#llllllllllllbd#",
                 9: "..#dddddddddddddd#", 10: "...#bb#..##..#dd#", 11: "...#lb#..lb..#bd#".replace("lb..", "bd.."),
                 12: "...#lb#..bd..#bd#", 13: "...#bb#..##..#dd#", 14: "...#bbd#....#ddd#", 15: "....#bd#....#dd#", 16: ".....###....###"})
HELM_SIDE = pic({0: "...######", 1: "..#rrrrrr###", 2: ".#rrr#####rr##", 3: ".#rr#bblllbbbb##", 4: ".#r#bblllbbbbbd#",
                 5: ".#rbblllbbbbbbdd#", 6: "..#bbllbbbbbbbdd#", 7: "..#bbbbbbbbbbbdd#", 8: "..#lllllllllllllb#", 9: "..#dddddddddddddd#",
                 10: "..#bbbbbd#...#d#", 11: "..#bblbbd#", 12: "..#bbbbbd#", 13: "..#bbbbdd#", 14: "...#bbbdd#", 15: "...#dbbbd#", 16: "....#####"})
HELM_UP = pic({0: "........####", 1: "........#rr#", 2: "......###rr###", 3: "....##bblrrbbd##", 4: "...#bbllbrrbbbdd#",
               5: "...#bllbbrrbbbdd#", 6: "...#blbbbrrbbbdd#", 7: "...#bbbbbrrbbbdd#", 8: "..#llllllllllllbd#", 9: "..#dddddddddddddd#",
               10: "...#bbbbbbbbbddd#", 11: "...#bbbbbbbbbddd#", 12: "...#bbbbbbbbbddd#", 13: "...#bbbbbbbbbddd#", 14: "...#dbbbbbbbdddd#",
               15: "....#dddddddddd#", 16: ".....##########"})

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
SHIELD = (pic({0: "..#######", 1: ".#ddddddd#", 2: "#dlllbbbbd#", 3: "#dllbbbbbd#", 4: "#dlbbrbbbd#", 5: "#dbbrrrbbd#",
               6: "#dbbbrbbbd#", 7: "#dbbbbbbbd#", 8: ".#dbbbbbd#", 9: ".#dbbbbbd#", 10: "..#dbbbd#", 11: "...#ddd#", 12: "....###"}, 11, 13),
          pic({0: "...####", 1: "..#dddd#", 2: ".#dllbbd#", 3: ".#dlbbbd#", 4: ".#dbrbbd#", 5: ".#dbrbbd#", 6: ".#dbrbbd#",
               7: ".#dbbbbd#", 8: "..#dbbd#", 9: "..#dbbd#", 10: "...#dd#", 11: "....##"}, 11, 13),
          pic({0: "..#######", 1: ".#ddddddd#", 2: "#ddddddddd#", 3: "#dddrrrddd#", 4: "#dddrddddd#", 5: "#dddrrrddd#",
               6: "#ddddddddd#", 7: "#ddddddddd#", 8: ".#ddddddd#", 9: ".#ddddddd#", 10: "..#ddddd#", 11: "...#ddd#", 12: "....###"}, 11, 13))
