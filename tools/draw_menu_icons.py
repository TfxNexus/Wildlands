"""Draws assets/art/menu_icons.png (original art): the small pictures in the pause menu and the
settings. 11 px cells in the order of ICONS, which menu_icons.gd reads from
data/menu_icons.json. Each is 9 x 9 with a dark line round it.   python tools/draw_menu_icons.py"""
import json
import os

from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
CELL = 11
INK = "1d1626"
COLOURS = {"h": "fff2b0", "g": "ffd95c", "o": "f0ac2c", "d": "a8641c", "w": "ffffff", "s": "c4ccd8", "t": "7c869c",
           "k": "2a1c25", "b": "5ab0f0", "B": "2c6cc0", "l": "8ad45a", "L": "3c8a34", "r": "f0605a", "R": "a82c3c",
           "p": "b48af0", "n": "a86c34", "N": "6c4026"}
ICONS = {
    "resume": "..g...... .hgg..... .hggg.... .hgggg... .hggggo.. .hgggo... .hggo.... .ggo..... ..o......",
    "save": "bbssssbb. bbskksbbb bbskksbbb bbssssbbb bbbbbbbbb bwwwwwwwb bwttttwwb bwwwwwwwb BwttttwwB",
    "creative": "......... ......hg. .....hgo. ....nno.. ...nn.... ..rn..... .rrr..... rrR...... RR.......",
    "settings": "...sss... .s.sss.s. .sssssss. ssst.tsss sss...sss tsst.tsst .tsssstt. .t.sst.t. ...ttt...",
    "quit": "NNNNNN... Nkkknn... Nkkknn.r. Nkkknn.rr Nkkkngrrr Nkkknn.rr Nkkknn.r. Nkkknn... NNNNNN...",
    "new": "....l.... ...lll... ..lllll.. .lllLLl.. ...lL.... ..lllLl.. .llllLLl. ....n.... ....N....",
    "open": "......... .ggg..... ggggggg.. gdddddddd gdhhhhhhh ddhgggggo dhgggggo. dhgggggo. ooooooo..",
    "help": "..ggggg.. .gg...gg. .gg...gg. .....ggo. ....ggo.. ...ggo... ...gg.... ......... ...gg....",
    "records": "o.ggggg.o oghggggoo o.hgggo.o .ohgggoo. ...ggo... ....o.... ....o.... ...ddd... ..ddddd..",
    "credits": ".rr...rr. rwrr.rrrr rwrrrrrrr rrrrrrrrR .rrrrrrR. ..rrrrR.. ...rrR... ....R.... .........",
    "master": "....s.... ...ss..b. .sss.b..b ssss..b.b ssss..b.b ssst..b.b .sst.b..b ...tt..b. ....t....",
    "music": "...gggggg ...gooooo ...g....o ...g....o ...g....o .ggg..ggo gggo.ggoo ggoo.goo. .oo......",
    "effects": "....h.... .g..h..g. ..g.h.g.. ....g.... hhhgwghhh ....g.... ..g.h.g.. .g..h..g. ....h....",
    "mute_away": "....s..r. ...ss.r.. .sssrr... sssrr.... ssrrs.... srrts.... rrstt.... r..tt.... ....t....",
    "fullscreen": "sss...sss s.......s s.......s ......... ......... ......... s.......s s.......s sss...sss",
    "vsync": "sssssssss sbbbbbbbs sbbbbwbbs sbbwbwbbs sbwbbbwbs sbbbbbbbs sssssssss ...sss... ..sssss..",
    "max_fps": "..sssss.. .swwwwws. swwwwwrws swwwwrwws swwwrwwws swwkkwwws swwkkwwws .swwwwws. ..sssss..",
    "view": "..sss.... .sbbbs... sbwbbbs.. sbbbbbs.. sbbbbbs.. .sbbbs... ..sssnn.. .....nnn. ......nn.",
    "interface_size": "sssssssss sgggggggs sssssssss swwwwwwws swBBBwwws swwwwwwws swBBBBBws swwwwwwws sssssssss",
    "backdrop": "bbbbbb... bBBBBb... bBpppppp. bBpPPPPp. bBpPlllll bbpPlLLLl ..ppLLLLl ....lLLLl ....lllll",
    "show_fps": "......... lll.lll.. l...l.l.. ll..lll.. l...l.... l...l.... ......... lllllllll .........",
    "brightness": "....g.... .g..g..g. ..gggg... ..ghhgg.. ggghhhggg ..gghgg.. ..gggg... .g..g..g. ....g....",
    "contrast": "..wwkkk.. .wwwkkkk. wwwwkkkkk wwwwkkkkk wwwwkkkkk wwwwkkkkk wwwwkkkkk .wwwkkkk. ..wwkkk..",
    "saturation": "....b.... ....b.... ...bbb... ..bwbbb.. ..bwbbb.. .bwbbbbB. .bbbbbbB. .bbbbbBB. ..BBBBB..",
    "colour_mode": "......... ..wwwww.. .wwrrrww. wwrrlllww wwrrkkllw wwbbkklww .wwbbbww. ..wwwww.. .........",
    "colour_help": "..rrr.... .rrrrr... .rrrrr... .rrpppll. .bbppplll .bbbbllll .bbbbllll ..bbblll. .........",
    "flashes": ".....gg.. ....gg... ...gg.... ..gggggg. .....ggo. ....ggo.. ...ggo... ..go..... .g.......",
    "aim_help": "....r.... ....r.... ..sssss.. ..s...s.. rrs.r.srr ..s...s.. ..sssss.. ....r.... ....r....",
    "run_toggle": "..nnnn... ..nnnN... ..nnnN... ..nnnN... ..nnnNn.. ..nnnnnnn ..NnnnnnN .kkkkkkkk .........",
    "pause_away": "..sssss.. .sBBBBBs. sBwBwBBBs sBwBwBBBs sBwBwBBBs sBwBwBBBs sBwBwBBBs .sBBBBBs. ..sssss..",
    "break_walls": "nnnnnnnnn NNNNNNNNN nnn.k.nnn NN.lll.NN nn.kLk.nn NNlllllNN nnlllllnn NNNNNNNNN .........",
    "raids": "s.......s ss.....ss .ss...ss. ..ss.ss.. ...sss... ..ss.ss.. nss...ssn .nn...nn. n.n...n.n",
    "events": ".......oo ......oog ....gooo. ...goog.. .wwgoo... wwwwg.... wwwwb.... wwwbb.... .bbb.....",
    "seasons": "...pp.... ..pwwp... ..pwwp.gg ...pp.ggg ....g.gg. oo..gg... ooo.g.... .oooo.... ....o....",
    "food_spoils": "......... ....n.l.. ...nlll.. .rrnrrr.. rwrrrrrr. rrrrkkrr. rrrrkkrR. .rrrrRR.. .........",
    "lean": "......... ..kkk.... sssssssss sttbbbttg stbwbbbts stbbbbbts stbbbbbts sttbbbtts sssssssss",
    "shake": "......... s.gggg.s. .sgooog.s s.gooog.. .sgooog.s s.gooog.. .sgooog.s s.gggg.s. .........",
    "sway": ".......l. ...lllll. ..llllLl. .lllLLll. .llLlll.. .lLlll... .Llll.... L........ .........",
    "minimap": "lllbblll. llbbllrl. lbblllrl. lbbllgll. bbllgllll bbglglll. bblllllll blllllll. .........",
    "coordinates": "...rrr... ..rwwrr.. ..rwwrR.. ..rrrrR.. ...rrR... ...rrR... ....R.... ..ddddd.. .........",
    "hint": "......... .sssssss. .swwwwws. .swkkkws. .swkwwws. .swkkwws. .swkwwws. .ttttttt. .........",
    "vignette": "kkkkkkkkk kkttttkkk ktsssstkk ktswwsstk ktswwwstk ktsswsstk kktsssttk kkkttttkk kkkkkkkkk",
    "controls": "......... sssssssss swswswsws sssssssss swswswsws sssssssss sswwwwwss ttttttttt .........",
    "reset": "...gggg.. .gg...gg. .g.....g. g......g. g.....ggg g......g. .g....... .gg...gg. ...gggg..",
    "back": "......... ...g..... ..gg..... .gggggggg ggggggggg .oooooooo ..oo..... ...o..... .........",
    "places": "..rrr.... .rrrrr... .rrwrr... .rrrrr... ..rrr.... ...r..... .l.r.lll. lllrLlbbl lLllllbbb",
    "journal": ".RRRRRRR. RrrrrrrrR RrgggggrR RrrrrrrrR RrrgggrrR RrrrrrrrR RrrrrrrrR Rwwwwwwww .RRRRRRRR",
}


def rgb(text):
    return tuple(int(text[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


if __name__ == "__main__":
    sheet = Image.new("RGBA", (CELL * len(ICONS), CELL))
    for n, (name, text) in enumerate(ICONS.items()):
        rows = text.split()
        assert len(rows) == 9 and all(len(row) == 9 for row in rows), name
        solid = {(x + 1, y + 1): key for y, row in enumerate(rows) for x, key in enumerate(row) if key != "."}
        for x in range(CELL):
            for y in range(CELL):
                if (x, y) in solid:
                    sheet.putpixel((n * CELL + x, y), rgb(COLOURS.get(solid[x, y], COLOURS["p"])))
                elif any((x + a, y + b) in solid for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    sheet.putpixel((n * CELL + x, y), rgb(INK))
    sheet.save(os.path.join(ROOT, "assets", "art", "menu_icons.png"))
    with open(os.path.join(ROOT, "data", "menu_icons.json"), "w", encoding="utf-8", newline="\n") as f:
        f.write(json.dumps(list(ICONS)) + "\n")
    big = sheet.resize((sheet.width * 6, 66), 0)
    print(len(ICONS), "icons")
